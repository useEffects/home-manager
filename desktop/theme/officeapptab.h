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
    constexpr int blur = @blur@;
    constexpr int offset = @offset@;
    constexpr int inset = blur + 1;
    const QRectF frame = rect.adjusted(inset, inset, -inset, -inset - offset);
    const qreal radius = qMin<qreal>(@radius@, qMin(frame.width(), frame.height()) / 2);
    if (radius <= width / 2) {
        return;
    }

    // The Qt Quick desktop style can replace Button with the tab's background.
    const QColor edge = QGuiApplication::palette().color(QPalette::Active, selected ? QPalette::Highlight : QPalette::Button);
    const qreal opacity = selected ? @selectedOpacity@ : @neutralOpacity@;
    QColor shade = selected ? edge : QColor(Qt::black);
    QPainterPath body;
    body.addRoundedRect(frame.marginsRemoved(QMarginsF(width / 2, width / 2, width / 2, width / 2)), radius - width / 2, radius - width / 2);

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    // Leave the middle empty even if the existing tab fill is translucent.
    for (int spread = blur; spread > 0; --spread) {
        QPainterPath shadow;
        shadow.addRoundedRect(frame.adjusted(-spread, -spread, spread, spread).translated(0, offset), radius + spread, radius + spread);
        shadow.addPath(body);
        shade.setAlphaF(opacity * (blur + 1 - spread) / (blur * (blur + 1) / 2));
        painter->fillPath(shadow, shade);
    }
    // Stroke and fill share a path so their edges cannot separate at fractional scale.
    painter->setPen(QPen(edge, width));
    painter->setBrush(fill);
    painter->drawPath(body);
    painter->restore();
}
}
