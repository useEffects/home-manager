import QtQuick
import org.kde.bluezqt as Bluez
import org.kde.plasma.private.volume as Audio

Row {
    id: status
    required property var paletteColors
    required property var readings
    readonly property var sink: Audio.Server.defaultSink
    spacing: 12

    component Symbol: PanelIcon {
        isMask: true
    }
    Symbol {
        source: status.readings.network === "802-3-ethernet"
            ? "network-wired-symbolic"
            : status.readings.network
            ? "network-wireless-signal-excellent-symbolic"
            : "network-offline-symbolic"
        color: status.paletteColors.teal
    }
    Symbol {
        visible: Bluez.Manager.operational && !Bluez.Manager.bluetoothBlocked &&
            (Bluez.Manager.usableAdapter?.powered ?? false)
        source: "bluetooth-active-symbolic"
        color: status.paletteColors.sapphire
    }
    Symbol {
        source: !status.sink || status.sink.muted
            ? "audio-volume-muted-symbolic"
            : "audio-volume-high-symbolic"
        color: status.paletteColors.mauve
    }
    Symbol {
        visible: status.readings.charge !== null && status.readings.charge !== undefined
        readonly property int charge: status.readings.charge ?? 0
        readonly property int step: Math.min(status.readings.charging ? 90 : 100, Math.round(charge / 10) * 10)
        source: `battery-level-${step}${status.readings.charging ? "-charging" : ""}-symbolic`
        color: charge <= 20 ? status.paletteColors.red : charge <= 50 ? status.paletteColors.yellow : status.paletteColors.green
    }
}
