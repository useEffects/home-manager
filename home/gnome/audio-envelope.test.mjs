import assert from 'node:assert/strict';
import test from 'node:test';

import {AudioEnvelope, FRAME_BYTES} from './panel-theme/audio-envelope.js';

function frame(left, right) {
    const bytes = Buffer.alloc(FRAME_BYTES);
    for (let offset = 0; offset < bytes.length; offset += 4) {
        bytes.writeInt16LE(left, offset);
        bytes.writeInt16LE(right, offset + 2);
    }
    return bytes;
}

test('reacts to stereo output levels and becomes flat when sound ends', () => {
    const envelope = new AudioEnvelope();
    const silence = frame(0, 0);
    assert.equal(envelope.push(silence), false);
    assert.equal(envelope.push(frame(1000, -1000)), true);
    const quiet = envelope.levels.at(-1);
    assert.ok(quiet > 0);
    assert.equal(envelope.push(frame(8000, -8000)), true);
    assert.ok(envelope.levels.at(-1) > quiet);
    assert.equal(envelope.levels.at(-2), quiet);

    for (const _ of envelope.levels)
        envelope.push(silence);
    assert.ok(envelope.levels.every(level => level === 0));
    assert.equal(envelope.push(silence), false);
});

test('a split PCM sample yields the same level as a complete stream frame', () => {
    const bytes = frame(0, -20000);
    const split = new AudioEnvelope();
    const whole = new AudioEnvelope();
    assert.equal(split.push(bytes.subarray(0, 513)), false);
    assert.equal(split.push(bytes.subarray(513)), true);
    whole.push(bytes);
    assert.deepEqual(split.levels, whole.levels);
});
