import QtQuick

Item {
    required property var levels
    implicitWidth: 28
    implicitHeight: 14

    Repeater {
        model: ["red", "peach", "yellow", "green", "teal", "sapphire", "mauve"]
        Rectangle {
            required property int index
            required property string modelData
            width: 2
            height: width + (parent.height - width) * (levels?.[index] ?? 0)
            x: index * (parent.width - width) / 6
            y: (parent.height - height) / 2
            radius: width / 2
            color: Design.colors[modelData]
        }
    }
}
