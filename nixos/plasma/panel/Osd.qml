import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell

// Plasma loads this by module name and drives it through these properties.
Window {
    property alias timeout: osd.timeout
    property alias osdValue: osd.osdValue
    property alias osdMaxValue: osd.osdMaxValue
    property alias osdAdditionalText: osd.osdAdditionalText
    property alias icon: osd.icon
    property alias showingProgress: osd.showingProgress

    width: osd.implicitWidth + 2 * Design.popover.padding
    height: osd.implicitHeight + 2 * Design.popover.padding
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput

    LayerShell.Window.scope: "on-screen-display"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom
    LayerShell.Window.margins.bottom: 2 * Design.panel.height
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.wantsToBeOnActiveScreen: true

    Rectangle {
        anchors.fill: parent
        radius: Design.popover.radius
        color: Design.colors.base

        OsdItem {
            id: osd
            anchors.centerIn: parent
        }
    }
}
