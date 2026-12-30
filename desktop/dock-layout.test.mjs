import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {runInNewContext} from 'node:vm';

const script = readFileSync(new URL('./dock-layout.js', import.meta.url), 'utf8').replace('@height@', '52');
const bar = {
    screen: 1,
    location: 'top',
    widgets: id => id === 'org.useeffects.catppuccin.status' ? [{}] : [],
};

function install(panels, widgetAvailable = true) {
    runInNewContext(script, {
        panels: () => panels,
        Panel: class {
            constructor() { panels.push(this); }
            widgets() { return []; }
            addWidget(id) {
                this.widget = id;
                return widgetAvailable ? {} : null;
            }
            remove() { panels.splice(panels.indexOf(this), 1); }
        },
    });
}

test('one dock is added on the Office bar screen without duplicating it', () => {
    const otherDock = {location: 'bottom', screen: 0, widgets: () => []};
    const panels = [bar, otherDock];
    install(panels);
    install(panels);
    assert.equal(panels.length, 3);
    assert.deepEqual(panels.slice(0, 2), [bar, otherDock]);
    assert.equal(panels[2].screen, bar.screen);
    assert.equal(panels[2].widget, 'org.useeffects.office.dock');
});

test('an existing bottom panel or stock session is not altered', () => {
    const customDock = {location: 'bottom', screen: 1, widgets: () => []};
    const panels = [bar, customDock];
    const stock = [{location: 'top', screen: 1, widgets: () => []}];
    install(panels);
    install(stock);
    assert.deepEqual(panels, [bar, customDock]);
    assert.equal(stock.length, 1);
});

test('a missing applet does not leave an empty panel behind', () => {
    const panels = [bar];
    assert.throws(() => install(panels, false), /Office Dock is not installed/);
    assert.deepEqual(panels, [bar]);
});
