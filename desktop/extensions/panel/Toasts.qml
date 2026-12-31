import QtQuick
import QtQuick.Effects
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.notificationmanager as NotificationManager

// New notifications below the bar. System Settings decides which may appear.
Window {
    id: toasts
    readonly property bool quiet: NotificationFocus.quiet
    readonly property int shadowInset: Design.space.sm
    // A hidden window never lays out its cards, so their height can't decide this.
    visible: fresh.count > 0 && !NotificationFocus.reading
    width: 292 + 2 * shadowInset
    // A layer surface may never be zero pixels tall; the compositor drops the client.
    height: Math.max(1, stack.implicitHeight + 2 * shadowInset)
    color: "transparent"
    transientParent: null
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus

    LayerShell.Window.scope: "notification"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
    LayerShell.Window.margins.top: Design.space.md + NotificationFocus.clearance - shadowInset
    LayerShell.Window.margins.right: Design.space.md - shadowInset
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    NotificationManager.Notifications {
        id: fresh
        limit: 5
        window: toasts
        showExpired: false
        showDismissed: false
        showAddedDuringInhibition: false
        showJobs: NotificationFocus.jobsInNotifications
        sortMode: NotificationManager.Notifications.SortByTypeAndUrgency
        sortOrder: Qt.AscendingOrder
        groupMode: NotificationManager.Notifications.GroupDisabled
        blacklistedDesktopEntries: NotificationFocus.popupBlacklistedApplications
        blacklistedNotifyRcNames: NotificationFocus.popupBlacklistedServices
        whitelistedDesktopEntries: toasts.quiet ? NotificationFocus.doNotDisturbPopupWhitelistedApplications : []
        whitelistedNotifyRcNames: toasts.quiet ? NotificationFocus.doNotDisturbPopupWhitelistedServices : []
        urgencies: {
            const {CriticalUrgency, NormalUrgency, LowUrgency} = NotificationManager.Notifications;
            if (toasts.quiet)
                return NotificationFocus.criticalPopupsInDoNotDisturbMode ? CriticalUrgency : 0;
            return CriticalUrgency | NormalUrgency | (NotificationFocus.lowPriorityPopups ? LowUrgency : 0);
        }
    }

    Column {
        id: stack
        x: toasts.shadowInset
        y: toasts.shadowInset
        width: parent.width - 2 * toasts.shadowInset
        spacing: Design.space.sm
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140 } }
        move: Transition { NumberAnimation { property: "y"; duration: 140; easing.type: Easing.OutCubic } }

        Repeater {
            model: fresh
            delegate: NotificationEntry {
                id: toast
                readonly property bool critical: model.urgency === NotificationManager.Notifications.CriticalUrgency
                source: fresh
                now: created
                width: stack.width
                fill: Design.colors.base
                radius: Design.popover.radius
                border.width: Design.hairline
                border.color: Design.colors.surface0
                Component.onCompleted: fresh.stopTimeout(row())
                onCreatedChanged: if (life.interval > 0) life.restart()

                RectangularShadow {
                    anchors.fill: parent
                    z: -1
                    radius: toast.radius
                    blur: toasts.shadowInset
                    offset: Qt.vector2d(0, Design.hairline)
                    color: Qt.alpha(toast.border.color, Design.tone.track)
                }

                Timer {
                    id: life
                    // Zero keeps a toast until it's dismissed; pointing at it holds it too.
                    interval: toast.running ? (NotificationFocus.permanentJobPopups ? 0 : NotificationFocus.popupTimeout)
                        : toast.critical ? 0 : toast.model.timeout < 0 ? NotificationFocus.popupTimeout : toast.model.timeout
                    running: interval > 0 && !toast.hovered
                    onTriggered: {
                        if (toast.running || toast.model.resident)
                            toast.model.dismissed = true;
                        else
                            fresh.expire(toast.row());
                    }
                }
            }
        }
    }
}
