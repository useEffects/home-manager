import QtQuick
import QtQuick.Window

// KDE's tray owns discovery, order, clicks and menus for every app. It has no
// settings for icon size or its overflow arrow, so match both to the bar here.
Item {
    id: bridge
    required property Item anchor
    property Item tray
    readonly property var grid: tray?.visibleLayout ?? null
    readonly property Item panelRoot: anchor?.Window.window?.contentItem ?? null

    function find(item) {
        if (item.visibleLayout && item.systemTrayState)
            return item;
        for (const child of item.children) {
            const found = find(child);
            if (found)
                return found;
        }
        return null;
    }

    function match() {
        if (!grid?.contentItem || !(grid.itemSize > 0))
            return;
        for (const sibling of grid.parent.children) {
            if (sibling !== grid && sibling.arrowAnimationDuration !== undefined)
                sibling.visible = false;
        }
        const factor = Math.min(1, Design.icon.glyph / grid.itemSize);
        for (const cell of grid.contentItem.children) {
            for (const child of cell.item?.iconContainer?.children ?? []) {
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
        running: !!bridge.panelRoot && !bridge.tray
        repeat: true
        onTriggered: bridge.tray = bridge.find(bridge.panelRoot)
    }
    Timer {
        id: refresh
        interval: 100
        onTriggered: bridge.match()
    }
}
