import QtQuick
import org.kde.kirigami as Kirigami

Row {
    required property string icon
    required property string value
    required property color iconColor
    required property color textColor
    property int minimumTextWidth: 0
    spacing: 6

    Kirigami.Icon {
        source: parent.icon
        color: parent.iconColor
        isMask: true
        width: 14
        height: 14
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        width: Math.max(implicitWidth, parent.minimumTextWidth)
        text: parent.value
        color: parent.textColor
        font.family: "Inter"
        font.pixelSize: 13
        font.weight: Font.DemiBold
        anchors.verticalCenter: parent.verticalCenter
    }
}
