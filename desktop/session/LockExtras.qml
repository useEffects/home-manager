import QtQuick
import org.kde.plasma.private.battery
import org.kde.plasma.private.keyboardindicator
import org.kde.plasma.private.sessions
import org.kde.plasma.workspace.components

// Everything on the lock screen besides the password, which works without these.
Item {
    id: extras
    required property Item field
    readonly property bool capsLocked: capsLock.locked

    KeyState { id: capsLock; key: Qt.Key_CapsLock }
    SessionManagement {
        id: session
        onAboutToSuspend: Unlock.password = ""
    }

    NowPlaying { id: media }
    Loader {
        x: extras.field.x
        y: extras.field.y + extras.field.height + 4 * Design.space.lg
        active: !!media.player
        sourceComponent: MediaRow {
            width: extras.field.width
            player: media.player
        }
    }

    Row {
        anchors { left: parent.left; bottom: parent.bottom; margins: 4 * Design.space.lg }
        spacing: Design.space.md
        Repeater {
            model: [
                {name: qsTr("Sleep"), icon: "system-suspend-symbolic", on: session.canSuspend, run: () => session.suspend()},
                {name: qsTr("Switch user"), icon: "system-switch-user-symbolic", on: session.canSwitchUser, run: () => session.switchUser()}
            ].filter(action => action.on)
            delegate: RoundButton {
                required property var modelData
                focusPolicy: Qt.TabFocus
                accent: Design.colors.subtext1
                text: modelData.name
                icon.name: modelData.icon
                onClicked: modelData.run()
            }
        }
        // Only there when the password might be typed in the wrong layout.
        FlatButton {
            visible: layouts.hasMultipleKeyboardLayouts
            focusPolicy: Qt.TabFocus
            height: Design.size.button
            radius: height / 2
            leftPadding: Design.inset
            rightPadding: Design.inset
            text: layouts.layoutNames.longName
            onClicked: layouts.keyboardLayout.switchToNextLayout()
            contentItem: Text {
                text: layouts.layoutNames.longName
                verticalAlignment: Text.AlignVCenter
                color: Design.colors.subtext1
                font: Design.captionFont
            }
            KeyboardLayoutSwitcher { id: layouts; acceptedButtons: Qt.NoButton }
        }
    }

    BatteryControlModel { id: power }
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 4 * Design.space.lg }
        visible: power.hasInternalBatteries
        height: Design.size.button
        spacing: Design.space.sm
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: `${power.percent}%`
            color: Design.colors.subtext1
            font: Design.captionFont
        }
        Battery {
            anchors.verticalCenter: parent.verticalCenter
            readings: ({charge: power.percent, charging: power.pluggedIn})
        }
    }
}
