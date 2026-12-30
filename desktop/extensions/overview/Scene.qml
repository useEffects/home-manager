import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin
import org.kde.kwin.private.effects

// One screen of the overview: desktops in a small strip, the current one's windows below.
FocusScope {
    id: scene
    readonly property var overview: KWin.SceneView.effect
    readonly property var output: KWin.SceneView.screen
    readonly property rect area: output.geometry
    readonly property var desktop: KWin.SceneView.currentDesktop
    readonly property int animationDuration: 200
    property bool ready: false
    property real progress: ready ? overview.target : 0
    readonly property bool finished: ready && progress === 0 && !overview.open && !overview.swiping
    focus: true

    Behavior on progress {
        NumberAnimation {
            // Under the fingers the windows only need smoothing, not an animation of their own.
            duration: scene.overview.swiping ? 50 : scene.animationDuration
            easing.type: Easing.OutCubic
        }
    }
    onFinishedChanged: {
        if (finished)
            overview.visible = false;
    }
    Component.onCompleted: {
        // The compositor has no colour scheme hint, so read the palette it draws with.
        Design.light = Qt.binding(() => Kirigami.Theme.backgroundColor.hslLightness > 0.5);
        ready = true;
    }

    // WindowHeap reports drags to other screens through these names.
    readonly property var effect: overview
    readonly property var targetScreen: output

    function choose(target) {
        if (target === desktop)
            overview.close();
        else
            KWin.SceneView.currentDesktop = target;
    }

    Keys.priority: Keys.AfterItem
    Keys.forwardTo: [heap]
    Keys.onPressed: event => {
        const desktops = KWin.Workspace.desktops;
        const step = {[Qt.Key_PageUp]: -1, [Qt.Key_PageDown]: 1}[event.key];
        if (step)
            KWin.SceneView.currentDesktop = desktops[Math.max(0, Math.min(desktops.length - 1, desktops.indexOf(desktop) + step))];
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Space)
            overview.close();
        else
            return;
        event.accepted = true;
    }

    KWin.WindowModel { id: windows }
    component Windows: KWin.WindowFilterModel {
        activity: KWin.Workspace.currentActivity
        screenName: scene.output.name
        windowModel: windows
        minimizedWindows: true
        windowType: KWin.WindowFilterModel.Normal | KWin.WindowFilterModel.Dialog
    }

    KWin.DesktopBackground {
        anchors.fill: parent
        activity: KWin.Workspace.currentActivity
        desktop: scene.desktop
        outputName: scene.output.name
    }
    Rectangle {
        anchors.fill: parent
        // Lighter than any window, so each one stands out without an edge or shadow.
        color: Design.colors.surface0
        opacity: scene.progress
        TapHandler { onTapped: scene.overview.close() }
    }

    // The bar stays put, so the overview feels like part of the desktop.
    Repeater {
        model: KWin.WindowFilterModel {
            activity: KWin.Workspace.currentActivity
            desktop: scene.desktop
            screenName: scene.output.name
            windowModel: windows
            windowType: KWin.WindowFilterModel.Dock
        }
        KWin.WindowThumbnail {
            required property var window
            wId: window.internalId
            x: window.x - scene.area.x
            y: window.y - scene.area.y
            width: window.width
            height: window.height
        }
    }

    Row {
        id: strip
        anchors.horizontalCenter: parent.horizontalCenter
        y: Design.panel.height + Design.space.lg + (scene.progress - 1) * Design.space.lg
        z: 2
        spacing: Design.space.lg
        opacity: scene.progress

        Repeater {
            model: KWin.Workspace.desktops
            DesktopCard {
                required property var modelData
                desktop: modelData
                current: modelData === scene.desktop
                area: scene.area
                filter: Windows { desktop: modelData }
                onChosen: scene.choose(modelData)
            }
        }
    }

    WindowHeap {
        id: heap
        anchors {
            fill: parent
            topMargin: Design.panel.height + strip.height + 3 * Design.space.lg
            leftMargin: 4 * Design.space.lg
            rightMargin: 4 * Design.space.lg
            bottomMargin: Design.dock.height + 2 * Design.space.lg
        }
        focus: true
        organized: true
        animationEnabled: true
        animationDuration: scene.animationDuration
        model: Windows { desktop: scene.desktop }
        delegate: WindowCard {
            windowHeap: heap
            contentItemParent: scene
            area: scene.area
            progress: scene.progress
        }
        onActivated: scene.overview.close()
    }

    Text {
        anchors.centerIn: heap
        visible: heap.count === 0
        opacity: scene.progress
        text: "No open windows"
        color: Design.colors.subtext0
        font: Design.bodyFont
    }
}
