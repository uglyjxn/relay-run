"""Relay Run music: seamless loops for the Old Town Square day-to-night cycle, the boss and the menu.
All composition is generated here (original). Run: python3 music.py OUTDIR [name ...]"""
import sys, os
import numpy as np
from synth import *

MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]
DORIAN = [0, 2, 3, 5, 7, 9, 10]
HARM_MINOR = [0, 2, 3, 5, 7, 8, 11]


# ================================================================== instruments (mono note renderers)
def i_pluck(f, d, v, bright=1.0, decay=3.0):
    d = d + 0.6
    k = np.arange(1, 13)
    amps = (1 / k ** 1.1) * np.exp(-k / (5 * bright))
    decs = decay + k * 1.8 / bright
    x = additive(f, d, list(amps), inharm=0.00008, decays=list(decs))
    return fade(x * env_exp(d, 0.1, 0.002), 0.001, 0.05) * v


def i_mandolin(f, d, v):
    a = i_pluck(f, d, v, 1.4, 4.5)
    b = i_pluck(f * 1.003, d, v, 1.4, 4.5)
    return (a + b) * 0.5


def i_guitar(f, d, v):
    return i_pluck(f, d, v, 0.8, 2.5)


def i_bass(f, d, v):
    d = d + 0.25
    x = additive(f, d, [1, 0.45, 0.18, 0.08], decays=[2.2, 3.5, 5, 7])
    return fade(x * env_adsr(d, 0.006, 0.08, 0.85, 0.12), 0.002, 0.03) * v


def i_synth_bass(f, d, v):
    x = saw(f, d, 20) + saw(f * 1.005, d, 20)
    x = lp(x, 900)
    return fade(x * env_adsr(d, 0.004, 0.08, 0.6, 0.05), 0.001, 0.01) * v * 0.6


def i_accordion(f, d, v):
    k = np.arange(1, 16)
    amps = list((1 / k) * np.exp(-k / 7))
    x = additive(f * 2 ** (6 / 1200), d, amps) + additive(f * 2 ** (-6 / 1200), d, amps)
    x += additive(f / 2, d, amps[:8]) * 0.35
    trem = 1 + 0.12 * sine(5.8, d)
    return x * trem * env_adsr(d, 0.035, 0.1, 0.8, min(0.08, d * 0.3)) * v * 0.35


def i_flute(f, d, v):
    vib = 1 + 0.006 * sine(5.2, d) * np.clip(T(d) / 0.35, 0, 1)
    x = additive(f * vib, d, [1, 0.25, 0.08, 0.03])
    breath = bp(noise(d), f * 0.8, min(f * 3, 15000)) * 0.08
    return (x + breath) * env_adsr(d, 0.06, 0.1, 0.85, min(0.12, d * 0.4)) * v * 0.6


def i_musicbox(f, d, v):
    d = 1.6
    x = additive(f, d, [1, 0, 0, 0.3], decays=[2.5, 1, 1, 7])
    x += sine(f * 5.93, d) * env_exp(d, 14) * 0.12
    return fade(x * env_exp(d, 0.2, 0.001), 0.001, 0.05) * v * 0.6


def i_bell(f, d, v):
    d = 2.2
    x = additive(f, d, [1, 0.5, 0.3], decays=[1.8, 2.6, 3.5])
    x += sine(f * 2.76, d) * env_exp(d, 3.5) * 0.3 + sine(f * 5.4, d) * env_exp(d, 7) * 0.1
    return fade(x, 0.001, 0.05) * v * 0.35


def i_pad(f, d, v):
    x = saw(f, d, 14) + saw(f * 1.006, d, 14) + saw(f * 0.995, d, 14)
    x = lp(x, 1400)
    return x * env_adsr(d, min(0.5, d * 0.3), 0.2, 0.8, min(0.6, d * 0.3)) * v * 0.25


def i_strings(f, d, v):
    vib = 1 + 0.004 * sine(5.0, d)
    x = saw(f * vib, d, 20) + saw(f * 1.004 * vib, d, 20)
    x = lp(x, 2200)
    return x * env_adsr(d, min(0.25, d * 0.3), 0.1, 0.85, min(0.3, d * 0.3)) * v * 0.3


def i_brass(f, d, v):
    e = env_adsr(d, 0.03, 0.1, 0.7, min(0.12, d * 0.3))
    ph = phase_of(f, d)
    out = np.zeros(len(ph))
    for k in range(1, 14):
        if f * k > SR * 0.45:
            break
        out += np.sin(2 * np.pi * ph * k) / k * e ** (1 + 0.3 * k)
    return out * v * 0.5


INST = dict(pluck=i_pluck, mandolin=i_mandolin, guitar=i_guitar, bass=i_bass, synth_bass=i_synth_bass,
            accordion=i_accordion, flute=i_flute, musicbox=i_musicbox, bell=i_bell, pad=i_pad,
            strings=i_strings, brass=i_brass)


# ------------------------------------------------------------------ percussion
def p_kick(v):
    return drive(sine(np.geomspace(120, 45, n(0.35)), 0.35) * env_exp(0.35, 9, 0.001), 1.5) * v


def p_frame(v):
    """Frame drum: low skin + slap."""
    d = 0.4
    skin = sine(np.geomspace(170, 95, n(d)), d) * env_exp(d, 10, 0.001)
    slap = bp(noise(0.05), 400, 2500) * env_exp(0.05, 60)
    return mix(skin, slap * 0.4) * v


def p_rim(v):
    d = 0.08
    return mix(bp(noise(d), 1500, 6000) * env_exp(d, 70), sine(1700, d) * env_exp(d, 90) * 0.4) * v * 0.6


def p_clap(v):
    out = np.zeros(n(0.25))
    for i in range(3):
        place(out, bp(noise(0.02), 900, 5000) * env_exp(0.02, 120), i * 0.011)
    place(out, bp(noise(0.2), 900, 5000) * env_exp(0.2, 20) * 0.5, 0.03)
    return out * v * 0.7


def p_shaker(v):
    d = 0.07
    return bp(noise(d), 5000, 11000) * env_adsr(d, 0.015, 0.01, 0.6, 0.04) * v * 0.35


def p_tamb(v):
    d = 0.18
    jing = mix(*[sine(f, d) * env_exp(d, 25) for f in (5200, 6900, 8100)]) * 0.12
    return mix(bp(noise(d), 6000, 12000) * env_exp(d, 22) * 0.5, jing) * v * 0.5


def p_tom(v):
    d = 0.5
    return drive(mix(sine(np.geomspace(140, 70, n(d)), d) * env_exp(d, 8, 0.001),
                     lp(noise(0.08), 1200) * env_exp(0.08, 40) * 0.4), 1.6) * v


def p_cymbal(v):
    d = 1.4
    return hp(noise(d), 6000) * env_exp(d, 3.5, 0.002) * v * 0.15


PERC = dict(kick=p_kick, frame=p_frame, rim=p_rim, clap=p_clap, shaker=p_shaker, tamb=p_tamb, tom=p_tom,
            cymbal=p_cymbal)


# ================================================================== composition helpers
class Song:
    def __init__(self, name, tonic, scale, bpm, meter, bars, prog, seed):
        self.name, self.tonic, self.scale, self.bpm, self.meter, self.bars = name, tonic, scale, bpm, meter, bars
        self.prog = prog  # list of scale degrees (0-based), one chord per bar, len == bars
        self.beat = 60.0 / bpm
        self.length = bars * meter * self.beat
        self.events = []  # (kind, name, midi_or_None, t, dur, vel, pan, rev)
        self.rng = np.random.default_rng(seed)

    def deg_to_midi(self, deg, octave=0):
        o, i = divmod(deg, 7)
        return self.tonic + 12 * (o + octave) + self.scale[i]

    def chord(self, bar, size=3):
        d = self.prog[bar % len(self.prog)]
        return [d + 2 * i for i in range(size)]

    def chord_pcs(self, bar):
        return {self.deg_to_midi(dg) % 12 for dg in self.chord(bar)}

    def t(self, bar, beat):
        return (bar * self.meter + beat) * self.beat

    def note(self, inst, m, bar, beat, dur_beats, vel, pan=0.0, rev=0.2):
        self.events.append(("n", inst, m, self.t(bar, beat), dur_beats * self.beat, vel, pan, rev))

    def hit(self, perc, bar, beat, vel, pan=0.0, rev=0.1):
        self.events.append(("p", perc, None, self.t(bar, beat), 0, vel, pan, rev))

    # ---------------- parts
    def bass_oompah(self, inst="bass", octave=-2, vel=0.8, pattern="root5", bars=None):
        for b in bars or range(self.bars):
            ch = self.chord(b)
            root = self.deg_to_midi(ch[0], octave)
            fifth = self.deg_to_midi(ch[2], octave)
            if root > self.tonic + 12 * octave + 7:
                root -= 12
                fifth -= 12
            if pattern == "root5":
                if self.meter == 3:
                    self.note(inst, root, b, 0, 1, vel)
                else:
                    self.note(inst, root, b, 0, 1, vel)
                    self.note(inst, fifth if fifth - root < 12 else fifth - 12, b, 2, 1, vel * 0.9)
            elif pattern == "eighths":
                for i in range(self.meter * 2):
                    self.note(inst, root if i % 4 != 3 else fifth - 12 if fifth - 12 > root - 6 else fifth, b, i * 0.5, 0.45,
                              vel * (1.0 if i % 2 == 0 else 0.75))
            elif pattern == "long":
                self.note(inst, root, b, 0, self.meter - 0.1, vel)
            elif pattern == "walk":
                ch_next = self.chord(b + 1)
                target = self.deg_to_midi(ch_next[0], octave)
                if target > self.tonic + 12 * octave + 7:
                    target -= 12
                notes = [root, self.deg_to_midi(ch[1], octave), fifth, target + (1 if target < root else -1)]
                for i, m in enumerate(notes[: self.meter]):
                    while m - root > 9:
                        m -= 12
                    self.note(inst, m, b, i, 0.9, vel * (1 if i == 0 else 0.8))

    def comp_stabs(self, inst="accordion", octave=0, vel=0.5, beats=None, dur=0.45, pan=0.2, bars=None):
        for b in bars or range(self.bars):
            for beat in (beats if beats is not None else ([1, 2] if self.meter == 3 else [1, 3])):
                for dg in self.chord(b):
                    self.note(inst, self.deg_to_midi(dg, octave), b, beat, dur, vel, pan, 0.25)

    def comp_hold(self, inst="pad", octave=0, vel=0.5, pan=0.0, rev=0.4, bars=None, size=3):
        for b in bars or range(self.bars):
            for i, dg in enumerate(self.chord(b, size)):
                self.note(inst, self.deg_to_midi(dg, octave), b, 0, self.meter, vel, pan + (i - 1) * 0.25, rev)

    def arpeggio(self, inst="guitar", octave=0, vel=0.45, step=0.5, pattern=(0, 1, 2, 1), pan=-0.3, bars=None, rev=0.3):
        for b in bars or range(self.bars):
            ch = self.chord(b, 4)
            ms = sorted(self.deg_to_midi(dg, octave) for dg in ch[:3]) + [self.deg_to_midi(ch[0], octave + 1)]
            k = 0
            beat = 0.0
            while beat < self.meter - 1e-6:
                m = ms[pattern[k % len(pattern)]]
                self.note(inst, m, b, beat, step * 1.5, vel * (1.0 if k % 2 == 0 else 0.8), pan, rev)
                beat += step
                k += 1

    def melody(self, inst, octave=1, vel=0.6, pan=0.0, rev=0.25, bars=None, density=0.6, seed=None, harmony=None):
        """Phrase-based melody (8 bars: A A' A cadence), stepwise contour, chord tones on strong beats."""
        rng = np.random.default_rng(seed if seed is not None else self.rng.integers(1 << 30))
        bars = list(bars or range(self.bars))
        if self.meter == 3:
            busy = [[(0, 1), (1, 0.5), (1.5, 0.5), (2, 1)], [(0, 0.5), (0.5, 0.5), (1, 1), (2, 1)],
                    [(0, 1.5), (1.5, 0.5), (2, 1)]]
            calm = [[(0, 2), (2, 1)], [(0, 1), (1, 2)], [(0, 3)], [(0, 1.5), (1.5, 1.5)]]
        else:
            busy = [[(0, 1), (1, 0.5), (1.5, 0.5), (2, 1.5), (3.5, 0.5)], [(0, 0.5), (0.5, 0.5), (1, 1), (2, 1), (3, 1)],
                    [(0, 1.5), (1.5, 0.5), (2, 1), (3, 0.5), (3.5, 0.5)], [(0, 1), (1, 1), (2, 1), (3, 1)]]
            calm = [[(0, 2), (2, 1), (3, 1)], [(0, 1.5), (1.5, 0.5), (2, 2)], [(0, 3), (3, 1)], [(0, 1), (1, 3)]]
        pool = busy if density >= 0.55 else calm
        pick = lambda: pool[rng.integers(len(pool))]
        motif_r = [pick(), pick()]
        if density >= 0.55 and rng.random() < 0.5:
            motif_r[1] = calm[rng.integers(len(calm))]  # breathe at the end of the motif
        def contour(k):
            steps = []
            direction = 1 if rng.random() < 0.5 else -1
            for _ in range(k):
                r = rng.random()
                st = 1 if r < 0.6 else (2 if r < 0.85 else (0 if r < 0.93 else 3))
                if rng.random() < 0.3:
                    direction = -direction
                steps.append(st * direction)
            return steps
        motif_s = [contour(len(r)) for r in motif_r]
        lo, hi = 7 * octave - 1, 7 * octave + 8
        deg = 7 * octave + 2

        def nearest_chord_deg(d, b):
            pcs = self.chord_pcs(b)
            for off in (0, 1, -1, 2, -2, 3, -3):
                if self.deg_to_midi(d + off) % 12 in pcs:
                    return d + off
            return d

        for idx, b in enumerate(bars):
            pos = idx % 8
            if pos == 7:
                r = [(0, self.meter - 0.5)]
                steps = [0]
            elif pos == 6:
                r = motif_r[0]
                steps = [-abs(x) if k > 0 else x for k, x in enumerate(motif_s[0])]  # lead down into cadence
            else:
                r = motif_r[pos % 2]
                steps = motif_s[pos % 2] if pos < 4 or pos % 2 else [-x for x in motif_s[pos % 2]]
            for k, (beat, dur) in enumerate(r):
                if beat >= self.meter:
                    continue
                strong = (beat in (0, 2)) if self.meter == 4 else beat == 0
                if k == 0:
                    deg = nearest_chord_deg(deg, b)
                else:
                    deg += steps[k]
                if pos == 7:
                    deg = int(round(deg / 7.0)) * 7
                elif strong:
                    deg = nearest_chord_deg(deg, b)
                while deg > hi:
                    deg -= 2
                while deg < lo:
                    deg += 2
                m = self.deg_to_midi(deg)
                dur_eff = min(dur, self.meter - beat)
                self.note(inst, m, b, beat, dur_eff * 0.95, vel * (1.0 if strong else 0.82), pan, rev)
                if harmony is not None:
                    self.note(inst, self.deg_to_midi(deg + harmony), b, beat, dur_eff * 0.95, vel * 0.5, -pan, rev)

    def perc_pattern(self, perc, hits, vel=0.7, bars=None, pan=0.0, every=1, humanize=0.008, rev=0.1):
        for b in bars or range(self.bars):
            if b % every:
                continue
            for beat, acc in hits:
                jitter = self.rng.normal(0, humanize)
                self.events.append(("p", perc, None, max(0, self.t(b, beat) + jitter), 0, vel * acc, pan, rev))

    # ---------------- render
    def render(self, rev_size=2.2, rev_decay=2.6, master_lp=16000):
        L = n(self.length)
        tail = n(4.0)
        dry = np.zeros((2, L + tail))
        wet_in = np.zeros((2, L + tail))
        cache = {}
        for kind, name, m, t0, dur, vel, pan, rev in self.events:
            if kind == "n":
                key = (name, m, round(dur, 3))
                if key not in cache:
                    cache[key] = INST[name](midi(m), dur, 1.0)
                x = cache[key] * vel
            else:
                x = PERC[name](1.0) * vel
            # small timing humanize for notes
            i0 = n(t0)
            if i0 >= L:
                i0 -= L
            gl = np.cos((pan + 1) * np.pi / 4)
            gr = np.sin((pan + 1) * np.pi / 4)
            m_ = min(len(x), L + tail - i0)
            dry[0, i0 : i0 + m_] += x[:m_] * gl
            dry[1, i0 : i0 + m_] += x[:m_] * gr
            wet_in[0, i0 : i0 + m_] += x[:m_] * gl * rev
            wet_in[1, i0 : i0 + m_] += x[:m_] * gr * rev
        irL, irR = reverb_ir(rev_size, rev_decay, seed=5, hf=5500)
        wetL = fftconvolve(wet_in[0] + wet_in[1] * 0.3, irL)[: L + tail]
        wetR = fftconvolve(wet_in[1] + wet_in[0] * 0.3, irR)[: L + tail]
        out = dry + np.stack([wetL, wetR]) * 0.9
        # fold the tail back onto the start: seamless loop
        loop = out[:, :L].copy()
        rest = out[:, L:]
        for k in range(0, rest.shape[1], L):
            seg = rest[:, k : k + L]
            loop[:, : seg.shape[1]] += seg
        # master: gentle bus compression + soft clip + level
        loop = np.stack([lp(hp(c, 30), master_lp) for c in loop])
        envl = lp(np.max(np.abs(loop), axis=0), 3)
        ref = np.percentile(envl, 90)
        gain = np.where(envl > ref * 0.7, (ref * 0.7 / np.maximum(envl, 1e-9)) ** 0.35, 1.0)
        loop *= gain
        rms = np.sqrt(np.mean(loop**2))
        loop *= 10 ** (-17 / 20) / rms
        loop = np.tanh(loop * 1.1) / 1.1
        pk = np.max(np.abs(loop))
        if pk > 0.95:
            loop *= 0.95 / pk
        return loop


# ================================================================== the pieces
def noon():
    # D major, bouncy 4/4: mandolin tune, accordion oom-pah, upright bass, shaker + frame drum
    prog = [0, 3, 4, 0, 5, 3, 4, 0] * 2
    s = Song("noon", 62, MAJOR, 116, 4, 16, prog, 101)
    s.bass_oompah("bass", -2, 0.85)
    s.comp_stabs("accordion", 0, 0.32, pan=0.25)
    s.melody("mandolin", 1, 0.55, pan=-0.15, bars=range(0, 8), density=0.75, seed=4)
    s.melody("accordion", 1, 0.42, pan=0.1, bars=range(8, 16), density=0.6, seed=4, harmony=-2)
    s.perc_pattern("shaker", [(i * 0.5, 1.0 if i % 2 else 0.6) for i in range(8)], 0.45, pan=0.35)
    s.perc_pattern("frame", [(0, 1.0), (2, 0.7), (2.5, 0.4)], 0.6)
    s.perc_pattern("tamb", [(1, 0.8), (3, 1.0)], 0.35, pan=-0.3, bars=range(8, 16))
    return s


def golden():
    # G major waltz 3/4: accordion melody, guitar pah-pah, bass oom, flute counter-line later
    prog = [0, 0, 3, 4, 0, 5, 1, 4] * 2
    s = Song("golden_hour", 55, MAJOR, 104, 3, 16, prog, 202)
    s.bass_oompah("bass", -1, 0.8)
    s.comp_stabs("guitar", 0, 0.38, beats=[1, 2], dur=0.6, pan=-0.3)
    s.melody("accordion", 1, 0.45, pan=0.15, density=0.65, seed=21)
    s.melody("flute", 1, 0.3, pan=-0.2, bars=range(8, 16), density=0.35, seed=77)
    s.perc_pattern("tamb", [(1, 0.6), (2, 0.8)], 0.3, pan=0.3)
    s.perc_pattern("frame", [(0, 1.0)], 0.45)
    return s


def dusk():
    # B minor 3/4, slower: flute melody, guitar arpeggios, soft pad, gentle bass
    prog = [0, 5, 2, 6, 0, 3, 4, 4] * 2
    s = Song("dusk", 59, HARM_MINOR, 88, 3, 16, prog, 303)
    s.bass_oompah("bass", -2, 0.7, pattern="long")
    s.arpeggio("guitar", -1, 0.36, 0.5, (0, 1, 2, 3, 2, 1), pan=-0.35)
    s.comp_hold("pad", 0, 0.28, rev=0.5)
    s.melody("flute", 1, 0.42, pan=0.15, density=0.45, seed=33)
    s.perc_pattern("shaker", [(1, 0.6), (2, 0.8)], 0.25, pan=0.4, bars=range(8, 16))
    return s


def night():
    # E minor 4/4, calm: music box over warm pad, plucked bass, rare bells
    prog = [0, 5, 3, 4, 0, 5, 2, 4] * 2
    s = Song("night", 64, MINOR, 76, 4, 16, prog, 404)
    s.comp_hold("pad", -1, 0.3, rev=0.6)
    s.bass_oompah("bass", -2, 0.55, pattern="long")
    s.arpeggio("musicbox", 0, 0.22, 1.0, (0, 2, 1, 3), pan=0.3, rev=0.5)
    s.melody("musicbox", 1, 0.35, pan=-0.2, rev=0.55, density=0.4, seed=41)
    for b in (3, 7, 11, 15):
        s.note("bell", s.deg_to_midi(s.chord(b)[0], 1), b, 0, 2, 0.35, 0.0, 0.7)
    s.perc_pattern("rim", [(3, 0.6)], 0.25, pan=0.3, every=2)
    return s


def night_market():
    # A dorian 4/4, lively: walking bass, accordion + mandolin duet, tambourine/clap, lantern bells
    prog = [0, 3, 0, 3, 6, 3, 4, 0] * 2
    s = Song("night_market", 57, DORIAN, 124, 4, 16, prog, 505)
    s.bass_oompah("bass", -1, 0.8, pattern="walk")
    s.comp_stabs("guitar", 0, 0.3, beats=[0.5, 1.5, 2.5, 3.5], dur=0.3, pan=-0.35)
    s.melody("accordion", 1, 0.45, pan=0.2, bars=range(0, 8), density=0.8, seed=55)
    s.melody("mandolin", 1, 0.5, pan=-0.15, bars=range(8, 16), density=0.8, seed=55, harmony=2)
    s.perc_pattern("frame", [(0, 1.0), (1.5, 0.5), (2, 0.8), (3.5, 0.5)], 0.6)
    s.perc_pattern("clap", [(1, 0.8), (3, 1.0)], 0.35, pan=0.15)
    s.perc_pattern("tamb", [(i * 0.5, 1.0 if i % 2 else 0.5) for i in range(8)], 0.3, pan=0.35)
    for b in range(1, 16, 2):
        s.note("bell", s.deg_to_midi(s.chord(b)[2], 2), b, 3.5, 1, 0.22, -0.4, 0.6)
    return s


def deepest_night():
    # D minor 4/4, tense: pulsing bass eighths, low strings, detuned music box, heartbeat drum
    prog = [0, 0, 5, 5, 3, 3, 4, 4] * 2
    s = Song("deepest_night", 62, HARM_MINOR, 96, 4, 16, prog, 606)
    s.bass_oompah("synth_bass", -2, 0.55, pattern="eighths")
    s.comp_hold("strings", -1, 0.3, rev=0.5)
    s.melody("musicbox", 1, 0.3, pan=0.25, rev=0.6, density=0.4, seed=66)
    s.melody("strings", 1, 0.28, pan=-0.2, rev=0.45, bars=range(8, 16), density=0.3, seed=67)
    s.perc_pattern("frame", [(0, 1.0), (0.5, 0.6), (2, 0.9), (2.5, 0.5)], 0.65)
    s.perc_pattern("rim", [(1, 0.6), (3, 0.8)], 0.25, pan=-0.3, bars=range(8, 16))
    s.perc_pattern("cymbal", [(0, 1.0)], 0.4, every=8)
    return s


def boss():
    # C minor 144: driving bass, toms, brass stabs, string ostinato
    prog = [0, 0, 5, 4, 0, 0, 3, 4] * 2
    s = Song("boss", 48, HARM_MINOR, 144, 4, 16, prog, 707)
    s.bass_oompah("synth_bass", -1, 0.65, pattern="eighths")
    s.arpeggio("strings", 0, 0.3, 0.5, (0, 1, 2, 1), pan=-0.3, rev=0.25)
    for b in range(16):
        for beat in ([0, 1.5, 3] if b % 2 == 0 else [0, 2.5]):
            for dg in s.chord(b):
                s.note("brass", s.deg_to_midi(dg, 0), b, beat, 0.4, 0.38, 0.2, 0.25)
    s.melody("brass", 1, 0.45, pan=-0.1, bars=range(8, 16), density=0.7, seed=71)
    s.perc_pattern("kick", [(0, 1.0), (1.5, 0.7), (2, 0.9), (3.5, 0.6)], 0.75)
    s.perc_pattern("clap", [(1, 0.9), (3, 1.0)], 0.4)
    s.perc_pattern("tom", [(2.5, 0.7), (3, 0.8), (3.5, 1.0)], 0.5, every=4, pan=0.2)
    s.perc_pattern("shaker", [(i * 0.5, 1.0 if i % 2 else 0.6) for i in range(8)], 0.35, pan=0.4)
    s.perc_pattern("cymbal", [(0, 1.0)], 0.6, every=4)
    return s


def menu():
    # D major waltz, gentle: music box + accordion pad, soft guitar
    prog = [0, 4, 5, 3, 0, 4, 3, 4] * 2
    s = Song("menu", 62, MAJOR, 92, 3, 16, prog, 808)
    s.bass_oompah("bass", -2, 0.6)
    s.comp_stabs("guitar", -1, 0.3, beats=[1, 2], dur=0.6, pan=-0.3)
    s.melody("musicbox", 1, 0.4, pan=0.15, rev=0.45, density=0.55, seed=81)
    s.comp_hold("accordion", 0, 0.12, rev=0.4, bars=range(8, 16))
    return s


PHRYGIAN = [0, 1, 3, 5, 7, 8, 10]


def stand():
    # 0.39 Last Stand: D phrygian 4/4, slow and heavy: low string drone, pulsing synth bass, a tolling bell,
    # a sparse dark music-box line and a heartbeat frame drum
    prog = [0, 0, 1, 1, 5, 5, 6, 0] * 2
    s = Song("stand", 50, PHRYGIAN, 84, 4, 16, prog, 909)
    s.comp_hold("strings", -1, 0.34, rev=0.6)
    s.bass_oompah("synth_bass", -2, 0.5, pattern="eighths")
    s.melody("strings", 0, 0.26, pan=-0.2, rev=0.5, density=0.3, seed=91)
    s.melody("musicbox", 1, 0.22, pan=0.25, rev=0.65, bars=range(8, 16), density=0.35, seed=92)
    for b in range(0, 16, 2):
        s.note("bell", s.deg_to_midi(s.chord(b)[0], -1), b, 0, 3, 0.4, 0.0, 0.75)
    s.perc_pattern("frame", [(0, 1.0), (0.5, 0.55), (2, 0.85), (2.5, 0.45)], 0.6)
    s.perc_pattern("tom", [(3, 0.7), (3.5, 0.9)], 0.4, every=4, pan=-0.2, bars=range(8, 16))
    s.perc_pattern("cymbal", [(0, 1.0)], 0.3, every=8)
    return s


def stand_boss():
    # 0.39 Last Stand boss minute: C# phrygian 138, war drums, low brass stabs, string ostinato
    prog = [0, 0, 1, 0, 5, 5, 6, 1] * 2
    s = Song("stand_boss", 49, PHRYGIAN, 138, 4, 16, prog, 919)
    s.bass_oompah("synth_bass", -1, 0.65, pattern="eighths")
    s.arpeggio("strings", 0, 0.3, 0.5, (0, 1, 0, 2), pan=-0.3, rev=0.3)
    for b in range(16):
        for beat in ([0, 0.75, 2] if b % 2 == 0 else [0, 2.5, 3]):
            for dg in s.chord(b):
                s.note("brass", s.deg_to_midi(dg, -1), b, beat, 0.45, 0.4, 0.15, 0.3)
    s.melody("brass", 0, 0.42, pan=-0.1, bars=range(8, 16), density=0.6, seed=93)
    s.perc_pattern("kick", [(0, 1.0), (0.75, 0.7), (2, 1.0), (2.75, 0.6)], 0.8)
    s.perc_pattern("tom", [(1, 0.6), (3, 0.8), (3.5, 1.0)], 0.55, pan=0.2)
    s.perc_pattern("frame", [(i * 0.5, 1.0 if i % 2 == 0 else 0.5) for i in range(8)], 0.3, pan=-0.35)
    s.perc_pattern("cymbal", [(0, 1.0)], 0.55, every=4)
    return s


SONGS = dict(noon=noon, golden_hour=golden, dusk=dusk, night=night, night_market=night_market,
             deepest_night=deepest_night, boss=boss, menu=menu,
             stand=stand, stand_boss=stand_boss)


def build(outdir, names=None):
    os.makedirs(outdir, exist_ok=True)
    for name, fn in SONGS.items():
        if names and name not in names:
            continue
        s = fn()
        y = s.render()
        path = os.path.join(outdir, f"music_{name}.wav")
        write_wav(path, y, stereo=True)
        print(f"{name:15s} {s.length:5.1f}s  {len(s.events)} events")


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else "out_music", sys.argv[2:])
