import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Effects

FlatButton {
    id: button
    property int extent: Design.size.button
    implicitWidth: extent
    implicitHeight: extent
    radius: extent / 2

    Controls.ToolTip {
        visible: button.hovered && !!text
        delay: 600
        text: button.text
        padding: Design.popover.padding
        enter: null
        exit: null

        background: Rectangle {
            id: surface
            radius: Design.radius.tile
            color: Design.colors.base
            border.width: Design.hairline
            border.color: Design.colors.surface0

            RectangularShadow {
                anchors.fill: parent
                z: -1
                radius: surface.radius
                blur: Design.space.sm
                offset: Qt.vector2d(0, Design.hairline)
                color: Qt.alpha(surface.border.color, Design.tone.track)
            }
        }
    }

    contentItem: Item {
        PanelIcon {
            anchors.centerIn: parent
            extent: button.icon.width
            source: button.icon.name
            color: button.lit ? button.ink : button.accent
        }
    }
}
