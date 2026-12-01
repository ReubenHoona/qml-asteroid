/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 */

#ifndef SCREENREADERAGENT_H
#define SCREENREADERAGENT_H

#include <QObject>
#include <QList>
#include <QPointer>
#include <QRectF>
#include <QSet>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class QQuickItem;
class QQuickWindow;
class ScreenReaderAgentBus;

/*
 * ScreenReaderAgent: the accessibility tree of one Qt Quick scene for the
 * screen reader (AUDIT-72 C-08; stock: TalkBack for Wear). It lives in the
 * process that draws the items, as Android's accessibility nodes do: every
 * application's Application has one while Settings > Accessibility >
 * Screen reader is on (nothing exists while it is off), and the launcher has
 * one for its own screens. The launcher is the reader: it takes the
 * gestures, decides what to do and speaks; an application's agent answers it
 * over the session bus (service = true):
 *
 *   service  org.asteroidos.a11y.agent.p<pid>   object /org/asteroidos/a11y/agent
 *   iface    org.asteroidos.a11y.Agent
 *   Next() -> s, Previous() -> s, First() -> s, Last() -> s, At(d x, d y) -> s,
 *   Current() -> s, Activate() -> b, LongPress() -> b, Scroll(i direction) -> b,
 *   Clear(), Adjust(i direction) -> s, NextRole(s role, i direction) -> s,
 *   DoAction(i index) -> b, Edit(s what) -> b, Page(i direction) -> s, Position() -> i, ScrollRange() -> s
 *   (s: the node as JSON, the keys of a node below; {} when there is none)
 *
 * What a node is (TalkBack's AccessibilityNodeInfoUtils rules, in Qt terms):
 *  - an actionable item: an Accessible role that is a control (Button,
 *    CheckBox, Switch, RadioButton, Slider, SpinBox, ComboBox, Link, PageTab,
 *    MenuItem, EditableText), an Accessible action handler (onPressAction,
 *    onToggleAction, onIncreaseAction, onDecreaseAction), or an item a tap
 *    reaches: a MouseArea or TapHandler of its own, or a MouseArea child
 *    that covers it (the usual QML delegate). A clickable item covering more
 *    than 60 % of the screen (a tap-anywhere background) is not one;
 *  - an item with an Accessible name set, or a role that says what it is
 *    (Heading, Graphic, ProgressBar, AlertMessage, Clock);
 *  - a text (Text, Label) that no node above holds.
 * A node holds the texts drawn inside it: without a name of its own, its name
 * is those texts joined with ", " (TalkBack reads a clickable view's
 * children); they are not read again on their own. Accessible.ignored items
 * are not nodes (their children can be). Only what shows counts: visible,
 * not transparent, inside the screen and its clipping parents.
 *
 * Reading order: top to bottom in rows, a row left to right (stock's linear
 * order on Wear's one-column screens); two nodes share a row when each one's
 * middle is inside the other's height, so a node as tall as the screen (the
 * watch face) is a row of its own and the complications on it keep their
 * rows. The focus: next() and previous() move
 * it one node; a node partly outside its scrolling view is scrolled fully in
 * (TalkBack ensureOnScreen); next() at the last node scrolls the view on and
 * goes to the first node it brings (TalkBack's focusDirection with scroll);
 * at(x, y) is explore by touch (the smallest node under the point). The
 * focus never wraps (TalkBack setWrap(false)): at an end the node comes back
 * with edge: true.
 *
 * Activation (TalkBack's double tap, android TouchExplorer): the node's
 * Accessible press or toggle action when the QML handles it, otherwise a tap
 * (press and release) at its middle; a long press holds it for 900 ms
 * (MouseArea's 800 ms press and hold).
 *
 * The launcher only: windowLayer is the item that holds the applications'
 * windows. What is drawn before it is under the application (not read), its
 * own content is the application's agent's, and windowShown says that the
 * last collection met it with nothing of the launcher drawn over it.
 * An item with `property bool eosA11yOpaque: true` (a full-screen panel)
 * hides what is drawn before it the same way while it covers 90 % of the
 * screen; `eosA11yHidden: true` keeps an
 * item and its children out (the focus ring itself).
 *
 * A node (QVariantMap, JSON on the bus): name, description, role ("button",
 * "switch", "checkbox", "radio", "slider", "heading", "image", "editbox",
 * "link", "tab", "progress", "dropdown", "" for none), checkable, checked,
 * selected, enabled, percent (sliders and progress, -1 otherwise),
 * scrollable (it is inside a view that scrolls: the crown scrolls it rather
 * than moving the focus, TalkBack MotionEventController), x, y, width, height
 * (window pixels), index, count, edge.
 * For TalkBack's usage hints and container info (R9): clickable (a double
 * tap does something: an actionable node), longClickable (a MouseArea with
 * onPressAndHold, a TapHandler with onLongPressed, or an item with
 * `property bool eosA11yLongPress: true`), adjustable (it handles the
 * Accessible increase or decrease action: Adjust() steps it); list (the
 * ListView it is an item of, as an id, "" for none), listIndex (its
 * delegate's index, from 0) and listCount (the view's count), -1 outside a
 * list (Android's CollectionInfo / CollectionItemInfo, which a RecyclerView
 * has and a ScrollView has not); scrolled (this call scrolled a view to show
 * it) and scrollPercent (where its view is, 0 at the start to 100 at the end,
 * -1 outside a view: TalkBack's scroll earcon pitch);
 * key (it is a key of a keyboard: an item of it or around it has `property bool
 * eosA11yKey: true`; TalkBack types a key when the finger lifts from it).
 * R12, for TalkBack's custom hints, the TalkBack menu's Actions and container info:
 * clickLabel / longClickLabel (the label of its click / long click action: `property string
 * eosA11yClickLabel`, `eosA11yLongClickLabel` on the item or its click part; TalkBack says
 * "Double-tap to <label>"); inputFocused (it has the input focus: an edit box with the active focus,
 * or `property bool eosA11yInputFocused` (the picker column being set; TalkBack's isFocused()));
 * actions (the labels of its custom actions: `property var eosA11yActions: [{ label, run }]` on the
 * item or an item around it (SwipeToReveal lends its Clear to the card inside); DoAction(i) runs
 * one); editing (an edit box with the input focus and a text: the menu's Move cursor to beginning /
 * end, Edit("start" / "end")); grid (the GridView it is in, "" for none), gridRow, gridColumn,
 * gridRows, gridColumns (from 0; -1 outside a grid; Android's CollectionInfo of a grid); pager (a
 * view that pages: a ListView with snapMode SnapOneItem, or a Flickable with `property bool
 * eosA11yPager: true`), pageIndex, pageCount, pagerVertical (such a view is not a list).
 *
 * Battery: no timer and no polling. While a node has the focus, its outline
 * is placed again after the frames the scene draws anyway (afterAnimating);
 * a still screen costs nothing.
 */
class ScreenReaderAgent : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickItem *root READ root WRITE setRoot NOTIFY rootChanged)
    Q_PROPERTY(QQuickItem *windowLayer READ windowLayer WRITE setWindowLayer NOTIFY windowLayerChanged)
    Q_PROPERTY(bool service READ service WRITE setService NOTIFY serviceChanged)
    Q_PROPERTY(QString serviceName READ serviceName NOTIFY serviceChanged)
    Q_PROPERTY(QQuickItem *focusItem READ focusItem NOTIFY focusChanged)
    Q_PROPERTY(QRectF focusRect READ focusRect NOTIFY focusRectChanged)
    Q_PROPERTY(bool hasFocus READ hasFocus NOTIFY focusChanged)
    Q_PROPERTY(bool windowShown READ windowShown NOTIFY collected)
    Q_PROPERTY(int longPressMs READ longPressMs WRITE setLongPressMs NOTIFY longPressMsChanged)

public:
    explicit ScreenReaderAgent(QObject *parent = nullptr);
    ~ScreenReaderAgent() override;

    QQuickItem *root() const { return m_root; }
    void setRoot(QQuickItem *root);
    QQuickItem *windowLayer() const { return m_windowLayer; }
    void setWindowLayer(QQuickItem *layer);
    bool service() const { return m_service; }
    void setService(bool on);
    QString serviceName() const;
    QQuickItem *focusItem() const { return m_focus; }
    QRectF focusRect() const { return m_focusRect; }
    bool hasFocus() const { return !m_focus.isNull(); }
    bool windowShown() const { return m_windowShown; }
    int longPressMs() const { return m_longPressMs; }
    void setLongPressMs(int ms);

    // every node now, in reading order
    Q_INVOKABLE QVariantList nodes();
    Q_INVOKABLE QVariantMap next();
    Q_INVOKABLE QVariantMap previous();
    Q_INVOKABLE QVariantMap first();
    Q_INVOKABLE QVariantMap last();
    // explore by touch: x, y in window pixels
    Q_INVOKABLE QVariantMap at(qreal x, qreal y);
    Q_INVOKABLE QVariantMap current();
    // the node of an item (tests; an application can move the focus itself)
    Q_INVOKABLE QVariantMap focusOn(QQuickItem *item);
    Q_INVOKABLE bool activate();
    Q_INVOKABLE bool longPress();
    // the view around the focus (or the first one that scrolls) by a page: 1 on, -1 back
    Q_INVOKABLE bool scroll(int direction);
    Q_INVOKABLE void clear();
    // the focused node's Accessible increase (1) or decrease (-1) action; the node as it is then, {} when it has none
    Q_INVOKABLE QVariantMap adjust(int direction);
    // the next (1) or previous (-1) node with this role (TalkBack's headings and controls reading controls),
    // scrolling on as next() does; {} with edge: true when there is none (the focus stays where it was)
    Q_INVOKABLE QVariantMap nextRole(const QString &role, int direction);
    // R12: the focused node's custom action (its actions' index), false when it has none there
    Q_INVOKABLE bool doAction(int index);
    // R12: the editing actions of the focused edit box: "start" / "end" move the cursor there
    Q_INVOKABLE bool edit(const QString &what);
    // R12: TalkBack's Scroll reading control: the view around the focus (or the first one that scrolls) a page on (1)
    // or back (-1), the focus on the first node that brought; { edge: true } when it cannot go further
    Q_INVOKABLE QVariantMap page(int direction);
    // R12: where that view is (0 at its start to 100 at its end; -1: no view), the two-finger scroll's tone
    Q_INVOKABLE int position();
    // R12: TalkBack's scroll position of that view, an item view's: { from, to, count } (the first and the last item
    // that show, from 0), a pager's also { pager: true, pageIndex, pageCount }; {} for none
    Q_INVOKABLE QVariantMap scrollRange();

    // the bus form of a node
    Q_INVOKABLE static QString toJson(const QVariantMap &node);

    static QString serviceNameFor(qint64 pid);

signals:
    void rootChanged();
    void windowLayerChanged();
    void serviceChanged();
    void focusChanged();
    void focusRectChanged();
    void collected();
    void longPressMsChanged();
    // R12: the focused item's Accessible name or description changed (a picker turned by the crown or two fingers, a
    // slider stepped by its own segments): TalkBack speaks such a content change of the node in focus. R15: also its
    // Accessible checked state (a switch toggled). On the bus: the signal Changed()
    void focusTextChanged();
    // a tap (or the start and end of a long press) was sent to the window (tests)
    void tapped(qreal x, qreal y, bool held);

private:
    struct Node {
        QPointer<QQuickItem> item;
        QRectF rect;            // the part that shows, window pixels
        QRectF full;            // all of it
        int kind = 0;
        int order = 0;          // paint order
        QString name;
        bool nameSet = false;
        QStringList texts;
        QString description;
        QString role;
        bool checkable = false;
        bool checked = false;
        bool selected = false;
        bool enabled = true;
        int percent = -1;
        QPointer<QQuickItem> view;
        bool scrollable = false;
        bool implicit = false;  // a clickable item with no Accessible role of its own
        bool longClickable = false;
        bool adjustable = false;
        QPointer<QQuickItem> list;
        int listIndex = -1;
        int listCount = -1;
        bool key = false;
        // R12
        QString clickLabel;
        QString longClickLabel;
        bool inputFocused = false;
        QStringList actions;
        bool editing = false;
        QPointer<QQuickItem> grid;
        int gridRow = -1;
        int gridColumn = -1;
        int gridRows = -1;
        int gridColumns = -1;
        QPointer<QQuickItem> pager;
        int pageIndex = -1;
        int pageCount = -1;
        bool pagerVertical = false;
        QPointer<QQuickItem> actionHolder;
    };
    struct Ctx {
        QRectF clip;
        int cover = -1;
        int epoch = 0;
        QQuickItem *view = nullptr;
        QQuickItem *list = nullptr;
        QQuickItem *grid = nullptr;
        QQuickItem *pager = nullptr;
        // the nearest item with custom actions (eosA11yActions) around
        QQuickItem *actions = nullptr;
    };

    QList<Node> collect();
    void visit(QQuickItem *item, const Ctx &ctx, QList<Node> &out, int &order);
    int classify(QQuickItem *item, QQuickItem **clickPart, bool *implicit) const;
    void fill(Node &n, QQuickItem *item, QQuickItem *clickPart) const;
    static void sortReadingOrder(QList<Node> &nodes);
    int indexOf(const QList<Node> &nodes, QQuickItem *item) const;
    QVariantMap describe(const Node &n, int index, int count, bool edge) const;
    QVariantMap focusNode(QList<Node> &nodes, int index, bool edge);
    QVariantMap step(int direction);
    bool ensureVisible(const Node &n);
    bool scrollView(QQuickItem *view, int direction, qreal amount);
    QQuickWindow *window() const;
    bool sendTap(const QPointF &p, bool held);
    void setFocusItem(QQuickItem *item, const QRectF &sceneRect);
    void updateRect();
    void watchWindow();
    QQuickItem *focusView(const QList<Node> &nodes) const;
    void watchText(QQuickItem *item);

    QPointer<QQuickItem> m_root;
    QPointer<QQuickItem> m_windowLayer;
    QPointer<QQuickItem> m_focus;
    QPointer<QQuickWindow> m_window;
    QRectF m_focusRect;
    QRectF m_focusScene;
    bool m_service = false;
    bool m_registered = false;
    bool m_windowShown = false;
    bool m_windowMet = false;
    // a view scrolled during the call being answered
    bool m_scrolled = false;
    int m_epoch = 0;
    QSet<QQuickItem *> m_clickParts;
    int m_longPressMs = 900;
    ScreenReaderAgentBus *m_bus = nullptr;
    QList<QMetaObject::Connection> m_textWatch;
};

/* The agent on the session bus (org.asteroidos.a11y.Agent); answers are JSON */
class ScreenReaderAgentBus : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.asteroidos.a11y.Agent")

public:
    explicit ScreenReaderAgentBus(ScreenReaderAgent *agent) : QObject(agent), m_agent(agent)
    {
        connect(agent, &ScreenReaderAgent::focusTextChanged, this, &ScreenReaderAgentBus::Changed);
    }

signals:
    // R12: the focused node's text changed (the reader asks Current() and says it again)
    void Changed();

public slots:
    QString Next() { return ScreenReaderAgent::toJson(m_agent->next()); }
    QString Previous() { return ScreenReaderAgent::toJson(m_agent->previous()); }
    QString First() { return ScreenReaderAgent::toJson(m_agent->first()); }
    QString Last() { return ScreenReaderAgent::toJson(m_agent->last()); }
    QString At(double x, double y) { return ScreenReaderAgent::toJson(m_agent->at(x, y)); }
    QString Current() { return ScreenReaderAgent::toJson(m_agent->current()); }
    bool Activate() { return m_agent->activate(); }
    bool LongPress() { return m_agent->longPress(); }
    bool Scroll(int direction) { return m_agent->scroll(direction); }
    void Clear() { m_agent->clear(); }
    QString Adjust(int direction) { return ScreenReaderAgent::toJson(m_agent->adjust(direction)); }
    QString NextRole(const QString &role, int direction) { return ScreenReaderAgent::toJson(m_agent->nextRole(role, direction)); }
    bool DoAction(int index) { return m_agent->doAction(index); }
    bool Edit(const QString &what) { return m_agent->edit(what); }
    QString Page(int direction) { return ScreenReaderAgent::toJson(m_agent->page(direction)); }
    int Position() { return m_agent->position(); }
    QString ScrollRange() { return ScreenReaderAgent::toJson(m_agent->scrollRange()); }

private:
    ScreenReaderAgent *m_agent;
};

#endif // SCREENREADERAGENT_H
