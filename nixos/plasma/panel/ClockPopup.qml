import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.notificationmanager as NotificationManager

RowLayout {
    id: popup
    required property date today
    required property var paletteColors
    property bool opened: false
    property date monthShown: new Date(today.getFullYear(), today.getMonth(), 1)
    Layout.minimumWidth: 600
    Layout.minimumHeight: 290
    spacing: Design.gap * 2

    NotificationManager.Notifications {
        id: notifications
        showJobs: false
        showExpired: true
        showDismissed: false
        showAddedDuringInhibition: true
        groupMode: NotificationManager.Notifications.GroupDisabled
    }

    onOpenedChanged: {
        if (opened) {
            monthShown = new Date(today.getFullYear(), today.getMonth(), 1);
        } else {
            notifications.lastRead = new Date();
        }
    }

    function shiftMonth(offset) {
        monthShown = new Date(monthShown.getFullYear(), monthShown.getMonth() + offset, 1);
    }

    component SmallAction: PanelAction {
        colors: popup.paletteColors
        display: Controls.AbstractButton.IconOnly
        implicitWidth: Design.actionHeight - 5
        implicitHeight: implicitWidth
        icon.width: Design.statusIcon
        icon.height: Design.statusIcon
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 315
        spacing: Design.gap
        RowLayout {
            Layout.fillWidth: true
            Controls.Label {
                Layout.fillWidth: true
                text: qsTr("Notifications")
                font: Design.headingFont
                color: popup.paletteColors.text
            }
            SmallAction {
                text: qsTr("Do Not Disturb")
                icon.name: "notifications-disabled-symbolic"
                accentColor: popup.paletteColors.mauve
                checked: NotificationFocus.silenced
                onClicked: NotificationFocus.toggle()
            }
            SmallAction {
                text: qsTr("Clear Notifications")
                icon.name: "edit-clear-all-symbolic"
                enabled: notifications.count > 0
                onClicked: {
                    for (let index = notifications.count - 1; index >= 0; index--)
                        notifications.close(notifications.index(index, 0));
                }
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: notifications.count === 0
            Column {
                anchors.centerIn: parent
                spacing: 8
                PanelIcon {
                    extent: Design.applicationIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: NotificationFocus.silenced ? "notifications-disabled-symbolic" : "notifications-symbolic"
                    isMask: true
                    color: popup.paletteColors.overlay1
                }
                Controls.Label {
                    text: NotificationFocus.silenced ? qsTr("Do Not Disturb is on") : qsTr("No notifications")
                    color: popup.paletteColors.subtext0
                    font: Design.bodyFont
                }
            }
        }
        ListView {
            id: list
            visible: notifications.count > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 7
            model: notifications
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            delegate: Rectangle {
                id: notification
                required property int index
                required property string applicationName
                required property string applicationIconName
                required property string iconName
                required property string summary
                required property string body
                required property var created
                required property bool hasDefaultAction
                required property bool closable
                width: ListView.view.width
                height: card.implicitHeight + 18
                radius: Design.actionRadius
                color: tap.hovered ? popup.paletteColors.surface1 : popup.paletteColors.surface0

                HoverHandler { id: tap }
                TapHandler {
                    enabled: notification.hasDefaultAction
                    onTapped: notifications.invokeDefaultAction(notifications.index(notification.index, 0))
                }

                RowLayout {
                    id: card
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 9

                    PanelIcon {
                        Layout.alignment: Qt.AlignTop
                        extent: Design.applicationIcon
                        Layout.preferredWidth: extent
                        Layout.preferredHeight: extent
                        source: notification.applicationIconName || notification.iconName || "notifications-symbolic"
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        RowLayout {
                            Layout.fillWidth: true
                            Controls.Label {
                                Layout.fillWidth: true
                                text: notification.applicationName
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: popup.paletteColors.subtext0
                                font: Design.captionFont
                            }
                            Controls.Label {
                                text: Qt.formatTime(notification.created, "h:mm")
                                color: popup.paletteColors.subtext0
                                font: Design.captionFont
                            }
                        }
                        Controls.Label {
                            Layout.fillWidth: true
                            text: notification.summary
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font: Design.controlFont
                            color: popup.paletteColors.text
                        }
                        Controls.Label {
                            Layout.fillWidth: true
                            visible: !!notification.body
                            text: notification.body
                            // KDE's notification model sanitizes client markup.
                            textFormat: Text.StyledText
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            color: popup.paletteColors.subtext1
                            font: Design.bodyFont
                        }
                    }
                    SmallAction {
                        Layout.alignment: Qt.AlignTop
                        visible: notification.closable
                        text: qsTr("Dismiss")
                        icon.name: "window-close-symbolic"
                        onClicked: notifications.close(notifications.index(notification.index, 0))
                    }
                }
            }
        }
    }

    Rectangle {
        Layout.preferredWidth: 1
        Layout.fillHeight: true
        color: popup.paletteColors.surface0
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 260
        spacing: 6
        Controls.Label {
            text: Qt.formatDate(popup.today, "dddd")
            font: Design.headingFont
            color: popup.paletteColors.text
        }
        Controls.Label {
            Layout.fillWidth: true
            text: Qt.formatDate(popup.today, qsTr("MMMM d"))
            elide: Text.ElideRight
            font: Design.calendarDateFont
            color: popup.paletteColors.text
        }
        RowLayout {
            Layout.fillWidth: true
            Controls.Label {
                Layout.fillWidth: true
                text: Qt.formatDate(popup.monthShown, "MMMM yyyy")
                color: popup.paletteColors.subtext0
                font: Design.bodyFont
            }
            SmallAction {
                text: qsTr("Previous month")
                icon.name: "go-previous-symbolic"
                onClicked: popup.shiftMonth(-1)
            }
            SmallAction {
                text: qsTr("Next month")
                icon.name: "go-next-symbolic"
                onClicked: popup.shiftMonth(1)
            }
        }
        Controls.DayOfWeekRow {
            Layout.fillWidth: true
            font: Design.controlFont
        }
        Controls.MonthGrid {
            id: calendar
            Layout.fillWidth: true
            Layout.fillHeight: true
            month: popup.monthShown.getMonth()
            year: popup.monthShown.getFullYear()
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
                    font: Design.bodyFont
                    anchors.centerIn: parent
                }
            }
        }
    }
}
