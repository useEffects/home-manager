import QtQuick
import org.kde.taskmanager as TaskManager

Row {
    id: pills
    signal activate(string desktop)
    signal overview()
    spacing: 5

    TaskManager.VirtualDesktopInfo { id: desktops }

    Repeater {
        model: desktops.desktopIds
        delegate: Item {
            id: target
            required property var modelData
            required property int index
            readonly property bool current: modelData === desktops.currentDesktop
            width: current ? 22 : 7
            height: Design.panel.height
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: desktops.desktopNames[index] ?? qsTr("Workspace")
            Accessible.onPressAction: use()
            Keys.onReturnPressed: use()
            function use() {
                if (current)
                    pills.overview();
                else
                    pills.activate(String(modelData));
            }
            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            PanelTab {
                anchors.centerIn: parent
                width: parent.width
                height: 7
                highlighted: target.current || target.activeFocus
                color: target.current ? Design.accent
                    : pointer.containsMouse ? Design.colors.surface1 : Design.colors.surface2
            }
            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                onClicked: target.use()
            }
        }
    }
}
