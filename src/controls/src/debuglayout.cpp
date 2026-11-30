/*
 * Copyright (C) 2026 eos-mainline contributors
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include "debuglayout.h"

#include <QPainter>
#include <QPen>
#include <QQuickWindow>

namespace {
// ViewGroup.DEBUG_CORNERS_COLOR
const QColor CORNERS(63, 127, 255);
// the optical bounds' Color.RED (a layout node's innerBoundsPaint in Compose)
const QColor BOUNDS(255, 0, 0);
// deeper than any real scene; a cycle cannot happen in an item tree, this only bounds the walk
const int MAX_DEPTH = 64;
}

DebugLayout::DebugLayout(QQuickItem *parent) : QQuickPaintedItem(parent)
{
    setAntialiasing(false);
    setOpaquePainting(false);
    // it takes no touch
    setEnabled(false);
}

void DebugLayout::setTarget(QQuickItem *target)
{
    if (m_target == target)
        return;
    m_target = target;
    emit targetChanged();
    refresh();
}

void DebugLayout::setLineLength(qreal v)
{
    if (qFuzzyCompare(m_lineLength, v))
        return;
    m_lineLength = v;
    emit lineLengthChanged();
    update();
}

void DebugLayout::setLineWidth(qreal v)
{
    if (qFuzzyCompare(m_lineWidth, v))
        return;
    m_lineWidth = v;
    emit lineWidthChanged();
    update();
}

QVariantList DebugLayout::rects() const
{
    QVariantList out;
    out.reserve(m_rects.size());
    for (const QRect &r : m_rects)
        out.append(QVariant(QVariantList { r.x(), r.y(), r.width(), r.height() }));
    return out;
}

QQuickItem *DebugLayout::scene() const
{
    return m_target ? m_target.data() : parentItem();
}

void DebugLayout::collect(QQuickItem *item, int depth, QVector<QRect> &out) const
{
    if (!item || item == this || !item->isVisible() || item->opacity() <= 0 || depth > MAX_DEPTH)
        return;
    // the scene itself and the items that hold this overlay (its Loader) are not drawn; what is inside them is
    if (item != scene() && !item->isAncestorOf(this) && item->width() >= 1 && item->height() >= 1) {
        const QRectF r = item->mapRectToItem(this, QRectF(0, 0, item->width(), item->height()));
        out.append(QRect(qRound(r.x()), qRound(r.y()), qRound(r.width()), qRound(r.height())));
        const QVariant leaf = item->property("debugLayoutLeaf");
        if (leaf.isValid() && leaf.toBool())
            return;
    }
    const QList<QQuickItem *> kids = item->childItems();
    for (QQuickItem *k : kids)
        collect(k, depth + 1, out);
}

bool DebugLayout::refresh()
{
    QVector<QRect> r;
    if (QQuickItem *s = scene())
        collect(s, 0, r);
    if (r == m_rects)
        return false;
    m_rects = r;
    update();
    emit rectsChanged();
    return true;
}

void DebugLayout::paint(QPainter *painter)
{
    painter->setRenderHint(QPainter::Antialiasing, false);
    // the bounds: a hairline inside them (drawRect(left, top, right - 1, bottom - 1))
    QPen pen(BOUNDS);
    pen.setWidth(0);
    pen.setCosmetic(true);
    painter->setPen(pen);
    painter->setBrush(Qt::NoBrush);
    for (const QRect &r : std::as_const(m_rects))
        painter->drawRect(QRect(r.x(), r.y(), r.width() - 1, r.height() - 1));
    // the corners over them (ViewGroup.drawRectCorners): two strokes at each corner, inside the bounds
    const qreal w = m_lineWidth;
    for (const QRect &r : std::as_const(m_rects)) {
        const qreal x1 = r.x(), y1 = r.y(), x2 = r.x() + r.width(), y2 = r.y() + r.height();
        const qreal l = qMin(m_lineLength, qMin(r.width() / 2.0, r.height() / 2.0));
        painter->fillRect(QRectF(x1, y1, l, w), CORNERS);
        painter->fillRect(QRectF(x1, y1, w, l), CORNERS);
        painter->fillRect(QRectF(x2 - l, y1, l, w), CORNERS);
        painter->fillRect(QRectF(x2 - w, y1, w, l), CORNERS);
        painter->fillRect(QRectF(x1, y2 - w, l, w), CORNERS);
        painter->fillRect(QRectF(x1, y2 - l, w, l), CORNERS);
        painter->fillRect(QRectF(x2 - l, y2 - w, l, w), CORNERS);
        painter->fillRect(QRectF(x2 - w, y2 - l, w, l), CORNERS);
    }
}

void DebugLayout::itemChange(ItemChange change, const ItemChangeData &value)
{
    QQuickPaintedItem::itemChange(change, value);
    if (change == ItemSceneChange)
        watchWindow(value.window);
}

void DebugLayout::componentComplete()
{
    QQuickPaintedItem::componentComplete();
    watchWindow(window());
    refresh();
}

void DebugLayout::watchWindow(QQuickWindow *w)
{
    disconnect(m_frame);
    m_frame = QMetaObject::Connection();
    // after each frame's animations: what moved is drawn again with the next frame
    if (w)
        m_frame = connect(w, &QQuickWindow::afterAnimating, this, [this]() { refresh(); });
}
