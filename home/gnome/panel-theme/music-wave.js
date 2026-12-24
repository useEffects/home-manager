import Atk from 'gi://Atk';
import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import {getMixerControl} from 'resource:///org/gnome/shell/ui/status/volume.js';

import {AudioEnvelope, CHANNELS, FRAME_BYTES, SAMPLE_RATE} from './audio-envelope.js';

export function addMusicWave() {
    // Reuse GNOME's media tracker instead of making a second set of MPRIS proxies.
    const source = Main.panel.statusArea.dateMenu?._messageList?._messageView?._mediaSource;
    if (!source) {
        console.error('Catppuccin Panel: GNOME media source is unavailable');
        return null;
    }

    const indicator = new PanelMenu.Button(0, 'Music output level', true);
    indicator.accessible_role = Atk.Role.IMAGE;
    indicator.setSensitive(false);
    indicator.add_style_class_name('catppuccin-music');
    const wave = new St.DrawingArea({
        style_class: 'catppuccin-music-wave',
        y_align: Clutter.ActorAlign.CENTER,
    });
    indicator.add_child(wave);

    let envelope = new AudioEnvelope();
    wave.connect('repaint', area => {
        const [width, height] = area.get_surface_size();
        const cr = area.get_context();
        cr.setSourceColor(area.get_theme_node().get_foreground_color());
        const {levels} = envelope;
        const x = i => 1 + i * (width - 2) / (levels.length - 1);
        const radius = i => 0.75 + levels[i] * Math.max(0, height / 2 - 1.75);
        cr.moveTo(x(0), height / 2 - radius(0));
        for (let i = 1; i < levels.length; i++)
            cr.lineTo(x(i), height / 2 - radius(i));
        for (let i = levels.length - 1; i >= 0; i--)
            cr.lineTo(x(i), height / 2 + radius(i));
        cr.closePath();
        cr.fill();
        cr.$dispose();
    });

    const settings = St.Settings.get();
    const mixer = getMixerControl();
    let output = null;
    let capture = null;
    const stopCapture = () => {
        if (!capture)
            return;

        const {process, cancellable} = capture;
        capture = null;
        cancellable.cancel();
        process.force_exit();
        envelope = new AudioEnvelope();
        if (wave.mapped)
            wave.queue_repaint();
    };

    const syncCapture = () => {
        if (!wave.mapped || !settings.enable_animations || !output || output.isMuted) {
            stopCapture();
            return;
        }
        if (capture)
            return;

        let process;
        try {
            process = Gio.Subprocess.new([
                '@parec@', '--device=@DEFAULT_MONITOR@', '--raw', '--format=s16le',
                `--rate=${SAMPLE_RATE}`, `--channels=${CHANNELS}`, '--latency-msec=32',
                '--client-name=Catppuccin Panel', '--stream-name=Music wave',
            ], Gio.SubprocessFlags.STDOUT_PIPE);
        } catch (error) {
            console.warn(`Catppuccin Panel: could not start the audio output monitor: ${error.message}`);
            return;
        }

        const cancellable = new Gio.Cancellable();
        const current = capture = {process, cancellable};
        const stream = process.get_stdout_pipe();
        const read = () => stream.read_bytes_async(FRAME_BYTES, GLib.PRIORITY_DEFAULT, cancellable, (fd, result) => {
            if (capture !== current)
                return;
            try {
                const bytes = fd.read_bytes_finish(result);
                if (!bytes.get_size())
                    throw new Error('audio output monitor closed');
                if (envelope.push(bytes.get_data()))
                    wave.queue_repaint();
            } catch (error) {
                console.warn(`Catppuccin Panel: ${error.message}`);
                stopCapture();
                return;
            }
            read();
        });
        read();
    };

    const syncOutput = () => {
        const nextOutput = mixer.get_default_sink();
        if (output !== nextOutput) {
            output?.disconnectObject(indicator);
            output = nextOutput;
            output?.connectObject('notify::is-muted', syncCapture, indicator);
            stopCapture();
        }
        syncCapture();
    };
    wave.connect('notify::mapped', syncCapture);
    mixer.connectObject('state-changed', syncOutput, 'default-sink-changed', syncOutput, indicator);
    settings.connectObject('notify::enable-animations', syncCapture, indicator);
    indicator.connect('destroy', stopCapture);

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
    syncOutput();
    return indicator;
}
