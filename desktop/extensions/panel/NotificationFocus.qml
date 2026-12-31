pragma Singleton

import QtQuick
import org.kde.notificationmanager as NotificationManager

NotificationManager.Settings {
    id: focusState
    property double now: Date.now()
    readonly property bool silenced: notificationsInhibitedUntil > now
    // Do Not Disturb, plus whatever apps and System Settings ask to keep quiet for.
    readonly property bool quiet: silenced || notificationsInhibitedByApplication
        || (inhibitNotificationsWhenScreensMirrored && screensMirrored)
        || (inhibitNotificationsWhenFullscreen && fullscreenFocused)
    // Toasts wait while the list is open and move below an open Quick Settings.
    property bool reading: false
    property int clearance: 0

    property Timer clock: Timer {
        interval: 10000
        repeat: true
        running: true
        onTriggered: focusState.now = Date.now()
    }

    function toggle() {
        notificationsInhibitedUntil = silenced ? new Date(0) : new Date(Date.now() + 60 * 60 * 1000);
        save();
    }
}
