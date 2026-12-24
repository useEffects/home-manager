import assert from 'node:assert/strict';
import test from 'node:test';

import {AudioSpectrum, FRAME_BYTES, SAMPLE_RATE} from './panel-theme/audio-spectrum.js';

function frame(tones, gain = 16000) {
    const bytes = Buffer.alloc(FRAME_BYTES);
    for (let offset = 0; offset < bytes.length; offset += 4) {
        const time = offset / 4 / SAMPLE_RATE;
        const sample = Math.round(gain * tones.reduce((sum, hertz) =>
            sum + Math.sin(2 * Math.PI * hertz * time), 0));
        bytes.writeInt16LE(sample, offset);
        bytes.writeInt16LE(-sample, offset + 2);
    }
    return bytes;
}

test('equal-volume tones light different bars even with opposite stereo phases', () => {
    for (const [band, hertz] of [125, 312.5, 875, 2500, 5000].entries()) {
        const spectrum = new AudioSpectrum();
        assert.equal(spectrum.push(frame([hertz])), true);
        for (const [index, level] of spectrum.levels.entries()) {
            if (index === band)
                assert.ok(level >= 0.5, `${hertz} Hz: ${spectrum.levels}`);
            else
                assert.equal(level, 0, `${hertz} Hz: ${spectrum.levels}`);
        }
    }
});

test('separate tones stay visible together, and silence clears the bars', () => {
    const spectrum = new AudioSpectrum();
    const silence = frame([]);
    assert.equal(spectrum.push(silence), false);
    spectrum.push(frame([125, 5000], 3500));
    const quiet = spectrum.levels.at(0);
    assert.ok(quiet > 0);
    spectrum.push(frame([125, 5000], 12000));
    assert.ok(spectrum.levels.at(0) > quiet);
    assert.ok(spectrum.levels.at(-1) > quiet);
    assert.equal(spectrum.levels.at(2), 0);

    for (let frameNumber = 0; frameNumber < 12; frameNumber++)
        spectrum.push(silence);
    assert.ok(spectrum.levels.every(level => level === 0));
    assert.equal(spectrum.push(silence), false);
});

test('partial stereo samples yield the same bars as a complete stream frame', () => {
    const bytes = frame([125, 2500], 12000);
    const split = new AudioSpectrum();
    const whole = new AudioSpectrum();
    assert.equal(split.push(bytes.subarray(0, 513)), false);
    assert.equal(split.push(bytes.subarray(513)), true);
    whole.push(bytes);
    assert.deepEqual(split.levels, whole.levels);
});
