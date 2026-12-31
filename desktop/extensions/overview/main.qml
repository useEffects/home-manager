import QtQuick
import org.kde.kwin as KWin

// Replaces KDE's Overview and keeps its shortcut name, so existing key bindings and
// the panel's workspace switcher opens this one.
KWin.SceneEffect {
    id: overview
    property bool open: false
    // While fingers are on the touchpad, how much of a full swipe they have covered.
    property bool swiping: false
    property real swiped: 0
    // The windows' place between the desktop (0) and the overview (1).
    readonly property real target: open ? 1 - swiped : swiped

    function settle(opened) {
        swiping = false;
        open = opened;
        swiped = 0;
        // The scene checks whether it should close as soon as it is created.
        if (opened)
            visible = true;
    }
    function close() { settle(false); }
    function toggle() { settle(!open); }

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

    // Up opens and down closes. KWin only calls a swipe activated after 200 pixels and
    // cancels any shorter one, so those settle here: a tenth is enough, as in KDE's own.
    component Swipe: KWin.SwipeGestureHandler {
        readonly property bool opens: direction === KWin.SwipeGestureHandler.Direction.Up
        onProgressChanged: {
            if (overview.open === opens)
                return;
            overview.swiping = true;
            overview.swiped = progress;
            if (opens)
                overview.visible = true;
        }
        onActivated: overview.settle(opens)
        onCancelled: {
            if (overview.swiping)
                overview.settle(overview.swiped > 0.1 ? opens : !opens);
        }
    }
    Swipe { fingerCount: 3; direction: KWin.SwipeGestureHandler.Direction.Up }
    Swipe { fingerCount: 4; direction: KWin.SwipeGestureHandler.Direction.Up }
    Swipe { fingerCount: 3; direction: KWin.SwipeGestureHandler.Direction.Down }
    Swipe { fingerCount: 4; direction: KWin.SwipeGestureHandler.Direction.Down }
}
