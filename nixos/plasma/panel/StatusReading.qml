import QtQuick

Row {
    id: reading
    required property string icon
    required property string value
    required property color color
    spacing: 5

    PanelIcon {
        anchors.verticalCenter: parent.verticalCenter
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
