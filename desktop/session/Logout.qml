import QtQuick
import QtQuick.Effects

// The power menu. Plasma loads it by name from a shell package, connects to these
// signals and says what the machine supports through maysd, canLogout and spdMethods.
Item {
    id: menu
    signal logoutRequested()
    signal haltRequested()
    signal haltUpdateRequested()
    signal suspendRequested(int method)
    signal rebootRequested()
    signal rebootRequested2(int option)
    signal rebootUpdateRequested()
    signal cancelRequested()
    signal lockScreenRequested()
    signal cancelSoftwareUpdateRequested()

    readonly property var actions: [
        {name: qsTr("Lock"), icon: "system-lock-screen-symbolic", color: "mauve", run: () => lockScreenRequested()},
        {name: qsTr("Sleep"), icon: "system-suspend-symbolic", color: "blue", on: spdMethods.SuspendState, run: () => suspendRequested(2)},
        {name: qsTr("Log out"), icon: "system-log-out-symbolic", color: "yellow", on: canLogout, type: ShutdownType.ShutdownTypeNone, run: () => logoutRequested()},
        {name: qsTr("Restart"), icon: "system-reboot-symbolic", color: "peach", on: maysd, type: ShutdownType.ShutdownTypeReboot, run: () => rebootRequested()},
        {name: qsTr("Shut down"), icon: "system-shutdown-symbolic", color: "red", on: maysd, type: ShutdownType.ShutdownTypeHalt, run: () => haltRequested()}
    ].filter(action => action.on ?? true)

    TapHandler { onTapped: menu.cancelRequested() }
    Keys.onEscapePressed: cancelRequested()

    Rectangle {
        id: surface
        anchors.centerIn: parent
        width: buttons.width + 2 * Design.popover.padding
        height: buttons.height + 2 * Design.popover.padding
        radius: Design.popover.radius
        color: Design.colors.base
        border.width: Design.hairline
        border.color: Design.accent

        RectangularShadow {
            anchors.fill: parent
            z: -1
            radius: surface.radius
            blur: Design.space.sm
            offset: Qt.vector2d(0, Design.hairline)
            color: Qt.alpha(surface.border.color, Design.tone.selected)
        }

        Row {
            id: buttons
            anchors.centerIn: parent
            spacing: Design.space.xs

            Repeater {
                id: entries
                model: menu.actions
                delegate: FlatButton {
                    id: entry
                    required property var modelData
                    required property int index
                    width: 84
                    height: 76
                    radius: Design.radius.tile
                    fill: "transparent"
                    text: modelData.name
                    icon.width: 22
                    accent: Design.colors[modelData.color]
                    onClicked: modelData.run()
                    Keys.onReturnPressed: click()
                    Keys.onEnterPressed: click()
                    Keys.onLeftPressed: entries.itemAt(Math.max(0, index - 1)).forceActiveFocus(Qt.TabFocusReason)
                    Keys.onRightPressed: entries.itemAt(Math.min(entries.count - 1, index + 1)).forceActiveFocus(Qt.TabFocusReason)
                    // Start on the action an app or shortcut asked for.
                    Component.onCompleted: {
                        if (modelData.type === sdtype)
                            forceActiveFocus(Qt.TabFocusReason);
                        else if (index === 0)
                            forceActiveFocus();
                    }

                    contentItem: Item {
                        Column {
                            anchors.centerIn: parent
                            spacing: Design.space.md
                            PanelIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                extent: entry.icon.width
                                source: entry.modelData.icon
                                color: entry.accent
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: entry.text
                                color: Design.colors.text
                                font: Design.captionFont
                            }
                        }
                    }
                }
            }
        }
    }
}
