import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin
import org.kde.kwin.private.effects

// One window: click to open, drag onto a desktop to move it, or close it here.
ExpoCell {
    id: card
    required property var window
    required property int index
    required property var windowHeap
    required property Item contentItemParent
    required property rect area
    required property real progress
    property bool animationEnabled: false
    readonly property bool activeHidden: window.skipSwitcher
    readonly property bool marked: hover.hovered || windowHeap.selectedIndex === index

    function activateWindow() {
        KWin.Workspace.activeWindow = window;
        windowHeap.activated();
    }

    // WindowHeap restores a drag after a window changes desktop; ours settles by itself.
    function restoreDND(origin) {}

    layout: windowHeap.layout
    shouldLayout: !activeHidden
    partialActivationFactor: progress
    naturalX: window.x - area.x
    naturalY: window.y - area.y
    naturalWidth: window.width
    naturalHeight: window.height
    persistentKey: window.internalId
    bottomMargin: caption.height + Design.space.lg

    component Glide: Behavior {
        enabled: card.animationEnabled && card.progress === 1
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Glide on x {}
    Glide on y {}
    Glide on width {}
    Glide on height {}

    contentItem: Item {
        parent: card.contentItemParent
        visible: !card.activeHidden && opacity > 0
        opacity: card.window.minimized ? card.progress : 1
        z: grip.active ? 1000 : 3 + card.window.stackingOrder / 1000

        Item {
            id: body
            width: parent.width
            height: parent.height
            scale: grip.active ? 0.5 : 1
            Drag.active: grip.active
            Drag.source: card.window
            Drag.keys: ["kwin-window"]
            Drag.hotSpot: Qt.point(grip.centroid.pressPosition.x, grip.centroid.pressPosition.y)
            transformOrigin: Item.Center

            Rectangle {
                anchors { fill: parent; margins: -Design.hairline }
                color: "transparent"
                border.width: Design.hairline
                border.color: card.marked ? Design.accent : Design.colors.surface2
                visible: card.progress === 1
            }
            KWin.WindowThumbnail {
                anchors.fill: parent
                wId: card.window.internalId
            }
            TapHandler { onTapped: card.activateWindow() }
            DragHandler {
                id: grip
                target: body
                onActiveChanged: {
                    if (active)
                        return;
                    body.Drag.drop();
                    body.x = 0;
                    body.y = 0;
                }
            }
        }

        RoundButton {
            anchors { top: body.top; right: body.right; margins: Design.space.sm }
            visible: card.progress === 1 && card.window.closeable && !grip.active
            focusPolicy: Qt.TabFocus
            text: qsTr("Close window")
            icon.name: "window-close-symbolic"
            fill: Design.colors.crust
            accent: Design.colors.red
            onClicked: card.window.closeWindow()
        }

        Row {
            id: caption
            anchors { top: body.bottom; topMargin: Design.space.md; horizontalCenter: parent.horizontalCenter }
            spacing: Design.space.sm
            opacity: grip.active ? 0 : card.progress

            TapHandler {
                enabled: caption.opacity > 0
                onTapped: card.activateWindow()
            }
            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: Design.icon.trayArtwork
                height: width
                source: card.window.icon
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Math.max(80, card.width - 40))
                text: card.window.caption
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: card.marked ? Design.colors.text : Design.colors.subtext0
                font: Design.bodyFont
            }
        }

        HoverHandler { id: hover }
        TapHandler {
            enabled: card.window.closeable
            acceptedButtons: Qt.MiddleButton
            onTapped: card.window.closeWindow()
        }
    }
}
