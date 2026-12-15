"""Render a 30 s "busy Last Stand wave" with the game's mixing rules, for listening tests.

    python tools/audio/cc0/wave_mix.py BANK OUT.wav [--old OLD_SFX_DIR]

BANK = folder with the Last Stand WAVs (audio/sfx_ls). With --old, renders the same script with the
0.43 sounds (audio/sfx, with Sfx.TRIM and the old pitches) for a before / after comparison.
Mixing copies scripts/sfx.gd: stacked copies -2.5 dB each (120 ms window), voice caps, BIG cues
duck the rest by 5 dB, a -1 dB limiter at the end.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import dsp  # noqa: E402

SR = dsp.SR
BIG = {"special_ballista", "special_bell", "special_mortar", "special_coil", "boss_intro", "boss_roar", "boss_kill",
       "wave_start", "wave_clear", "victory", "defeat", "set_bonus", "core_hit", "tower_wreck", "elite_kill"}
MAX_SAME = {"hit": 3, "kill": 4, "coin": 3, "lens_tick": 2, "tower_hit": 3}
OLD_TRIM = {"shoot": -9.0, "zap": -9.0, "pulse": -7.0, "lob": -6.0, "hit": -5.0, "kill": -3.0, "coin": -5.0,
            "swoop": -6.0, "thump": -4.0, "ready": -4.0}
# new name -> (old name, old pitch) for the before render
OLD_MAP = {"shot_ballista": ("shoot", 1.0), "shot_bell": ("pulse", 1.0), "shot_mortar": ("lob", 1.0),
           "shot_coil": ("zap", 1.0), "shot_prism": (None, 1.0), "shot_spore": (None, 1.0), "shot_winch": (None, 1.0),
           "shot_cds": (None, 1.0), "lens_tick": ("thump", 1.6), "tower_hit": (None, 1.0), "tower_wreck": ("boom", 0.8)}


def script(seed: int = 7) -> list[tuple[float, str, float]]:
    """(time, sound, pitch) events of a busy wave: 6 towers, lens on a crowd, kills, coins, a special, an elite."""
    r = np.random.default_rng(seed)
    ev: list[tuple[float, str, float]] = [(0.2, "wave_start", 1.1)]
    t = 2.5
    hits = 0
    while t < 28.0:   # lens ticks every 0.25 s, climbing pitch while they keep hitting
        hits = hits + 1 if r.random() < 0.85 else 0
        ev.append((t, "lens_tick", 1.0 + min(hits, 10) * 0.03))
        t += 0.25
    for kind, every, start in [("shot_ballista", 0.9, 3.0), ("shot_bell", 1.6, 3.4), ("shot_mortar", 2.2, 4.0),
                               ("shot_coil", 1.1, 3.2), ("shot_prism", 0.5, 5.0), ("shot_winch", 2.5, 6.0)]:
        t = start
        while t < 28.0:
            ev.append((t + r.uniform(-0.05, 0.05), kind, 1.0))
            t += every
    t = 3.6
    while t < 27.5:   # hits land
        ev.append((t, "hit", r.uniform(0.9, 1.1)))
        t += r.uniform(0.12, 0.35)
    t = 4.5
    while t < 27.5:   # kills, bursts in the middle
        n = 1 if t < 12 or t > 20 else int(r.integers(1, 4))
        for k in range(n):
            ev.append((t + k * 0.04, "kill", r.uniform(0.9, 1.15)))
            ev.append((t + k * 0.04 + 0.35, "coin", 1.0))
        t += r.uniform(0.35, 0.9)
    for t in [9.0, 9.6, 10.4, 16.2, 16.9]:
        ev.append((t, "tower_hit", 1.0))
    ev += [(13.0, "special_bell", 1.0), (18.5, "elite_kill", 1.0), (21.0, "core_hit", 1.0), (22.5, "special_mortar", 1.0),
           (24.0, "tower_wreck", 1.0), (28.6, "wave_clear", 1.1)]
    return sorted(ev)


def load_bank(d: Path, name: str) -> list[np.ndarray]:
    out = []
    for suf in ["", "_2", "_3", "_4", "_5", "_6"]:
        p = d / (name + suf + ".wav")
        if p.exists():
            out.append(dsp.load(p))
    return out


def render(bank: Path, out: Path, old: bool) -> None:
    r = np.random.default_rng(3)
    mix = np.zeros(int(31.0 * SR), np.float32)
    duck = np.zeros_like(mix)
    big_mix = np.zeros_like(mix)
    cache: dict[str, list[np.ndarray]] = {}
    stack: dict[str, tuple[int, float]] = {}
    playing: dict[str, list[tuple[float, float]]] = {}
    last_var: dict[str, int] = {}
    for t, name, pitch in script():
        gain = 0.0
        src = name
        if old:
            o, op = OLD_MAP.get(name, (name, 1.0))
            if o is None:
                continue
            if name == "lens_tick":   # 0.43: thump at 1.5 + 0.05 per hit
                pitch = 1.5 + (pitch - 1.0) / 0.03 * 0.05
            else:
                pitch *= op
            src = o
            gain = OLD_TRIM.get(src, 0.0)
        if src not in cache:
            cache[src] = load_bank(bank, src)
        vs = cache[src]
        if not vs:
            continue
        k = int(r.integers(len(vs)))
        if len(vs) > 2 and k == last_var.get(src, -1):
            k = (k + 1) % len(vs)
        last_var[src] = k
        x = dsp.pitch(vs[k], pitch * r.uniform(0.96, 1.04))
        if not old:
            c, t0 = stack.get(name, (0, -10.0))
            if t - t0 > 0.12:
                c, t0 = 0, t
            c += 1
            stack[name] = (c, t0)
            gain += max(-9.0, -2.5 * (c - 1))
            alive = [(a, b) for a, b in playing.get(name, []) if b > t]
            if len(alive) >= MAX_SAME.get(name, 4):   # voice cap: the oldest copy is cut (approximated: dropped from the list)
                alive.pop(0)
            playing[name] = alive + [(t, t + len(x) / SR)]
        a = int(t * SR)
        b = min(len(mix), a + len(x))
        target = big_mix if (not old and name in BIG) else mix
        target[a:b] += x[: b - a] * dsp.db(gain)
        if not old and name in BIG:
            duck[a: min(len(duck), a + int(0.18 * SR))] = 1.0
    if not old:   # ducking envelope: instant down, 0.35 s release
        env = np.zeros_like(duck)
        v = 0.0
        rel = 1.0 / (0.35 * SR)
        for i in range(len(duck)):
            v = 1.0 if duck[i] > 0 else max(0.0, v - rel)
            env[i] = v
        mix = mix * dsp.db(-5.0 * 1.0) ** env + big_mix
    # limiter (simple look-ahead-free peak follower)
    g = np.ones_like(mix)
    pk = np.maximum.accumulate(np.abs(mix)) * 0 + np.abs(mix)
    ceil = dsp.db(-1.0)
    gain = 1.0
    for i in range(len(mix)):
        need = ceil / pk[i] if pk[i] > ceil else 1.0
        gain = min(need, gain + (1.0 - gain) * 0.0005)
        g[i] = gain
    dsp.save(out, mix * g)


if __name__ == "__main__":
    old = "--old" in sys.argv
    args = [a for a in sys.argv[1:] if a != "--old"]
    render(Path(args[0]), Path(args[1]), old)
