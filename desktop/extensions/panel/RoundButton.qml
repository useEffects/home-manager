import QtQuick
import QtQuick.Controls as Controls

FlatButton {
    id: button
    property int extent: Design.size.button
    implicitWidth: extent
    implicitHeight: extent
    radius: extent / 2
    Controls.ToolTip.visible: hovered && !!text
    Controls.ToolTip.delay: 600
    Controls.ToolTip.text: text

    contentItem: Item {
        PanelIcon {
            anchors.centerIn: parent
            extent: button.icon.width
            source: button.icon.name
            color: button.lit ? button.ink : button.accent
        }
    }
}
