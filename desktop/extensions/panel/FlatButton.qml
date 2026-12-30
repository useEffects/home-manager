import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Templates as T

// Every button shares this fill, hover tone and keyboard focus ring.
T.AbstractButton {
    id: button
    property color accent: Design.accent
    property color fill: Design.fill
    property real radius: Design.radius.control
    property real leftRadius: radius
    property real rightRadius: radius
    readonly property bool lit: checked && enabled
    readonly property color ink: lit ? Design.ink(accent) : Design.colors.text
    readonly property color surface: lit ? accent : fill

    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding
    hoverEnabled: true
    opacity: enabled ? 1 : 0.45
    font: Design.labelFont
    icon.width: Design.icon.glyph
    icon.height: Design.icon.glyph
    Accessible.name: text

    background: Rectangle {
        id: plate
        radius: button.radius
        topLeftRadius: button.leftRadius
        bottomLeftRadius: topLeftRadius
        topRightRadius: button.rightRadius
        bottomRightRadius: topRightRadius
        color: button.down ? Design.shade(button.surface, button.ink, Design.tone.pressed)
            : button.hovered ? Design.shade(button.surface, button.ink, Design.tone.hover) : button.surface

        Rectangle {
            anchors.fill: parent
            visible: button.visualFocus
            radius: plate.radius
            topLeftRadius: plate.topLeftRadius
            bottomLeftRadius: plate.bottomLeftRadius
            topRightRadius: plate.topRightRadius
            bottomRightRadius: plate.bottomRightRadius
            color: "transparent"
            border.width: 2
            border.color: button.lit ? button.ink : button.accent
        }
    }
}
