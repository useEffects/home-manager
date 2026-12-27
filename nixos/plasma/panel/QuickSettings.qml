import QtQuick
import QtQuick.Layouts

// Draws whatever ControlCenter describes; nothing here knows about a device.
ColumnLayout {
    id: view
    required property string heading
    property var battery: null
    property var actions: []
    property var toggles: []
    property var levels: []
    property var player: null
    spacing: Design.space.md

    RowLayout {
        Layout.leftMargin: Design.space.xs
        spacing: Design.space.sm

        Loader {
            active: !!view.battery
            visible: active
            sourceComponent: Battery { readings: view.battery }
        }
        Text {
            Layout.fillWidth: true
            text: view.heading
            color: Design.colors.text
            font: Design.titleFont
        }
        Repeater {
            model: view.actions
            delegate: RoundButton {
                required property var modelData
                text: modelData.name
                icon.name: modelData.icon
                accent: Design.colors[modelData.color]
                onClicked: modelData.run()
            }
        }
    }

    GridLayout {
        columns: 2
        columnSpacing: Design.space.sm
        rowSpacing: Design.space.sm
        uniformCellWidths: true

        Repeater {
            // Bind through the index so a state change updates a tile in place.
            model: view.toggles.length
            delegate: Tile {
                required property int index
                readonly property var control: view.toggles[index]
                Layout.fillWidth: true
                text: control.name
                detail: control.detail
                icon.name: control.icon
                accent: Design.colors[control.color]
                enabled: control.available ?? true
                checked: control.active
                onClicked: control.toggle(!checked)
            }
        }
    }

    ColumnLayout {
        visible: view.levels.length > 0
        spacing: Design.space.sm

        Repeater {
            model: view.levels.length
            delegate: Level {
                required property int index
                readonly property var control: view.levels[index]
                Layout.fillWidth: true
                label: control.name
                iconName: control.icon
                accent: Design.colors[control.color]
                muted: control.muted ?? false
                enabled: control.available ?? true
                from: control.from ?? 0
                to: control.to
                value: control.value
                onMoved: control.set(value)
                tap: control.tap ?? null
            }
        }
    }

    MediaRow {
        visible: !!view.player
        player: view.player ?? ({})
        Layout.fillWidth: true
    }
}
