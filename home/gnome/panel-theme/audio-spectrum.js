export const SAMPLE_RATE = 16000;
export const CHANNELS = 2;
const FRAME_SIZE = 512;
export const FRAME_BYTES = FRAME_SIZE * CHANNELS * 2;

const FLOOR_DB = -60;
const RELEASE_DECAY = 0.63;
const bandEdges = [50, 160, 315, 630, 1260, 2520, 5040, SAMPLE_RATE / 2]
    .map(hertz => Math.ceil(hertz * FRAME_SIZE / SAMPLE_RATE));
const unit = value => Math.max(0, Math.min(1, value));
const windowWeights = Float32Array.from({length: FRAME_SIZE},
    (_, i) => (1 - Math.cos(2 * Math.PI * i / FRAME_SIZE)) / 2);
const cosine = Float32Array.from({length: FRAME_SIZE / 2},
    (_, i) => Math.cos(2 * Math.PI * i / FRAME_SIZE));
const sine = Float32Array.from({length: FRAME_SIZE / 2},
    (_, i) => -Math.sin(2 * Math.PI * i / FRAME_SIZE));
const reversed = new Uint16Array(FRAME_SIZE);
for (let i = 1; i < FRAME_SIZE; i++)
    reversed[i] = (reversed[i >> 1] >> 1) | ((i & 1) * (FRAME_SIZE / 2));

function transform(real, imaginary) {
    for (let size = 2; size <= FRAME_SIZE; size *= 2) {
        const half = size / 2;
        const stride = FRAME_SIZE / size;
        for (let start = 0; start < FRAME_SIZE; start += size) {
            for (let i = 0; i < half; i++) {
                const even = start + i;
                const odd = even + half;
                const rotation = i * stride;
                const re = real[odd] * cosine[rotation] - imaginary[odd] * sine[rotation];
                const im = real[odd] * sine[rotation] + imaginary[odd] * cosine[rotation];
                real[odd] = real[even] - re;
                imaginary[odd] = imaginary[even] - im;
                real[even] += re;
                imaginary[even] += im;
            }
        }
    }
}

export class AudioSpectrum {
    levels = Array(bandEdges.length - 1).fill(0);
    #real = new Float32Array(FRAME_SIZE);
    #imaginary = new Float32Array(FRAME_SIZE);
    #decibels = new Float32Array(bandEdges.length - 1);
    #baseline = new Float32Array(bandEdges.length - 1).fill(FLOOR_DB);
    #peaks = new Float32Array(bandEdges.length - 1);
    #index = 0;
    #channel = 0;
    #lowByte = null;

    push(bytes) {
        let changed = false;
        for (const byte of bytes) {
            if (this.#lowByte === null) {
                this.#lowByte = byte;
                continue;
            }

            const sample = ((byte << 24) | (this.#lowByte << 16)) >> 16;
            this.#lowByte = null;
            const value = sample * windowWeights[this.#index] / 32768;
            const slot = reversed[this.#index];
            if (this.#channel === 0) {
                this.#real[slot] = value;
                this.#channel = 1;
            } else {
                this.#imaginary[slot] = value;
                this.#channel = 0;
                if (++this.#index === FRAME_SIZE) {
                    if (this.#updateLevels())
                        changed = true;
                    this.#index = 0;
                }
            }
        }
        return changed;
    }

    #updateLevels() {
        const real = this.#real;
        const imaginary = this.#imaginary;
        transform(real, imaginary);

        let loudest = FLOOR_DB;
        for (let band = 0; band < this.levels.length; band++) {
            let power = 0;
            for (let bin = bandEdges[band]; bin < bandEdges[band + 1]; bin++) {
                // Sum the mirrored bins to recover both channels' energy without phase cancellation.
                const mirror = FRAME_SIZE - bin;
                power += real[bin] ** 2 + imaginary[bin] ** 2 +
                         real[mirror] ** 2 + imaginary[mirror] ** 2;
            }
            // Correct for the Hann window's mean squared weight and average the two channels.
            const rms = Math.sqrt(power / (2 * 3 / 8)) / FRAME_SIZE;
            const db = Math.max(FLOOR_DB, 20 * Math.log10(rms));
            this.#decibels[band] = db;
            loudest = Math.max(loudest, db);
        }

        let changed = false;
        for (let band = 0; band < this.levels.length; band++) {
            const db = this.#decibels[band];
            const signal = unit((db - FLOOR_DB) / 46);
            const shape = unit(1 + (db - loudest) / 32);
            // Leave vertical room for attacks above each band's slower background level.
            const attack = unit((db - this.#baseline[band]) / 12);
            this.#baseline[band] += (db - this.#baseline[band]) * 0.14;
            const target = signal * unit(0.12 + 0.43 * shape + 0.55 * attack);
            const peak = Math.max(target, this.#peaks[band] * RELEASE_DECAY);
            this.#peaks[band] = peak;
            const level = Math.round(peak * 10) / 10;
            changed ||= this.levels[band] !== level;
            this.levels[band] = level;
        }
        return changed;
    }
}
