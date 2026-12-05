"""chud-run UI sound sets (0.30). Original, synthesised from maths (no samples).

Four style sets share one gesture plan so they can be mixed per sound:
  gilded  - Gilded Chime: small warm gold bells and glass, airy hall
  wood    - Soft Wood: marimba / kalimba bars, wood-block taps, small room
  felt    - Paper & Felt: felt-muted piano, paper flicks and card slides, very soft
  harp    - Storybook Harp: plucked harp + celesta, glissandi, lush hall
Everything sits in D major pentatonic (D E F# A B) so it agrees with the music.

Run: python3 ui_sets.py OUTDIR [set ...]  -> OUTDIR/<set>/<sound>.wav
"""
import sys, os
import numpy as np
from synth import SR, T, n, midi, sine, noise, env_exp, env_adsr, fade, lp, hp, bp, bp_sweep, mix, place, \
    reverb_mono, normalize, trim_tail, write_wav

R = np.random.default_rng(23)

# D major pentatonic helpers (MIDI). D5 = 74.
PENT = [62, 64, 66, 69, 71, 74, 76, 78, 81, 83, 86, 88, 90, 93, 95, 98]


# ------------------------------------------------------------------ building blocks
def soft_env(d, attack, decay):
    """Exponential decay with a smooth (raised-cosine) attack: no clicks."""
    t = T(d)
    a = np.where(t < attack, 0.5 - 0.5 * np.cos(np.pi * np.clip(t / max(attack, 1e-5), 0, 1)), 1.0)
    return a * np.exp(-t * decay)


def modal(f, d, ratios, amps, decays, attack=0.0015):
    """Sum of damped sine partials (bars, bells, blocks)."""
    t = T(d)
    out = np.zeros(len(t))
    for r, a, k in zip(ratios, amps, decays):
        fr = f * r
        if fr >= SR * 0.45 or a == 0:
            continue
        out += a * np.sin(2 * np.pi * fr * t + r) * np.exp(-t * k)
    a_n = n(attack)
    if a_n > 1:
        out[:a_n] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, a_n))
    return out


def rnoise(d, seed=None):
    g = np.random.default_rng(seed) if seed is not None else R
    return g.uniform(-1, 1, n(d))


def silence(d):
    return np.zeros(n(d))


def room(x, wet, d=0.9, decay=5.0, hf=6000):
    return reverb_mono(x, wet, d, decay, hf)


# ------------------------------------------------------------------ instruments
# Each set gives: note(m, d, v), tap(v), air(d, up), body(v), sparkle(m, v), hall(x)

class Gilded:
    key = "gilded"
    name = "Gilded Chime"
    blurb = "Small warm gold bells and glass, a soft airy hall. Matches the gold frames."

    @staticmethod
    def note(m, d=0.9, v=1.0):
        f = midi(m)
        # warm handbell: strong fundamental, hum below, inharmonic upper partials die fast
        x = modal(f, d, [1.0, 0.5, 2.0, 2.76, 4.07, 5.43],
                  [1.0, 0.18, 0.35, 0.22, 0.10, 0.05],
                  [3.5 / d * 1.2, 4.0, 7.0, 11.0, 16.0, 24.0], attack=0.002)
        strike = hp(rnoise(0.01), 3000) * soft_env(0.01, 0.0005, 500) * 0.08
        return mix(x, strike) * v

    @staticmethod
    def tap(v=1.0):
        # tiny glass tink
        return modal(midi(98), 0.12, [1, 2.32, 4.25], [0.5, 0.2, 0.08], [40, 60, 90], 0.0008) * v

    @staticmethod
    def air(d=0.25, up=True):
        nz = bp_sweep(rnoise(d), 1400 if up else 4200, 4200 if up else 1400, 1.6)
        return lp(nz, 5000) * env_adsr(d, d * 0.45, d * 0.2, 0.5, d * 0.35) * 0.3

    @staticmethod
    def body(v=1.0):
        # soft low bell "dong" plus a felt thump
        x = modal(midi(50), 0.7, [1.0, 2.0, 2.92, 4.1], [1.0, 0.3, 0.12, 0.05], [7, 10, 16, 22], 0.003)
        th = lp(rnoise(0.06), 400) * soft_env(0.06, 0.002, 60) * 0.6
        return mix(x * 0.8, th) * v

    @staticmethod
    def sparkle(m=93, v=1.0):
        return modal(midi(m), 0.6, [1, 2.76, 5.4], [0.6, 0.2, 0.06], [6, 12, 20], 0.001) * v

    @staticmethod
    def hall(x, amt=1.0):
        return room(x, 0.32 * amt, 1.4, 3.6, 7000)


class Wood:
    key = "wood"
    name = "Soft Wood"
    blurb = "Marimba and kalimba bars, rounded wood-block taps, a small warm room."

    @staticmethod
    def note(m, d=0.6, v=1.0):
        f = midi(m)
        # marimba bar: 1, ~3.9, ~9.2 partials, uppers die fast; slight mallet thump
        x = modal(f, d, [1.0, 3.93, 9.2, 2.0], [1.0, 0.28, 0.06, 0.05], [5.5 + f / 400, 22, 50, 12], 0.0015)
        mallet = lp(rnoise(0.015), 1800) * soft_env(0.015, 0.0008, 300) * 0.25
        return mix(x, mallet) * v

    @staticmethod
    def tap(v=1.0):
        # small rounded wood block
        f = 1250.0
        x = modal(f, 0.08, [1.0, 2.57, 4.1], [1.0, 0.25, 0.08], [70, 120, 200], 0.0006)
        return x * v * 0.8

    @staticmethod
    def air(d=0.25, up=True):
        # soft brushed rattle: a few wooden ticks spread out
        out = silence(d)
        k = 5
        for i in range(k):
            at = (i / k) * d * 0.8
            f = 900 + (i if up else k - i) * 140
            place(out, modal(f, 0.05, [1, 2.6], [1, 0.2], [110, 180], 0.0006) * (0.25 + 0.1 * i / k), at)
        return out

    @staticmethod
    def body(v=1.0):
        # hollow low wooden thunk (box drum)
        x = modal(130.0, 0.35, [1.0, 1.58, 2.4, 3.9], [1.0, 0.35, 0.15, 0.06], [16, 24, 34, 60], 0.0015)
        th = lp(rnoise(0.03), 900) * soft_env(0.03, 0.001, 120) * 0.35
        return mix(x, th) * v

    @staticmethod
    def sparkle(m=93, v=1.0):
        # kalimba tine: almost pure, slight bright 2nd mode
        f = midi(m)
        return modal(f, 0.5, [1.0, 5.9], [0.8, 0.12], [8, 40], 0.001) * v

    @staticmethod
    def hall(x, amt=1.0):
        return room(x, 0.16 * amt, 0.6, 7.0, 5000)


class Felt:
    key = "felt"
    name = "Paper & Felt"
    blurb = "Felt-muted piano, paper flicks and card slides. The quietest, most understated set."

    @staticmethod
    def note(m, d=0.7, v=1.0):
        f = midi(m)
        ks = range(1, 9)
        ratios = [k * np.sqrt(1 + 0.0004 * k * k) for k in ks]
        amps = [1.0, 0.45, 0.22, 0.12, 0.06, 0.03, 0.015, 0.008]
        decs = [3.8 + f / 500 + 1.5 * k for k in ks]
        x = modal(f, d, ratios, amps, decs, attack=0.004)
        x = lp(x, 2200)
        hammer = lp(rnoise(0.02), 700) * soft_env(0.02, 0.001, 150) * 0.2
        return mix(x, hammer) * v

    @staticmethod
    def tap(v=1.0):
        # paper flick: short bright noise snap
        d = 0.04
        x = lp(bp(rnoise(d), 1500, 5000), 4500) * soft_env(d, 0.0008, 140)
        return x * v * 0.55

    @staticmethod
    def air(d=0.25, up=True):
        # card sliding over paper: grainy band noise
        nz = rnoise(d)
        grain = np.clip(lp(rnoise(d), 60) * 6 + 0.6, 0.2, 1.0)
        x = bp_sweep(nz, 1500 if up else 3500, 3500 if up else 1500, 1.0) * grain
        return lp(x, 4200) * env_adsr(d, d * 0.3, d * 0.2, 0.7, d * 0.45) * 0.45

    @staticmethod
    def body(v=1.0):
        # cardboard box set down on felt
        x = modal(165.0, 0.22, [1.0, 1.9, 2.7], [1.0, 0.3, 0.1], [22, 34, 50], 0.002)
        th = lp(rnoise(0.05), 600) * soft_env(0.05, 0.002, 70) * 0.5
        return lp(mix(x * 0.8, th), 1500) * v

    @staticmethod
    def sparkle(m=93, v=1.0):
        return Felt.note(m, 0.5, 0.7 * v)

    @staticmethod
    def hall(x, amt=1.0):
        return room(x, 0.14 * amt, 0.7, 6.0, 4000)


class Harp:
    key = "harp"
    name = "Storybook Harp"
    blurb = "Plucked harp with celesta on top, glissandi for menus, a lush hall. Fairy-tale feel."

    @staticmethod
    def note(m, d=0.9, v=1.0):
        f = midi(m)
        p = 0.27  # pluck position
        ks = range(1, 13)
        amps = [abs(np.sin(np.pi * k * p)) / k ** 1.15 for k in ks]
        decs = [2.6 + f / 600 + 0.9 * k * k ** 0.5 for k in ks]
        x = modal(f, d, list(ks), amps, decs, attack=0.0012)
        x = lp(x, 6000)
        pick = bp(rnoise(0.008), 1500, 5000) * soft_env(0.008, 0.0005, 600) * 0.06
        return mix(x, pick) * v

    @staticmethod
    def tap(v=1.0):
        # muted string tick
        f = midi(86)
        x = modal(f, 0.07, [1, 2, 3], [1, 0.4, 0.15], [55, 80, 110], 0.0008)
        return x * v * 0.6

    @staticmethod
    def air(d=0.25, up=True):
        # tiny harp glissando
        notes = [74, 76, 78, 81, 83, 86, 88] if up else [88, 86, 83, 81, 78, 76, 74]
        out = silence(d + 0.5)
        step = d / len(notes)
        for i, m in enumerate(notes):
            place(out, Harp.note(m, 0.5, 0.22 + 0.04 * (i if up else len(notes) - i) / len(notes)), i * step)
        return out

    @staticmethod
    def body(v=1.0):
        # low plucked string plus a soft frame-drum touch
        x = Harp.note(50, 0.8, 0.9)
        dr = modal(95.0, 0.25, [1.0, 1.6], [1.0, 0.3], [18, 30], 0.002) * 0.5
        return mix(x, dr) * v

    @staticmethod
    def sparkle(m=93, v=1.0):
        # celesta: sine + 4th harmonic, quick bright decay
        f = midi(m)
        return modal(f, 0.6, [1.0, 4.0, 3.0], [0.7, 0.2, 0.05], [7, 18, 14], 0.001) * v

    @staticmethod
    def hall(x, amt=1.0):
        return room(x, 0.3 * amt, 1.5, 3.2, 6500)


SETS = [Gilded, Wood, Felt, Harp]


# ------------------------------------------------------------------ gestures (shared plan)
def seq(S, notes, gap, d=0.8, v=1.0, out_d=None, fn=None):
    fn = fn or S.note
    out = silence(out_d or (gap * len(notes) + d))
    for i, m in enumerate(notes):
        place(out, fn(m, d, v), i * gap)
    return out


def g_hover(S):
    if S is Felt:
        return S.tap(0.35)
    if S is Wood:
        return S.tap(0.4) * 0.7
    return S.sparkle(98, 0.25)[: n(0.18)]


def g_click(S):
    out = silence(0.4)
    place(out, S.tap(0.6), 0)
    place(out, S.note(86, 0.35, 0.5), 0.004)
    return S.hall(out, 0.5)


def g_pick(S):
    # confirm: up a fourth, A5 -> D6
    out = silence(0.8)
    place(out, S.tap(0.4), 0)
    place(out, S.note(81, 0.5, 0.6), 0)
    place(out, S.note(86, 0.7, 0.75), 0.07)
    return S.hall(out, 0.7)


def g_menu_open(S):
    out = silence(0.9)
    place(out, S.air(0.18, True) * 0.7, 0)
    for i, m in enumerate([74, 78, 81]):
        place(out, S.note(m, 0.55, 0.45 + 0.1 * i), 0.05 + i * 0.045)
    return S.hall(out, 0.7)


def g_menu_close(S):
    out = silence(0.7)
    place(out, S.air(0.14, False) * 0.55, 0)
    for i, m in enumerate([81, 74]):
        place(out, S.note(m, 0.45, 0.5 - 0.08 * i), 0.03 + i * 0.05)
    return S.hall(out, 0.6)


def g_denied(S):
    # soft "nuh-uh": two low, damped notes falling a semitone, no buzz
    out = silence(0.45)
    place(out, S.tap(0.35), 0)
    a = S.note(57, 0.18, 0.8) * soft_env(0.18, 0.001, 18)
    b = S.note(56, 0.24, 0.7) * soft_env(0.24, 0.001, 14)
    place(out, lp(a, 1600), 0.0)
    place(out, lp(b, 1400), 0.11)
    return S.hall(out, 0.3)


def g_card_deal(S):
    out = silence(0.35)
    place(out, S.air(0.12, True) * 0.8, 0)
    place(out, S.tap(0.45), 0.09)
    return S.hall(out, 0.4)


def g_reroll(S):
    out = silence(0.7)
    for i in range(4):
        place(out, S.tap(0.25 + 0.05 * i), i * 0.03)
    place(out, S.air(0.15, True) * 0.5, 0)
    place(out, S.note(78, 0.4, 0.45), 0.13)
    place(out, S.note(83, 0.5, 0.5), 0.18)
    return S.hall(out, 0.6)


def g_reveal_rare(S):
    out = silence(1.5)
    for i, m in enumerate([74, 78, 81, 86]):
        place(out, S.note(m, 0.9, 0.35 + 0.05 * i), i * 0.06)
    for i, m in enumerate([93, 98]):
        place(out, S.sparkle(m, 0.35), 0.28 + i * 0.07)
    return S.hall(out, 1.1)


def g_reveal_mythic(S):
    out = silence(2.4)
    place(out, S.body(0.5), 0)
    for i, m in enumerate([62, 66, 69, 74, 78, 81, 86, 90]):
        place(out, S.note(m, 1.2, 0.28 + 0.03 * i), i * 0.05)
    for m in [74, 78, 81, 86]:
        place(out, S.note(m, 1.6, 0.22), 0.45)
    for i, m in enumerate([93, 98, 102, 105]):
        place(out, S.sparkle(m, 0.28), 0.45 + i * 0.06)
    return S.hall(out, 1.4)


def g_freeze(S):
    # card frozen: high crystalline fall, a hint of frost
    out = silence(0.9)
    for i, m in enumerate([93, 90, 86]):
        place(out, S.sparkle(m, 0.4 - 0.05 * i), i * 0.05)
    frost = bp(rnoise(0.3), 4000, 8000) * env_adsr(0.3, 0.05, 0.05, 0.6, 0.2) * 0.06
    place(out, frost, 0.0)
    return S.hall(out, 1.0)


def g_set_bonus(S):
    # set completed: strum of D major add9
    out = silence(1.4)
    place(out, S.body(0.45), 0)
    for i, m in enumerate([62, 69, 74, 76, 78, 81]):
        place(out, S.note(m, 1.1, 0.33), 0.03 + i * 0.03)
    place(out, S.sparkle(93, 0.3), 0.25)
    return S.hall(out, 1.0)


def g_place(S):
    out = silence(0.6)
    place(out, S.body(0.9), 0)
    place(out, S.tap(0.35), 0.06)
    place(out, S.note(69, 0.4, 0.35), 0.06)
    return S.hall(out, 0.5)


def g_move(S):
    # tower lifted / moved: lighter, up a fifth from place
    out = silence(0.5)
    place(out, S.body(0.45), 0)
    place(out, S.note(76, 0.35, 0.35), 0.03)
    return S.hall(out, 0.5)


def g_sell(S):
    out = silence(0.9)
    place(out, S.tap(0.4), 0)
    for i, m in enumerate([90, 86, 81]):
        place(out, S.sparkle(m, 0.42 - 0.06 * i), 0.02 + i * 0.065)
    place(out, S.body(0.3), 0.18)
    return S.hall(out, 0.7)


def g_upgrade(S):
    out = silence(1.0)
    place(out, S.body(0.35), 0)
    for i, m in enumerate([74, 78, 81, 86]):
        place(out, S.note(m, 0.6, 0.4 + 0.06 * i), 0.02 + i * 0.05)
    place(out, S.sparkle(93, 0.35), 0.22)
    return S.hall(out, 0.8)


def g_overcharge(S):
    # finished tower pushed further: upgrade with a warm low octave and extra glint
    out = silence(1.3)
    place(out, S.body(0.6), 0)
    for i, m in enumerate([62, 69, 74, 81, 86]):
        place(out, S.note(m, 0.8, 0.36 + 0.05 * i), 0.02 + i * 0.05)
    for i, m in enumerate([93, 98]):
        place(out, S.sparkle(m, 0.3), 0.26 + i * 0.06)
    return S.hall(out, 1.0)


def g_tally(S):
    # end screen row counted: tiny tick (pitch rises per row in game)
    return mix(S.tap(0.5), S.note(86, 0.25, 0.25)[: n(0.25)] * soft_env(0.25, 0.001, 14))


def g_wave_start(S):
    # call to action: low body + rising D-A-D motif, firm but not harsh
    out = silence(1.8)
    place(out, S.body(0.9), 0)
    place(out, S.note(62, 1.0, 0.55), 0)
    place(out, S.note(69, 0.9, 0.6), 0.16)
    place(out, S.body(0.6), 0.32)
    place(out, S.note(74, 1.2, 0.7), 0.32)
    place(out, S.note(62, 1.2, 0.35), 0.32)
    return S.hall(out, 1.0)


def g_wave_clear(S):
    out = silence(2.2)
    for i, m in enumerate([69, 74, 78, 81, 86]):
        place(out, S.note(m, 1.1, 0.36 + 0.04 * i), i * 0.07)
    for m in [62, 69, 74, 78]:
        place(out, S.note(m, 1.4, 0.22), 0.4)
    place(out, S.sparkle(93, 0.3), 0.42)
    return S.hall(out, 1.2)


def g_victory(S):
    out = silence(3.6)
    mel = [(74, 0.0), (78, 0.16), (81, 0.32), (86, 0.48), (83, 0.9), (86, 1.08)]
    for m, at in mel:
        place(out, S.note(m, 1.3 if at > 1 else 0.8, 0.5), at)
    place(out, S.body(0.6), 0.0)
    place(out, S.body(0.8), 1.08)
    for m in [50, 57, 62, 66, 69, 74]:
        place(out, S.note(m, 2.2, 0.24), 1.08)
    for i, m in enumerate([93, 98, 102]):
        place(out, S.sparkle(m, 0.3), 1.15 + i * 0.08)
    return S.hall(out, 1.3)


def g_defeat(S):
    # gentle, rueful descent in B minor colour; ends on an open fifth
    out = silence(3.2)
    mel = [(81, 0.0), (78, 0.28), (76, 0.56), (71, 0.9)]
    for m, at in mel:
        place(out, lp(S.note(m, 1.1, 0.5), 2500), at)
    for m in [47, 54, 59, 62]:
        place(out, lp(S.note(m, 2.0, 0.26), 1800), 0.9)
    place(out, S.body(0.6), 0.9)
    return S.hall(out, 1.3)


# name: (gesture, peak, what it is)
SOUNDS = [
    ("ui_hover", g_hover, 0.14, "Mouse moves onto a button"),
    ("ui_click", g_click, 0.4, "Any button pressed"),
    ("pick", g_pick, 0.6, "Confirm: augment picked, runner picked, menu choice"),
    ("menu_open", g_menu_open, 0.55, "Menu / pause / panel opens"),
    ("menu_close", g_menu_close, 0.5, "Menu / panel closes"),
    ("denied", g_denied, 0.55, "Not allowed (no gold, bad spot, full)"),
    ("card_deal", g_card_deal, 0.45, "Draft card slides in (one per card)"),
    ("reroll", g_reroll, 0.55, "Reroll a draft card"),
    ("freeze", g_freeze, 0.5, "Freeze / unfreeze a draft card"),
    ("reveal_rare", g_reveal_rare, 0.6, "Rare draft opens"),
    ("reveal_mythic", g_reveal_mythic, 0.75, "Mythic draft opens"),
    ("set_bonus", g_set_bonus, 0.65, "Augment set bonus reached"),
    ("place", g_place, 0.7, "Tower placed"),
    ("move", g_move, 0.55, "Tower picked up / moved"),
    ("sell", g_sell, 0.6, "Tower sold"),
    ("upgrade", g_upgrade, 0.65, "Tower upgraded"),
    ("overcharge", g_overcharge, 0.7, "Overcharge bought on a finished tower"),
    ("tally", g_tally, 0.32, "End screen counts a row"),
    ("wave_start", g_wave_start, 0.8, "Wave starts"),
    ("wave_clear", g_wave_clear, 0.75, "Wave cleared"),
    ("victory", g_victory, 0.85, "Run won"),
    ("defeat", g_defeat, 0.8, "Run lost"),
]


# Longest a sound may ring (s): small UI sounds must stay out of the way.
MAXLEN = {"ui_hover": 0.18, "ui_click": 0.45, "tally": 0.25, "card_deal": 0.45, "denied": 0.6, "pick": 0.9,
          "menu_open": 0.9, "menu_close": 0.7, "reroll": 0.8, "move": 0.7, "place": 0.9, "freeze": 1.1, "sell": 1.0}


def cap(x, d):
    if len(x) <= n(d):
        return x
    x = x[: n(d)].copy()
    k = min(len(x) // 2, n(d * 0.4))
    x[-k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    return x


def build(outdir, only_sets=None):
    for S in SETS:
        if only_sets and S.key not in only_sets:
            continue
        d = os.path.join(outdir, S.key)
        os.makedirs(d, exist_ok=True)
        for name, g, peak, _ in SOUNDS:
            x = g(S)
            x = hp(x, 70)
            x = trim_tail(x, 2e-4)
            if name in MAXLEN:
                x = cap(x, MAXLEN[name])
            x = fade(x, 0.0005, 0.02)
            x = normalize(x, peak)
            write_wav(os.path.join(d, name + ".wav"), x)
        print("built", S.key)


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else "out_ui", sys.argv[2:] or None)
