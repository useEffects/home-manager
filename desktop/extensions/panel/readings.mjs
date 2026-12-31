import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import NM from 'gi://NM';

import {AudioSpectrum, CHANNELS, FRAME_BYTES, SAMPLE_RATE} from './audio-spectrum.js';
import {formatRate, getRate} from './download-rate.js';
import {cpuTicks, cpuUsage, diskUsage, memoryUsage} from './metrics.mjs';

const decode = new TextDecoder();
const text = path => decode.decode(GLib.file_get_contents(path)[1]).trim();
const write = values => print(JSON.stringify(values));
const loop = new GLib.MainLoop(null, false);
const warnings = new Map();
function warn(key, error) {
    if (warnings.get(key) !== error.message)
        console.warn(`Catppuccin Plasma panel (${key}): ${error.message}`);
    warnings.set(key, error.message);
}
function read(key, callback) {
    try {
        const value = callback();
        warnings.delete(key);
        return value;
    } catch (error) {
        warn(key, error);
        return null;
    }
}
function every(seconds, callback) {
    callback();
    GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, seconds, () => {
        callback();
        return GLib.SOURCE_CONTINUE;
    });
}
function names(path) {
    const directory = Gio.File.new_for_path(path).enumerate_children('standard::name', Gio.FileQueryInfoFlags.NONE, null);
    const result = [];
    try {
        for (let entry; (entry = directory.next_file(null));)
            result.push(entry.get_name());
    } finally {
        directory.close(null);
    }
    return result;
}
function packageSensor() {
    for (const device of names('/sys/class/hwmon')) {
        const directory = `/sys/class/hwmon/${device}`;
        if (text(`${directory}/name`) !== 'coretemp')
            continue;
        const label = names(directory).find(file =>
            /^temp\d+_label$/.test(file) && text(`${directory}/${file}`) === 'Package id 0');
        if (label)
            return `${directory}/${label.replace('_label', '_input')}`;
    }
    return null;
}
function vitals() {
    let previous = null;
    const root = Gio.File.new_for_path('/');
    // Lenovo's root is a tmpfs; /nix shares the persistent system drive with /home.
    const rootType = read('root filesystem type', () =>
        root.query_filesystem_info('filesystem::type', null).get_attribute_string('filesystem::type'));
    const diskVolume = rootType === 'tmpfs' ? Gio.File.new_for_path('/nix') : root;
    const sensor = read('CPU sensor discovery', packageSensor);
    every(2, () => {
        const current = read('CPU counter', () => cpuTicks(text('/proc/stat')));
        const cpu = current ? cpuUsage(previous, current) : null;
        previous = current;
        const ram = read('memory counters', () => memoryUsage(text('/proc/meminfo')));
        const disk = read('disk space', () => {
            const info = diskVolume.query_filesystem_info('filesystem::used,filesystem::free', null);
            if (!info.has_attribute('filesystem::used') || !info.has_attribute('filesystem::free'))
                throw new Error('Missing disk counters');
            return diskUsage(info.get_attribute_uint64('filesystem::used'), info.get_attribute_uint64('filesystem::free'));
        });
        const temperature = sensor ? read('CPU temperature', () => {
            const value = Number(text(sensor));
            if (!Number.isFinite(value))
                throw new Error('Invalid CPU package temperature');
            return Math.round(value / 1000);
        }) : null;
        write({cpu, ram, disk, temperature});
    });
}

Gio._promisify(Gio.DBusConnection.prototype, 'call', 'call_finish');
Gio._promisify(Gio.Subprocess.prototype, 'communicate_utf8_async', 'communicate_utf8_finish');

async function command(args) {
    const cli = Gio.Subprocess.new(args, Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_PIPE);
    const [stdout, stderr] = await cli.communicate_utf8_async(null, null);
    if (!cli.get_successful())
        throw new Error(stderr.trim() || `${args[0]} failed`);
    return stdout.trim();
}

const screenSaver = 'org.freedesktop.ScreenSaver';
const playbackProperty = 'org.mpris.MediaPlayer2.Player';
const zero = () => new AudioSpectrum().levels;

function media() {
    const bus = Gio.DBus.session;
    const get = (destination, path, iface, method, args = null) =>
        bus.call(destination, path, iface, method, args, null, Gio.DBusCallFlags.NONE, 700, null);
    const network = read('NetworkManager', () => NM.Client.new(null));
    let previous = null;
    every(2, () => {
        const iface = network?.get_primary_connection()?.get_devices()[0]?.get_ip_iface();
        const current = iface ? read('network counter', () => ({
            iface,
            bytes: BigInt(text(`/sys/class/net/${iface}/statistics/rx_bytes`)),
            time: GLib.get_monotonic_time(),
        })) : null;
        write({download: formatRate(current ? getRate(previous, current) : null)});
        previous = current;
    });

    let capture = null;
    let playing = false;
    let busy = false;
    let revision = 0;
    let locked = true;
    let requestStopped = false;
    function showPlayer(next) {
        if (playing !== next) {
            playing = next;
            write({playing});
        }
    }
    function stopCapture() {
        if (!capture)
            return;
        const {process, cancellable} = capture;
        capture = null;
        cancellable.cancel();
        process.force_exit();
        write({levels: zero()});
    }
    function startCapture(sink, monitor) {
        const spectrum = new AudioSpectrum();
        const process = Gio.Subprocess.new([
            '@parec@', `--device=${monitor}`, '--raw', '--format=s16le',
            `--rate=${SAMPLE_RATE}`, `--channels=${CHANNELS}`, '--latency-msec=32',
            '--client-name=Catppuccin Plasma Panel', '--stream-name=Music spectrum',
        ], Gio.SubprocessFlags.STDOUT_PIPE);
        const cancellable = new Gio.Cancellable();
        const current = capture = {process, cancellable, sink};
        const stream = process.get_stdout_pipe();
        const next = () => stream.read_bytes_async(FRAME_BYTES, GLib.PRIORITY_DEFAULT, cancellable, (fd, result) => {
            if (capture !== current)
                return;
            try {
                const bytes = fd.read_bytes_finish(result);
                if (!bytes.get_size())
                    throw new Error('Audio output monitor closed');
                if (spectrum.push(bytes.get_data()))
                    write({levels: spectrum.levels});
                next();
            } catch (error) {
                warn('audio monitor', error);
                stopCapture();
            }
        });
        next();
    }

    // Stop promptly when Pulse changes the default sink or the sink's mute state.
    let events = null;
    function watchOutput() {
        if (events)
            return;
        const process = Gio.Subprocess.new(['@pactl@', 'subscribe'],
            Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE);
        events = process;
        const changes = new Gio.DataInputStream({base_stream: process.get_stdout_pipe()});
        const listen = () => changes.read_line_async(GLib.PRIORITY_DEFAULT, null, (stream, result) => {
            try {
                const [line] = stream.read_line_finish_utf8(result);
                if (line === null)
                    throw new Error('Pulse output changes stream closed');
                if (line.startsWith("Event 'change' on sink #") || line.startsWith("Event 'change' on server #") ||
                    line.startsWith("Event 'remove' on sink #")) {
                    revision++;
                    sync();
                }
                listen();
            } catch (error) {
                events = null;
                if (!requestStopped)
                    warn('output changes', error);
            }
        });
        listen();
    }

    async function sync() {
        if (busy || requestStopped)
            return;
        busy = true;
        const currentRevision = revision;
        try {
            if (locked) {
                const active = await get(screenSaver, '/ScreenSaver', screenSaver, 'GetActive');
                if (revision !== currentRevision)
                    return;
                locked = active.get_child_value(0).get_boolean();
            }
            if (locked) {
                stopCapture();
                showPlayer(false);
                return;
            }

            const reply = await get('org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus', 'ListNames');
            const [peers] = reply.deepUnpack();
            const states = await Promise.allSettled(peers.filter(name => name.startsWith('org.mpris.MediaPlayer2.')).map(name =>
                get(name, '/org/mpris/MediaPlayer2', 'org.freedesktop.DBus.Properties', 'Get',
                    new GLib.Variant('(ss)', [playbackProperty, 'PlaybackStatus']))));
            const activePlayer = states.some(result => result.status === 'fulfilled' &&
                result.value.get_child_value(0).get_variant().deepUnpack() === 'Playing');
            if (revision !== currentRevision || requestStopped)
                return;
            showPlayer(activePlayer);
            if (!activePlayer) {
                stopCapture();
                return;
            }
            watchOutput();
            const [sink, available] = await Promise.all([
                command(['@pactl@', 'get-default-sink']),
                command(['@pactl@', '--format=json', 'list', 'sinks']),
            ]);
            if (revision !== currentRevision || requestStopped)
                return;
            // Bind to the monitor of the exact sink whose mute state was checked.
            const output = JSON.parse(available).find(device => device.name === sink);
            if (!output?.monitor_source || output.mute || capture?.sink !== sink)
                stopCapture();
            if (output?.monitor_source && output.mute === false && !capture)
                startCapture(sink, output.monitor_source);
        } catch (error) {
            locked = true;
            stopCapture();
            showPlayer(false);
            warn('playback state', error);
        } finally {
            busy = false;
            if (revision !== currentRevision)
                sync();
        }
    }

    bus.signal_subscribe(screenSaver, screenSaver, 'ActiveChanged', '/ScreenSaver', null,
        Gio.DBusSignalFlags.NONE, (_bus, _name, _path, _interface, _signal, params) => {
            revision++;
            locked = params.get_child_value(0).get_boolean();
            if (locked) {
                stopCapture();
                showPlayer(false);
            } else {
                sync();
            }
        });
    Gio.bus_watch_name_on_connection(bus, screenSaver, Gio.BusNameWatcherFlags.NONE, () => sync(), () => {
        revision++;
        locked = true;
        stopCapture();
        showPlayer(false);
    });
    write({playing, levels: zero()});
    every(1, sync);
    return () => {
        requestStopped = true;
        stopCapture();
        events?.force_exit();
    };
}

function controls() {
    const network = read('NetworkManager', () => NM.Client.new(null));
    const battery = read('UPower', () => Gio.DBusProxy.new_for_bus_sync(
        Gio.BusType.SYSTEM, Gio.DBusProxyFlags.DO_NOT_AUTO_START, null, 'org.freedesktop.UPower',
        '/org/freedesktop/UPower/devices/DisplayDevice', 'org.freedesktop.UPower.Device', null));
    every(2, () => {
        const readBattery = key => battery?.get_cached_property(key)?.deepUnpack();
        const percent = readBattery('Percentage');
        const wireless = network?.get_active_connections()
            .find(connection => connection.get_connection_type() === NM.SETTING_WIRELESS_SETTING_NAME &&
                connection.get_state() === NM.ActiveConnectionState.ACTIVATED);
        write({
            wired: network?.get_primary_connection()?.get_connection_type() === NM.SETTING_WIRED_SETTING_NAME,
            wifi: wireless ? {
                name: wireless.get_id(),
                strength: wireless.get_devices()[0]?.get_active_access_point?.()?.get_strength() ?? 100,
            } : null,
            charge: readBattery('IsPresent') && Number.isFinite(percent) ? Math.round(percent) : null,
            charging: readBattery('State') === 1,
        });
    });
}

let shutdown;
if (ARGV[0] === 'vitals')
    vitals();
else if (ARGV[0] === 'media')
    shutdown = media();
else if (ARGV[0] === 'controls')
    controls();
else
    throw new Error('Expected panel section vitals, media, or controls');
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, 15, () => {
    shutdown?.();
    loop.quit();
    return GLib.SOURCE_REMOVE;
});
loop.run();
