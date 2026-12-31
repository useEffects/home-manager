import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

ColumnLayout {
    id: picker
    required property var chooser
    required property color accent
    readonly property string key: chooser?.key ?? ""
    spacing: Design.space.xs

    onKeyChanged: list.contentY = 0

    function focusFirst() {
        for (let i = 0; i < entries.count; ++i) {
            const row = entries.itemAt(i);
            if (row.enabled) {
                row.forceActiveFocus(Qt.TabFocusReason);
                return;
            }
        }
        if (extra.visible && extra.enabled)
            extra.forceActiveFocus(Qt.TabFocusReason);
    }

    Text {
        Layout.fillWidth: true
        Layout.leftMargin: Design.space.xs
        text: picker.chooser?.title ?? ""
        color: Design.colors.text
        font: Design.labelFont
        Accessible.role: Accessible.Heading
    }

    Text {
        Layout.fillWidth: true
        Layout.leftMargin: Design.space.xs
        visible: !!text
        text: picker.chooser?.notice || (entries.count === 0 ? picker.chooser?.empty ?? "" : "")
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        color: picker.chooser?.error ? Design.colors.red : Design.colors.subtext0
        font: Design.bodyFont
    }

    Flickable {
        id: list
        readonly property real maxHeight: 4 * Design.size.tile + 3 * Design.space.xs
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, maxHeight)
        visible: entries.count > 0
        contentHeight: rows.height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        clip: true

        Column {
            id: rows
            width: list.width - (list.interactive ? 2 * Design.space.xs : 0)
            spacing: Design.space.xs

            Repeater {
                id: entries
                model: picker.chooser?.model ?? null
                delegate: Tile {
                    required property var model
                    readonly property var entry: picker.chooser.entry(model)
                    width: rows.width
                    text: entry.name
                    detail: entry.detail ?? ""
                    icon.name: entry.icon
                    trailingIcon: checked ? "emblem-ok-symbolic" : entry.trailingIcon ?? ""
                    accent: enabled ? picker.accent : Design.colors.overlay0
                    checked: entry.current ?? false
                    enabled: !!entry.run
                    opacity: 1
                    focusPolicy: Qt.StrongFocus
                    Accessible.description: [detail, entry.action].filter(Boolean).join(". ")
                    Keys.onReturnPressed: clicked()
                    onClicked: entry.run()
                    onActiveFocusChanged: {
                        if (activeFocus && list.interactive)
                            list.contentY = Math.max(y + height - list.height, Math.min(y, list.contentY));
                    }
                }
            }
        }

        Controls.ScrollBar.vertical: Controls.ScrollBar {
            visible: list.interactive
            policy: Controls.ScrollBar.AlwaysOn
            width: Design.space.xs
            padding: 0
            contentItem: Rectangle {
                radius: width / 2
                color: Design.colors.overlay0
            }
        }
    }

    Tile {
        id: extra
        readonly property var footer: picker.chooser?.action
        Layout.fillWidth: true
        implicitHeight: Design.size.level
        visible: !!footer
        enabled: visible && (footer?.enabled ?? true)
        text: footer?.name ?? ""
        icon.name: footer?.icon ?? ""
        accent: enabled ? picker.accent : Design.colors.overlay0
        opacity: 1
        focusPolicy: Qt.StrongFocus
        Keys.onReturnPressed: clicked()
        onClicked: footer.run()
    }
}
