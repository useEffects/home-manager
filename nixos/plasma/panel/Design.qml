pragma Singleton

import QtQuick
import "appearance.js" as Appearance

QtObject {
    readonly property int panelHeight: 38
    readonly property int gap: 8
    readonly property int statusIcon: 14
    readonly property int actionIcon: 16
    readonly property int applicationIcon: 20
    readonly property int trayIcon: 16
    readonly property int actionHeight: 34
    readonly property int tileHeight: 46
    readonly property int actionRadius: 12
    readonly property int popupPadding: 12
    readonly property var insets: ({workspace: 15, controls: 16})
    readonly property var spectrum: ["red", "peach", "yellow", "green", "teal", "sapphire", "mauve"]
    readonly property var points: Appearance.typography.pointSizes
    readonly property font panelFont: typeface(points.panel, Font.Bold)
    readonly property font bodyFont: typeface(points.interface)
    readonly property font controlFont: typeface(points.interface, Font.Bold)
    readonly property font captionFont: typeface(points.caption)
    readonly property font headingFont: typeface(points.document, Font.Bold)
    readonly property font calendarDateFont: typeface(points.calendarDate)

    function typeface(size, weight = Font.Normal) {
        return Qt.font({family: Appearance.typography.sans, pointSize: size, weight});
    }
}
