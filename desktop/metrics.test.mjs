import assert from 'node:assert/strict';
import test from 'node:test';

import {cpuTicks, cpuUsage, memoryUsage} from './extensions/panel/metrics.mjs';

test('CPU usage measures busy ticks since the last sample and excludes counted guest time', () => {
    const before = cpuTicks('cpu  100 20 30 400 20 5 5 0 2 3');
    const after = cpuTicks('cpu  110 20 35 410 25 5 5 0 7 3');
    assert.equal(cpuUsage(null, before), null);
    assert.equal(cpuUsage(before, after), 50);
    assert.equal(cpuUsage(after, after), null);
    assert.equal(cpuUsage(after, before), null);
});

test('memory usage treats the kernel estimate of reclaimable memory as available', () => {
    const sample = 'MemTotal:  8000 kB\nMemFree:  1000 kB\nMemAvailable:  3000 kB\n';
    assert.equal(memoryUsage(sample), 63);
    assert.throws(() => memoryUsage('MemTotal: 8000 kB'), /Invalid memory counters/);
});
