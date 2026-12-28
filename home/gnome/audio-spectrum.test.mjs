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
    for (const [band, hertz] of [125, 218.75, 468.75, 937.5, 1875, 3750, 6562.5].entries()) {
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
    spectrum.push(frame([125, 6562.5], 3500));
    const quiet = spectrum.levels.at(0);
    assert.ok(quiet > 0);
    spectrum.push(frame([125, 6562.5], 12000));
    assert.ok(spectrum.levels.at(0) > quiet);
    assert.ok(spectrum.levels.at(-1) > quiet);
    assert.equal(spectrum.levels.at(2), 0);

    for (let frameNumber = 0; frameNumber < 12; frameNumber++)
        spectrum.push(silence);
    assert.ok(spectrum.levels.every(level => level === 0));
    assert.equal(spectrum.push(silence), false);
});

test('quiet beats rise above a sustained mix, then settle instead of staying pegged', () => {
    const spectrum = new AudioSpectrum();
    const backing = frame([125, 937.5, 3750], 480);
    for (let i = 0; i < 48; i++)
        spectrum.push(backing);
    const [bass, , , mids] = spectrum.levels;
    assert.ok(bass > 0 && bass === mids, `Quiet backing: ${spectrum.levels}`);

    spectrum.push(frame([125], 2800));
    assert.ok(spectrum.levels[0] >= bass + 0.2, `Quiet kick: ${spectrum.levels}`);
    assert.ok(spectrum.levels[0] >= spectrum.levels[3] + 0.2);
    for (let i = 0; i < 12; i++)
        spectrum.push(backing);
    assert.ok(Math.abs(spectrum.levels[0] - bass) < 0.15, `Settled mix: ${spectrum.levels}`);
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
