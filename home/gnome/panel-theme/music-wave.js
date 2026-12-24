import Cairo from 'cairo';
import Atk from 'gi://Atk';
import Clutter from 'gi://Clutter';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';

export function addMusicWave() {
    // Reuse GNOME's media tracker instead of making a second set of MPRIS proxies.
    const source = Main.panel.statusArea.dateMenu?._messageList?._messageView?._mediaSource;
    if (!source) {
        console.error('Catppuccin Panel: GNOME media source is unavailable');
        return null;
    }

    const indicator = new PanelMenu.Button(0, 'Media playing', true);
    indicator.accessible_role = Atk.Role.IMAGE;
    indicator.setSensitive(false);
    indicator.add_style_class_name('catppuccin-music');
    const wave = new St.DrawingArea({
        style_class: 'catppuccin-music-wave',
        y_align: Clutter.ActorAlign.CENTER,
    });
    indicator.add_child(wave);

    const timeline = new Clutter.Timeline({
        actor: wave,
        duration: 1100,
        repeat_count: -1,
    });
    timeline.connectObject('new-frame', () => wave.queue_repaint(), wave);
    wave.connect('repaint', area => {
        const [width, height] = area.get_surface_size();
        const cr = area.get_context();
        cr.setSourceColor(area.get_theme_node().get_foreground_color());
        cr.setLineWidth(2);
        cr.setLineCap(Cairo.LineCap.ROUND);

        const phase = timeline.get_progress() * 2 * Math.PI;
        const y = x => height / 2 + height / 4 * Math.sin((x - 1) * 4 * Math.PI / (width - 2) - phase);
        cr.moveTo(1, y(1));
        for (let x = 2; x <= width - 1; x++)
            cr.lineTo(x, y(x));
        cr.stroke();
        cr.$dispose();
    });

    const settings = St.Settings.get();
    const syncAnimation = () => {
        if (wave.mapped && settings.enable_animations)
            timeline.start();
        else
            timeline.stop();
        if (wave.mapped)
            wave.queue_repaint();
    };
    wave.connect('notify::mapped', syncAnimation);
    settings.connectObject('notify::enable-animations', syncAnimation, indicator);
    indicator.connect('destroy', () => timeline.stop());

    const syncVisibility = () => {
        indicator.visible = !Main.sessionMode.isLocked &&
            source.players.some(player => player.status === 'Playing');
    };
    const watchPlayer = player => player.connectObject('changed', syncVisibility, indicator);
    source.connectObject(
        'player-added', (_source, player) => {
            watchPlayer(player);
            syncVisibility();
        },
        'player-removed', (_source, player) => {
            player.disconnectObject(indicator);
            syncVisibility();
        },
        indicator);
    source.players.forEach(watchPlayer);
    Main.sessionMode.connectObject('updated', syncVisibility, indicator);
    syncVisibility();
    Main.panel.addToStatusArea('catppuccin-music', indicator, 0, 'right');
    return indicator;
}
