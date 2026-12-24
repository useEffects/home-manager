import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

import {addLockWallpaper} from './lock-wallpaper.js';
import {addMusicWave} from './music-wave.js';

export default class PanelTheme extends Extension {
    enable() {
        const {quickSettings} = Main.panel.statusArea;
        this._indicators = quickSettings._indicators;
        this._styledIcons = new Map();
        const styleIcons = () => {
            const icons = [
                [quickSettings._network?._primaryIndicator, 'catppuccin-network-status'],
                [quickSettings._volumeOutput?._indicator, 'catppuccin-volume-status'],
            ];
            for (const [icon, styleClass] of icons) {
                if (icon && !this._styledIcons.has(icon)) {
                    icon.add_style_class_name(styleClass);
                    this._styledIcons.set(icon, styleClass);
                }
            }
        };
        // GNOME creates the Quick Settings indicators asynchronously.
        this._childAddedId = this._indicators.connect('child-added', styleIcons);
        styleIcons();
        this._music = addMusicWave();
        this._removeLockWallpaper = addLockWallpaper();
    }

    disable() {
        this._removeLockWallpaper();
        this._removeLockWallpaper = null;
        this._music?.destroy();
        this._music = null;
        this._indicators.disconnect(this._childAddedId);
        for (const [icon, styleClass] of this._styledIcons)
            icon.remove_style_class_name(styleClass);

        this._indicators = this._styledIcons = null;
    }
}
