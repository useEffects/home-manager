import GLib from 'gi://GLib';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';

export function groupAppTray() {
    const panel = Main.panel;
    let idle = 0;
    const sync = () => {
        idle = 0;
        const indicators = new Map(Object.entries(panel.statusArea)
            .filter(([role, actor]) => role.startsWith('appindicator-') && actor?.container)
            .map(([, actor]) => [actor.container, actor]));

        for (const {box, tray, icons, updateVisibility} of groups) {
            const {container} = tray;
            const previousCount = icons.get_n_children();
            let index = 0;
            for (const child of box.get_children()) {
                if (child === container) {
                    // Keep new items on the same side of the existing items as in the panel.
                    index += previousCount;
                    continue;
                }
                const actor = indicators.get(child);
                if (!actor)
                    continue;

                if (!container.get_parent())
                    box.insert_child_below(container, child);
                box.remove_child(child);
                icons.insert_child_at_index(child, index++);
                actor.connectObject('notify::visible', updateVisibility, tray);
            }
            updateVisibility();
        }
        return GLib.SOURCE_REMOVE;
    };
    const schedule = () => {
        if (!idle)
            idle = GLib.idle_add(GLib.PRIORITY_DEFAULT_IDLE, sync);
    };

    const groups = [panel._leftBox, panel._centerBox, panel._rightBox].map(box => {
        const tray = new PanelMenu.ButtonBox({
            style_class: 'panel-button catppuccin-app-tray', reactive: true, track_hover: true,
        });
        const icons = new St.BoxLayout({style_class: 'panel-status-indicators-box'});
        tray.add_child(icons);
        const updateVisibility = () => {
            let hasVisibleIcon = false;
            // A hidden button's native wrapper would still take up a gap in the box.
            for (const child of icons.get_children()) {
                child.visible = child.child?.visible ?? false;
                hasVisibleIcon ||= child.visible;
            }
            tray.container.visible = !Main.sessionMode.isLocked && hasVisibleIcon;
        };
        icons.connect('child-removed', (_icons, child) => {
            child.child?.disconnectObject(tray);
            updateVisibility();
        });
        box.connectObject('child-added', schedule, tray);
        Main.sessionMode.connectObject('updated', updateVisibility, tray);
        return {box, tray, icons, updateVisibility};
    });
    sync();

    return () => {
        if (idle)
            GLib.Source.remove(idle);
        for (const {box, tray, icons} of groups) {
            box.disconnectObject(tray);
            let index = box.get_children().indexOf(tray.container);
            for (const child of icons.get_children()) {
                icons.remove_child(child);
                child.show();
                box.insert_child_at_index(child, index++);
            }
            tray.destroy();
        }
    };
}
