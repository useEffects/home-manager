import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

import {groupAppTray} from './app-tray.js';
import {addLockWallpaper} from './lock-wallpaper.js';
import {addMusicWave} from './music-wave.js';
import {separateNotifications} from './notifications.js';

function watchBattery(indicator) {
    const {powerToggle} = indicator._systemItem;
    const icons = [indicator._indicator, powerToggle._icon];
    const proxy = powerToggle._proxy;
    let activeClass = null;

    const setClass = nextClass => {
        if (activeClass === nextClass)
            return;

        for (const icon of icons) {
            if (activeClass)
                icon.remove_style_class_name(activeClass);
            if (nextClass)
                icon.add_style_class_name(nextClass);
        }
        activeClass = nextClass;
    };

    const sync = () => {
        const {IsPresent, Percentage} = proxy;
        if (!IsPresent || !Number.isFinite(Percentage)) {
            setClass(null);
            return;
        }

        const charge = Math.round(Percentage);
        const level = charge <= 20 ? 'low' : charge <= 50 ? 'medium' : 'high';
        setClass(`catppuccin-battery-${level}`);
    };
    // Use the same UPower display device as GNOME's own battery indicator.
    const signalId = proxy.connect('g-properties-changed', sync);
    sync();
    return () => {
        proxy.disconnect(signalId);
        setClass(null);
    };
}

export default class PanelTheme extends Extension {
    enable() {
        const {quickSettings} = Main.panel.statusArea;
        this._indicators = quickSettings._indicators;
        this._indicators.add_style_class_name('catppuccin-quick-settings-indicators');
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
            if (!this._removeBatteryStyle && quickSettings._system)
                this._removeBatteryStyle = watchBattery(quickSettings._system);
        };
        // GNOME creates the Quick Settings indicators asynchronously.
        this._childAddedId = this._indicators.connect('child-added', styleIcons);
        styleIcons();
        this._restoreAppTray = groupAppTray();
        this._music = addMusicWave();
        this._removeLockWallpaper = addLockWallpaper();
        this._restoreNotifications = separateNotifications();
    }

    disable() {
        this._restoreAppTray();
        this._restoreAppTray = null;
        this._restoreNotifications();
        this._restoreNotifications = null;
        this._removeBatteryStyle?.();
        this._removeBatteryStyle = null;
        this._removeLockWallpaper();
        this._removeLockWallpaper = null;
        this._music?.destroy();
        this._music = null;
        this._indicators.disconnect(this._childAddedId);
        this._indicators.remove_style_class_name('catppuccin-quick-settings-indicators');
        for (const [icon, styleClass] of this._styledIcons)
            icon.remove_style_class_name(styleClass);

        this._indicators = this._styledIcons = null;
    }
}
