import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.bluezqt as Bluez
import org.kde.kirigami as Kirigami
import org.kde.plasma.networkmanagement as Network
import org.kde.plasma.private.brightnesscontrolplugin as Power
import org.kde.plasma.private.volume as Audio

ColumnLayout {
    id: center
    required property var paletteColors
    readonly property var sink: Audio.Server.defaultSink
    spacing: 10

    Network.EnabledConnections { id: networkState }
    Network.Handler { id: network }
    Power.ScreenBrightnessControl { id: screens; isSilent: true }

    component Toggle: Controls.Button {
        id: button
        required property color accentColor
        readonly property color ink: !checked ? center.paletteColors.text
            : Kirigami.ColorUtils.brightnessForColor(accentColor) === Kirigami.ColorUtils.Dark
            ? "#ffffff" : "#11111b"
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumHeight: 41
        icon.width: 14
        icon.height: 14
        checkable: true
        contentItem: Item {
            implicitWidth: label.implicitWidth
            implicitHeight: label.implicitHeight

            Row {
                id: label
                anchors.centerIn: parent
                spacing: 6

                Kirigami.Icon {
                    width: button.icon.width
                    height: button.icon.height
                    anchors.verticalCenter: parent.verticalCenter
                    source: button.icon.name
                    isMask: true
                    color: button.ink
                }
                Text {
                    visible: button.display !== Controls.AbstractButton.IconOnly
                    anchors.verticalCenter: parent.verticalCenter
                    text: button.text
                    font: button.font
                    color: button.ink
                }
            }
        }
        background: Rectangle {
            radius: height / 2
            color: button.checked ? button.accentColor
                : button.hovered ? center.paletteColors.surface1 : center.paletteColors.surface0
            opacity: button.enabled ? 1 : 0.65
            border.width: button.visualFocus ? 2 : 0
            border.color: button.accentColor
        }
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

    Controls.Label {
        text: qsTr("Quick Settings")
        font.bold: true
    }

    RowLayout {
        Toggle {
            text: qsTr("Wi-Fi")
            icon.name: "network-wireless-symbolic"
            accentColor: center.paletteColors.teal
            enabled: networkState.wirelessHwEnabled
            checked: networkState.wirelessEnabled
            onClicked: network.enableWireless(checked)
        }
        Toggle {
            text: qsTr("Bluetooth")
            icon.name: "bluetooth-symbolic"
            accentColor: center.paletteColors.sapphire
            enabled: Bluez.Manager.operational
            checked: !Bluez.Manager.bluetoothBlocked && (Bluez.Manager.usableAdapter?.powered ?? false)
            onClicked: {
                Bluez.Manager.bluetoothBlocked = !checked;
                if (Bluez.Manager.usableAdapter)
                    Bluez.Manager.usableAdapter.powered = checked;
            }
        }
    }

    RowLayout {
        Toggle {
            text: qsTr("Mute")
            icon.name: "audio-volume-muted-symbolic"
            display: Controls.AbstractButton.IconOnly
            Layout.fillWidth: false
            Layout.preferredWidth: 42
            Controls.ToolTip.visible: hovered
            Controls.ToolTip.text: text
            accentColor: center.paletteColors.mauve
            enabled: !!center.sink
            checked: center.sink?.muted ?? false
            onClicked: center.sink.muted = checked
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
    }

    Repeater {
        model: screens.displays
        delegate: RowLayout {
            required property string displayName
            required property string label
            required property int brightness
            required property int maxBrightness
            Controls.Label {
                text: label || qsTr("Brightness")
                elide: Text.ElideRight
                Layout.maximumWidth: 120
            }
            Rail {
                from: 1
                to: maxBrightness
                value: brightness
                accentColor: center.paletteColors.yellow
                onMoved: screens.setBrightness(displayName, Math.round(value))
                Accessible.name: qsTr("Brightness")
            }
        }
    }

    Item { Layout.fillHeight: true }
}
