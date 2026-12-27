import QtQuick
import QtQuick.Layouts

// Icon and text start at the left edge; the whole tile takes the accent when on.
FlatButton {
    id: tile
    property string detail: ""
    radius: Design.radius.tile
    leftPadding: Design.inset
    rightPadding: Design.space.md
    implicitHeight: Design.size.tile

    contentItem: RowLayout {
        spacing: Design.space.md + 2

        PanelIcon {
            source: tile.icon.name
            color: tile.lit ? tile.ink : tile.accent
        }
        Column {
            Layout.fillWidth: true
            Text {
                width: parent.width
                text: tile.text
                color: tile.ink
                font: Design.labelFont
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: !!text
                text: tile.detail
                color: tile.lit ? Qt.alpha(tile.ink, 0.74) : Design.colors.subtext0
                font: Design.captionFont
                elide: Text.ElideRight
            }
        }
    }
}
