import QtQuick

// A solid battery whose fill tracks the real charge.
Item {
    id: battery
    required property var readings
    readonly property color level: readings.charge <= 20 ? Design.colors.red : readings.charge <= 50 ? Design.colors.yellow : Design.colors.green
    readonly property color track: Qt.tint(Design.colors.base, Qt.alpha(Design.colors.text, 0.3))
    implicitWidth: Design.icon.glyph
    implicitHeight: Math.round(Design.icon.glyph * 2 / 3)

    Rectangle {
        id: body
        anchors { left: parent.left; right: terminal.left; rightMargin: 1 }
        height: parent.height
        radius: Design.radius.bar
        color: battery.track
        Rectangle {
            width: parent.width * (battery.readings.charge ?? 0) / 100
            height: parent.height
            radius: Math.min(width / 2, parent.radius)
            color: battery.level
        }
    }
    Rectangle {
        id: terminal
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 2
        height: Design.space.xs
        radius: width / 2
        color: battery.readings.charge >= 100 ? battery.level : battery.track
    }
    PanelIcon {
        anchors.centerIn: body
        visible: battery.readings.charging === true
        extent: body.height - 2
        source: "battery-charging-symbolic"
        color: Design.colors.crust
    }
}
