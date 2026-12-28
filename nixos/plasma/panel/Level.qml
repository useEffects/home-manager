import QtQuick
import QtQuick.Templates as T

// Material's thick slider: one rounded block that fills from its icon.
T.Slider {
    id: level
    required property string iconName
    required property string label
    property color accent: Design.accent
    property bool muted: false
    property int percent: Math.round(position * 100)
    property var tap: null
    property bool animated: true
    property bool split: false

    readonly property real extent: leftPadding + visualPosition * availableWidth
    readonly property color solid: muted || !enabled ? Design.colors.surface2 : accent
    readonly property real rightRadius: split ? Design.radius.bar : Design.radius.tile
    implicitWidth: 260
    implicitHeight: Design.size.level
    // Even at zero the block still surrounds its icon.
    leftPadding: 2 * Design.inset + Design.icon.control
    stepSize: (to - from) / 20
    hoverEnabled: true
    wheelEnabled: true
    live: true
    opacity: enabled ? 1 : 0.45
    Accessible.name: label

    background: Rectangle {
        radius: Design.radius.tile
        topRightRadius: level.rightRadius
        bottomRightRadius: topRightRadius
        color: level.hovered ? Design.shade(Design.fill, Design.colors.text, Design.tone.hover / 2) : Design.fill

        Rectangle {
            id: block
            width: level.extent
            height: parent.height
            radius: parent.radius
            topRightRadius: width >= level.width - level.rightRadius ? level.rightRadius : radius
            bottomRightRadius: topRightRadius
            color: level.solid
            Behavior on width {
                enabled: level.animated && level.visible && !level.pressed
                NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
            }
        }
        PanelIcon {
            x: Design.inset
            anchors.verticalCenter: parent.verticalCenter
            source: level.iconName
            color: Design.ink(level.solid)
        }
        // The value moves onto the block once it no longer fits beside it.
        Text {
            readonly property bool beside: level.width - level.extent >= implicitWidth + 2 * Design.space.lg
            x: (beside ? parent.width : block.width) - width - Design.space.lg
            anchors.verticalCenter: parent.verticalCenter
            text: level.percent
            color: beside ? Design.colors.subtext1 : Design.ink(level.solid)
            font: Design.captionFont
        }
        Rectangle {
            anchors.fill: parent
            visible: level.visualFocus
            radius: parent.radius
            topRightRadius: level.rightRadius
            bottomRightRadius: topRightRadius
            color: "transparent"
            border.width: 2
            border.color: Design.colors.text
        }
    }
    handle: Item {}

    // The icon is a button of its own, so pressing it never moves the value.
    MouseArea {
        id: muteButton
        width: level.leftPadding
        height: parent.height
        enabled: !!level.tap
        activeFocusOnTab: enabled
        Accessible.ignored: !enabled
        Accessible.role: Accessible.Button
        Accessible.name: level.muted ? qsTr("Unmute %1").arg(level.label) : qsTr("Mute %1").arg(level.label)
        Accessible.onPressAction: level.tap?.()
        Keys.onReturnPressed: level.tap()
        Keys.onSpacePressed: level.tap()
        onClicked: level.tap()

        Rectangle {
            anchors.fill: parent
            visible: muteButton.activeFocus
            radius: Design.radius.tile
            color: "transparent"
            border.width: 2
            border.color: Design.ink(level.solid)
        }
    }
}
