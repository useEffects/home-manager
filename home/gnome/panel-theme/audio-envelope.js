export const SAMPLE_RATE = 16000;
export const CHANNELS = 2;
const SAMPLES_PER_POINT = SAMPLE_RATE * CHANNELS * 32 / 1000;
export const FRAME_BYTES = SAMPLES_PER_POINT * 2;

export class AudioEnvelope {
    levels = Array(20).fill(0);
    #lowByte = null;
    #samples = 0;
    #energy = 0;

    push(bytes) {
        let changed = false;
        for (const byte of bytes) {
            if (this.#lowByte === null) {
                this.#lowByte = byte;
                continue;
            }

            const sample = ((byte << 24) | (this.#lowByte << 16)) >> 16;
            this.#lowByte = null;
            this.#energy += sample * sample;
            if (++this.#samples !== SAMPLES_PER_POINT)
                continue;

            // Measure both channels without mixing them, which can cancel opposing samples.
            const rms = Math.sqrt(this.#energy / SAMPLES_PER_POINT) / 32768;
            const level = 3 * rms / (1 + 2 * rms);
            changed ||= this.levels.some(previous => previous !== level);
            this.levels.shift();
            this.levels.push(level);
            this.#samples = this.#energy = 0;
        }
        return changed;
    }
}
