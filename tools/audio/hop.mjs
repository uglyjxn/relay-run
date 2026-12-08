import { writeFileSync } from 'node:fs';

// Original synthesized runner foley. Run with node tools/audio/hop.mjs.
const sampleRate = 44100;
const tau = 2 * Math.PI;

function writeSound(name, duration, signal) {
    const samples = Math.ceil(duration * sampleRate);
    const bytes = Buffer.alloc(44 + samples * 2);
    bytes.write('RIFF', 0);
    bytes.writeUInt32LE(bytes.length - 8, 4);
    bytes.write('WAVEfmt ', 8);
    bytes.writeUInt32LE(16, 16);
    bytes.writeUInt16LE(1, 20);
    bytes.writeUInt16LE(1, 22);
    bytes.writeUInt32LE(sampleRate, 24);
    bytes.writeUInt32LE(sampleRate * 2, 28);
    bytes.writeUInt16LE(2, 32);
    bytes.writeUInt16LE(16, 34);
    bytes.write('data', 36);
    bytes.writeUInt32LE(samples * 2, 40);

    let seed = 41;
    let noise = 0;
    for (let i = 0; i < samples; i++) {
        const time = i / sampleRate;
        seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
        noise += 0.18 * (seed / 0x80000000 - 1 - noise);
        const fade = Math.min(1, time / 0.004, (duration - time) / 0.012);
        bytes.writeInt16LE(Math.round(32767 * fade * signal(time, noise)), 44 + i * 2);
    }

    writeFileSync(new URL(`../../audio/sfx/${name}.wav`, import.meta.url), bytes);
}

writeSound('hop', 0.09, (time, noise) =>
    (0.25 * noise + 0.10 * Math.sin(tau * (170 * time + 300 * time ** 2))) * Math.exp(-32 * time));
writeSound('hop_land', 0.12, (time, noise) =>
    (0.18 * Math.sin(tau * (95 * time - 150 * time ** 2)) + 0.16 * noise) * Math.exp(-33 * time));
