import QtQuick
import org.kde.bluezqt as Bluez
import org.kde.plasma.private.volume as Audio

Row {
    id: status
    required property var readings
    spacing: Design.panel.gap

    component Symbol: PanelIcon {
        extent: Design.icon.status
        anchors.verticalCenter: parent?.verticalCenter
    }
    Symbol {
        source: StatusIcons.network(status.readings)
        color: Design.colors.teal
    }
    Symbol {
        visible: Bluez.Manager.operational && !Bluez.Manager.bluetoothBlocked && (Bluez.Manager.usableAdapter?.powered ?? false)
        source: "bluetooth-active-symbolic"
        color: Design.colors.sapphire
    }
    Symbol {
        source: StatusIcons.volume(Audio.Server.defaultSink)
        color: Design.colors.mauve
    }
    Battery {
        anchors.verticalCenter: parent.verticalCenter
        visible: Number.isFinite(status.readings.charge)
        readings: status.readings
    }
}
