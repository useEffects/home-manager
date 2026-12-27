import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.bluezqt as Bluez
import org.kde.plasma.networkmanagement as Network
import org.kde.plasma.private.batterymonitor as Battery
import org.kde.plasma.private.brightnesscontrolplugin as Power
import org.kde.plasma.private.volume as Audio

ColumnLayout {
    id: center
    required property var paletteColors
    required property var readings
    required property bool light
    signal commandRequested(string command)
    readonly property var sink: Audio.Server.defaultSink
    readonly property bool bluetoothOn: !Bluez.Manager.bluetoothBlocked && (Bluez.Manager.usableAdapter?.powered ?? false)
    readonly property int batteryPercent: readings.charge ?? -1
    spacing: Design.gap

    Network.EnabledConnections { id: networkState }
    Network.Handler { id: network }
    Power.ScreenBrightnessControl { id: screens; isSilent: true }
    Power.KeyboardBrightnessControl { id: keyboard; isSilent: true }
    Battery.PowerProfilesControl { id: profiles; isSilent: true }

    component Tile: PanelAction {
        colors: center.paletteColors
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumHeight: implicitHeight
    }

    component IconAction: PanelAction {
        colors: center.paletteColors
        display: Controls.AbstractButton.IconOnly
    }

    component Rail: Controls.Slider {
        id: slider
        required property color accentColor
        Layout.fillWidth: true
        implicitHeight: 27
        background: Rectangle {
            x: slider.leftPadding
            y: (slider.height - height) / 2
            width: slider.availableWidth
            height: 4
            radius: height / 2
            color: center.paletteColors.surface2
            Rectangle {
                width: parent.width * slider.visualPosition
                height: parent.height
                radius: parent.radius
                color: slider.accentColor
            }
        }
        handle: Rectangle {
            implicitWidth: 16
            implicitHeight: 16
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: (slider.height - height) / 2
            radius: width / 2
            color: center.paletteColors.text
            border.width: slider.activeFocus ? 2 : 1
            border.color: slider.accentColor
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Design.gap
        ColumnLayout {
            spacing: 2
            Controls.Label {
                text: qsTr("Quick Settings")
                font: Design.headingFont
                color: center.paletteColors.text
            }
            Controls.Label {
                visible: center.batteryPercent >= 0
                text: center.readings.charging
                    ? qsTr("Charging · %1%").arg(center.batteryPercent)
                    : qsTr("Battery · %1%").arg(center.batteryPercent)
                color: center.paletteColors.subtext0
                font: Design.captionFont
            }
        }
        Item { Layout.fillWidth: true }
        Repeater {
            model: [
                {name: qsTr("System Settings"), icon: "preferences-system-symbolic", color: "blue", command: "settings"},
                {name: qsTr("Lock Screen"), icon: "object-locked-symbolic", color: "mauve", command: "lock"},
                {name: qsTr("Power Options"), icon: "preferences-system-power-symbolic", color: "red", command: "power"}
            ]
            delegate: IconAction {
                required property var modelData
                text: modelData.name
                icon.name: modelData.icon
                accentColor: center.paletteColors[modelData.color]
                onClicked: center.commandRequested(modelData.command)
            }
        }
    }

    // The control definitions contain state and behavior only; all tiles use PanelAction.
    readonly property var toggles: [
        {
            name: qsTr("Wi-Fi"), icon: "am-wireless-symbolic", color: "teal",
            enabled: networkState.wirelessHwEnabled, active: networkState.wirelessEnabled,
            toggle: enable => network.enableWireless(enable)
        },
        {
            name: qsTr("Bluetooth"), icon: "bluetooth-symbolic", color: "sapphire",
            enabled: Bluez.Manager.operational, active: center.bluetoothOn,
            toggle: enable => {
                Bluez.Manager.bluetoothBlocked = !enable;
                if (Bluez.Manager.usableAdapter)
                    Bluez.Manager.usableAdapter.powered = enable;
            }
        },
        {
            name: qsTr("Do Not Disturb"), icon: "notifications-disabled-symbolic", color: "mauve",
            active: NotificationFocus.silenced, offLabel: qsTr("For one hour"),
            toggle: () => NotificationFocus.toggle()
        },
        {
            name: qsTr("Airplane Mode"), icon: "airplane-mode-symbolic", color: "peach",
            active: Network.Configuration.airplaneModeEnabled,
            toggle: enable => network.enableAirplaneMode(enable)
        },
        {
            name: qsTr("Dark Style"), icon: "weather-clear-night-symbolic", color: "lavender",
            active: !center.light, onLabel: qsTr("Mocha"), offLabel: qsTr("Latte"),
            toggle: enable => center.commandRequested(enable ? "mocha" : "latte")
        },
        {
            name: qsTr("Power Saver"), icon: "battery-low-symbolic", color: "green",
            enabled: profiles.profiles.includes("power-saver") && profiles.profiles.includes("balanced"),
            active: profiles.activeProfile === "power-saver",
            toggle: enable => profiles.setProfile(enable ? "power-saver" : "balanced")
        }
    ]

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Design.gap
        rowSpacing: Design.gap

        Repeater {
            model: center.toggles.length
            delegate: Tile {
                required property int index
                readonly property var control: center.toggles[index]
                text: control.name
                detail: checked ? control.onLabel ?? qsTr("On") : control.offLabel ?? qsTr("Off")
                icon.name: control.icon
                accentColor: center.paletteColors[control.color]
                enabled: control.enabled ?? true
                checked: control.active
                onClicked: control.toggle(!checked)
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        IconAction {
            text: qsTr("Mute")
            icon.name: checked || !center.sink ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
            accentColor: center.paletteColors.mauve
            enabled: !!center.sink
            checked: center.sink?.muted ?? false
            onClicked: center.sink.muted = !checked
        }
        Rail {
            enabled: !!center.sink
            from: 0
            to: 65536
            value: center.sink?.volume ?? 0
            accentColor: center.paletteColors.mauve
            onMoved: center.sink.volume = Math.round(value)
            Accessible.name: qsTr("Volume")
        }
        Controls.Label {
            text: center.sink ? `${Math.round(center.sink.volume * 100 / 65536)}%` : "\u2014"
            font: Design.bodyFont
            color: center.paletteColors.subtext0
            Layout.minimumWidth: 35
            horizontalAlignment: Text.AlignRight
        }
    }

    Repeater {
        model: screens.displays
        delegate: RowLayout {
            required property string displayName
            required property string label
            required property int brightness
            required property int maxBrightness
            Layout.fillWidth: true
            PanelIcon {
                source: "display-brightness-symbolic"
                isMask: true
                color: center.paletteColors.yellow
                Layout.preferredWidth: Design.actionHeight
                Layout.preferredHeight: Design.actionIcon
            }
            Rail {
                from: 1
                to: maxBrightness
                value: brightness
                accentColor: center.paletteColors.yellow
                onMoved: screens.setBrightness(displayName, Math.round(value))
                Accessible.name: label || qsTr("Brightness")
            }
            Controls.Label {
                text: maxBrightness > 0 ? `${Math.round(brightness / maxBrightness * 100)}%` : "\u2014"
                font: Design.bodyFont
                color: center.paletteColors.subtext0
                Layout.minimumWidth: 35
                horizontalAlignment: Text.AlignRight
            }
        }
    }

    RowLayout {
        visible: keyboard.isBrightnessAvailable
        Layout.fillWidth: true
        PanelIcon {
            source: "keyboard-brightness-symbolic"
            isMask: true
            color: center.paletteColors.blue
            Layout.preferredWidth: Design.actionHeight
            Layout.preferredHeight: Design.actionIcon
        }
        Rail {
            to: keyboard.brightnessMax
            value: keyboard.brightness
            accentColor: center.paletteColors.blue
            onMoved: keyboard.brightness = Math.round(value)
            Accessible.name: qsTr("Keyboard backlight")
        }
        Controls.Label {
            text: keyboard.brightnessMax > 0 ? `${Math.round(keyboard.brightness * 100 / keyboard.brightnessMax)}%` : "\u2014"
            font: Design.bodyFont
            color: center.paletteColors.subtext0
            Layout.minimumWidth: 35
            horizontalAlignment: Text.AlignRight
        }
    }

    PanelAction {
        colors: center.paletteColors
        Layout.fillWidth: true
        text: qsTr("Night Light Settings")
        icon.name: "redshift-status-on"
        accentColor: center.paletteColors.peach
        onClicked: center.commandRequested("nightlight")
    }
}
