/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include "screenreaderagent.h"

#include <QAccessible>
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QMetaObject>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTextDocumentFragment>
#include <QTimer>
#include <qpa/qwindowsysteminterface.h>

#include <algorithm>
#include <unistd.h>

#include <QMetaMethod>
#include <QQmlContext>

#include <private/qobject_p.h>
#include <private/qmetaobject_p.h>
#include <private/qquickaccessibleattached_p.h>
#include <private/qquickitem_p.h>
#include <private/qquickpointerhandler_p.h>

Q_LOGGING_CATEGORY(lcReader, "asteroid.screenreader", QtWarningMsg)

namespace {

const char *const kPath = "/org/asteroidos/a11y/agent";

enum Kind { None = 0, Text = 1, Labelled = 2, Actionable = 3 };

// an implicit clickable larger than this share of the screen is a background, not a node
constexpr qreal kBackgroundShare = 0.6;
// a MouseArea child covering this share of its parent makes the parent the clickable node
constexpr qreal kClickPartShare = 0.8;
// the part of a view a scroll moves at the end of the list
constexpr qreal kPage = 0.75;
// an eosA11yOpaque item hides what is drawn before it when it covers this share of the screen
constexpr qreal kOpaqueShare = 0.9;

bool effectivelyVisible(QQuickItem *item)
{
    for (QQuickItem *i = item; i; i = i->parentItem()) {
        if (!i->isVisible() || i->opacity() <= 0.01)
            return false;
    }
    return true;
}

bool tapHandlerOn(QQuickItem *item)
{
    QQuickItemPrivate *d = QQuickItemPrivate::get(item);
    if (!d->hasPointerHandlers())
        return false;
    for (QQuickPointerHandler *h : d->extra->pointerHandlers) {
        if (h->enabled() && h->inherits("QQuickTapHandler"))
            return true;
    }
    return false;
}

// (a disabled one counts: the screen reader says "disabled")
bool mouseAreaOn(QQuickItem *item)
{
    return item->inherits("QQuickMouseArea") && item->property("acceptedButtons").toInt() != 0;
}

// a signal of o has a receiver (a QML handler counts: onPressAndHold, onLongPressed)
bool signalConnected(QObject *o, const char *name)
{
    const QMetaObject *mo = o->metaObject();
    for (int i = 0; i < mo->methodCount(); i++) {
        const QMetaMethod m = mo->method(i);
        if (m.methodType() == QMetaMethod::Signal && m.name() == name)
            return QObjectPrivate::get(o)->isSignalConnected(uint(QMetaObjectPrivate::signalIndex(m)));
    }
    return false;
}

// a long press does something: a MouseArea's pressAndHold or a TapHandler's longPressed has a handler
bool longPressOn(QQuickItem *item)
{
    if (!item)
        return false;
    if (item->property("eosA11yLongPress").toBool())
        return true;
    if (item->inherits("QQuickMouseArea") && item->isEnabled() && signalConnected(item, "pressAndHold"))
        return true;
    QQuickItemPrivate *d = QQuickItemPrivate::get(item);
    if (d->hasPointerHandlers()) {
        for (QQuickPointerHandler *h : d->extra->pointerHandlers) {
            if (h->enabled() && h->inherits("QQuickTapHandler") && signalConnected(h, "longPressed"))
                return true;
        }
    }
    return false;
}

// where a view is: 0 at its start, 100 at its end
int scrollPercent(QQuickItem *v)
{
    if (!v)
        return -1;
    const bool vertical = v->property("contentHeight").toReal() + v->property("topMargin").toReal()
                    + v->property("bottomMargin").toReal() > v->height() + 1;
    const qreal size = vertical ? v->height() : v->width();
    const qreal content = vertical ? v->property("contentHeight").toReal() : v->property("contentWidth").toReal();
    const qreal origin = vertical ? v->property("originY").toReal() : v->property("originX").toReal();
    const qreal lo = origin - (vertical ? v->property("topMargin").toReal() : v->property("leftMargin").toReal());
    const qreal hi = origin + content + (vertical ? v->property("bottomMargin").toReal() : v->property("rightMargin").toReal()) - size;
    if (hi <= lo)
        return 0;
    const qreal now = v->property(vertical ? "contentY" : "contentX").toReal();
    return qRound(100.0 * qBound<qreal>(0, (now - lo) / (hi - lo), 1));
}

bool scrollsVertically(QQuickItem *v)
{
    const qreal content = v->property("contentHeight").toReal() + v->property("topMargin").toReal()
            + v->property("bottomMargin").toReal();
    return v->property("flickableDirection").toInt() != 1 && content > v->height() + 1;
}

bool scrollsHorizontally(QQuickItem *v)
{
    const qreal content = v->property("contentWidth").toReal() + v->property("leftMargin").toReal()
            + v->property("rightMargin").toReal();
    return v->property("flickableDirection").toInt() != 2 && content > v->width() + 1;
}

bool isView(QQuickItem *item)
{
    return item->inherits("QQuickFlickable") && item->property("interactive").toBool()
            && (scrollsVertically(item) || scrollsHorizontally(item));
}

QString roleKey(QAccessible::Role role)
{
    switch (role) {
    case QAccessible::Button:
    case QAccessible::ButtonMenu:
    case QAccessible::ButtonDropDown:
        return QStringLiteral("button");
    case QAccessible::CheckBox: return QStringLiteral("checkbox");
    case QAccessible::Switch: return QStringLiteral("switch");
    case QAccessible::RadioButton: return QStringLiteral("radio");
    case QAccessible::Slider: return QStringLiteral("slider");
    case QAccessible::Heading: return QStringLiteral("heading");
    case QAccessible::Graphic: return QStringLiteral("image");
    case QAccessible::EditableText: return QStringLiteral("editbox");
    case QAccessible::Link: return QStringLiteral("link");
    case QAccessible::PageTab: return QStringLiteral("tab");
    case QAccessible::ProgressBar: return QStringLiteral("progress");
    case QAccessible::ComboBox: return QStringLiteral("dropdown");
    default: return QString();
    }
}

bool controlRole(QAccessible::Role role)
{
    switch (role) {
    case QAccessible::Button:
    case QAccessible::ButtonMenu:
    case QAccessible::ButtonDropDown:
    case QAccessible::CheckBox:
    case QAccessible::Switch:
    case QAccessible::RadioButton:
    case QAccessible::Slider:
    case QAccessible::SpinBox:
    case QAccessible::ComboBox:
    case QAccessible::Link:
    case QAccessible::PageTab:
    case QAccessible::MenuItem:
    case QAccessible::EditableText:
        return true;
    default:
        return false;
    }
}

bool namedRole(QAccessible::Role role)
{
    switch (role) {
    case QAccessible::Heading:
    case QAccessible::Graphic:
    case QAccessible::ProgressBar:
    case QAccessible::AlertMessage:
    case QAccessible::Clock:
    case QAccessible::Notification:
        return true;
    default:
        return false;
    }
}

bool hasAction(QQuickAccessibleAttached *att)
{
    if (!att)
        return false;
    QStringList actions;
    att->availableActions(&actions);
    return actions.contains(QAccessibleActionInterface::pressAction())
            || actions.contains(QAccessibleActionInterface::toggleAction())
            || actions.contains(QAccessibleActionInterface::increaseAction())
            || actions.contains(QAccessibleActionInterface::decreaseAction());
}

QString plainText(QQuickItem *item)
{
    QString t = item->property("text").toString();
    const int format = item->property("textFormat").toInt();
    // Text.RichText 1, StyledText 4, MarkdownText 3, AutoText 2
    if (format == 1 || format == 4 || (format == 2 && Qt::mightBeRichText(t)))
        t = QTextDocumentFragment::fromHtml(t).toPlainText();
    else if (format == 3)
        t = QTextDocumentFragment::fromMarkdown(t).toPlainText();
    return t.simplified();
}

QRectF sceneRect(QQuickItem *item)
{
    return item->mapRectToScene(QRectF(0, 0, item->width(), item->height()));
}

}

ScreenReaderAgent::ScreenReaderAgent(QObject *parent) : QObject(parent) {}

ScreenReaderAgent::~ScreenReaderAgent()
{
    setService(false);
}

void ScreenReaderAgent::setRoot(QQuickItem *root)
{
    if (m_root == root)
        return;
    m_root = root;
    clear();
    emit rootChanged();
}

void ScreenReaderAgent::setWindowLayer(QQuickItem *layer)
{
    if (m_windowLayer == layer)
        return;
    m_windowLayer = layer;
    emit windowLayerChanged();
}

void ScreenReaderAgent::setLongPressMs(int ms)
{
    if (m_longPressMs == ms || ms < 0)
        return;
    m_longPressMs = ms;
    emit longPressMsChanged();
}

QString ScreenReaderAgent::serviceNameFor(qint64 pid)
{
    return QStringLiteral("org.asteroidos.a11y.agent.p%1").arg(pid);
}

QString ScreenReaderAgent::serviceName() const
{
    return m_registered ? serviceNameFor(::getpid()) : QString();
}

void ScreenReaderAgent::setService(bool on)
{
    if (on == m_service)
        return;
    m_service = on;
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (on) {
        if (!m_bus)
            m_bus = new ScreenReaderAgentBus(this);
        if (bus.isConnected() && bus.registerObject(QLatin1String(kPath), m_bus, QDBusConnection::ExportAllSlots)) {
            m_registered = bus.registerService(serviceNameFor(::getpid()));
            if (!m_registered)
                bus.unregisterObject(QLatin1String(kPath));
        }
        if (!m_registered)
            qCWarning(lcReader) << "screen reader: the agent is not on the session bus";
    } else if (m_registered) {
        bus.unregisterService(serviceNameFor(::getpid()));
        bus.unregisterObject(QLatin1String(kPath));
        m_registered = false;
    }
    emit serviceChanged();
}

QQuickWindow *ScreenReaderAgent::window() const
{
    return m_root ? m_root->window() : nullptr;
}

/* ---- the tree --------------------------------------------------------------- */

int ScreenReaderAgent::classify(QQuickItem *item, QQuickItem **clickPart, bool *implicit) const
{
    *clickPart = nullptr;
    *implicit = false;
    QQuickAccessibleAttached *att = QQuickAccessibleAttached::attachedProperties(item);
    if (att && att->ignored())
        return None;
    QAccessible::Role role = att ? att->role() : QAccessible::NoRole;
    const bool isText = item->inherits("QQuickText");
    if (role == QAccessible::NoRole || role == QAccessible::Client) {
        if (isText)
            role = QAccessible::StaticText;
        else if (item->inherits("QQuickTextInput") || item->inherits("QQuickTextEdit"))
            role = QAccessible::EditableText;
    }
    // a MouseArea child that covers it: the item is what a tap on it reaches
    QQuickItem *cover = nullptr;
    if (item->width() > 0 && item->height() > 0) {
        const QList<QQuickItem *> kids = item->childItems();
        for (QQuickItem *c : kids) {
            if (!c->isVisible() || !mouseAreaOn(c))
                continue;
            // a MouseArea that is a control of its own (QuickPanelToggle, Button) is its own node
            if (QQuickAccessibleAttached *ca = QQuickAccessibleAttached::attachedProperties(c)) {
                if (controlRole(ca->role()) || ca->wasNameExplicitlySet() || hasAction(ca))
                    continue;
            }
            const QRectF r = QRectF(c->x(), c->y(), c->width(), c->height()) & QRectF(0, 0, item->width(), item->height());
            if (r.width() * r.height() >= kClickPartShare * item->width() * item->height()) {
                cover = c;
                break;
            }
        }
    }
    if (controlRole(role) || hasAction(att)) {
        *clickPart = cover;
        return Actionable;
    }
    // a tap reaches it: its own MouseArea or TapHandler, or a MouseArea child that covers it
    bool clickable = mouseAreaOn(item) || tapHandlerOn(item) || cover;
    if (clickable && !isText) {
        *clickPart = cover;
        *implicit = true;
        // a tap-anywhere background is not a node
        QQuickWindow *w = window();
        const QRectF vis = sceneRect(item) & QRectF(0, 0, w ? w->width() : 0, w ? w->height() : 0);
        const qreal screen = w ? qreal(w->width()) * w->height() : 0;
        if (screen > 0 && vis.width() * vis.height() <= kBackgroundShare * screen)
            return Actionable;
        *clickPart = nullptr;
        *implicit = false;
    }
    if (role == QAccessible::StaticText)
        return Text;
    if (att && (att->wasNameExplicitlySet() || namedRole(role)))
        return Labelled;
    return None;
}

void ScreenReaderAgent::fill(Node &n, QQuickItem *item, QQuickItem *clickPart) const
{
    n.longClickable = longPressOn(item) || longPressOn(clickPart);
    QQuickAccessibleAttached *att = QQuickAccessibleAttached::attachedProperties(item);
    if (att) {
        QStringList actions;
        att->availableActions(&actions);
        n.adjustable = actions.contains(QAccessibleActionInterface::increaseAction())
                || actions.contains(QAccessibleActionInterface::decreaseAction());
    }
    QAccessible::Role role = att ? att->role() : QAccessible::NoRole;
    if ((role == QAccessible::NoRole || role == QAccessible::Client)
            && (item->inherits("QQuickTextInput") || item->inherits("QQuickTextEdit")))
        role = QAccessible::EditableText;
    n.role = roleKey(role);
    if (att && att->wasNameExplicitlySet()) {
        n.name = att->name().simplified();
        n.nameSet = true;
    } else if (item->inherits("QQuickText")) {
        n.name = plainText(item);
        n.nameSet = true;
    }
    if (att) {
        n.description = att->description().simplified();
        const QAccessible::State st = att->state();
        n.checkable = st.checkable || role == QAccessible::Switch || role == QAccessible::CheckBox
                || role == QAccessible::RadioButton;
        n.checked = st.checked;
        n.selected = st.selected;
    }
    n.enabled = item->isEnabled();
    if (role == QAccessible::Slider || role == QAccessible::ProgressBar) {
        if (QAccessibleInterface *iface = QAccessible::queryAccessibleInterface(item)) {
            if (QAccessibleValueInterface *v = iface->valueInterface()) {
                const double lo = v->minimumValue().toDouble(), hi = v->maximumValue().toDouble();
                const double cur = v->currentValue().toDouble();
                if (hi > lo)
                    n.percent = qRound(100.0 * (qBound(lo, cur, hi) - lo) / (hi - lo));
            }
        }
    }
}

void ScreenReaderAgent::visit(QQuickItem *item, const Ctx &ctx, QList<Node> &out, int &order)
{
    if (!item->isVisible() || item->opacity() <= 0.01)
        return;
    if (item->property("eosA11yHidden").toBool())
        return;
    if (m_windowLayer && item == m_windowLayer) {
        // drawn over everything before it; what it holds is the application's
        out.clear();
        m_epoch++;
        m_windowMet = true;
        return;
    }
    const QRectF full = sceneRect(item);
    const QRectF vis = full & ctx.clip;
    // an opaque panel that covers the screen (not one beside it or a small preview of it)
    if (item->property("eosA11yOpaque").toBool()
            && vis.width() * vis.height() >= kOpaqueShare * ctx.clip.width() * ctx.clip.height()) {
        out.clear();
        m_epoch++;
        m_windowMet = false;
    }
    Ctx child = ctx;
    if (item->clip())
        child.clip = ctx.clip & full;
    if (isView(item))
        child.view = item;
    // a list (Android's CollectionInfo): its items say where they are in it
    if (item->inherits("QQuickListView"))
        child.list = item;

    QQuickItem *clickPart = nullptr;
    // a MouseArea that makes its parent the node is that node's (not one of its own)
    bool implicit = false;
    const int kind = m_clickParts.contains(item) ? None : classify(item, &clickPart, &implicit);
    if (clickPart)
        m_clickParts.insert(clickPart);
    const bool shows = vis.width() >= 1 && vis.height() >= 1;
    if (kind != None && shows) {
        Node n;
        n.item = item;
        n.rect = vis;
        n.full = full;
        n.kind = kind;
        n.order = order++;
        n.view = ctx.view;
        n.scrollable = ctx.view != nullptr;
        n.implicit = implicit;
        fill(n, item, clickPart);
        // a keyboard's key (WearKeyboard: the key's item holds its label)
        for (QQuickItem *k = item; k && k != m_root; k = k->parentItem()) {
            if (k->property("eosA11yKey").toBool()) {
                n.key = true;
                break;
            }
        }
        if (ctx.list) {
            // the delegate under the node's middle (ListView.indexAt, content coordinates)
            int index = -1;
            QQuickItem *content = ctx.list->property("contentItem").value<QQuickItem *>();
            if (content) {
                const QPointF c = content->mapFromScene(full.center());
                QMetaObject::invokeMethod(ctx.list, "indexAt", Q_RETURN_ARG(int, index), Q_ARG(qreal, c.x()), Q_ARG(qreal, c.y()));
            }
            if (index >= 0) {
                n.list = ctx.list;
                n.listIndex = index;
                n.listCount = ctx.list->property("count").toInt();
            }
        }
        const bool covered = ctx.cover >= 0 && ctx.epoch == m_epoch && ctx.cover < out.size();
        child.epoch = m_epoch;
        if (kind == Actionable && implicit && covered) {
            // a MouseArea inside a control is that control's: its texts are the control's
            child.cover = ctx.cover;
        } else if (kind == Actionable) {
            out.append(n);
            child.cover = out.size() - 1;
        } else if (covered) {
            // a text or a labelled item inside a node: part of that node's name
            Node &c = out[ctx.cover];
            if (!c.nameSet && !n.name.isEmpty())
                c.texts.append(n.name);
            if (kind == Labelled)
                child.cover = ctx.cover;
        } else if (kind == Labelled) {
            out.append(n);
            child.cover = out.size() - 1;
        } else if (!n.name.isEmpty()) {
            out.append(n);
        }
    }
    const QList<QQuickItem *> kids = QQuickItemPrivate::get(item)->paintOrderChildItems();
    for (QQuickItem *c : kids)
        visit(c, child, out, order);
}

void ScreenReaderAgent::sortReadingOrder(QList<Node> &nodes)
{
    // rows: a node joins the row whose vertical span holds its middle while the row's first node's middle is
    // inside its span too (a node as tall as the screen, the watch face, does not take the complications on it
    // into its row); rows top to bottom, a row left to right
    std::stable_sort(nodes.begin(), nodes.end(), [](const Node &a, const Node &b) {
        return a.rect.top() < b.rect.top();
    });
    QList<Node> sorted;
    int i = 0;
    while (i < nodes.size()) {
        qreal top = nodes[i].rect.top(), bottom = nodes[i].rect.bottom();
        const qreal firstMid = nodes[i].rect.center().y();
        int j = i + 1;
        while (j < nodes.size()) {
            const qreal mid = nodes[j].rect.center().y();
            if (mid > bottom || mid < top)
                break;
            if (firstMid > nodes[j].rect.bottom() || firstMid < nodes[j].rect.top())
                break;
            j++;
        }
        QList<Node> row = nodes.mid(i, j - i);
        std::stable_sort(row.begin(), row.end(), [](const Node &a, const Node &b) {
            return a.rect.left() < b.rect.left();
        });
        sorted.append(row);
        i = j;
    }
    nodes = sorted;
}

QList<ScreenReaderAgent::Node> ScreenReaderAgent::collect()
{
    QList<Node> out;
    m_windowMet = false;
    QQuickWindow *w = window();
    if (!m_root || !w) {
        if (m_windowShown) {
            m_windowShown = false;
        }
        emit collected();
        return out;
    }
    Ctx ctx;
    ctx.clip = QRectF(0, 0, w->width(), w->height());
    ctx.epoch = ++m_epoch;
    m_clickParts.clear();
    int order = 0;
    visit(m_root, ctx, out, order);
    m_clickParts.clear();
    for (Node &n : out) {
        if (!n.nameSet && !n.texts.isEmpty())
            n.name = n.texts.join(QStringLiteral(", "));
        if (n.description == n.name)
            n.description.clear();
    }
    // a node with nothing to say and no control role is not one (nor a disabled MouseArea with no text)
    out.erase(std::remove_if(out.begin(), out.end(), [](const Node &n) {
        return n.name.isEmpty() && n.role.isEmpty() && (n.kind != Actionable || (n.implicit && !n.enabled));
    }), out.end());
    sortReadingOrder(out);
    m_windowShown = m_windowMet && out.isEmpty();
    emit collected();
    return out;
}

int ScreenReaderAgent::indexOf(const QList<Node> &nodes, QQuickItem *item) const
{
    if (!item)
        return -1;
    for (int i = 0; i < nodes.size(); i++) {
        if (nodes[i].item == item)
            return i;
    }
    return -1;
}

QVariantMap ScreenReaderAgent::describe(const Node &n, int index, int count, bool edge) const
{
    QVariantMap m;
    m.insert(QStringLiteral("name"), n.name);
    m.insert(QStringLiteral("description"), n.description);
    m.insert(QStringLiteral("role"), n.role);
    m.insert(QStringLiteral("checkable"), n.checkable);
    m.insert(QStringLiteral("checked"), n.checked);
    m.insert(QStringLiteral("selected"), n.selected);
    m.insert(QStringLiteral("enabled"), n.enabled);
    m.insert(QStringLiteral("percent"), n.percent);
    m.insert(QStringLiteral("scrollable"), n.scrollable);
    m.insert(QStringLiteral("x"), n.rect.x());
    m.insert(QStringLiteral("y"), n.rect.y());
    m.insert(QStringLiteral("width"), n.rect.width());
    m.insert(QStringLiteral("height"), n.rect.height());
    m.insert(QStringLiteral("index"), index);
    m.insert(QStringLiteral("count"), count);
    m.insert(QStringLiteral("edge"), edge);
    // TalkBack's usage hints and container info
    m.insert(QStringLiteral("clickable"), n.kind == Actionable);
    m.insert(QStringLiteral("longClickable"), n.longClickable);
    m.insert(QStringLiteral("adjustable"), n.adjustable);
    m.insert(QStringLiteral("list"), n.list ? QStringLiteral("%1").arg(quintptr(n.list.data()), 0, 16) : QString());
    m.insert(QStringLiteral("listIndex"), n.list ? n.listIndex : -1);
    m.insert(QStringLiteral("listCount"), n.list ? n.listCount : -1);
    m.insert(QStringLiteral("scrolled"), m_scrolled);
    m.insert(QStringLiteral("scrollPercent"), n.view ? scrollPercent(n.view) : -1);
    m.insert(QStringLiteral("key"), n.key);
    return m;
}

QString ScreenReaderAgent::toJson(const QVariantMap &node)
{
    return QString::fromUtf8(QJsonDocument(QJsonObject::fromVariantMap(node)).toJson(QJsonDocument::Compact));
}

QVariantList ScreenReaderAgent::nodes()
{
    const QList<Node> ns = collect();
    QVariantList l;
    for (int i = 0; i < ns.size(); i++)
        l.append(describe(ns[i], i, ns.size(), false));
    return l;
}

/* ---- the focus ------------------------------------------------------------------ */

void ScreenReaderAgent::watchWindow()
{
    QQuickWindow *w = m_focus ? window() : nullptr;
    if (w == m_window)
        return;
    if (m_window)
        disconnect(m_window, &QQuickWindow::afterAnimating, this, &ScreenReaderAgent::updateRect);
    m_window = w;
    if (m_window)
        connect(m_window, &QQuickWindow::afterAnimating, this, &ScreenReaderAgent::updateRect);
}

void ScreenReaderAgent::setFocusItem(QQuickItem *item, const QRectF &scene)
{
    const bool changed = m_focus != item;
    if (changed && m_focus)
        disconnect(m_focus, &QObject::destroyed, this, nullptr);
    m_focus = item;
    if (changed && item)
        connect(item, &QObject::destroyed, this, [this] { clear(); });
    m_focusScene = scene;
    const QRectF r = item && m_root ? m_root->mapRectFromScene(scene) : QRectF();
    watchWindow();
    if (changed)
        emit focusChanged();
    if (r != m_focusRect) {
        m_focusRect = r;
        emit focusRectChanged();
    }
}

/* after a frame: the outline follows the node (a list scrolled, a panel moved); hidden while it does not show */
void ScreenReaderAgent::updateRect()
{
    QQuickItem *item = m_focus;
    if (!item || !m_root || !window())
        return;
    QRectF r;
    if (effectivelyVisible(item)) {
        r = sceneRect(item) & QRectF(0, 0, window()->width(), window()->height());
        for (QQuickItem *p = item->parentItem(); p; p = p->parentItem()) {
            if (p->clip())
                r &= sceneRect(p);
        }
    }
    if (r.width() < 1 || r.height() < 1)
        r = QRectF();
    if (r == m_focusScene)
        return;
    m_focusScene = r;
    const QRectF local = r.isNull() ? QRectF() : m_root->mapRectFromScene(r);
    if (local != m_focusRect) {
        m_focusRect = local;
        emit focusRectChanged();
    }
}

QVariantMap ScreenReaderAgent::focusNode(QList<Node> &nodes, int index, bool edge)
{
    if (index < 0 || index >= nodes.size())
        return QVariantMap();
    QQuickItem *item = nodes[index].item;
    if (ensureVisible(nodes[index])) {
        // scrolled: where everything is now
        nodes = collect();
        index = indexOf(nodes, item);
        if (index < 0)
            return QVariantMap();
    }
    setFocusItem(item, nodes[index].rect);
    return describe(nodes[index], index, nodes.size(), edge);
}

bool ScreenReaderAgent::scrollView(QQuickItem *view, int direction, qreal amount)
{
    if (!view || direction == 0)
        return false;
    const bool vertical = scrollsVertically(view);
    if (!vertical && !scrollsHorizontally(view))
        return false;
    const char *pos = vertical ? "contentY" : "contentX";
    const qreal size = vertical ? view->height() : view->width();
    const qreal content = vertical ? view->property("contentHeight").toReal() : view->property("contentWidth").toReal();
    const qreal origin = vertical ? view->property("originY").toReal() : view->property("originX").toReal();
    const qreal startMargin = vertical ? view->property("topMargin").toReal() : view->property("leftMargin").toReal();
    const qreal endMargin = vertical ? view->property("bottomMargin").toReal() : view->property("rightMargin").toReal();
    const qreal lo = origin - startMargin;
    const qreal hi = qMax(lo, origin + content + endMargin - size);
    const qreal now = view->property(pos).toReal();
    const qreal to = qBound(lo, now + direction * amount, hi);
    if (qAbs(to - now) < 0.5)
        return false;
    view->setProperty(pos, to);
    if (view->inherits("QQuickItemView"))
        QMetaObject::invokeMethod(view, "forceLayout");
    m_scrolled = true;
    return true;
}

/* a node cut by the edge of its view is scrolled fully in (TalkBack's ensureOnScreen) */
bool ScreenReaderAgent::ensureVisible(const Node &n)
{
    QQuickItem *view = n.view;
    if (!view || !n.item)
        return false;
    const QRectF local = view->mapRectFromScene(n.full);
    if (scrollsVertically(view)) {
        if (local.height() >= view->height())
            return local.top() > 0.5 ? scrollView(view, 1, local.top()) : false;
        if (local.bottom() > view->height() + 0.5)
            return scrollView(view, 1, local.bottom() - view->height());
        if (local.top() < -0.5)
            return scrollView(view, -1, -local.top());
    } else if (scrollsHorizontally(view)) {
        if (local.right() > view->width() + 0.5 && local.width() < view->width())
            return scrollView(view, 1, local.right() - view->width());
        if (local.left() < -0.5 && local.width() < view->width())
            return scrollView(view, -1, -local.left());
    }
    return false;
}

QVariantMap ScreenReaderAgent::step(int direction)
{
    QList<Node> ns = collect();
    if (ns.isEmpty()) {
        clear();
        return QVariantMap();
    }
    int i = indexOf(ns, m_focus);
    int target;
    if (i >= 0) {
        target = i + direction;
    } else if (!m_focus || m_focusScene.isNull()) {
        target = direction > 0 ? 0 : ns.size() - 1;
    } else {
        // the focused item went (scrolled away, a delegate reused): the nearest node in that direction
        const QRectF old = m_focusScene;
        target = -1;
        for (int k = 0; k < ns.size(); k++) {
            const QRectF &r = ns[k].rect;
            const bool after = r.top() > old.top() + 1 || (qAbs(r.top() - old.top()) <= 1 && r.left() > old.left());
            if (direction > 0 && after) { target = k; break; }
            if (direction < 0 && !after && r != old) target = k;
        }
        if (target < 0)
            target = direction > 0 ? ns.size() : -1;
    }
    if (target >= 0 && target < ns.size())
        return focusNode(ns, target, false);

    // the end of what shows: the view goes on (TalkBack: focusDirection with scroll)
    const Node &endNode = i >= 0 ? ns[i] : (direction > 0 ? ns.last() : ns.first());
    QQuickItem *view = endNode.view;
    if (!view) {
        for (int k = direction > 0 ? ns.size() - 1 : 0; k >= 0 && k < ns.size(); k -= direction) {
            if (ns[k].view) { view = ns[k].view; break; }
        }
    }
    QQuickItem *was = i >= 0 ? ns[i].item.data() : nullptr;
    QSet<QQuickItem *> seen;
    for (const Node &n : std::as_const(ns))
        seen.insert(n.item);
    const qreal page = view ? kPage * (scrollsVertically(view) ? view->height() : view->width()) : 0;
    if (view && scrollView(view, direction, page)) {
        ns = collect();
        const int from = direction > 0 ? 0 : ns.size() - 1;
        for (int k = from; k >= 0 && k < ns.size(); k += direction) {
            if (!seen.contains(ns[k].item) && ns[k].view == view)
                return focusNode(ns, k, false);
        }
        const int j = indexOf(ns, was);
        if (j >= 0 && j + direction >= 0 && j + direction < ns.size())
            return focusNode(ns, j + direction, false);
    }
    // nothing further: the same node again, at its end (no wrap)
    if (i < 0)
        i = indexOf(ns, was);
    if (i >= 0 && i < ns.size()) {
        setFocusItem(ns[i].item, ns[i].rect);
        return describe(ns[i], i, ns.size(), true);
    }
    QVariantMap m;
    m.insert(QStringLiteral("edge"), true);
    return m;
}

QVariantMap ScreenReaderAgent::next() { m_scrolled = false; return step(1); }
QVariantMap ScreenReaderAgent::previous() { m_scrolled = false; return step(-1); }

QVariantMap ScreenReaderAgent::first()
{
    m_scrolled = false;
    QList<Node> ns = collect();
    return focusNode(ns, 0, false);
}

QVariantMap ScreenReaderAgent::last()
{
    m_scrolled = false;
    QList<Node> ns = collect();
    return focusNode(ns, ns.size() - 1, false);
}

QVariantMap ScreenReaderAgent::at(qreal x, qreal y)
{
    m_scrolled = false;
    QList<Node> ns = collect();
    int best = -1;
    qreal bestArea = 0;
    for (int k = 0; k < ns.size(); k++) {
        const QRectF &r = ns[k].rect;
        if (!r.contains(QPointF(x, y)))
            continue;
        const qreal area = r.width() * r.height();
        if (best < 0 || area < bestArea || (area == bestArea && ns[k].order > ns[best].order)) {
            best = k;
            bestArea = area;
        }
    }
    if (best < 0)
        return QVariantMap();
    // exploring does not scroll
    setFocusItem(ns[best].item, ns[best].rect);
    return describe(ns[best], best, ns.size(), false);
}

QVariantMap ScreenReaderAgent::current()
{
    m_scrolled = false;
    if (!m_focus)
        return QVariantMap();
    QList<Node> ns = collect();
    const int i = indexOf(ns, m_focus);
    if (i < 0)
        return QVariantMap();
    setFocusItem(ns[i].item, ns[i].rect);
    return describe(ns[i], i, ns.size(), false);
}

QVariantMap ScreenReaderAgent::focusOn(QQuickItem *item)
{
    m_scrolled = false;
    QList<Node> ns = collect();
    return focusNode(ns, indexOf(ns, item), false);
}

/* TalkBack's adjustable widget (a slider: the reading control's up and down): the item's own increase or decrease
 * action, then the node as it reads now (its new value) */
QVariantMap ScreenReaderAgent::adjust(int direction)
{
    m_scrolled = false;
    QQuickItem *item = m_focus;
    if (!item || direction == 0 || !item->isEnabled() || !effectivelyVisible(item))
        return QVariantMap();
    QQuickAccessibleAttached *att = QQuickAccessibleAttached::attachedProperties(item);
    if (!att)
        return QVariantMap();
    const QString action = direction > 0 ? QAccessibleActionInterface::increaseAction()
                                         : QAccessibleActionInterface::decreaseAction();
    QStringList actions;
    att->availableActions(&actions);
    if (!actions.contains(action) || !att->doAction(action))
        return QVariantMap();
    QList<Node> ns = collect();
    const int i = indexOf(ns, item);
    if (i < 0)
        return QVariantMap();
    setFocusItem(ns[i].item, ns[i].rect);
    return describe(ns[i], i, ns.size(), false);
}

/* The headings (or controls) reading control: the next node with the role, scrolling on as next() does; none: the
 * focus goes back to where it was and the answer is { edge: true } */
QVariantMap ScreenReaderAgent::nextRole(const QString &role, int direction)
{
    m_scrolled = false;
    QPointer<QQuickItem> was = m_focus;
    const QRectF wasScene = m_focusScene;
    const int dir = direction < 0 ? -1 : 1;
    bool scrolled = false;
    // at most a long list's worth of steps (each one is a collection of the screen)
    for (int k = 0; k < 200; k++) {
        QVariantMap n = step(dir);
        scrolled = scrolled || m_scrolled;
        if (n.isEmpty() || n.value(QStringLiteral("edge")).toBool())
            break;
        const bool match = role == QLatin1String("control") ? n.value(QStringLiteral("clickable")).toBool()
                                                           : n.value(QStringLiteral("role")).toString() == role;
        if (match) {
            n.insert(QStringLiteral("scrolled"), scrolled);
            return n;
        }
    }
    // nothing further: back where it was (it may have scrolled away: then the nearest node there)
    if (was) {
        QList<Node> ns = collect();
        const int i = indexOf(ns, was);
        if (i >= 0)
            focusNode(ns, i, false);
        else
            setFocusItem(was, wasScene);
    }
    QVariantMap m;
    m.insert(QStringLiteral("edge"), true);
    m.insert(QStringLiteral("scrolled"), scrolled);
    return m;
}

void ScreenReaderAgent::clear()
{
    if (m_focus)
        disconnect(m_focus, &QObject::destroyed, this, nullptr);
    const bool had = !m_focus.isNull();
    m_focus = nullptr;
    m_focusScene = QRectF();
    watchWindow();
    if (had)
        emit focusChanged();
    if (!m_focusRect.isNull()) {
        m_focusRect = QRectF();
        emit focusRectChanged();
    }
}

/* ---- actions --------------------------------------------------------------------- */

bool ScreenReaderAgent::sendTap(const QPointF &p, bool held)
{
    QQuickWindow *w = window();
    if (!w)
        return false;
    const QPointF global = w->mapToGlobal(p);
    QWindowSystemInterface::handleMouseEvent<QWindowSystemInterface::SynchronousDelivery>(
            w, p, global, Qt::LeftButton, Qt::LeftButton, QEvent::MouseButtonPress);
    emit tapped(p.x(), p.y(), held);
    auto release = [w = QPointer<QQuickWindow>(w), p, global]() {
        if (w)
            QWindowSystemInterface::handleMouseEvent<QWindowSystemInterface::SynchronousDelivery>(
                    w, p, global, Qt::NoButton, Qt::LeftButton, QEvent::MouseButtonRelease);
    };
    if (held)
        QTimer::singleShot(m_longPressMs, this, release);
    else
        release();
    return true;
}

bool ScreenReaderAgent::activate()
{
    QQuickItem *item = m_focus;
    if (!item || !effectivelyVisible(item))
        return false;
    if (!item->isEnabled())
        return false;
    // the action the item handles itself (Accessible.onPressAction, onToggleAction)
    if (QQuickAccessibleAttached *att = QQuickAccessibleAttached::attachedProperties(item)) {
        QStringList actions;
        att->availableActions(&actions);
        for (const QString &a : {QAccessibleActionInterface::pressAction(), QAccessibleActionInterface::toggleAction()}) {
            if (actions.contains(a) && att->doAction(a))
                return true;
        }
    }
    if (item->inherits("QQuickTextInput") || item->inherits("QQuickTextEdit"))
        item->forceActiveFocus(Qt::OtherFocusReason);
    // a tap at its middle (android TouchExplorer: a click at the focus when the node takes no click action)
    if (m_focusScene.isNull())
        return false;
    return sendTap(m_focusScene.center(), false);
}

bool ScreenReaderAgent::longPress()
{
    QQuickItem *item = m_focus;
    if (!item || !effectivelyVisible(item) || !item->isEnabled() || m_focusScene.isNull())
        return false;
    return sendTap(m_focusScene.center(), true);
}

bool ScreenReaderAgent::scroll(int direction)
{
    QList<Node> ns = collect();
    QQuickItem *view = nullptr;
    const int i = indexOf(ns, m_focus);
    if (i >= 0)
        view = ns[i].view;
    for (int k = 0; !view && k < ns.size(); k++)
        view = ns[k].view;
    if (!view)
        return false;
    const qreal page = kPage * (scrollsVertically(view) ? view->height() : view->width());
    return scrollView(view, direction > 0 ? 1 : -1, page);
}
