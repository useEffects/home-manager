#pragma once

#include <QGuiApplication>
#include <QPainter>
#include <QPainterPath>
#include <QPalette>

namespace OfficeAppTab
{
inline void paint(QPainter *painter, const QRectF &rect, bool selected, const QColor &fill)
{
    constexpr qreal width = @hairline@;
    constexpr int inset = @qtInset@;
    const QRectF frame = rect.adjusted(inset, inset, -inset, -inset);
    const qreal radius = qMin<qreal>(@radius@, qMin(frame.width(), frame.height()) / 2);
    if (radius <= width / 2) {
        return;
    }

    // The Qt Quick desktop style can replace Button with the tab's background.
    const QColor edge = QGuiApplication::palette().color(QPalette::Active, selected ? QPalette::Highlight : QPalette::Button);
    QPainterPath body;
    body.addRoundedRect(frame.marginsRemoved(QMarginsF(width / 2, width / 2, width / 2, width / 2)), radius - width / 2, radius - width / 2);

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    // Stroke and fill share a path so their edges cannot separate at fractional scale.
    painter->setPen(QPen(edge, width));
    painter->setBrush(fill);
    painter->drawPath(body);
    painter->restore();
}
}
