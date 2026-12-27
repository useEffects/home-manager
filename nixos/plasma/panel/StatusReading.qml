import QtQuick

Row {
    required property string icon
    required property string value
    required property color iconColor
    required property color textColor
    property int minimumTextWidth: 0
    spacing: 6

    PanelIcon {
        source: parent.icon
        color: parent.iconColor
        isMask: true
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        width: Math.max(implicitWidth, parent.minimumTextWidth)
        text: parent.value
        color: parent.textColor
        font: Design.panelFont
        anchors.verticalCenter: parent.verticalCenter
    }
}
