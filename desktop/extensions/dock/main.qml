import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import QtQuick.Templates as T
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import "AppArtwork.js" as AppArtwork

PlasmoidItem {
    id: dock
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        Component.onCompleted: launcherList = Plasmoid.configuration.launchers
        onLauncherListChanged: Plasmoid.configuration.launchers = launcherList
    }

    component DockMenu: Controls.Menu {
        popupType: T.Popup.Window
        width: Design.dock.menuWidth
        background: Rectangle {
            color: Design.colors.base
            radius: Design.radius.control
        }
    }

    fullRepresentation: ListView {
        id: row
        readonly property real screenWidth: Window.window?.screen?.width ?? implicitWidth
        implicitWidth: Math.max(Design.dock.cell, tasks.count * Design.dock.cell) + 2 * Design.space.xs
        implicitHeight: Design.dock.height
        Layout.preferredWidth: Math.min(row.implicitWidth, row.screenWidth)
        Layout.minimumWidth: Math.min(row.implicitWidth, Design.dock.cell * 3)
        Layout.fillWidth: true
        orientation: ListView.Horizontal
        leftMargin: Design.space.xs
        rightMargin: Design.space.xs
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: tasks

        delegate: FlatButton {
            id: task
            required property int index
            required property var model
            readonly property url launcher: model.LauncherUrlWithoutIcon
            readonly property bool pinned: tasks.launcherList.includes(String(launcher))
            readonly property bool running: model.IsWindow || model.IsGroupParent
            width: Design.dock.cell
            height: Design.dock.cell
            y: Design.space.xs
            fill: "transparent"
            text: model.AppName || model.display
            activeFocusOnTab: true

            function openTask() {
                if (model.IsGroupParent)
                    windows.popup(task, 0, -windows.height);
                else
                    tasks.requestActivate(tasks.makeModelIndex(index));
            }

            onClicked: openTask()
            Keys.onReturnPressed: openTask()
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Menu) {
                    actions.popup(task, 0, -actions.height);
                    event.accepted = true;
                }
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: actions.popup(task, 0, -actions.height)
            }
            Controls.ToolTip.visible: hovered && !windows.visible && !actions.visible
            Controls.ToolTip.text: text
            Controls.ToolTip.delay: 500

            contentItem: Item {
                Kirigami.Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Design.space.xs
                    width: Design.dock.icon
                    height: width
                    source: AppArtwork.forLauncher(task.launcher) || task.model.decoration
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Design.dock.dot
                    height: width
                    radius: width / 2
                    color: task.model.IsActive ? Design.accent : Design.colors.overlay1
                    visible: task.running
                }
            }

            DockMenu {
                id: windows
                Instantiator {
                    model: task.model.IsGroupParent ? task.model.ChildCount : 0
                    delegate: Controls.MenuItem {
                        id: window
                        required property int index
                        readonly property var windowIndex: tasks.makeModelIndex(task.index, index)
                        text: tasks.data(windowIndex, Qt.DisplayRole)
                        onTriggered: tasks.requestActivate(windowIndex)
                    }
                    onObjectAdded: (index, item) => windows.insertItem(index, item)
                    onObjectRemoved: (_, item) => windows.removeItem(item)
                }
            }
            DockMenu {
                id: actions
                Controls.MenuItem {
                    text: qsTr("New Window")
                    icon.name: "tab-new-symbolic"
                    visible: task.running && task.model.CanLaunchNewInstance
                    height: visible ? implicitHeight : 0
                    onTriggered: tasks.requestNewInstance(tasks.makeModelIndex(task.index))
                }
                Controls.MenuItem {
                    text: task.pinned ? qsTr("Remove from Dock") : qsTr("Keep in Dock")
                    icon.name: task.pinned ? "list-remove-symbolic" : "list-add-symbolic"
                    enabled: String(task.launcher) !== ""
                    onTriggered: {
                        if (task.pinned)
                            tasks.requestRemoveLauncher(task.launcher);
                        else
                            tasks.requestAddLauncher(task.launcher);
                    }
                }
            }
        }
    }
}
