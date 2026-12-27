import QtQuick
import org.kde.kwin as KWin

// Replaces KDE's Overview and keeps its shortcut name, so existing key bindings and
// the workspace pills open this one.
KWin.SceneEffect {
    id: overview
    property bool open: false
    // How far an unfinished swipe has come, so the windows follow the fingers.
    property real drag: 0

    function show() {
        drag = 0;
        visible = true;
        open = true;
    }
    function close() {
        drag = 0;
        open = false;
    }
    function toggle() { open ? close() : show(); }

    delegate: Scene {}

    KWin.ShortcutHandler {
        name: "Overview"
        text: "Toggle Overview"
        sequence: "Meta+W"
        onActivated: overview.toggle()
    }
    KWin.ScreenEdgeHandler {
        edge: KWin.ScreenEdgeHandler.TopLeftEdge
        onActivated: overview.toggle()
    }

    component SwipeUp: KWin.SwipeGestureHandler {
        direction: KWin.SwipeGestureHandler.Direction.Up
        onProgressChanged: {
            if (overview.open)
                return;
            overview.drag = progress;
            if (progress > 0)
                overview.visible = true;
        }
        onActivated: overview.show()
        onCancelled: overview.drag = 0
    }
    component SwipeDown: KWin.SwipeGestureHandler {
        direction: KWin.SwipeGestureHandler.Direction.Down
        onActivated: overview.close()
    }
    SwipeUp { fingerCount: 3 }
    SwipeUp { fingerCount: 4 }
    SwipeDown { fingerCount: 3 }
    SwipeDown { fingerCount: 4 }
}
