import QtQuick
import QtQuick.Window

Item {
    id: bridge
    required property Item anchor
    property Item nativeTray
    readonly property var grid: nativeTray?.visibleLayout ?? null
    readonly property Item panelRoot: anchor.Window.window?.contentItem ?? null
    width: 0
    height: 0

    // The native tray owns discovery and menus. Keep its input targets intact and
    // only scale the icon containers of the visible status notifier delegates.
    function findTray(item) {
        if (item.visibleLayout && item.systemTrayState && item.oneRowOrColumn !== undefined)
            return item;
        for (const child of item.children) {
            const found = findTray(child);
            if (found)
                return found;
        }
        return null;
    }

    function resizeIcons() {
        if (!grid?.contentItem || !(grid.itemSize > 0))
            return;
        const factor = Math.min(1, Design.trayIcon / grid.itemSize);
        for (const cell of grid.contentItem.children) {
            if (cell.model?.itemType !== "StatusNotifier" || !cell.item?.iconContainer)
                continue;
            for (const child of cell.item.iconContainer.children) {
                if (child.source !== undefined)
                    child.scale = factor;
            }
        }
    }

    onGridChanged: refresh.restart()

    Connections {
        target: bridge.grid?.contentItem ?? null
        function onChildrenChanged() { refresh.restart(); }
    }

    Connections {
        target: bridge.grid
        function onItemSizeChanged() { refresh.restart(); }
    }

    Timer {
        interval: 350
        running: !!bridge.panelRoot && !bridge.nativeTray
        repeat: true
        onTriggered: bridge.nativeTray = bridge.findTray(bridge.panelRoot)
    }

    Timer {
        id: refresh
        interval: 100
        onTriggered: bridge.resizeIcons()
    }
}
