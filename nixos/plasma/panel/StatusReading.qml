import QtQuick

Row {
    id: reading
    required property string icon
    required property string value
    required property color color
    spacing: Design.space.xs

    PanelIcon {
        anchors.verticalCenter: parent.verticalCenter
        extent: Design.icon.status
        source: reading.icon
        color: reading.color
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: reading.value
        color: Design.colors.text
        font: Design.barFont
    }
}
