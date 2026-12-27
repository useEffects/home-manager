import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Controls.Button {
    id: button
    required property var colors
    property color accentColor: colors.text
    property string detail: ""
    readonly property color ink: !checked ? colors.text
        : Kirigami.ColorUtils.brightnessForColor(accentColor) === Kirigami.ColorUtils.Dark
        ? "#ffffff" : "#11111b"
    readonly property bool iconOnly: display === Controls.AbstractButton.IconOnly
    font: Design.controlFont
    implicitWidth: iconOnly
        ? Design.actionHeight : implicitContentWidth + leftPadding + rightPadding
    implicitHeight: Math.max(detail ? Design.tileHeight : Design.actionHeight, implicitContentHeight + Design.gap)
    horizontalPadding: iconOnly ? 0 : Design.popupPadding
    verticalPadding: 0
    icon.width: Design.actionIcon
    icon.height: Design.actionIcon
    opacity: enabled ? 1 : 0.5
    Controls.ToolTip.visible: hovered && iconOnly
    Controls.ToolTip.text: text

    contentItem: RowLayout {
        spacing: Design.gap

        PanelIcon {
            visible: !!button.icon.name
            extent: button.icon.width
            Layout.alignment: Qt.AlignCenter
            source: button.icon.name
            isMask: true
            color: button.checked ? button.ink : button.accentColor
        }
        ColumnLayout {
            visible: !button.iconOnly
            Layout.fillWidth: true
            spacing: 1
            Text {
                Layout.fillWidth: true
                text: button.text
                color: button.ink
                font: button.font
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                visible: !!button.detail
                text: button.detail
                color: button.checked ? button.ink : button.colors.subtext0
                opacity: button.checked ? 0.82 : 1
                font: Design.captionFont
                elide: Text.ElideRight
            }
        }
    }
    background: Rectangle {
        radius: button.iconOnly ? width / 2 : Design.actionRadius
        color: button.checked
            ? (button.down ? Qt.darker(button.accentColor, 1.13) : button.accentColor)
            : button.down || button.hovered ? button.colors.surface1 : button.colors.surface0
        border.width: button.visualFocus ? 2 : 0
        border.color: button.checked ? button.ink : button.accentColor
    }
}
