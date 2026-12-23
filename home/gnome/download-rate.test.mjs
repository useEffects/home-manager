import assert from 'node:assert/strict';
import test from 'node:test';

import {formatRate, getRate} from './download-meter/rate.js';

test('reports receive bytes per second using the actual sample duration', () => {
    const start = {iface: 'wifi0', bytes: 0n, time: 1_000_000};
    const next = {...start, bytes: 3_000_000n, time: 3_500_000};
    assert.equal(formatRate(getRate(start, next)), '1.2 MB/s');
    assert.equal(formatRate(getRate(next, {...next, time: 5_000_000})), '0 B/s');
});

test('waits for a valid baseline after startup, a route change, or a counter reset', () => {
    const start = {iface: 'wifi0', bytes: 32_000n, time: 1_000_000};
    const next = {...start, bytes: 64_000n, time: 3_000_000};
    assert.equal(getRate(null, start), null);
    assert.equal(getRate(start, {...next, iface: 'eth0'}), null);
    assert.equal(getRate(start, {...next, bytes: 1n}), null);
    assert.equal(getRate(start, {...next, time: start.time}), null);
    assert.equal(formatRate(getRate(start, next)), '16.0 kB/s');
});
