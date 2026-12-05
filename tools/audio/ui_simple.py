"""chud-run UI sounds, round 2 (0.30): simple and satisfying (jan: round 1 was "doing too much").
Original, synthesised from maths. Every sound is one to four short dry hits, no melodies, no long tails.

  pop    - Soft Pop: round bubbly bloops
  thock  - Thock: deep tactile key presses
  wood   - Wood Tap: dry little wood blocks
  tink   - Glass Tink: tiny clear glass taps
All in D major pentatonic.

Run: python3 ui_simple.py OUTDIR [set ...]  -> OUTDIR/<set>/<sound>.wav
"""
import sys, os
import numpy as np
from synth import SR, T, n, midi, lp, hp, bp, mix, place, reverb_mono, normalize, trim_tail, fade, write_wav
from ui_sets import modal, soft_env, rnoise, silence, cap

R = np.random.default_rng(31)


def nz(d, seed):
    return np.random.default_rng(seed).uniform(-1, 1, n(d))


# ------------------------------------------------------------------ sets
class Pop:
    key = "pop"
    name = "Soft Pop"
    blurb = "Round little bloops, like popping bubble wrap"

    @staticmethod
    def hit(m, v=1.0, d=0.14):
        f = midi(m - 12)
        t = T(d)
        fr = f * (1 + 0.9 * np.exp(-t * 90))         # quick downward blip = the "pop"
        ph = np.cumsum(fr) / SR
        x = np.sin(2 * np.pi * ph) * soft_env(d, 0.002, 30)
        x += 0.25 * np.sin(4 * np.pi * ph) * soft_env(d, 0.002, 60)
        return x * v

    @staticmethod
    def tick(v=1.0):
        return Pop.hit(93, 0.35 * v, 0.05)

    @staticmethod
    def low(v=1.0):
        return lp(Pop.hit(57, 1.0, 0.2), 1100) * v

    wet = 0.06


class Thock:
    key = "thock"
    name = "Thock"
    blurb = "Deep, tactile key presses, like a nice keyboard"

    @staticmethod
    def hit(m, v=1.0, d=0.12):
        f = midi(m - 24)  # hollow body tuned low
        body = modal(f, d, [1.0, 2.3, 3.6], [1.0, 0.35, 0.12], [45, 70, 110], 0.0008)
        clk = lp(bp(nz(0.012, m), 1200, 5000), 6000) * soft_env(0.012, 0.0003, 400) * 0.5
        return mix(body, clk) * v

    @staticmethod
    def tick(v=1.0):
        return lp(bp(nz(0.008, 3), 1800, 5000), 6000) * soft_env(0.008, 0.0003, 600) * 0.6 * v

    @staticmethod
    def low(v=1.0):
        body = modal(95.0, 0.16, [1.0, 2.1, 3.3], [1.0, 0.4, 0.15], [32, 50, 80], 0.001)
        clk = lp(nz(0.02, 9), 1500) * soft_env(0.02, 0.0005, 150) * 0.5
        return mix(body, clk) * v

    wet = 0.04


class Wood:
    key = "wood"
    name = "Wood Tap"
    blurb = "Dry little wood blocks and marimba taps"

    @staticmethod
    def hit(m, v=1.0, d=0.16):
        f = midi(m - 12)
        x = modal(f, d, [1.0, 3.93, 2.0], [1.0, 0.2, 0.05], [26, 70, 40], 0.001)
        mallet = lp(nz(0.01, m), 2500) * soft_env(0.01, 0.0005, 400) * 0.2
        return mix(x, mallet) * v

    @staticmethod
    def tick(v=1.0):
        return modal(1500.0, 0.03, [1.0, 2.6], [1.0, 0.2], [180, 260], 0.0005) * 0.5 * v

    @staticmethod
    def low(v=1.0):
        x = modal(140.0, 0.2, [1.0, 1.6, 2.5], [1.0, 0.3, 0.1], [28, 40, 60], 0.0012)
        return mix(x, lp(nz(0.02, 4), 900) * soft_env(0.02, 0.0005, 150) * 0.3) * v

    wet = 0.06


class Tink:
    key = "tink"
    name = "Glass Tink"
    blurb = "Tiny clear glass taps, the lightest and brightest"

    @staticmethod
    def hit(m, v=1.0, d=0.2):
        f = midi(m)
        return modal(f, d, [1.0, 2.76], [1.0, 0.12], [20, 45], 0.0008) * v

    @staticmethod
    def tick(v=1.0):
        return modal(midi(98), 0.04, [1.0], [1.0], [110], 0.0005) * 0.35 * v

    @staticmethod
    def low(v=1.0):
        th = modal(110.0, 0.14, [1.0, 2.0], [1.0, 0.2], [35, 60], 0.001)
        return mix(th, Tink.hit(74, 0.25, 0.15)) * v

    wet = 0.08


SETS = [Pop, Thock, Wood, Tink]


# ------------------------------------------------------------------ gestures: 1-4 short hits each
def hits(S, notes, gap, v=1.0, d=None):
    out = silence(gap * len(notes) + 0.35)
    for i, m in enumerate(notes):
        place(out, S.hit(m, v) if d is None else S.hit(m, v, d), i * gap)
    return out


def flick(seed=5):
    d = 0.05
    return lp(bp(nz(d, seed), 1500, 4500), 5000) * soft_env(d, 0.004, 70) * 0.35


def g(S, name):
    if name == "ui_hover":
        return S.tick(0.8)
    if name == "ui_click":
        return S.hit(81, 0.8)
    if name == "pick":
        return hits(S, [81, 86], 0.06)
    if name == "menu_open":
        return mix(S.hit(78, 0.8), S.tick(0.5))
    if name == "menu_close":
        return S.hit(71, 0.7)
    if name == "denied":
        out = silence(0.3)
        place(out, lp(S.low(0.9), 1200), 0)
        place(out, lp(S.low(0.7), 1100), 0.09)
        return out
    if name == "card_deal":
        out = silence(0.15)
        place(out, flick(), 0)
        place(out, S.tick(0.7), 0.035)
        return out
    if name == "reroll":
        out = silence(0.35)
        place(out, flick(6), 0)
        place(out, S.hit(83, 0.6), 0.05)
        return out
    if name == "freeze":
        return Tink.hit(90, 0.6) if S is not Tink else S.hit(93, 0.7)
    if name == "reveal_rare":
        return hits(S, [81, 86, 90], 0.07, 0.8)
    if name == "reveal_mythic":
        out = hits(S, [78, 81, 86, 90], 0.065, 0.85)
        place(out, S.low(0.5), 0)
        return out
    if name == "set_bonus":
        return hits(S, [74, 78, 81], 0.05, 0.85)
    if name == "place":
        out = silence(0.35)
        place(out, S.low(1.0), 0)
        place(out, S.hit(69, 0.35), 0.03)
        return out
    if name == "move":
        return S.low(0.6)
    if name == "sell":
        return hits(S, [86, 81], 0.06, 0.85)
    if name == "upgrade":
        out = hits(S, [81, 88], 0.06)
        place(out, S.low(0.35), 0)
        return out
    if name == "overcharge":
        out = hits(S, [81, 86, 93], 0.05)
        place(out, S.low(0.5), 0)
        return out
    if name == "tally":
        return S.tick(1.0)
    if name == "wave_start":
        out = silence(0.6)
        place(out, S.low(1.0), 0)
        place(out, S.hit(74, 0.8, 0.3), 0.12)
        return out
    if name == "wave_clear":
        return hits(S, [74, 78, 81, 86], 0.07, 0.85, 0.3)
    if name == "victory":
        out = hits(S, [74, 78, 81], 0.09, 0.8, 0.3)
        for m in [74, 81, 86]:
            place(out, S.hit(m, 0.55, 0.6), 0.3)
        out = np.concatenate([out, silence(0.4)])
        return out
    if name == "defeat":
        out = hits(S, [81, 76, 71], 0.16, 0.7, 0.35)
        place(out, S.low(0.8), 0.48)
        return lp(out, 3000)
    raise KeyError(name)


# name: peak, longest
SOUNDS = {
    "ui_hover": (0.13, 0.08), "ui_click": (0.4, 0.2), "pick": (0.55, 0.4), "menu_open": (0.45, 0.25),
    "menu_close": (0.4, 0.25), "denied": (0.5, 0.35), "card_deal": (0.35, 0.18), "reroll": (0.45, 0.35),
    "freeze": (0.4, 0.3), "reveal_rare": (0.55, 0.6), "reveal_mythic": (0.65, 0.7), "set_bonus": (0.55, 0.5),
    "place": (0.65, 0.35), "move": (0.45, 0.3), "sell": (0.5, 0.4), "upgrade": (0.6, 0.45),
    "overcharge": (0.65, 0.5), "tally": (0.3, 0.08), "wave_start": (0.7, 0.6), "wave_clear": (0.65, 0.8),
    "victory": (0.75, 1.4), "defeat": (0.7, 1.2),
}
LONG = {"wave_start", "wave_clear", "victory", "defeat", "reveal_mythic", "reveal_rare"}


def loud(x):
    """RMS (dB) over the loudest 60 ms: how big a short hit feels."""
    w = n(0.06)
    if len(x) <= w:
        return 10 * np.log10(np.mean(x ** 2) + 1e-12)
    c = np.convolve(x ** 2, np.ones(w) / w, "valid")
    return 10 * np.log10(np.max(c) + 1e-12)


def render(S, name):
    peak, longest = SOUNDS[name]
    x = g(S, name)
    x = reverb_mono(x, S.wet * (2.0 if name in LONG else 1.0), 0.4, 9.0, 5000)
    x = hp(x, 60)
    x = trim_tail(x, 3e-4)
    x = cap(x, longest)
    return fade(x, 0.0003, 0.01)


def build(outdir, only_sets=None):
    # Soft Pop at the listed peaks sets the loudness; the other sets match it (peak-limited to 0.95).
    ref = {name: loud(normalize(render(Pop, name), SOUNDS[name][0])) for name in SOUNDS}
    for S in SETS:
        if only_sets and S.key not in only_sets:
            continue
        d = os.path.join(outdir, S.key)
        os.makedirs(d, exist_ok=True)
        for name in SOUNDS:
            x = render(S, name)
            x = x * 10 ** ((ref[name] - loud(x)) / 20)
            lim = {"ui_hover": 0.3, "tally": 0.45}.get(name, 0.95)
            if np.max(np.abs(x)) > lim:
                x = normalize(x, lim)
            write_wav(os.path.join(d, name + ".wav"), x)
        print("built", S.key)


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else "out_ui2", sys.argv[2:] or None)
