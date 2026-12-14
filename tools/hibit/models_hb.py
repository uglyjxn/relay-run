"""Round 2 model rework for the hi-bit mock-ups (jan 2026-12-14: "rework the models too", Eastward look with a touch
of Hades). Adds parts to the existing models in this process only (the game's tools/art_b models are untouched):
- every tower stands on a new plinth: stone courses, chipped top ring, riveted iron band, plank deck, two little
  brazier flames at the front, moss in the joints
- runners get belts, pouches, buttons, shoulder pieces and bedrolls; foes get armour plates, chains and glowing runes
- the keep gets buttresses, torches by the door, arrow slits and a wooden hoarding
patch() swaps them in; mats_for(key, mats) adds the new materials to a palette."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b')]
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg
from models2 import glow, none_arr

FLAME = dict(ramp=glow('#6a1a06', '#c8401a', '#ff8a2a', '#ffc860', '#fff0c0'), emit=True)
RUNE = dict(ramp=glow('#5a0a10', '#c0202a', '#ff5a3a', '#ffb08a'), emit=True)
NEW = {'iron2': dict(base='#3a3c48', spec=True), 'rivet': dict(base='#8a8e9a', spec=True), 'flame': FLAME, 'rune': RUNE,
       'mossj': dict(base='#4a6a32'), 'deck': dict(base='#7a5434'), 'deckdk': dict(base='#4e3422'), 'bowl': dict(base='#2e2a30', spec=True),
       'leather2': dict(base='#5a3a26'), 'buckle2': dict(base='#d8b060', spec=True), 'roll': dict(base='#6a6a4a'), 'chain': dict(base='#6a6e7a', spec=True),
       'pad': dict(base='#4a3a3a'), 'stonecap': dict(base='#9a9488')}


def mats_for(mats):
    m = dict(mats)
    for k, v in NEW.items():
        m.setdefault(k, v)
    return m


def plinth_hb(m, r=13.0, h=3.2):
    """same footprint and top height as models3.plinth, far more built"""
    def courses(lp, ln):
        out = none_arr(len(lp))
        a = np.degrees(np.arctan2(lp[:, 0], lp[:, 2]))
        row = np.floor((lp[:, 1] + 10) / 1.9).astype(int)
        joint = (((lp[:, 1] + 10) % 1.9) < 0.4) | (np.abs(((a + 720 + (row % 2) * 11) % 22) - 11) > 10.2)
        side = np.abs(ln[:, 1]) < 0.6
        out[joint & side] = 'stonedk'
        moss = joint & side & (np.sin(a * 0.11 + lp[:, 1] * 1.3) > 0.55) & (lp[:, 1] < 0)
        out[moss] = 'mossj'
        out[ln[:, 1] > 0.8] = 'stonetop'
        return out
    m.add('cyl', 'stone', c=(0, h * 0.55, 0), h=h * 0.55, r=r + 0.8, rr=0.8, paint=courses)       # wide footing
    m.add('cyl', 'stone', c=(0, h * 1.2, 0), h=h * 0.85, r=r - 0.4, rr=0.6, paint=courses)
    m.add('tor', 'iron2', c=(0, h * 1.25, 0)).p.update(R=r - 0.1, r=0.55)
    for i in range(10):
        a = i / 10 * 2 * np.pi
        m.add('sph', 'rivet', c=(np.sin(a) * (r + 0.4), h * 1.25, np.cos(a) * (r + 0.4)), r=0.45)
    def planks(lp, ln):
        out = none_arr(len(lp))
        out[((lp[:, 0] + 20) % 2.2) < 0.35] = 'deckdk'
        out[np.hypot(lp[:, 0], lp[:, 2]) > r - 3.2] = 'stonecap'
        return out
    m.add('cyl', 'deck', c=(0, 2 * h + 0.35, 0), h=0.55, r=r - 1.0, rr=0.3, paint=planks)
    # two little braziers at the front corners (warm light, Hades-style accent)
    for s in (-1, 1):
        a = deg(48 * s); c = np.array([np.sin(a) * (r - 1.2), 2 * h + 1.0, np.cos(a) * (r - 1.2)])
        m.add('cyl', 'bowl', c=tuple(c), h=0.6, r=1.3, rr=0.3)
        m.add('cap', 'flame', a=tuple(c + [0, 0.4, 0]), b=tuple(c + [0.2, 2.8, 0]), ra=0.95, rb=0.15)
    return 2 * h + 1.2


def runner_extras(key, m):
    if key == 'player':      # Chuddy: belt + pouch, coat buttons, leather pauldrons, bedroll
        m.add('tor', 'leather2', c=(0, 10.8, 0.2)).p.update(R=7.6, r=0.9)
        m.add('box', 'buckle2', c=(0, 10.8, 7.7), b=(1.2, 0.9, 0.4), r=0.2)
        m.add('box', 'leather2', c=(-6.2, 9.4, 3.8), R=rot_y(deg(-40)), b=(1.8, 1.9, 1.2), r=0.5)
        for y in (13.0, 15.6, 18.2):
            m.add('sph', 'buckle2', c=(0.9, y, 7.0 - (y - 13) * 0.12), r=0.5)
        for s in (-1, 1):
            m.add('ell', 'pad', c=(7.2 * s, 20.0, 0), R=rot_z(deg(-25 * s)), r=(3.6, 1.6, 3.8), k=0.3)
        m.add('cap', 'roll', a=(-6.0, 22.5, -6.4), b=(6.0, 22.5, -6.4), ra=2.0)
        for x in (-3.5, 3.5):
            m.add('tor', 'leather2', c=(x, 22.5, -6.4), R=rot_z(deg(90))).p.update(R=2.1, r=0.35)
    if key == 'kestrel':     # pouches on the belt, copper bracers, coil on the hip
        for s in (-1, 1):
            m.add('box', 'leather2', c=(4.6 * s, 11.8, 3.0), R=rot_y(deg(25 * s)), b=(1.5, 1.6, 1.0), r=0.4)
            m.add('cyl', 'copper', c=(7.4 * s, 13.6, 1.4), h=1.2, r=1.7, rr=0.4)
        m.add('tor', 'copperdk', c=(-5.8, 9.5, -2.0), R=rot_z(deg(70))).p.update(R=1.8, r=0.5)
    if key == 'lamplighter':  # belt with bell charms, satchel
        m.add('tor', 'leather2', c=(0, 13.5, 0.4)).p.update(R=7.4, r=0.8)
        for x in (-3.0, 0.0, 3.0):
            m.add('sph', 'buckle2', c=(x, 12.0, 7.2), r=0.7)
        m.add('box', 'leather2', c=(6.6, 11.0, 2.0), R=rot_y(deg(30)), b=(2.0, 2.2, 1.4), r=0.6)
    if key == 'warden':       # chain over the shoulder, rivets, glowing rune on the tabard
        for i in range(9):
            t = i / 8
            m.add('tor', 'chain', c=(-7 + 14 * t, 24 - 12 * t, 6.4 + np.sin(t * 3.1) * 0.8), R=rot_x(deg(90 * (i % 2)))).p.update(R=0.8, r=0.3)
        m.add('box', 'rune', c=(0, 7.5, 7.1), b=(1.0, 1.6, 0.3), r=0.2)
    return m


def foe_extras(key, m):
    if key == 'grunt':        # iron shoulder plate, belt of teeth, glowing war paint
        m.add('ell', 'iron2', c=(-8.0, 24.0, 0), R=rot_z(deg(25)), r=(4.6, 2.0, 4.6), k=0.4)
        for i in range(3):
            m.add('sph', 'rivet', c=(-8.0 + (i - 1) * 2.0, 25.6 - abs(i - 1) * 0.6, 3.2), r=0.45)
        m.add('tor', 'leather2', c=(0, 12.5, 0)).p.update(R=10.0, r=1.0)
        for i in range(5):
            a = deg(-40 + i * 20)
            m.add('cap', 'tusk', a=(np.sin(a) * 10.6, 12.0, np.cos(a) * 10.6), b=(np.sin(a) * 11.2, 9.6, np.cos(a) * 11.2), ra=0.6, rb=0.15)
    if key == 'heavy':        # chained bracers, glowing cracks
        for s in (-1, 1):
            m.add('tor', 'chain', c=(14.0 * s, 14.0, 3.0), R=rot_z(deg(70 * s))).p.update(R=3.6, r=0.6)
        for (x, y) in ((-4, 26), (3, 22), (6, 28)):
            m.add('cap', 'rune', a=(x, y, 10.6), b=(x + 1.5, y - 3, 10.4), ra=0.45)
    return m


_PATCHED = False


def patch():
    """swap the new plinth into every tower model (models3 / models6 import it by name) and add the new materials"""
    global _PATCHED
    if _PATCHED:
        return
    import models3 as T, models6 as T6, build_game as B
    T.plinth = plinth_hb; T6.plinth = plinth_hb
    for nm in ('BALLISTA_MATS', 'BELL_MATS', 'MORTAR_MATS', 'COIL_MATS', 'CDS_MATS', 'CORE_MATS'):
        setattr(T, nm, mats_for(getattr(T, nm)))
    for k, (fn, mats, yaw, top) in list(B.T6_TOWERS.items()):
        B.T6_TOWERS[k] = (fn, mats_for(mats), yaw, top)
    for k, (rig, fn, mats, S) in list(B.WALKERS.items()):
        B.WALKERS[k] = (rig, Extra(k, fn), mats_for(mats), S)
    _PATCHED = True


class Extra:
    def __init__(self, key, fn):
        self.key, self.fn = key, fn

    def __call__(self, *a, **kw):
        m = self.fn(*a, **kw)
        return foe_extras(self.key, runner_extras(self.key, m))


def keep_hb():
    """the Last Stand keep with buttresses, door torches, arrow slits and a wooden hoarding round the top"""
    import dark_stand as D
    m, top = D.keep()
    R = 27.0
    for i in range(6):
        a = i / 6 * 2 * np.pi + np.pi / 6
        c = np.array([np.sin(a) * (R + 2.2), 0, np.cos(a) * (R + 2.2)])
        m.add('box', 'stone', c=tuple(c + [0, 14.0, 0]), R=rot_y(a), b=(2.6, 7.0, 2.8), r=0.6)
        m.add('box', 'stonedk', c=tuple(c + [np.sin(a) * 1.2, 22.0, np.cos(a) * 1.2]), R=rot_y(a) @ rot_x(deg(30)), b=(2.6, 2.0, 2.0), r=0.5)
    for j in range(8):
        a = j / 8 * 2 * np.pi
        if abs(np.cos(a) - 1) < 0.1:
            continue
        m.add('box', 'stonedk', c=(np.sin(a) * (R + 0.2), 33.0, np.cos(a) * (R + 0.2)), R=rot_y(a), b=(0.45, 2.4, 0.6))
    for s in (-1, 1):
        a = deg(14 * s); c = np.array([np.sin(a) * (R + 1.4), 20.5, np.cos(a) * (R + 1.4)])
        m.add('cap', 'iron', a=tuple(c - [0, 2.5, 0]), b=tuple(c), ra=0.5)
        m.add('cyl', 'iron', c=tuple(c + [0, 0.3, 0]), h=0.5, r=1.2, rr=0.2)
        m.add('cap', 'flame', a=tuple(c + [0, 0.6, 0]), b=tuple(c + [0.3, 4.2, 0.2]), ra=1.2, rb=0.2)
    def hoard(lp, ln):
        out = none_arr(len(lp)); a = np.degrees(np.arctan2(lp[:, 0], lp[:, 2]))
        out[np.abs(((a + 720) % 9) - 4.5) > 4.0] = 'wooddk'
        return out
    m.add('cyl', 'wood', c=(0, 44.5, 0), h=1.6, r=R + 1.6, rr=0.3, paint=hoard)
    return m


def keep_mats(base):
    return mats_for(dict(base, flame=FLAME))
