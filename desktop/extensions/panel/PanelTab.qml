import QtQuick
import QtQuick.Effects

Rectangle {
    id: tab
    property bool highlighted: false
    height: Design.panel.pill
    radius: height / 2
    color: Design.colors.crust
    border.width: Design.hairline
    border.color: highlighted ? Design.accent : Design.colors.surface0

    RectangularShadow {
        anchors.fill: parent
        z: -1
        radius: tab.radius
        blur: Design.space.xs
        offset: Qt.vector2d(0, Design.hairline)
        color: Qt.alpha(tab.border.color, tab.highlighted ? Design.tone.selected : Design.tone.track)
    }
}
