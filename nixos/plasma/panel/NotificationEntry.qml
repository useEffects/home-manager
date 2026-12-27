import QtQuick
import org.kde.notificationmanager as NotificationManager

// Connects a card to one row of KDE's notification model.
NotificationCard {
    id: entry
    required property var model
    required property int index
    required property var source
    readonly property bool job: model.type === NotificationManager.Notifications.JobType
    readonly property bool running: job && model.jobState !== NotificationManager.Notifications.JobStateStopped
    readonly property bool paused: running && model.jobState === NotificationManager.Notifications.JobStateSuspended

    function row() { return source.index(index, 0); }
    function finish() { return model.resident ? NotificationManager.Notifications.None : NotificationManager.Notifications.Close; }

    application: model.applicationName || model.originName || ""
    iconSource: model.image || model.iconName || model.applicationIconName
    created: model.updated && !isNaN(model.updated) ? model.updated : model.created
    summary: model.summary ?? ""
    body: model.body || (running ? model.jobDetails?.text ?? "" : "")
    progress: running ? (model.percentage ?? 0) / 100 : -1
    closable: model.closable ?? !running
    activatable: !model.expired && (model.hasDefaultAction ?? false)
    actions: running ? [
        ...(model.suspendable ? [{label: paused ? qsTr("Resume") : qsTr("Pause"), run: () => paused ? source.resumeJob(row()) : source.suspendJob(row())}] : []),
        ...(model.killable ? [{label: qsTr("Cancel"), run: () => source.killJob(row())}] : [])
    ] : model.expired ? [] : Array.from(model.actionNames ?? [], (name, position) => ({
        label: model.actionLabels[position], run: () => source.invokeAction(row(), name, finish())
    }))

    onActivated: source.invokeDefaultAction(row(), finish())
    onDismissed: source.close(row())
}
