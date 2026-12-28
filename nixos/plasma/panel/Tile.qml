import QtQuick
import QtQuick.Layouts

// Icon and text start at the left edge; the whole tile takes the accent when on.
FlatButton {
    id: tile
    property string detail: ""
    property string trailingIcon: ""
    property bool split: false
    radius: Design.radius.tile
    rightRadius: split ? Design.radius.bar : radius
    leftPadding: Design.inset
    rightPadding: split ? Design.space.xs : Design.space.md
    implicitHeight: Design.size.tile
    Accessible.description: detail

    contentItem: RowLayout {
        spacing: tile.split ? Design.space.sm : Design.space.md + 2

        PanelIcon {
            source: tile.icon.name
            color: tile.lit ? tile.ink : tile.accent
        }
        Column {
            Layout.fillWidth: true
            Text {
                width: parent.width
                text: tile.text
                textFormat: Text.PlainText
                color: tile.ink
                font: Design.labelFont
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: !!text
                text: tile.detail
                textFormat: Text.PlainText
                color: tile.lit ? Qt.alpha(tile.ink, 0.74) : Design.colors.subtext0
                font: Design.captionFont
                elide: Text.ElideRight
            }
        }
        PanelIcon {
            visible: !!tile.trailingIcon
            source: tile.trailingIcon
            color: tile.ink
        }
    }
}
