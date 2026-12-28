import QtQuick
import Qt5Compat.GraphicalEffects
import org.kde.kwin as KWin

// A live miniature of one desktop. The pill below matches the workspace pills in the bar.
Column {
    id: card
    required property var desktop
    required property bool current
    required property rect area
    required property var filter
    signal chosen()
    readonly property int thumbnailHeight: 72
    spacing: Design.space.md

    Item {
        width: Math.round(card.thumbnailHeight * card.area.width / card.area.height)
        height: card.thumbnailHeight

        Rectangle {
            anchors { fill: parent; margins: -3 }
            radius: Design.radius.control + 3
            color: Design.accent
            visible: hover.hovered || drop.containsDrag
        }
        Item {
            id: miniature
            width: card.area.width
            height: card.area.height
            scale: parent.height / height
            transformOrigin: Item.TopLeft
            layer.enabled: true
            layer.smooth: true
            layer.textureSize: Qt.size(parent.width * 2, parent.height * 2)
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: miniature.width
                    height: miniature.height
                    radius: Design.radius.control / miniature.scale
                }
            }

            KWin.DesktopBackground {
                anchors.fill: parent
                activity: KWin.Workspace.currentActivity
                desktop: card.desktop
                outputName: KWin.SceneView.screen.name
            }
            Repeater {
                model: card.filter
                KWin.WindowThumbnail {
                    required property var window
                    wId: window.internalId
                    visible: !window.minimized
                    x: window.x - card.area.x
                    y: window.y - card.area.y
                    z: window.stackingOrder
                    width: window.width
                    height: window.height
                }
            }
        }

        HoverHandler { id: hover }
        TapHandler { onTapped: card.chosen() }
        DropArea {
            id: drop
            anchors.fill: parent
            keys: ["kwin-window"]
            onDropped: event => event.source.desktops = [card.desktop]
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: card.current ? 22 : 7
        height: 7
        radius: 3.5
        color: card.current ? Design.accent : Design.colors.overlay0
        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
}
