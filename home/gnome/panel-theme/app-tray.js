import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';

export function groupAppTray() {
    const panel = Main.panel;
    let idle = 0;
    const sync = () => {
        idle = 0;
        const indicators = new Map(Object.entries(panel.statusArea)
            .filter(([role, actor]) => role.startsWith('appindicator-') && actor?.container)
            .map(([, actor]) => [actor.container, actor]));

        for (const {box, tray, updateVisibility} of groups) {
            const previousCount = tray.get_n_children();
            let index = 0;
            for (const child of box.get_children()) {
                if (child === tray) {
                    // Keep new items on the same side of the existing items as in the panel.
                    index += previousCount;
                    continue;
                }
                const actor = indicators.get(child);
                if (!actor)
                    continue;

                if (!tray.get_parent())
                    box.insert_child_below(tray, child);
                box.remove_child(child);
                tray.insert_child_at_index(child, index++);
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
        const tray = new St.BoxLayout({
            style_class: 'catppuccin-app-tray', reactive: true, track_hover: true,
            y_align: Clutter.ActorAlign.CENTER, visible: false,
        });
        const updateVisibility = () => {
            tray.visible = !Main.sessionMode.isLocked && tray.get_children().some(child => child.child?.visible);
        };
        tray.connect('child-removed', (_tray, child) => {
            child.child?.disconnectObject(tray);
            updateVisibility();
        });
        box.connectObject('child-added', schedule, tray);
        Main.sessionMode.connectObject('updated', updateVisibility, tray);
        return {box, tray, updateVisibility};
    });
    sync();

    return () => {
        if (idle)
            GLib.Source.remove(idle);
        for (const {box, tray} of groups) {
            box.disconnectObject(tray);
            let index = box.get_children().indexOf(tray);
            for (const child of tray.get_children()) {
                tray.remove_child(child);
                box.insert_child_at_index(child, index++);
            }
            tray.destroy();
        }
    };
}
