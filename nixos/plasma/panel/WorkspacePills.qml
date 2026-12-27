import QtQuick
import org.kde.taskmanager as TaskManager

Row {
    id: pills
    required property color accentColor
    required property color mutedColor
    signal activate(string desktop)
    signal overview()
    spacing: 6

    TaskManager.VirtualDesktopInfo { id: desktops }

    Repeater {
        model: desktops.desktopIds
        delegate: Item {
            id: target
            required property var modelData
            required property int index
            readonly property bool current: modelData === desktops.currentDesktop
            width: current ? 28 : 8
            height: 38
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: desktops.desktopNames[index] ?? qsTr("Workspace")
            Accessible.onPressAction: useWorkspace()
            Keys.onReturnPressed: useWorkspace()
            function useWorkspace() {
                if (current)
                    pills.overview();
                else
                    pills.activate(String(modelData));
            }
            Rectangle {
                height: target.current ? 8 : 6
                radius: height / 2
                width: target.current ? target.width : 6
                anchors.centerIn: parent
                color: target.current || pointer.containsMouse || target.activeFocus
                    ? pills.accentColor : pills.mutedColor
            }
            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                onClicked: target.useWorkspace()
            }
        }
    }
}
