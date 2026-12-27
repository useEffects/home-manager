import QtQuick

// A solid battery whose fill tracks the real charge.
Item {
    id: battery
    required property var readings
    readonly property color level: readings.charge <= 20 ? Design.colors.red : readings.charge <= 50 ? Design.colors.yellow : Design.colors.green
    readonly property color track: Qt.tint(Design.colors.base, Qt.alpha(Design.colors.text, 0.3))
    implicitWidth: 24
    implicitHeight: 11

    Rectangle {
        id: body
        width: 21
        height: parent.height
        radius: 3.5
        color: battery.track
        Rectangle {
            width: Math.max(radius * 2, parent.width * (battery.readings.charge ?? 0) / 100)
            height: parent.height
            radius: parent.radius
            color: battery.level
        }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: body.width + 1
        width: 1.5
        height: 4
        radius: 0.75
        color: battery.readings.charge >= 100 ? battery.level : battery.track
    }
    PanelIcon {
        anchors.centerIn: body
        visible: battery.readings.charging === true
        extent: 9
        source: "battery-charging-symbolic"
        color: Design.colors.crust
    }
}
