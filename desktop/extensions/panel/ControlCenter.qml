import QtQuick
import org.kde.bluezqt as Bluez
import org.kde.kcmutils as KCM
import org.kde.kitemmodels as Models
import org.kde.plasma.networkmanagement as Network
import org.kde.plasma.private.batterymonitor as Battery
import org.kde.plasma.private.bluetooth as Bluetooth
import org.kde.plasma.private.brightnesscontrolplugin as Power
import org.kde.plasma.private.volume as Audio

// Describes the machine's controls to QuickSettings. Adding one is one entry here.
QuickSettings {
    id: center
    required property var readings
    signal commandRequested(string command)
    readonly property bool wifiAvailable: adapters.wirelessDeviceAvailable && networkState.wirelessHwEnabled
    readonly property bool wifiOn: wifiAvailable && networkState.networkingEnabled && networkState.wirelessEnabled
    readonly property bool bluetoothAvailable: Bluez.Manager.operational && Bluez.Manager.adapters.length > 0
    readonly property bool bluetoothHardBlocked: Bluez.Manager.rfkill.state === Bluez.Rfkill.HardBlocked
    readonly property bool bluetoothOn: Bluez.Manager.bluetoothOperational
    readonly property var connectedBluetooth: Bluez.Manager.connectedDevices[0] ?? null
    readonly property bool hasBattery: Number.isFinite(readings.charge)
    property string wifiActivationPath: ""
    property string wifiError: ""

    Network.AvailableDevices { id: adapters }
    Network.EnabledConnections { id: networkState }
    Network.Handler {
        id: network
        onConnectionActivationFailed: (path, message) => {
            if (center.wifiActivationPath && path === center.wifiActivationPath) {
                center.wifiError = message || qsTr("Could not connect to Wi-Fi.");
                center.wifiActivationPath = "";
            }
        }
    }

    Models.KSortFilterProxyModel {
        id: networks
        sourceModel: Network.AppletProxyModel { sourceModel: Network.NetworkModel {} }
        filterRowCallback: (row, parent) => {
            const source = networks.sourceModel;
            return source.data(source.index(row, 0, parent), source.Models.KRoleNames.role("Type")) === Network.Enums.Wireless;
        }
    }
    Bluetooth.DevicesProxyModel {
        id: devices
        hideBlockedDevices: true
        sourceModel: Bluetooth.SharedDevicesStateProxyModel
    }
    onOpenPickerChanged: {
        if (opened && openPicker === "wifi" && wifiOn)
            network.requestScan();
    }
    onWifiOnChanged: {
        if (opened && openPicker === "wifi" && wifiOn)
            network.requestScan();
        else if (!wifiOn) {
            wifiError = "";
            wifiActivationPath = "";
        }
    }

    readonly property var wifiPicker: ({
        key: "wifi", title: qsTr("Wi-Fi Networks"),
        model: wifiOn ? networks : null,
        notice: !adapters.wirelessDeviceAvailable ? qsTr("No Wi-Fi adapter available.")
            : !networkState.wirelessHwEnabled ? qsTr("Wi-Fi is blocked by hardware.")
            : !networkState.networkingEnabled ? qsTr("Networking is off.")
            : !wifiOn ? qsTr("Turn on Wi-Fi to see networks.")
            : wifiError || (network.scanning ? qsTr("Scanning for networks\u2026") : ""),
        error: wifiOn && !!wifiError,
        empty: qsTr("No networks found."),
        entry: wifiEntry,
        action: wifiOn ? {
            name: qsTr("Scan Again"), icon: "view-refresh-symbolic", enabled: !network.scanning,
            run: () => network.requestScan()
        } : null
    })

    function wifiEntry(row) {
        const state = row.ConnectionState;
        const connected = state === Network.Enums.Activated;
        const connecting = state === Network.Enums.Activating;
        const disconnecting = state === Network.Enums.Deactivating;
        const saved = !!row.Uuid;
        const needsPassword = !saved && [Network.Enums.StaticWep, Network.Enums.WpaPsk,
            Network.Enums.Wpa2Psk, Network.Enums.SAE].includes(row.SecurityType);
        const actionable = !!row.DevicePath && row.DevicePath !== "/" && !connecting && !disconnecting
            && (connected || saved ? !!row.ConnectionPath : !!row.SpecificPath && row.SpecificPath !== "/");
        return {
            name: row.ItemUniqueName, icon: row.ConnectionIcon, current: connected,
            detail: connecting ? qsTr("Connecting\u2026") : disconnecting ? qsTr("Disconnecting\u2026")
                : connected ? qsTr("Connected") : saved ? qsTr("Saved")
                : needsPassword ? qsTr("Password required")
                : row.SecurityType !== Network.Enums.NoneSecurity ? qsTr("Secured network") : "",
            trailingIcon: needsPassword ? "go-next-symbolic" : "",
            action: connected ? qsTr("Disconnect") : needsPassword ? qsTr("Connect in Wi-Fi settings") : qsTr("Connect"),
            run: actionable ? () => {
                wifiError = "";
                wifiActivationPath = !connected && saved ? row.ConnectionPath : "";
                if (connected)
                    network.deactivateConnection(row.ConnectionPath, row.DevicePath);
                else if (saved)
                    network.activateConnection(row.ConnectionPath, row.DevicePath, row.SpecificPath);
                else if (needsPassword)
                    // The Wi-Fi KCM owns the native password prompt for new personal networks.
                    KCM.KCMLauncher.openSystemSettings("kcm_mobile_wifi");
                else
                    network.addAndActivateConnection(row.DevicePath, row.SpecificPath);
            } : null
        };
    }

    readonly property var bluetoothPicker: ({
        key: "bluetooth", title: qsTr("Bluetooth Devices"),
        model: bluetoothOn ? devices : null,
        notice: bluetoothHardBlocked ? qsTr("Bluetooth is blocked by hardware.")
            : !bluetoothAvailable ? qsTr("No Bluetooth adapter available.")
            : !bluetoothOn ? qsTr("Turn on Bluetooth to see devices.") : "",
        empty: qsTr("No paired Bluetooth devices."),
        entry: bluetoothEntry,
        action: bluetoothOn ? {
            name: qsTr("Pair New Device\u2026"), icon: "list-add-symbolic",
            run: () => Bluetooth.LaunchApp.launchWizard()
        } : null
    })

    function bluetoothEntry(row) {
        return {
            name: row.DeviceFullName, icon: row.Icon, current: row.Connected,
            detail: row.Connecting ? qsTr("Connecting\u2026") : row.Disconnecting ? qsTr("Disconnecting\u2026")
                : row.ConnectionFailed ? qsTr("Connection failed") : row.Connected ? qsTr("Connected")
                : !row.Device.adapter.powered ? qsTr("Adapter is off") : qsTr("Paired"),
            action: row.Connected ? qsTr("Disconnect") : qsTr("Connect"),
            run: !row.Connecting && !row.Disconnecting && row.Device.adapter.powered ? () => {
                const state = Bluetooth.SharedDevicesStateProxyModel;
                if (row.Connected)
                    state.registerDisconnectingCallForDeviceUbi(row.Device.disconnectFromDevice(), row.Ubi);
                else
                    state.registerConnectingCallForDeviceUbi(row.Device.connectToDevice(), row.Ubi);
            } : null
        };
    }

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
            available: wifiAvailable && networkState.networkingEnabled, active: wifiOn,
            detail: !wifiOn ? qsTr("Off") : readings.wifi?.name ?? qsTr("Not connected"),
            picker: wifiPicker,
            toggle: on => network.enableWireless(on)
        },
        {
            name: qsTr("Bluetooth"), icon: bluetoothOn ? "network-bluetooth-symbolic" : "network-bluetooth-inactive-symbolic", color: "sapphire",
            available: bluetoothAvailable && !bluetoothHardBlocked, active: bluetoothOn,
            detail: !bluetoothOn ? qsTr("Off") : connectedBluetooth?.name ?? qsTr("On"),
            picker: bluetoothPicker,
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
        picker: outputPicker, output: sink,
        set: value => {
            if (sink)
                Audio.GlobalService.setOutputVolume(sink.name, sink.index, Math.round(value));
        },
        tap: () => {
            if (sink)
                sink.muted = !sink.muted;
        }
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
