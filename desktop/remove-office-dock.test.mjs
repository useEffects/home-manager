import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {runInNewContext} from 'node:vm';

const script = readFileSync(new URL('./remove-office-dock.js', import.meta.url), 'utf8');
const dock = 'org.useeffects.office.dock';
const status = 'org.useeffects.catppuccin.status';
const clock = 'org.kde.plasma.digitalclock';
const notes = 'org.kde.plasma.notes';

function profile() {
    const panels = [];
    const desktops = [];

    function add(list, settings, ...plugins) {
        const config = [...plugins];
        const containment = {
            settings,
            config,
            widgets: type => config.flatMap(plugin => !type || type === plugin ? [{
                remove: () => config.splice(config.indexOf(plugin), 1),
            }] : []),
            remove: () => list.splice(list.indexOf(containment), 1),
        };
        list.push(containment);
        return containment;
    }

    return {
        panels,
        desktops,
        panel: (settings, ...plugins) => add(panels, settings, ...plugins),
        desktop: (settings, ...plugins) => add(desktops, settings, ...plugins),
        migrate: () => runInNewContext(script, {panels: () => [...panels], desktops: () => [...desktops]}),
    };
}

test('removes dock-only panels, not unrelated bottom or empty panels', () => {
    const p = profile();
    const bar = p.panel({location: 'top'}, status);
    const custom = p.panel({location: 'bottom', screen: 0}, clock);
    const empty = p.panel({location: 'bottom', screen: 1});
    p.panel({location: 'bottom', screen: 1}, dock);
    p.panel({location: 'left', screen: 0}, dock, dock);

    p.migrate();
    p.migrate();
    assert.deepEqual(p.panels, [bar, custom, empty]);
    assert.deepEqual(custom.config, [clock]);
});

test('removes only the dock widget from customized panels and desktops', () => {
    const p = profile();
    const panel = p.panel({location: 'left', height: 48}, clock, dock, notes, dock);
    const desktop = p.desktop({wallpaper: 'custom.png'}, dock, notes);

    p.migrate();
    assert.deepEqual(p.panels, [panel]);
    assert.deepEqual(panel.config, [clock, notes]);
    assert.deepEqual(panel.settings, {location: 'left', height: 48});
    assert.deepEqual(p.desktops, [desktop]);
    assert.deepEqual(desktop.config, [notes]);
    assert.deepEqual(desktop.settings, {wallpaper: 'custom.png'});
});

test('leaves a fresh Office top bar and desktop alone', () => {
    const p = profile();
    const bar = p.panel({location: 'top'}, status);
    const desktop = p.desktop({wallpaper: 'CatppuccinRibbon'});

    p.migrate();
    assert.deepEqual(p.panels, [bar]);
    assert.deepEqual(bar.config, [status]);
    assert.deepEqual(desktop.config, []);
});
