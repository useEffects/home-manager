import Atk from 'gi://Atk';
import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import NM from 'gi://NM';
import St from 'gi://St';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';

import {formatRate, getRate} from './rate.js';

export default class DownloadMeter extends Extension {
    enable() {
        const cancellable = this._cancellable = new Gio.Cancellable();
        this._styledStatusIcons = new Map();
        this._styleStatusIcons();
        this._indicator = new PanelMenu.Button(0, 'Download speed', true);
        this._indicator.setSensitive(false);
        this._indicator.accessible_role = Atk.Role.LABEL;
        this._indicator.add_style_class_name('download-meter');
        const content = new St.BoxLayout({style_class: 'download-meter-content'});
        content.add_child(new St.Icon({
            icon_name: 'go-down-symbolic',
            style_class: 'system-status-icon',
            y_align: Clutter.ActorAlign.CENTER,
        }));
        this._label = new St.Label({
            style_class: 'download-meter-rate',
            text: formatRate(null),
            y_align: Clutter.ActorAlign.CENTER,
        });
        content.add_child(this._label);
        this._indicator.add_child(content);
        Main.panel.addToStatusArea('download-meter', this._indicator, 0, 'right');

        NM.Client.new_async(cancellable, (_source, result) => {
            if (cancellable.is_cancelled())
                return;
            try {
                this._client = NM.Client.new_finish(result);
            } catch (error) {
                console.error(`${this.metadata.name}: ${error.message}`);
                return;
            }

            this._sample(cancellable);
            this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 2, () => {
                this._sample(cancellable);
                return GLib.SOURCE_CONTINUE;
            });
        });
    }

    _primaryInterface() {
        return this._client.get_primary_connection()?.get_devices()[0]?.get_ip_iface();
    }

    _clearRate() {
        this._previous = null;
        this._label.text = formatRate(null);
    }

    _styleStatusIcons() {
        const quickSettings = Main.panel.statusArea.quickSettings;
        const icons = [
            [quickSettings?._network?._primaryIndicator, 'catppuccin-network-status'],
            [quickSettings?._volumeOutput?._indicator, 'catppuccin-volume-status'],
        ];
        for (const [icon, styleClass] of icons) {
            if (icon && !this._styledStatusIcons.has(icon)) {
                icon.add_style_class_name(styleClass);
                this._styledStatusIcons.set(icon, styleClass);
            }
        }
    }

    _sample(cancellable) {
        this._styleStatusIcons();
        if (this._sampling)
            return;

        const iface = this._primaryInterface();
        if (!iface) {
            this._clearRate();
            return;
        }

        this._sampling = true;
        const file = Gio.File.new_for_path(`/sys/class/net/${iface}/statistics/rx_bytes`);
        file.load_contents_async(cancellable, (source, result) => {
            if (cancellable.is_cancelled())
                return;
            this._sampling = false;
            if (iface !== this._primaryInterface()) {
                this._clearRate();
                return;
            }

            try {
                const [, contents] = source.load_contents_finish(result);
                const counter = new TextDecoder().decode(contents).trim();
                if (!/^\d+$/.test(counter))
                    throw new Error('Invalid receive counter');

                const current = {iface, bytes: BigInt(counter), time: GLib.get_monotonic_time()};
                this._label.text = formatRate(getRate(this._previous, current));
                this._previous = current;
                this._readFailed = false;
            } catch (error) {
                this._clearRate();
                if (!this._readFailed)
                    console.warn(`${this.metadata.name}: ${iface}: ${error.message}`);
                this._readFailed = true;
            }
        });
    }

    disable() {
        this._cancellable.cancel();
        if (this._timer)
            GLib.Source.remove(this._timer);
        this._indicator.destroy();
        for (const [icon, styleClass] of this._styledStatusIcons)
            icon.remove_style_class_name(styleClass);
        this._styledStatusIcons.clear();

        this._cancellable = this._client = this._indicator = this._label = this._previous = null;
        this._timer = 0;
        this._sampling = this._readFailed = false;
    }
}
