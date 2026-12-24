import St from 'gi://St';

import {InjectionManager} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {UnlockDialog} from 'resource:///org/gnome/shell/ui/unlockDialog.js';

export function addLockWallpaper() {
    const injections = new InjectionManager();
    injections.overrideMethod(UnlockDialog.prototype, '_createBackground', original =>
        function (monitorIndex) {
            original.call(this, monitorIndex);

            const {x, y, width, height} = Main.layoutManager.monitors[monitorIndex];
            const wallpaper = new St.Widget({
                style_class: 'catppuccin-lock-wallpaper',
                x, y, width, height,
            });
            this.add_style_class_name('catppuccin-lock-screen');
            this._backgroundGroup.add_child(wallpaper);

            // Keep the artwork sharp on the clock page and leave the native prompt background alone.
            const sync = () => {
                wallpaper.opacity = Math.round(255 * (1 - this._adjustment.value));
            };
            this._adjustment.connectObject('notify::value', sync, wallpaper);
            sync();
        });

    const dialog = Main.screenShield?._dialog;
    if (dialog instanceof UnlockDialog)
        dialog._updateBackgrounds();

    return () => {
        injections.clear();
        const dialog = Main.screenShield?._dialog;
        if (dialog instanceof UnlockDialog) {
            dialog.remove_style_class_name('catppuccin-lock-screen');
            dialog._updateBackgrounds();
        }
    };
}
