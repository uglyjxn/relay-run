"""Relay Run sound effects, synthesised from scratch (original, no samples).
Run: python3 sfx.py OUTDIR [name ...]  -> OUTDIR/<name>.wav (variants as <name>_2.wav ...)"""
import sys, os
import numpy as np
from synth import *

R = np.random.default_rng(11)


def click(d=0.004, fc=4000):
    return hp(noise(d), fc) * env_exp(d, 900)


def thud(f0, f1, d, decay):
    f = np.geomspace(f0, f1, n(d))
    return sine(f, d) * env_exp(d, decay, 0.001)


# ------------------------------------------------------------------ combat
def hit(v=0):
    """Punchy impact: click transient + pitched body + crunchy noise."""
    d = 0.16
    body = thud(240 + 30 * v, 70, d, 26)
    crunch = bp(noise(d), 900 + 300 * v, 3800) * env_exp(d, 55)
    snap = click(0.006, 2500)
    x = mix(body * 0.9, crunch * 0.55, snap * 0.8)
    return drive(x, 2.2)


def kill(v=0):
    """Satisfying pop: bright pop, downward squelch, short sparkle."""
    d = 0.32
    pop = thud(900 + 80 * v, 180, 0.09, 30)
    sq = square(np.geomspace(520 + 40 * v, 110, n(0.18)), 0.18, 12) * env_exp(0.18, 18)
    sq = lp(sq, 2600)
    crunch = bp(noise(0.12), 600, 5000) * env_exp(0.12, 40)
    sp_t = 0.06
    sparkle = mix(sine(midi(88 + v), 0.2) * env_exp(0.2, 22) * 0.25, sine(midi(95 + v), 0.15) * env_exp(0.15, 30) * 0.15)
    x = mix(pop * 0.8, sq * 0.45, crunch * 0.45)
    out = np.zeros(n(d))
    place(out, x, 0)
    place(out, sparkle, sp_t)
    return drive(out, 1.6)


def elite_kill():
    """Bigger kill: crunch + rising two-note chime."""
    base = kill(1)
    out = np.zeros(n(0.75))
    place(out, base * 1.1, 0)
    boom = thud(160, 45, 0.4, 9) * 0.8 + lp(noise(0.4), 900) * env_exp(0.4, 12) * 0.5
    place(out, boom, 0)
    for i, m in enumerate([84, 91, 96]):
        bell = additive(midi(m), 0.45, [1, 0.0, 0.35, 0, 0.12], decays=[7, 9, 12, 14, 18]) * 0.28
        place(out, fade(bell), 0.07 + i * 0.07)
    return drive(reverb_mono(out, 0.25, 0.6), 1.3)


def shoot(v=0):
    """Ballista: taut string twang + air whoosh."""
    d = 0.2
    f = midi(50 + v * 2)
    twang = additive(f * np.geomspace(1.08, 1.0, n(d)), d, [1, 0.8, 0.6, 0.5, 0.35, 0.25, 0.2, 0.15],
                     decays=[18, 24, 30, 38, 46, 55, 64, 75])
    whoosh = bp_sweep(noise(0.14), 3000, 900, 1.2) * env_exp(0.14, 22, 0.01)
    snap = click(0.004, 3000)
    return drive(mix(twang * 0.75, lp(whoosh, 5000) * 0.3, snap * 0.45), 1.5)


def pulse():
    """Bell tower ring: soft inharmonic bell + low bloom."""
    d = 0.9
    f = midi(69)
    b = additive(f, d, [1, 0.5, 0.45, 0.25, 0.2], inharm=0.0, decays=[4, 6, 7, 10, 14])
    b += sine(f * 2.76, d) * env_exp(d, 9) * 0.3 + sine(f * 5.4, d) * env_exp(d, 18) * 0.12
    bloom = sine(f / 2, d) * env_exp(d, 6, 0.03) * 0.4
    strike = click(0.008, 1800) * 0.6
    return reverb_mono(mix(b * 0.5, bloom, strike), 0.2, 0.8)


def zap(v=0):
    """Coil: crackly electric arc."""
    d = 0.14
    t = T(d)
    carrier = 1600 + 200 * v
    mod = sine(97, d) * 1200
    fm = np.sin(2 * np.pi * phase_of(carrier + mod, d))
    buzz = np.sign(fm) * 0.6 + fm * 0.4
    crack = (R.uniform(-1, 1, len(t)) * (R.uniform(0, 1, len(t)) > 0.85))
    x = mix(lp(buzz, 6000) * 0.5, bp(crack, 1500, 6500) * 0.5) * env_exp(d, 26, 0.001)
    return drive(hp(x, 300), 1.8)


def lob():
    """Mortar fire: deep thoomp + rising whistle."""
    d = 0.4
    thoomp = mix(thud(140, 55, 0.25, 14), lp(noise(0.12), 500) * env_exp(0.12, 30) * 0.8)
    whistle = sine(np.geomspace(700, 1500, n(0.32)), 0.32) * env_adsr(0.32, 0.05, 0.1, 0.6, 0.15) * 0.12
    out = np.zeros(n(d))
    place(out, drive(thoomp, 1.8) * 0.9, 0)
    place(out, whistle, 0.06)
    return out


def thump():
    """Mortar shell landing: compact explosion."""
    d = 0.45
    sub = thud(110, 38, d, 9)
    body = lp(noise(d), 1400) * env_exp(d, 14)
    crack = bp(noise(0.05), 1500, 6000) * env_exp(0.05, 60)
    return drive(mix(sub * 1.0, body * 0.7, crack * 0.5), 2.0)


def boom():
    """Big explosion: sub drop, rumble, debris crackle."""
    d = 1.1
    sub = thud(90, 28, d, 4.5)
    rumble = lp_sweep(noise(d), 2500, 180, 0.8) * env_exp(d, 4)
    crack = bp(noise(0.07), 1200, 7000) * env_exp(0.07, 45)
    debris = hp(noise(d) * (R.uniform(0, 1, n(d)) > 0.97), 2500) * env_exp(d, 6, 0.05) * 0.5
    return drive(reverb_mono(mix(sub, rumble * 0.9, crack * 0.6, debris), 0.18, 0.9), 2.2)


def slam():
    """Boss ground slam: heavy thud with metallic ring."""
    d = 1.2
    sub = thud(70, 26, d, 3.5)
    body = lp(noise(0.5), 600) * env_exp(0.5, 7)
    ring = additive(73, d, [0.2, 0.3, 0.4, 0.3, 0.3, 0.2, 0.2], inharm=0.004, decays=[3, 4, 5, 6, 7, 8, 9]) * 0.35
    return drive(reverb_mono(mix(sub * 1.1, body, ring), 0.22, 1.0), 2.4)


def mark_pop():
    d = 0.18
    a = sine(np.geomspace(900, 1700, n(0.06)), 0.06) * env_exp(0.06, 30)
    b = sine(midi(91), 0.14) * env_exp(0.14, 22) * 0.5
    out = np.zeros(n(d))
    place(out, a, 0)
    place(out, b, 0.04)
    return mix(out, click(0.004) * 0.4)


def swoop():
    """Flyer dive: whooshing pass with pitch fall."""
    d = 0.45
    w = bp_sweep(noise(d), 1800, 400, 2.0) * env_adsr(d, 0.15, 0.05, 0.9, 0.25)
    flap = sine(np.geomspace(500, 260, n(d)), d) * (0.5 + 0.5 * sine(14, d)) * env_adsr(d, 0.1, 0.1, 0.6, 0.2) * 0.12
    return mix(lp(w, 3000, 4) * 0.9, flap)


def heal():
    """Mender: soft rising shimmer."""
    out = np.zeros(n(0.6))
    for i, m in enumerate([76, 81, 85, 88]):
        tone = additive(midi(m), 0.4, [1, 0.2, 0.08]) * env_exp(0.4, 9, 0.02) * 0.22
        place(out, tone, i * 0.05)
    return reverb_mono(out, 0.35, 0.8)


def core_hit():
    """Something reached the core: alarming low clang."""
    d = 0.55
    clang = additive(110, d, [1, 0.6, 0.7, 0.4, 0.5, 0.3], inharm=0.01, decays=[5, 7, 8, 10, 12, 15])
    thd = thud(120, 45, 0.3, 12)
    buzz = square(np.geomspace(220, 160, n(0.3)), 0.3, 12) * env_exp(0.3, 10) * 0.3
    return drive(mix(clang * 0.5, thd * 0.9, lp(buzz, 1800)), 2.0)


def hurt():
    """Player takes damage: crunchy hit + falling square."""
    d = 0.35
    h = hit(2)
    fall = lp(square(np.geomspace(500, 120, n(0.3)), 0.3, 16), 2200) * env_exp(0.3, 8) * 0.35
    out = np.zeros(n(d))
    place(out, h * 0.9, 0)
    place(out, fall, 0.02)
    return drive(out, 1.4)


# ------------------------------------------------------------------ player / economy
def dash():
    """Quick airy swish with a little lift."""
    d = 0.22
    sw = bp_sweep(noise(d), 500, 2600, 1.4) * env_adsr(d, 0.02, 0.05, 0.7, 0.14)
    lift = sine(np.geomspace(300, 700, n(0.12)), 0.12) * env_exp(0.12, 25) * 0.25
    return mix(lp(sw, 3500, 4) * 0.9, lift)


def coin(v=0):
    """Two-note coin chime, bright and short (original interval: a fourth, not a fifth/third)."""
    d = 0.3
    m1, m2 = 86 + v, 91 + v
    tone = lambda m, dd: additive(midi(m), dd, [1, 0.0, 0.3, 0.0, 0.1], decays=[12, 1, 18, 1, 30])
    out = np.zeros(n(d))
    place(out, tone(m1, 0.06) * env_adsr(0.06, 0.001, 0.02, 0.8, 0.01) * 0.5, 0)
    place(out, tone(m2, 0.24) * env_exp(0.24, 14) * 0.55, 0.055)
    place(out, click(0.003, 6000) * 0.3, 0)
    return out


def pick():
    """Card pick / confirm: warm pluck pair."""
    out = np.zeros(n(0.3))
    for i, m in enumerate([72, 79]):
        p = additive(midi(m), 0.25, [1, 0.5, 0.3, 0.15], decays=[12, 18, 25, 32]) * 0.4
        place(out, p, i * 0.06)
    return out


def ui_click():
    """Menu button: crisp wooden tick."""
    d = 0.06
    tick = bp(noise(d), 1800, 5000) * env_exp(d, 140)
    tone = sine(midi(84), d) * env_exp(d, 70) * 0.35
    return mix(tick * 0.6, tone)


def ui_hover():
    d = 0.04
    return mix(sine(midi(91), d) * env_exp(d, 110) * 0.18, bp(noise(d), 3000, 7000) * env_exp(d, 200) * 0.1)


def place_tower():
    """Tower placed: solid clunk + latch."""
    d = 0.3
    clunk = mix(thud(210, 90, 0.18, 18), bp(noise(0.08), 400, 2200) * env_exp(0.08, 40) * 0.6)
    latch = mix(click(0.01, 3000) * 0.5, sine(midi(79), 0.12) * env_exp(0.12, 25) * 0.2)
    out = np.zeros(n(d))
    place(out, drive(clunk, 1.6), 0)
    place(out, latch, 0.07)
    return out


def remove():
    d = 0.25
    c = thud(260, 120, 0.15, 20) * 0.7
    down = lp(square(np.geomspace(520, 260, n(0.15)), 0.15, 10), 2000) * env_exp(0.15, 18) * 0.25
    return mix(c, down)


def sell():
    """Coins spill: three quick coin pings falling + rattle."""
    out = np.zeros(n(0.45))
    for i, v in enumerate([5, 2, -2]):
        place(out, coin(v) * 0.6, i * 0.06)
    rattle = bp(noise(0.25), 3000, 9000) * env_exp(0.25, 14) * (R.uniform(0, 1, n(0.25)) > 0.9) * 0.4
    place(out, rattle, 0.02)
    return out


def upgrade():
    """Upgrade: ratchet clicks then a bright ascending chime."""
    out = np.zeros(n(0.7))
    for i in range(3):
        place(out, mix(click(0.01, 2000) * 0.5, thud(400 + i * 80, 200, 0.05, 50) * 0.3), i * 0.045)
    for i, m in enumerate([76, 83, 88]):
        tone = additive(midi(m), 0.4, [1, 0.3, 0.2, 0.1], decays=[7, 10, 14, 18]) * 0.3
        place(out, tone, 0.14 + i * 0.06)
    return reverb_mono(out, 0.2, 0.6)


def denied():
    """Not allowed: two low dull buzzes."""
    out = np.zeros(n(0.25))
    b = lp(square(155, 0.08, 10), 900) * env_adsr(0.08, 0.003, 0.02, 0.8, 0.02) * 0.45
    place(out, b, 0)
    place(out, b * 0.8, 0.11)
    return out


def ready():
    """Special recharged: soft rising ding."""
    out = np.zeros(n(0.45))
    place(out, additive(midi(84), 0.12, [1, 0.2]) * env_exp(0.12, 25) * 0.3, 0)
    place(out, additive(midi(91), 0.4, [1, 0.25, 0.1], decays=[8, 12, 18]) * 0.35, 0.07)
    return out


def relay():
    """Relay chain: zip through the activation zone."""
    d = 0.3
    zipp = sine(np.geomspace(800, 2400, n(d)), d) * env_adsr(d, 0.01, 0.05, 0.6, 0.15) * 0.3
    sh = bp(noise(d), 2500, 6000) * env_exp(d, 14) * 0.1
    return mix(zipp, sh, ready() * 0.5)


# ------------------------------------------------------------------ tower specials
def special_ballista():
    """Volley: rapid string twangs layered with a rising whoosh."""
    out = np.zeros(n(0.6))
    for i in range(5):
        place(out, shoot(i % 3) * (0.8 - i * 0.08), i * 0.055)
    rise = bp_sweep(noise(0.4), 500, 4000, 1.5) * env_adsr(0.4, 0.05, 0.1, 0.7, 0.2) * 0.4
    place(out, rise, 0)
    return drive(out, 1.3)


def special_bell():
    """Great toll: deep bell with shimmer and a shockwave."""
    d = 2.0
    f = midi(52)
    b = additive(f, d, [1, 0.7, 0.5, 0.4, 0.3, 0.2], decays=[1.6, 2.2, 3, 4, 5, 6])
    b += sine(f * 2.4, d) * env_exp(d, 2.5) * 0.4 + sine(f * 5.2, d) * env_exp(d, 6) * 0.2
    hum = sine(f / 2, d) * env_exp(d, 1.4, 0.05) * 0.5
    wave_ = lp(noise(0.6), 400) * env_exp(0.6, 6) * 0.6
    strike = thud(300, 80, 0.12, 25) * 0.8
    return drive(reverb_mono(mix(b * 0.45, hum, wave_, strike), 0.3, 1.4, 3.0), 1.4)


def special_mortar():
    """Lane bombardment: launch, then rolling explosions."""
    out = np.zeros(n(1.6))
    place(out, lob() * 0.9, 0)
    for i in range(4):
        place(out, thump() * (0.75 - 0.08 * i), 0.35 + i * 0.16)
    return drive(reverb_mono(out, 0.18, 0.9), 1.6)


def special_coil():
    """Overload: charging whine then a big crackling discharge."""
    out = np.zeros(n(1.0))
    charge_d = 0.35
    whine = saw(np.geomspace(200, 1800, n(charge_d)), charge_d, 20) * env_adsr(charge_d, 0.2, 0.05, 0.9, 0.03) * 0.2
    place(out, lp(whine, 4000), 0)
    for i in range(6):
        place(out, zap(i % 3) * (1.0 - i * 0.1), charge_d + i * 0.05)
    crack = boom()[: n(0.6)] * 0.45
    place(out, hp(crack, 200), charge_d)
    return drive(out, 1.5)


# ------------------------------------------------------------------ waves / bosses / run
def brass(m, d, bright=1.0):
    """Synth horn: saw harmonics whose brightness follows the envelope."""
    e = env_adsr(d, 0.04, 0.12, 0.75, min(0.15, d * 0.4))
    f = midi(m) * (1 + 0.004 * sine(5.5, d))
    ph = phase_of(f, d)
    out = np.zeros(len(ph))
    for k in range(1, 16):
        if midi(m) * k > SR * 0.45:
            break
        out += np.sin(2 * np.pi * ph * k) / k * e ** (1 + 0.35 * k / bright)
    return out * 0.5


def drum_hit(f0=150, d=0.3):
    return drive(mix(thud(f0, f0 * 0.45, d, 12), lp(noise(0.1), 1500) * env_exp(0.1, 30) * 0.4), 1.5)


def wave_start():
    """Horn call + drum: the town gate opens."""
    out = np.zeros(n(1.3))
    notes = [(62, 0.0, 0.16), (62, 0.18, 0.1), (69, 0.3, 0.7)]
    for m, at, d in notes:
        place(out, brass(m, d) * 0.5 + brass(m - 12, d) * 0.3, at)
    place(out, drum_hit(130), 0.0)
    place(out, drum_hit(130) * 0.8, 0.18)
    place(out, drum_hit(100, 0.6) * 1.1, 0.3)
    return drive(reverb_mono(out, 0.25, 1.2, 3.5), 1.3)


def wave_clear():
    """Bright chime cascade + warm chord."""
    out = np.zeros(n(1.6))
    for i, m in enumerate([74, 78, 81, 86, 90]):
        tone = additive(midi(m), 0.8, [1, 0.25, 0.15, 0.05], decays=[4, 6, 8, 10]) * 0.25
        place(out, tone, i * 0.07)
    for m in [62, 66, 69]:
        place(out, brass(m, 0.9, 0.6) * 0.18, 0.3)
    return reverb_mono(out, 0.3, 1.3, 3.0)


def boss_intro():
    """The Breaker arrives: low horn drone, gong and heavy steps."""
    out = np.zeros(n(3.2))
    for m in [36, 43, 48]:
        place(out, brass(m, 2.2, 0.5) * 0.35, 0.2)
    gong_f = 78.0
    gong = additive(gong_f, 3.0, [0.5, 0.7, 0.6, 0.5, 0.4, 0.4, 0.3, 0.25], inharm=0.02,
                    decays=[0.8, 1.1, 1.4, 1.7, 2.0, 2.4, 2.9, 3.4])
    place(out, gong * 0.5 * env_adsr(3.0, 0.08, 0.1, 1, 0.3), 0.0)
    for i in range(3):
        place(out, slam()[: n(0.8)] * 0.7, 1.4 + i * 0.5)
    return drive(reverb_mono(out, 0.3, 1.6, 2.5), 1.5)


def boss_roar():
    """Breaker growl: detuned saws through a moving filter."""
    d = 1.0
    f = np.geomspace(85, 60, n(d)) * (1 + 0.03 * sine(7, d))
    g = saw(f, d, 30) + saw(f * 1.012, d, 30) + saw(f * 0.5, d, 20)
    g = lp_sweep(g, 400, 1800, 2.0) * env_adsr(d, 0.08, 0.2, 0.7, 0.4)
    grit = bp(noise(d), 300, 1500) * env_adsr(d, 0.1, 0.2, 0.5, 0.4) * 0.4
    return drive(mix(g * 0.5, grit), 2.5)


def boss_kill():
    """Boss down: huge boom then triumphant chord swell."""
    out = np.zeros(n(3.0))
    place(out, boom() * 1.0, 0)
    place(out, slam() * 0.7, 0.1)
    for m in [62, 69, 74, 78]:
        place(out, brass(m, 1.6, 0.8) * 0.2, 0.7)
    for i, m in enumerate([86, 90, 93, 98]):
        place(out, additive(midi(m), 1.0, [1, 0.2, 0.1], decays=[3, 5, 7]) * 0.2, 0.75 + i * 0.08)
    return drive(reverb_mono(out, 0.3, 1.6, 2.5), 1.3)


def victory():
    """Short fanfare in D major."""
    out = np.zeros(n(2.8))
    mel = [(62, 0.0, 0.14), (66, 0.15, 0.14), (69, 0.3, 0.14), (74, 0.45, 0.45), (71, 0.95, 0.14), (74, 1.1, 1.2)]
    for m, at, d in mel:
        place(out, brass(m, d) * 0.5, at)
    for m in [50, 57, 62, 66]:
        place(out, brass(m, 1.3, 0.6) * 0.18, 1.1)
    for at in [0.0, 0.3, 0.45, 1.1]:
        place(out, drum_hit(120, 0.5) * 0.6, at)
    for i, m in enumerate([86, 90, 93, 98]):
        place(out, additive(midi(m), 1.0, [1, 0.2], decays=[3, 5]) * 0.15, 1.15 + i * 0.07)
    return drive(reverb_mono(out, 0.3, 1.5, 3.0), 1.2)


def defeat():
    """Slow descending minor horn with a dull drum."""
    out = np.zeros(n(3.0))
    mel = [(62, 0.0, 0.5), (60, 0.5, 0.5), (57, 1.0, 0.5), (53, 1.5, 1.3)]
    for m, at, d in mel:
        place(out, brass(m, d, 0.6) * 0.45, at)
    for m in [41, 48]:
        place(out, brass(m, 1.4, 0.4) * 0.25, 1.5)
    place(out, drum_hit(80, 1.0) * 0.8, 1.5)
    return reverb_mono(out, 0.35, 1.5, 2.8)


# ------------------------------------------------------------------ 0.15 polish: runner kits, new foes, draft, warnings
def zone_enter():
    """Stepping into an activation zone: soft airy thump with a bright edge."""
    d = 0.18
    th = thud(320, 140, 0.12, 30) * 0.5
    air = bp_sweep(noise(d), 900, 3200, 1.6) * env_exp(d, 22) * 0.35
    return mix(th, air, click(0.004, 5000) * 0.2)


def lantern_plant():
    """Lantern set down: small glass clink and a warm flicker."""
    out = np.zeros(n(0.4))
    clink = additive(midi(93), 0.25, [1, 0, 0.4, 0, 0.2], inharm=0.02, decays=[14, 1, 20, 1, 28]) * 0.35
    place(out, clink, 0)
    flick = bp(noise(0.3), 300, 1400) * env_adsr(0.3, 0.05, 0.05, 0.6, 0.18) * 0.25
    place(out, flick, 0.03)
    place(out, thud(260, 160, 0.08, 40) * 0.4, 0)
    return out


def lantern_fire():
    """A lantern fires a zone: whoomp of flame plus a rising chime."""
    out = np.zeros(n(0.55))
    whoomp = lp(noise(0.3), 1200) * env_adsr(0.3, 0.03, 0.08, 0.5, 0.18) * 0.6
    place(out, whoomp, 0)
    for i, m in enumerate([79, 86]):
        place(out, additive(midi(m), 0.3, [1, 0.3, 0.1], decays=[10, 14, 20]) * 0.3, 0.05 + i * 0.06)
    return reverb_mono(out, 0.2, 0.5)


def bash():
    """Shield bash: heavy wooden-metal shove."""
    d = 0.3
    body = thud(180, 60, 0.22, 16)
    clang = additive(330, 0.25, [1, 0.5, 0.6, 0.3], inharm=0.015, decays=[14, 16, 20, 24]) * 0.35
    crunch = bp(noise(0.1), 500, 3000) * env_exp(0.1, 35) * 0.5
    return drive(mix(body, clang, crunch), 2.0)


def static_full():
    """Kestrel's static bar fills: crackle rising into a buzz."""
    d = 0.45
    buzz = lp(saw(np.geomspace(110, 220, n(d)), d, 20), 2400) * env_adsr(d, 0.15, 0.05, 0.6, 0.2) * 0.3
    crk = hp(noise(d), 3000) * (R.uniform(0, 1, n(d)) > 0.96) * env_adsr(d, 0.2, 0.05, 0.8, 0.1) * 0.6
    ping = additive(midi(96), 0.2, [1, 0.2]) * env_exp(0.2, 20) * 0.25
    out = mix(buzz, crk)
    place(out, ping, 0.3)
    return out


def thunder_run():
    """Thunder Run starts: thunder roll and electric fanfare."""
    out = np.zeros(n(1.0))
    roll = lp(noise(0.9), 500) * env_adsr(0.9, 0.05, 0.2, 0.6, 0.5) * 0.8
    place(out, roll, 0)
    place(out, special_coil()[: n(0.5)] * 0.5, 0)
    for i, m in enumerate([74, 81, 86]):
        place(out, brass(m, 0.35, 0.8) * 0.18, 0.12 + i * 0.08)
    return drive(out, 1.3)


def chalk_split():
    """Chalk split: dry scratch and a bright twang pair."""
    d = 0.18
    scratch = bp(noise(d), 2500, 7000) * env_exp(d, 30) * 0.4
    tw = mix(shoot(1)[: n(0.15)] * 0.4, sine(midi(88), 0.1) * env_exp(0.1, 35) * 0.2)
    out = np.zeros(n(d))
    place(out, scratch, 0)
    place(out, tw, 0.02)
    return out


def brood_pop():
    """Broodsack bursts: wet pop and scatter."""
    d = 0.35
    pop = thud(700, 120, 0.12, 25)
    wet = lp(noise(0.25), 1600) * env_exp(0.25, 16) * 0.6
    patter = bp(noise(0.3), 1500, 5000) * (R.uniform(0, 1, n(0.3)) > 0.93) * env_exp(0.3, 10) * 0.5
    out = np.zeros(n(d))
    place(out, mix(pop, wet), 0)
    place(out, patter, 0.05)
    return drive(out, 1.5)


def sapper_fuse():
    """Sapper lights a keg: hiss of a fuse."""
    d = 0.6
    hiss = hp(noise(d), 2500) * env_adsr(d, 0.02, 0.05, 0.7, 0.2) * 0.4
    sp = hp(noise(d), 4000) * (R.uniform(0, 1, n(d)) > 0.97) * env_adsr(d, 0.02, 0.05, 0.8, 0.2) * 0.6
    return mix(hiss, sp, click(0.006, 3000) * 0.5)


def glimmer():
    """Glimmer fades out: soft descending glass shimmer."""
    out = np.zeros(n(0.6))
    for i, m in enumerate([96, 91, 87, 84]):
        place(out, additive(midi(m), 0.3, [1, 0.2], decays=[12, 18]) * 0.18, i * 0.05)
    return reverb_mono(out, 0.4, 0.7)


def card_deal():
    """Draft card slides in: paper whoosh and a tap."""
    d = 0.16
    sw = bp_sweep(noise(d), 3000, 1200, 1.2) * env_adsr(d, 0.02, 0.03, 0.6, 0.08) * 0.4
    tap = mix(click(0.005, 2500) * 0.4, thud(500, 300, 0.04, 60) * 0.25)
    out = np.zeros(n(d))
    place(out, sw, 0)
    place(out, tap, 0.1)
    return out


def reroll():
    """Card flip on reroll: quick flutter and a pluck."""
    out = np.zeros(n(0.3))
    for i in range(4):
        place(out, bp(noise(0.02), 2000, 6000) * env_exp(0.02, 150) * 0.4, i * 0.025)
    place(out, additive(midi(81), 0.18, [1, 0.4, 0.2], decays=[18, 24, 30]) * 0.3, 0.11)
    return out


def reveal_rare():
    """A Rare draft: two-chord shimmer."""
    out = np.zeros(n(0.9))
    for i, m in enumerate([72, 76, 79, 84]):
        place(out, additive(midi(m), 0.6, [1, 0.3, 0.15], decays=[5, 8, 12]) * 0.2, i * 0.04)
    return reverb_mono(out, 0.35, 0.9)


def reveal_mythic():
    """A Mythic draft: glittering rise and a bright chord."""
    out = np.zeros(n(1.4))
    for i, m in enumerate([72, 76, 79, 83, 86, 91, 95]):
        place(out, additive(midi(m), 0.4, [1, 0.25], decays=[8, 12]) * 0.16, i * 0.045)
    for m in [79, 83, 86, 91]:
        place(out, brass(m, 0.8, 0.9) * 0.1, 0.35)
    return reverb_mono(out, 0.4, 1.2)


def set_bonus():
    """Set bonus reached: lock-in clunk plus a three-note rise."""
    out = np.zeros(n(0.7))
    place(out, thud(300, 150, 0.1, 30) * 0.5, 0)
    for i, m in enumerate([79, 84, 88]):
        place(out, additive(midi(m), 0.35, [1, 0.3, 0.12], decays=[8, 12, 16]) * 0.3, 0.06 + i * 0.07)
    return reverb_mono(out, 0.25, 0.6)


def heartbeat():
    """Core in danger: low double heartbeat."""
    out = np.zeros(n(0.6))
    place(out, thud(70, 45, 0.16, 18), 0)
    place(out, thud(60, 40, 0.18, 16) * 0.75, 0.2)
    return lp(out, 400)


def sting_elite():
    """Elite wave: short dissonant horn stab and drum."""
    out = np.zeros(n(1.0))
    for m in [50, 56, 62]:
        place(out, brass(m, 0.6, 0.9) * 0.22, 0)
    place(out, drum_hit(110, 0.5) * 0.7, 0)
    place(out, drum_hit(90, 0.5) * 0.6, 0.2)
    return reverb_mono(out, 0.3, 0.9)


def sting_final():
    """Last wave: rising horn line over drums."""
    out = np.zeros(n(1.6))
    for i, m in enumerate([50, 53, 57, 62]):
        place(out, brass(m, 0.5, 0.8) * 0.24, i * 0.18)
        place(out, drum_hit(100 - i * 6, 0.4) * 0.5, i * 0.18)
    for m in [50, 57, 62, 66]:
        place(out, brass(m, 0.9, 1.0) * 0.14, 0.75)
    place(out, drum_hit(70, 0.9) * 0.8, 0.75)
    return reverb_mono(out, 0.3, 1.2)


# ------------------------------------------------------------------ bank
BANK = {
    # name: (generator(s), peak level)
    "hit": ([lambda: hit(0), lambda: hit(1), lambda: hit(2)], 0.6),
    "kill": ([lambda: kill(0), lambda: kill(1), lambda: kill(2)], 0.7),
    "elite_kill": ([elite_kill], 0.85),
    "shoot": ([lambda: shoot(0), lambda: shoot(1), lambda: shoot(2)], 0.45),
    "pulse": ([pulse], 0.55),
    "zap": ([lambda: zap(0), lambda: zap(1), lambda: zap(2)], 0.4),
    "lob": ([lob], 0.6),
    "thump": ([thump], 0.7),
    "boom": ([boom], 0.9),
    "slam": ([slam], 0.9),
    "mark_pop": ([mark_pop], 0.5),
    "swoop": ([swoop], 0.5),
    "heal": ([heal], 0.45),
    "core_hit": ([core_hit], 0.85),
    "hurt": ([hurt], 0.8),
    "dash": ([dash], 0.55),
    "coin": ([lambda: coin(0), lambda: coin(2), lambda: coin(-1)], 0.5),
    "pick": ([pick], 0.55),
    "ui_click": ([ui_click], 0.5),
    "ui_hover": ([ui_hover], 0.3),
    "place": ([place_tower], 0.75),
    "remove": ([remove], 0.6),
    "sell": ([sell], 0.6),
    "upgrade": ([upgrade], 0.7),
    "denied": ([denied], 0.55),
    "ready": ([ready], 0.5),
    "relay": ([relay], 0.6),
    "special_ballista": ([special_ballista], 0.85),
    "special_bell": ([special_bell], 0.85),
    "special_mortar": ([special_mortar], 0.9),
    "special_coil": ([special_coil], 0.85),
    "wave_start": ([wave_start], 0.8),
    "wave_clear": ([wave_clear], 0.75),
    "boss_intro": ([boss_intro], 0.95),
    "boss_roar": ([boss_roar], 0.85),
    "boss_kill": ([boss_kill], 0.95),
    "victory": ([victory], 0.85),
    "defeat": ([defeat], 0.8),
    # 0.15 polish
    "zone_enter": ([zone_enter], 0.45),
    "lantern_plant": ([lantern_plant], 0.55),
    "lantern_fire": ([lantern_fire], 0.6),
    "bash": ([bash], 0.75),
    "static_full": ([static_full], 0.55),
    "thunder_run": ([thunder_run], 0.85),
    "chalk_split": ([chalk_split], 0.4),
    "brood_pop": ([brood_pop], 0.65),
    "sapper_fuse": ([sapper_fuse], 0.5),
    "glimmer": ([glimmer], 0.45),
    "card_deal": ([card_deal], 0.45),
    "reroll": ([reroll], 0.55),
    "reveal_rare": ([reveal_rare], 0.6),
    "reveal_mythic": ([reveal_mythic], 0.75),
    "set_bonus": ([set_bonus], 0.65),
    "heartbeat": ([heartbeat], 0.7),
    "sting_elite": ([sting_elite], 0.8),
    "sting_final": ([sting_final], 0.85),
}


def build(outdir, only=None):
    os.makedirs(outdir, exist_ok=True)
    for name, (gens, peak) in BANK.items():
        if only and name not in only:
            continue
        for i, g in enumerate(gens):
            x = trim_tail(hp(g(), 25))
            x = fade(x, 0.0005, 0.01)
            x = normalize(x, peak)
            fn = name if i == 0 else f"{name}_{i + 1}"
            write_wav(os.path.join(outdir, fn + ".wav"), x)
            print(f"{fn:20s} {len(x) / SR:5.2f}s")


if __name__ == "__main__":
    # python3 sfx.py OUTDIR [name ...]  -> only the named sounds (0.15: keeps the older files untouched)
    build(sys.argv[1] if len(sys.argv) > 1 else "out_sfx", sys.argv[2:] or None)
