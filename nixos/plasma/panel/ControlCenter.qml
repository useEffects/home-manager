import QtQuick
import org.kde.bluezqt as Bluez
import org.kde.plasma.networkmanagement as Network
import org.kde.plasma.private.batterymonitor as Battery
import org.kde.plasma.private.brightnesscontrolplugin as Power
import org.kde.plasma.private.volume as Audio

// Describes the machine's controls to QuickSettings. Adding one is one entry here.
QuickSettings {
    id: center
    required property var readings
    signal commandRequested(string command)
    readonly property bool bluetoothOn: !Bluez.Manager.bluetoothBlocked && (Bluez.Manager.usableAdapter?.powered ?? false)
    readonly property var headset: Bluez.Manager.devices.find(device => device.connected) ?? null
    readonly property bool hasBattery: Number.isFinite(readings.charge)

    Network.EnabledConnections { id: networkState }
    Network.Handler { id: network }
    Power.ScreenBrightnessControl { id: screens; isSilent: true }
    Power.KeyboardBrightnessControl { id: keyboard; isSilent: true }
    Battery.PowerProfilesControl { id: profiles; isSilent: true }
    NowPlaying { id: media }

    heading: hasBattery ? `${readings.charge}%` : qsTr("Quick Settings")
    battery: hasBattery ? readings : null

    actions: [
        {name: qsTr("Screenshot"), icon: "applets-screenshooter-symbolic", color: "sapphire", run: () => commandRequested("screenshot")},
        {name: qsTr("System Settings"), icon: "emblem-system-symbolic", color: "blue", run: () => commandRequested("settings")},
        {name: qsTr("Lock Screen"), icon: "system-lock-screen-symbolic", color: "mauve", run: () => commandRequested("lock")},
        {name: qsTr("Power Options"), icon: "system-shutdown-symbolic", color: "red", run: () => commandRequested("power")}
    ]

    toggles: [
        {
            name: qsTr("Wi-Fi"), icon: StatusIcons.wifi(readings.wifi), color: "teal",
            available: networkState.wirelessHwEnabled, active: networkState.wirelessEnabled,
            detail: !networkState.wirelessEnabled ? qsTr("Off") : readings.wifi?.name ?? qsTr("Not connected"),
            toggle: on => network.enableWireless(on)
        },
        {
            name: qsTr("Bluetooth"), icon: bluetoothOn ? "bluetooth-active-symbolic" : "bluetooth-disabled-symbolic", color: "sapphire",
            available: Bluez.Manager.operational, active: bluetoothOn,
            detail: !bluetoothOn ? qsTr("Off") : headset?.name ?? qsTr("On"),
            toggle: on => {
                Bluez.Manager.bluetoothBlocked = !on;
                if (Bluez.Manager.usableAdapter)
                    Bluez.Manager.usableAdapter.powered = on;
            }
        },
        {
            name: qsTr("Do Not Disturb"), icon: "notifications-disabled-symbolic", color: "maroon",
            active: NotificationFocus.silenced, detail: NotificationFocus.silenced ? qsTr("For one hour") : qsTr("Off"),
            toggle: () => NotificationFocus.toggle()
        },
        {
            name: qsTr("Dark Style"), icon: "weather-clear-night-symbolic", color: "mauve",
            active: !Design.light, detail: Design.light ? qsTr("Latte") : qsTr("Mocha"),
            toggle: on => commandRequested(on ? "mocha" : "latte")
        },
        {
            name: qsTr("Power Saver"), icon: "power-profile-power-saver-symbolic", color: "green",
            available: profiles.profiles.includes("power-saver") && profiles.profiles.includes("balanced"),
            active: profiles.activeProfile === "power-saver",
            detail: ({"power-saver": qsTr("On"), balanced: qsTr("Balanced"), performance: qsTr("Performance")})[profiles.activeProfile] ?? qsTr("Off"),
            toggle: on => profiles.setProfile(on ? "power-saver" : "balanced")
        },
        {
            name: qsTr("Airplane"), icon: "airplane-mode-symbolic", color: "yellow",
            active: Network.Configuration.airplaneModeEnabled, detail: Network.Configuration.airplaneModeEnabled ? qsTr("On") : qsTr("Off"),
            toggle: on => network.enableAirplaneMode(on)
        }
    ]

    readonly property var sink: Audio.Server.defaultSink?.name === "auto_null" ? null : Audio.Server.defaultSink
    Audio.PulseObjectFilterModel {
        id: outputs
        sourceModel: Audio.SinkModel {}
        filterOutInactiveDevices: true
    }

    readonly property var outputPicker: ({
        key: "output", title: qsTr("Sound Output"), model: outputs,
        empty: qsTr("No audio outputs available."),
        entry: row => ({
            name: row.Description, icon: "audio-speakers-symbolic", current: row.PulseObject.default,
            detail: row.PulseObject.default ? qsTr("Default") : "",
            action: qsTr("Set as default output"),
            run: () => {
                if (!row.PulseObject.default)
                    row.PulseObject.default = true;
            }
        })
    })

    readonly property var sound: ({
        name: qsTr("Volume"), color: "mauve", available: !!sink, muted: sink?.muted ?? true,
        icon: StatusIcons.volume(sink), to: Audio.PulseAudio.NormalVolume, value: sink?.volume ?? 0,
        picker: outputPicker,
        set: value => {
            sink.muted = false;
            sink.volume = Math.round(value);
        },
        tap: () => sink.muted = !sink.muted
    })
    // One bar per display that reports a backlight, then the keyboard's.
    levels: [sound, ...displays.entries, ...(keyboard.isBrightnessAvailable ? [{
        name: qsTr("Keyboard backlight"), icon: "keyboard-brightness-symbolic", color: "peach",
        to: keyboard.brightnessMax, value: keyboard.brightness, set: value => keyboard.brightness = Math.round(value)
    }] : [])]

    Instantiator {
        id: displays
        property var entries: []
        function refresh() {
            entries = Array.from({length: count}, (_, index) => objectAt(index)?.entry).filter(Boolean);
        }
        model: screens.displays
        delegate: QtObject {
            required property string displayName
            required property string label
            required property int brightness
            required property int maxBrightness
            readonly property var entry: ({
                name: label || qsTr("Brightness"), icon: "display-brightness-symbolic", color: "yellow",
                from: 1, to: maxBrightness, value: brightness,
                set: value => screens.setBrightness(displayName, Math.round(value))
            })
            onEntryChanged: Qt.callLater(displays.refresh)
        }
        onObjectAdded: Qt.callLater(refresh)
        onObjectRemoved: Qt.callLater(refresh)
    }

    player: media.player
}
