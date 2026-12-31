import QtQuick
import QtQuick.Effects
import QtQuick.Window
import org.kde.layershell as LayerShell

// Plasma loads this by module name and drives it through these properties.
QtObject {
    id: osd
    property int timeout: 1500
    property var osdValue
    property int osdMaxValue: 100
    property string osdAdditionalText: ""
    property string icon: ""
    property bool showingProgress: false
    property bool visible: false

    // Plasma resets the value as it hides, so fade out on the last one shown.
    property var shown
    onVisibleChanged: if (visible) shown = osdValue
    onOsdValueChanged: if (visible) shown = osdValue

    readonly property Window surface: Window {
        id: overlay
        readonly property int shadowInset: Design.space.sm
        visible: card.opacity > 0
        width: card.width + 2 * shadowInset
        height: card.height + 2 * shadowInset
        color: "transparent"
        flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput

        LayerShell.Window.scope: "on-screen-display"
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.anchors: LayerShell.Window.AnchorBottom
        LayerShell.Window.margins.bottom: 2 * Design.panel.height - shadowInset
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
        LayerShell.Window.wantsToBeOnActiveScreen: true

        Rectangle {
            id: card
            anchors.centerIn: parent
            width: item.implicitWidth + 2 * Design.popover.padding
            height: item.implicitHeight + 2 * Design.popover.padding
            radius: Design.popover.radius
            color: Design.colors.base
            border.width: Design.hairline
            border.color: Design.colors.surface0
            opacity: osd.visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }

            RectangularShadow {
                anchors.fill: parent
                z: -1
                radius: card.radius
                blur: overlay.shadowInset
                offset: Qt.vector2d(0, Design.hairline)
                color: Qt.alpha(card.border.color, Design.tone.track)
            }

            OsdItem {
                id: item
                anchors.centerIn: parent
                osdValue: osd.shown
                osdMaxValue: osd.osdMaxValue
                osdAdditionalText: osd.osdAdditionalText
                icon: osd.icon
                showingProgress: osd.showingProgress
                // Appear at the current level; only move once in view.
                animated: card.opacity === 1
            }
        }
    }
}
