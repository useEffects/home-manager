import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.notificationmanager as NotificationManager

RowLayout {
    id: popup
    required property date now
    property bool opened: false
    spacing: Design.space.lg + Design.space.xs

    onOpenedChanged: {
        NotificationFocus.reading = opened;
        if (opened)
            calendar.reset();
        else if (history.count > 0)
            history.lastRead = new Date();
    }

    NotificationManager.Notifications {
        id: history
        window: popup.Window.window
        showJobs: NotificationFocus.jobsInNotifications
        showExpired: true
        showDismissed: true
        showAddedDuringInhibition: true
        groupMode: NotificationManager.Notifications.GroupDisabled
    }

    ColumnLayout {
        Layout.preferredWidth: 268
        Layout.fillHeight: true
        spacing: Design.space.sm

        RowLayout {
            Layout.leftMargin: Design.space.xs
            Layout.minimumHeight: 24
            Text {
                Layout.fillWidth: true
                text: qsTr("Notifications")
                color: Design.colors.text
                font: Design.titleFont
            }
            FlatButton {
                id: clear
                visible: history.count > 0
                fill: "transparent"
                text: qsTr("Clear all")
                horizontalPadding: Design.space.sm
                verticalPadding: 3
                contentItem: Text {
                    text: clear.text
                    color: Design.accent
                    font: Design.captionFont
                }
                onClicked: {
                    for (let row = history.count - 1; row >= 0; row--)
                        history.close(history.index(row, 0));
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 132
            visible: history.count === 0
            Column {
                anchors.centerIn: parent
                spacing: Design.space.sm
                PanelIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    extent: 22
                    source: NotificationFocus.silenced ? "notifications-disabled-symbolic" : "preferences-system-notifications-symbolic"
                    color: Design.colors.surface2
                }
                Text {
                    text: NotificationFocus.silenced ? qsTr("Do Not Disturb is on") : qsTr("You're all caught up")
                    color: Design.colors.subtext0
                    font: Design.bodyFont
                }
            }
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: Math.min(contentHeight, 260)
            visible: history.count > 0
            clip: true
            spacing: Design.space.sm
            model: history
            boundsBehavior: Flickable.StopAtBounds
            delegate: NotificationEntry {
                source: history
                now: popup.now
                width: ListView.view.width
            }
        }

        RowLayout {
            Layout.leftMargin: Design.space.xs
            Layout.minimumHeight: 26
            Text {
                Layout.fillWidth: true
                text: qsTr("Do Not Disturb")
                color: Design.colors.text
                font: Design.bodyFont
            }
            FlatSwitch {
                text: qsTr("Do Not Disturb")
                checked: NotificationFocus.silenced
                onClicked: NotificationFocus.toggle()
            }
        }
    }

    MonthCalendar {
        id: calendar
        Layout.preferredWidth: 7 * (Design.size.day + 2)
        Layout.rightMargin: Design.space.xs
        Layout.alignment: Qt.AlignTop
        today: popup.now
    }
}
