import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Templates as T

// Every button shares this fill, hover tone and keyboard focus ring.
T.AbstractButton {
    id: button
    property color accent: Design.accent
    property color fill: Design.fill
    property real radius: Design.radius.control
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
        radius: button.radius
        color: button.down ? Design.shade(button.surface, button.ink, Design.tone.pressed)
            : button.hovered ? Design.shade(button.surface, button.ink, Design.tone.hover) : button.surface

        Rectangle {
            anchors.fill: parent
            visible: button.visualFocus
            radius: parent.radius
            color: "transparent"
            border.width: 2
            border.color: button.lit ? button.ink : button.accent
        }
    }
}
