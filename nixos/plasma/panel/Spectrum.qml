import QtQuick

Item {
    required property var levels
    required property var colors
    implicitWidth: 30
    implicitHeight: 18

    Repeater {
        model: 7
        Rectangle {
            required property int index
            readonly property real pitch: parent.width / 7
            x: (index + 0.5) * pitch - width / 2
            y: (parent.height - height) / 2
            width: Math.min(2.5, pitch * 0.6)
            height: width + Math.max(0, parent.height - width - 2) * (levels?.[index] ?? 0)
            radius: width / 2
            color: colors[index]
            antialiasing: true
        }
    }
}
