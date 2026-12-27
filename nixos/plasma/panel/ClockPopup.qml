import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.notificationmanager as NotificationManager

RowLayout {
    id: popup
    required property date today
    required property var paletteColors
    Layout.minimumWidth: 580
    Layout.minimumHeight: 245
    spacing: 12

    NotificationManager.Notifications {
        id: notifications
        showJobs: false
        showExpired: true
        showDismissed: false
        groupMode: NotificationManager.Notifications.GroupDisabled
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 280
        Controls.Label {
            text: qsTr("Notifications")
            font.bold: true
        }
        Controls.Label {
            visible: notifications.count === 0
            text: qsTr("No notifications")
            color: popup.paletteColors.subtext0
            Layout.fillHeight: true
            verticalAlignment: Text.AlignVCenter
        }
        ListView {
            id: list
            visible: notifications.count > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: notifications
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            delegate: Rectangle {
                required property int index
                required property string applicationName
                required property string summary
                width: ListView.view.width
                height: card.implicitHeight + 14
                radius: 8
                color: popup.paletteColors.surface0
                RowLayout {
                    id: card
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    ColumnLayout {
                        Layout.fillWidth: true
                        Controls.Label {
                            Layout.fillWidth: true
                            text: applicationName
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: popup.paletteColors.subtext0
                        }
                        Controls.Label {
                            Layout.fillWidth: true
                            text: summary
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.bold: true
                        }
                    }
                    Controls.Button {
                        id: dismiss
                        text: qsTr("Dismiss")
                        implicitWidth: 26
                        implicitHeight: 26
                        Controls.ToolTip.visible: hovered
                        Controls.ToolTip.text: text
                        contentItem: Text {
                            text: "\u00d7"
                            color: popup.paletteColors.text
                            font.pixelSize: 16
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            radius: 6
                            color: dismiss.hovered || dismiss.visualFocus
                                ? popup.paletteColors.surface1 : "transparent"
                        }
                        onClicked: notifications.close(notifications.index(index, 0))
                    }
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 280
        Controls.Label {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDate(popup.today, "dddd, MMMM d")
            font.bold: true
        }
        Controls.DayOfWeekRow {
            Layout.fillWidth: true
        }
        Controls.MonthGrid {
            id: calendar
            Layout.fillWidth: true
            Layout.fillHeight: true
            month: popup.today.getMonth()
            year: popup.today.getFullYear()
            delegate: Item {
                required property var model
                opacity: model.month === calendar.month ? 1 : 0.42
                Rectangle {
                    width: Math.min(parent.width, parent.height) - 2
                    height: width
                    radius: width / 2
                    color: popup.paletteColors.pink
                    visible: model.today
                    anchors.centerIn: parent
                }
                Controls.Label {
                    text: model.day
                    color: model.today ? "#11111b" : popup.paletteColors.text
                    anchors.centerIn: parent
                }
            }
        }
    }
}
