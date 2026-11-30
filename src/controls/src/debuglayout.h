/*
 * Copyright (C) 2026 eos-mainline contributors
 * SPDX-License-Identifier: BSD-3-Clause
 */

#ifndef DEBUGLAYOUT_H
#define DEBUGLAYOUT_H

#include <QMetaObject>
#include <QPointer>
#include <QQuickPaintedItem>
#include <QRect>
#include <QVariantList>
#include <QVector>
#include <QtQml/qqmlregistration.h>

/*
 * DebugLayout: Developer options > Debug layouts (/org/asteroidos/developer/debug-layout; stock debug.layout,
 * which every process's views read, the system UI's too) drawn over the items of a scene, as stock's
 * ViewGroup.onDebugDraw draws over each view's children:
 *  - the bounds of every visible item in red, one pixel wide, inside the bounds (Color.RED, the debug paint's
 *    hairline: drawRect(left, top, right - 1, bottom - 1); Compose draws a layout node's bounds the same red);
 *  - its corners in blue, DEBUG_CORNERS_COLOR rgb(63, 127, 255), lineLength (8 dp) long and lineWidth (1 dp)
 *    wide, inside the bounds (drawRectCorners), over the red.
 * Not drawn: margins and optical insets (no such item properties in QML). An item with
 * `property bool debugLayoutLeaf: true` is drawn but not the items inside it (a watch face, which stock draws
 * as one surface).
 *
 * The items are collected after each frame of the window (afterAnimating) and drawn again only when one moved,
 * appeared or went, so a still screen costs nothing. The walk and the painting are C++ (the launcher's scene has
 * thousands of items). Made only while the option is on (a Loader in Application.qml and in the launcher).
 */
class DebugLayout : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    /* the scene whose items are drawn (not itself); the parent item when unset */
    Q_PROPERTY(QQuickItem *target READ target WRITE setTarget NOTIFY targetChanged)
    /* the corner strokes' length and width, px */
    Q_PROPERTY(qreal lineLength READ lineLength WRITE setLineLength NOTIFY lineLengthChanged)
    Q_PROPERTY(qreal lineWidth READ lineWidth WRITE setLineWidth NOTIFY lineWidthChanged)
    /* the bounds drawn last, [x, y, width, height] in this item */
    Q_PROPERTY(QVariantList rects READ rects NOTIFY rectsChanged)
    Q_PROPERTY(int count READ count NOTIFY rectsChanged)

public:
    explicit DebugLayout(QQuickItem *parent = nullptr);

    QQuickItem *target() const { return m_target; }
    void setTarget(QQuickItem *target);
    qreal lineLength() const { return m_lineLength; }
    void setLineLength(qreal v);
    qreal lineWidth() const { return m_lineWidth; }
    void setLineWidth(qreal v);
    QVariantList rects() const;
    int count() const { return m_rects.size(); }

    /* Collects the bounds again; draws and returns true when they changed. */
    Q_INVOKABLE bool refresh();

    void paint(QPainter *painter) override;

signals:
    void targetChanged();
    void lineLengthChanged();
    void lineWidthChanged();
    void rectsChanged();

protected:
    void itemChange(ItemChange change, const ItemChangeData &value) override;
    void componentComplete() override;

private:
    QQuickItem *scene() const;
    void collect(QQuickItem *item, int depth, QVector<QRect> &out) const;
    void watchWindow(QQuickWindow *window);

    QPointer<QQuickItem> m_target;
    qreal m_lineLength = 16;
    qreal m_lineWidth = 2;
    QVector<QRect> m_rects;
    QMetaObject::Connection m_frame;
};

#endif // DEBUGLAYOUT_H
