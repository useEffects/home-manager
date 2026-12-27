import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

ColumnLayout {
    id: calendar
    required property date today
    property date month: new Date(today.getFullYear(), today.getMonth(), 1)
    readonly property bool currentMonth: month.getMonth() === today.getMonth() && month.getFullYear() === today.getFullYear()
    spacing: 0

    function reset() { month = new Date(today.getFullYear(), today.getMonth(), 1); }
    function shift(offset) { month = new Date(month.getFullYear(), month.getMonth() + offset, 1); }

    RowLayout {
        Layout.fillWidth: true
        spacing: 2
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                Layout.fillWidth: true
                text: calendar.currentMonth ? Qt.formatDate(calendar.today, "dddd") : Qt.formatDate(calendar.month, "yyyy")
                color: Design.accent
                font: Design.captionFont
            }
            Text {
                Layout.fillWidth: true
                text: calendar.currentMonth ? Qt.formatDate(calendar.today, "d MMMM") : Qt.formatDate(calendar.month, "MMMM")
                color: Design.colors.text
                font: Design.displayFont
            }
        }
        Repeater {
            model: [{name: qsTr("Previous month"), icon: "go-previous-symbolic", by: -1}, {name: qsTr("Next month"), icon: "go-next-symbolic", by: 1}]
            delegate: RoundButton {
                required property var modelData
                Layout.alignment: Qt.AlignTop
                extent: 24
                fill: "transparent"
                accent: Design.colors.subtext0
                text: modelData.name
                icon.name: modelData.icon
                onClicked: calendar.shift(modelData.by)
            }
        }
    }

    Controls.DayOfWeekRow {
        Layout.fillWidth: true
        Layout.topMargin: Design.space.sm
        padding: 0
        spacing: 0
        delegate: Text {
            required property string narrowName
            text: narrowName
            color: Design.colors.overlay1
            font: Design.captionFont
            horizontalAlignment: Text.AlignHCenter
        }
    }
    Controls.MonthGrid {
        id: grid
        Layout.fillWidth: true
        month: calendar.month.getMonth()
        year: calendar.month.getFullYear()
        padding: 0
        spacing: 0
        delegate: Item {
            required property var model
            implicitWidth: Design.size.day + 2
            implicitHeight: Design.size.day
            Rectangle {
                anchors.centerIn: parent
                visible: parent.model.today
                width: Design.size.day - 2
                height: width
                radius: width / 2
                color: Design.accent
            }
            Text {
                anchors.centerIn: parent
                text: parent.model.day
                color: parent.model.today ? Design.ink(Design.accent)
                    : parent.model.month === grid.month ? Design.colors.text : Design.colors.surface2
                font: Design.bodyFont
            }
        }
    }
}
