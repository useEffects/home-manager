import QtQuick
import QtQuick.Window

// KDE's tray owns discovery, order, clicks and menus for every app. It has no
// settings for icon size or its overflow arrow, so match both to the bar here.
Item {
    id: bridge
    required property Item anchor
    property Item tray
    readonly property var grid: tray?.visibleLayout ?? null
    property int retries: 0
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
        // KDE only offers fixed steps, which are wider than the rest of the bar.
        grid.cellWidth = Design.icon.glyph + Design.panel.gap;
        let waiting = false;
        for (const cell of grid.contentItem.children) {
            if (cell.item === undefined)
                continue;
            const extent = cell.model?.itemType === "Plasmoid" ? Design.icon.glyph : Design.icon.trayArtwork;
            const inset = Math.max(0, (grid.itemSize - extent) / 2);
            const icons = cell.item?.iconContainer?.children ?? [];
            waiting = waiting || icons.length === 0;
            for (const icon of icons) {
                icon.anchors.margins = inset;
                // Kirigami would brighten the icon while pointing at it.
                if (icon.active !== undefined)
                    icon.active = false;
            }
        }
        // Items load in their own time, so look again until each has its icon.
        if (waiting && retries++ < 30)
            refresh.restart();
    }

    onGridChanged: refresh.restart()
    Connections {
        target: bridge.grid?.contentItem ?? null
        function onChildrenChanged() {
            bridge.retries = 0;
            refresh.restart();
        }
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
