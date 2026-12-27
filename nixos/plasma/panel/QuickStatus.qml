import QtQuick
import org.kde.bluezqt as Bluez
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.volume as Audio

Row {
    id: status
    required property var paletteColors
    required property var readings
    readonly property var sink: Audio.Server.defaultSink
    spacing: 12

    component Symbol: Kirigami.Icon {
        width: 14
        height: 14
        isMask: true
    }
    Symbol {
        source: status.readings.network === "802-3-ethernet"
            ? Qt.resolvedUrl("status-icons/devices/network-wired-symbolic.svg")
            : status.readings.network
            ? Qt.resolvedUrl("status-icons/status/network-wireless-signal-excellent-symbolic.svg")
            : Qt.resolvedUrl("status-icons/status/network-offline-symbolic.svg")
        color: status.paletteColors.teal
    }
    Symbol {
        visible: Bluez.Manager.operational && !Bluez.Manager.bluetoothBlocked &&
            (Bluez.Manager.usableAdapter?.powered ?? false)
        source: Qt.resolvedUrl("status-icons/status/bluetooth-active-symbolic.svg")
        color: status.paletteColors.sapphire
    }
    Symbol {
        source: !status.sink || status.sink.muted
            ? Qt.resolvedUrl("status-icons/status/audio-volume-muted-symbolic.svg")
            : Qt.resolvedUrl("status-icons/status/audio-volume-high-symbolic.svg")
        color: status.paletteColors.mauve
    }
    Symbol {
        visible: status.readings.charge !== null && status.readings.charge !== undefined
        readonly property int charge: status.readings.charge ?? 0
        readonly property int step: Math.min(status.readings.charging ? 90 : 100, Math.round(charge / 10) * 10)
        source: Qt.resolvedUrl(`status-icons/status/battery-level-${step}${status.readings.charging ? "-charging" : ""}-symbolic.svg`)
        color: charge <= 20 ? status.paletteColors.red : charge <= 50 ? status.paletteColors.yellow : status.paletteColors.green
    }
}
