"""0.38 coin looks (jan 2026-12-08: "rework the look of coins"). Four style-B looks, 3 value tiers, 8 spin frames.
Usage: python3 coins.py OUTDIR [looks]  -> OUTDIR/<look>_<tier>.png strips (8 frames) + meta.json"""
import sys, os, json
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from sdf import render, deg, Model, rot_x, rot_y, rot_z
from shade import shade
from models2 import glow

SC = 1.45 * 1.4   # 0.38: drawn bigger than unit scale so coins read on the ground
S = 56
FRAMES = 8
TIERS = (0, 1, 2)            # value < 4, < 10, >= 10
RAD = (5.6, 7.0, 8.4)        # model units (1 unit = 0.54 world px)

GOLD = dict(base='#f2be38', spec=True, spec_t=0.86)
GOLD_D = dict(base='#b07818', spec=True)
SILVER = dict(base='#b8c4d4', spec=True, spec_t=0.86)
SILVER_D = dict(base='#7a8698', spec=True)
COPPER = dict(base='#c4703a', spec=True, spec_t=0.86)
COPPER_D = dict(base='#8a4824', spec=True)
GEM = dict(ramp=glow('#7a1830', '#e04a5a', '#ffc0c0'), emit=True)
CLOTH = dict(base='#a8643a')
CORD = dict(base='#e8b030', spec=True)


def _coin(m, r, face, rim, cy, tilt=0.0, mark=True, z=0.0, x=0.0):
    """an upright coin (face toward +z before yaw), centre height cy"""
    R = rot_x(deg(90)) @ rot_z(deg(tilt))
    m.add('cyl', rim, c=(x, cy, z), R=R, h=r * 0.16, r=r, rr=r * 0.08)
    m.add('cyl', face, c=(x, cy, z), R=R, h=r * 0.19, r=r * 0.78, rr=r * 0.05, k=0.2)
    if mark:   # raised star / spark: two crossed bars + a dot
        for a in (0, 60, 120):
            m.add('box', rim, c=(x, cy, z), R=R @ rot_y(deg(a)), b=(r * 0.42, r * 0.24, r * 0.09), r=r * 0.05, k=0.15)


def minted(tier):
    m = Model(); r = RAD[tier]
    _coin(m, r, 'gold', 'gold_d', r + 1.0)
    return m, dict(gold=GOLD, gold_d=GOLD_D)


def metals(tier):
    m = Model(); r = RAD[1] * (0.9 + 0.1 * tier)
    _coin(m, r, 'face', 'rim', r + 1.0)
    face, rim = [(COPPER, COPPER_D), (SILVER, SILVER_D), (GOLD, GOLD_D)][tier]
    return m, dict(face=face, rim=rim)


def stacks(tier):
    m = Model(); r = RAD[0] * 1.05
    if tier == 0:
        _coin(m, r, 'gold', 'gold_d', r + 1.0)
    elif tier == 1:   # a short stack of flat coins + one leaning on it
        for i in range(4):
            ox = (0.7, -0.5, 0.6, -0.3)[i]
            m.add('cyl', 'gold_dd', c=(ox, 0.45 + i * 1.8, 0), h=0.45, r=r * 0.93, rr=0.2)
            m.add('cyl', 'gold', c=(ox, 1.25 + i * 1.8, 0), h=0.45, r=r * 0.97, rr=0.35)
        _coin(m, r * 0.9, 'gold', 'gold_d', r * 0.9 + 0.6, tilt=-18, mark=True, z=r * 1.1, x=r * 0.5)
    else:            # a small tied coin pouch with coins spilled at its foot
        m.add('ell', 'cloth', c=(0, 5.2, 0), r=(5.8, 5.2, 5.4))
        m.add('cyl', 'cord', c=(0, 10.0, 0), h=0.7, r=2.4, rr=0.5, k=0.5)
        m.add('ell', 'cloth', c=(0, 11.8, 0), r=(3.4, 2.2, 3.2), k=0.8)
        for (x, z, a) in ((5.5, 4.0, 0), (-4.5, 5.0, 40), (1.0, 6.5, 80)):
            m.add('cyl', 'gold_d', c=(x, 0.6, z), R=rot_y(deg(a)), h=0.55, r=3.2, rr=0.25)
            m.add('cyl', 'gold', c=(x, 1.0, z), R=rot_y(deg(a)), h=0.25, r=2.4, rr=0.1, k=0.1)
    return m, dict(gold=GOLD, gold_d=GOLD_D, gold_dd=dict(base='#6a4210'), cloth=CLOTH, cord=CORD)


def _ingot(m, c, a, s=1.0):
    R = rot_y(deg(a))
    m.add('box', 'gold_d', c=(c[0], c[1] + 1.4 * s, c[2]), R=R, b=(5.4 * s, 1.4 * s, 3.0 * s), r=0.5 * s)
    m.add('box', 'gold', c=(c[0], c[1] + 3.4 * s, c[2]), R=R, b=(4.4 * s, 0.9 * s, 2.2 * s), r=0.5 * s, k=0.9 * s)
    m.add('box', 'gold_d', c=(c[0], c[1] + 4.35 * s, c[2]), R=R, b=(1.6 * s, 0.25 * s, 0.9 * s), r=0.2 * s, k=0.3)


def ingot(tier):
    m = Model()
    if tier == 0:   # a small nugget
        m.add('ell', 'gold', c=(0, 3.0, 0), r=(4.2, 3.0, 3.6))
        m.add('ell', 'gold', c=(2.0, 4.4, 0.5), r=(2.4, 2.0, 2.2), k=1.0)
        m.add('ell', 'gold_d', c=(-2.0, 2.2, 1.5), r=(2.2, 1.6, 2.0), k=1.0)
    elif tier == 1:
        _ingot(m, (0, 0, 0), 0, 1.05)
    else:            # two ingots side by side + one on top
        _ingot(m, (0, 0, -3.2), 0, 1.0)
        _ingot(m, (0, 0, 3.2), 0, 1.0)
        _ingot(m, (0, 4.6, 0), 90, 1.0)
    return m, dict(gold=GOLD, gold_d=GOLD_D)


LOOKS = {'minted': minted, 'metals': metals, 'stacks': stacks, 'ingot': ingot}
SPIN = {'minted': True, 'metals': True, 'stacks': False, 'ingot': False}
SPIN_T = {('stacks', 0): True}   # the single coin of Stacks still spins


PICK = 'ingot'   # 0.38: the look the game uses (jan picked D Nuggets and bars 2026-12-08), atlases coin_0..2 via build_game.py


def model(look, tier):
    return LOOKS[look](tier)[0]


def mats(look, tier):
    return LOOKS[look](tier)[1]


def yaw_of(look, tier, f):
    spin = SPIN_T.get((look, tier), SPIN[look])
    return f / FRAMES * 180.0 if spin else 25.0 + 20.0 * np.sin(f / FRAMES * 2 * np.pi)   # spin, or a slow sway


def _job(a):
    look, tier, f = a
    model, mats = LOOKS[look](tier)
    b = render(model, S, S, yaw=deg(yaw_of(look, tier, f)), anchor=(0.5, 0.82), scale=SC)
    return np.array(shade(b, mats, 'painted'))


if __name__ == '__main__':
    OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
    looks = sys.argv[2].split(',') if len(sys.argv) > 2 else list(LOOKS)
    jobs = [(l, t, f) for l in looks for t in TIERS for f in range(FRAMES)]
    with ProcessPoolExecutor(4) as ex:
        res = list(ex.map(_job, jobs))
    strips = {}
    for (l, t, f), img in zip(jobs, res):
        strips.setdefault((l, t), [None] * FRAMES)[f] = img
    for (l, t), fr in strips.items():
        Image.fromarray(np.concatenate(fr, 1), 'RGBA').save(f'{OUT}/{l}_{t}.png')
    json.dump(dict(S=S, frames=FRAMES, anchor=[0.5, 0.82]), open(f'{OUT}/meta.json', 'w'))
    print('coins', len(jobs))
