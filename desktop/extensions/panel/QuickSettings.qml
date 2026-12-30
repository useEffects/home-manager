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
    property bool opened: visible
    property string openPicker: ""
    property Item pickerTrigger: null
    spacing: Design.space.md

    function closePicker(restoreFocus) {
        if (restoreFocus)
            pickerTrigger?.forceActiveFocus(Qt.TabFocusReason);
        openPicker = "";
        pickerTrigger = null;
    }

    onOpenedChanged: {
        if (!opened)
            closePicker(false);
    }
    Keys.onEscapePressed: event => {
        event.accepted = !!openPicker;
        if (event.accepted)
            closePicker(true);
    }

    component PickerButton: RoundButton {
        id: chevron
        required property var chooser
        readonly property bool expanded: !!chooser && view.openPicker === chooser.key
        visible: !!chooser
        text: chooser?.title ?? ""
        icon.name: expanded ? "go-up-symbolic" : "go-down-symbolic"
        radius: Design.radius.tile
        leftRadius: Design.radius.bar
        focusPolicy: Qt.StrongFocus
        Accessible.description: expanded ? qsTr("Hide choices") : qsTr("Show choices")
        Keys.onReturnPressed: clicked()
        onClicked: {
            if (expanded) {
                view.closePicker(false);
            } else {
                view.pickerTrigger = chevron;
                view.openPicker = chooser.key;
            }
        }
    }

    component PickerLoader: Loader {
        id: loader
        required property var chooser
        required property color accent
        readonly property string key: chooser?.key ?? ""
        active: !!key && view.openPicker === key
        visible: active
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 0

        function focusRows() {
            if (active && view.pickerTrigger?.visualFocus)
                item?.focusFirst();
        }
        onLoaded: Qt.callLater(focusRows)
        onKeyChanged: Qt.callLater(focusRows)
        sourceComponent: DevicePicker {
            chooser: loader.chooser
            accent: loader.accent
        }
    }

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
            delegate: RowLayout {
                id: cell
                required property int index
                readonly property var control: view.toggles[index]
                Layout.row: 2 * Math.floor(index / 2)
                Layout.column: index % 2
                Layout.fillWidth: true
                spacing: Design.radius.bar

                Tile {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: cell.control.name
                    detail: cell.control.detail
                    icon.name: cell.control.icon
                    accent: Design.colors[cell.control.color]
                    split: !!cell.control.picker
                    enabled: cell.control.available ?? true
                    checked: cell.control.active
                    focusPolicy: Qt.StrongFocus
                    Accessible.checkable: true
                    Accessible.checked: checked
                    Keys.onReturnPressed: clicked()
                    onClicked: cell.control.toggle(!checked)
                }
                PickerButton {
                    chooser: cell.control.picker ?? null
                    Layout.fillHeight: true
                    accent: Design.colors[cell.control.color]
                    checked: expanded || cell.control.active
                }
            }
        }

        PickerLoader {
            readonly property int controlIndex: view.toggles.findIndex(control => control.picker?.key === view.openPicker)
            readonly property var control: view.toggles[controlIndex]
            Layout.row: controlIndex < 0 ? 1 : 2 * Math.floor(controlIndex / 2) + 1
            Layout.column: 0
            Layout.columnSpan: 2
            chooser: control?.picker ?? null
            accent: control ? Design.colors[control.color] : Design.accent
        }
    }

    ColumnLayout {
        visible: view.levels.length > 0
        spacing: Design.space.sm

        Repeater {
            model: view.levels.length
            delegate: ColumnLayout {
                id: levelRow
                required property int index
                readonly property var control: view.levels[index]
                Layout.fillWidth: true
                spacing: Design.space.xs

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Design.radius.bar

                    Level {
                        id: slider
                        readonly property QtObject output: levelRow.control.output ?? null
                        property bool outputChangedDuringPress: false
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        label: levelRow.control.name
                        iconName: levelRow.control.icon
                        accent: Design.colors[levelRow.control.color]
                        muted: levelRow.control.muted ?? false
                        split: !!levelRow.control.picker
                        enabled: levelRow.control.available ?? true
                        from: levelRow.control.from ?? 0
                        to: levelRow.control.to
                        // Don't snap a grabbed volume slider to a previous server reply.
                        Binding on value {
                            when: !slider.pressed || (!slider.output && !slider.outputChangedDuringPress)
                            value: levelRow.control.value
                            restoreMode: Binding.RestoreNone
                        }
                        onOutputChanged: if (pressed) outputChangedDuringPress = true
                        onPressedChanged: if (pressed) outputChangedDuringPress = false
                        onMoved: {
                            if (!pressed || !outputChangedDuringPress)
                                levelRow.control.set(value);
                        }
                        tap: levelRow.control.tap ?? null
                    }
                    PickerButton {
                        chooser: levelRow.control.picker ?? null
                        Layout.fillHeight: true
                        accent: Design.colors[levelRow.control.color]
                        checked: expanded
                    }
                }
                PickerLoader {
                    chooser: levelRow.control.picker ?? null
                    accent: Design.colors[levelRow.control.color]
                }
            }
        }
    }

    MediaRow {
        visible: !!view.player
        player: view.player ?? ({})
        Layout.fillWidth: true
    }
}
