import QtQuick
import org.kde.taskmanager as TaskManager

Row {
    id: switcher
    signal activate(string desktop)
    signal overview()
    spacing: Design.space.xs

    TaskManager.VirtualDesktopInfo { id: desktops }

    Repeater {
        model: desktops.desktopIds
        delegate: Item {
            id: target
            required property var modelData
            required property int index
            readonly property bool current: modelData === desktops.currentDesktop
            width: Math.max(Design.icon.glyph, label.implicitWidth + Design.space.xs)
            height: Design.panel.height
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: desktops.desktopNames[index] ?? qsTr("Workspace")
            Accessible.onPressAction: use()
            Keys.onReturnPressed: use()
            function use() {
                if (current)
                    switcher.overview();
                else
                    switcher.activate(String(modelData));
            }

            PanelHover {
                anchors.centerIn: parent
                width: parent.width
                hovered: pointer.containsMouse
            }
            Text {
                id: label
                anchors.centerIn: parent
                text: target.index + 1
                font: Design.barFont
                color: target.current || target.activeFocus ? Design.accent
                    : Design.colors.subtext0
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
