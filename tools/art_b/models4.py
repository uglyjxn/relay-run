"""0.25 Bulwark: a lane foe behind a big front shield that blocks bolts from the front.
Three looks for jan to pick from (A Door Shield, B Shell Dome, C Iron Pavise). Same SDF kit as models2."""
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg
from models import spot, sph_dir
from models2 import none_arr, glow

# ---------------------------------------------------------------- A: Door Shield (grunt cousin with a riveted door)
BULWARK_A_MATS = {
    'skin': dict(base='#7d8f6a'), 'belly': dict(base='#b6bf8e'), 'toe': dict(base='#5c6a4c'),
    'wood': dict(base='#8a5a34'), 'wooddk': dict(base='#5e3a22'), 'iron': dict(base='#5f6577', spec=True, spread=1.15),
    'rivet': dict(base='#c9ccd6', spec=True), 'eye': dict(ramp=glow('#7a3a10', '#ffb040', '#fff0a0'), emit=True),
    'helm': dict(base='#4c5162', spec=True, spread=1.15), 'horn': dict(base='#e8dcc0'),
}


def bulwark_a():
    m = Model()
    for s in (-1, 1):
        x = 5.6 * s
        m.add('ell', 'toe', c=(x, 2.4, 1.6), r=(4.4, 2.6, 5.0), k=0)
        m.add('cap', 'skin', a=(x, 3.0, 0), b=(x * 0.8, 9.0, 0), ra=3.6, k=1.2)
    def body_paint(lp, ln):
        out = none_arr(len(lp))
        out[(lp[:, 2] > 4.0) & (np.abs(lp[:, 0]) < 7)] = 'belly'
        return out
    m.add('ell', 'skin', c=(0, 15.5, -1.0), r=(11.5, 10.5, 9.0), k=2.5, paint=body_paint)
    # helmet with two short horns, eyes glowing under the brim
    def face(lp, ln):
        out = none_arr(len(lp))
        for s in (-1, 1):
            out[spot(lp, 22 * s, -8, 9, sx=1.2, sy=0.6)] = 'eye'
        return out
    m.add('sph', 'skin', c=(0, 24.5, 0.5), r=6.0, k=2.0, paint=face)
    m.add('ell', 'helm', c=(0, 27.0, 0.0), r=(7.2, 4.2, 7.2), k=0.5)
    m.add('cyl', 'helm', c=(0, 25.2, 0.0), h=0.6, r=7.8, rr=0.3, k=0)
    for s in (-1, 1):
        m.add('cap', 'horn', a=(5.5 * s, 28.0, 0), b=(9.5 * s, 32.5, -1.0), ra=1.6, rb=0.4, k=0.4)
    # arms hold the door in front (kept still while walking)
    for s in (-1, 1):
        m.add('cap', 'skin', a=(9.0 * s, 19.0, 0), b=(7.5 * s, 14.0, 7.5), ra=3.2, rb=2.8, k=1.0)
    # the door: planks, two iron bands, rivets
    m.add('box', 'wood', c=(0, 15.0, 11.0), R=rot_x(deg(-6)), b=(11.0, 13.0, 1.4), r=0.8, k=0)
    for x in (-5.5, 0.0, 5.5):
        m.add('box', 'wooddk', c=(x + 2.7, 15.0, 12.3), R=rot_x(deg(-6)), b=(0.25, 12.6, 0.3), k=0)
    for y in (8.0, 22.0):
        m.add('box', 'iron', c=(0, y, 12.6 - (y - 15) * 0.1), R=rot_x(deg(-6)), b=(11.3, 1.3, 0.6), r=0.3, k=0)
        for x in (-8.5, -3, 3, 8.5):
            m.add('sph', 'rivet', c=(x, y, 13.3 - (y - 15) * 0.1), r=0.8, k=0)
    return m


# ---------------------------------------------------------------- B: Shell Dome (hunched beast behind a domed carapace shield)
BULWARK_B_MATS = {
    'skin': dict(base='#6f8fa6'), 'belly': dict(base='#a9c4cf'), 'toe': dict(base='#4f667a'),
    'shell': dict(base='#7f6a9e'), 'shelldk': dict(base='#54426e'), 'rim': dict(base='#c89a4a', spec=True),
    'eye': dict(ramp=glow('#1f5a7a', '#6fe0ff', '#e8ffff'), emit=True), 'claw': dict(base='#efe4c8'),
}


def bulwark_b():
    m = Model()
    for s in (-1, 1):
        x = 6.5 * s
        m.add('ell', 'toe', c=(x, 2.6, 0.5), r=(4.8, 2.8, 5.4), k=0)
        m.add('cap', 'skin', a=(x, 3.0, -1.0), b=(x * 0.8, 9.0, -1.0), ra=3.8, k=1.2)
        for t in (-1.8, 0, 1.8):
            m.add('sph', 'claw', c=(x + t, 1.6, 5.6), r=1.1, k=0.4)
    m.add('ell', 'skin', c=(0, 15.0, -3.0), r=(12.0, 10.5, 10.0), k=2.5)
    def face(lp, ln):
        out = none_arr(len(lp))
        for s in (-1, 1):
            out[spot(lp, 30 * s, 10, 9)] = 'eye'
        return out
    m.add('sph', 'skin', c=(0, 26.0, -2.0), r=5.6, k=2.0, paint=face)
    for s in (-1, 1):
        m.add('cap', 'skin', a=(10.0 * s, 18.0, -1.0), b=(8.0 * s, 15.0, 6.0), ra=3.4, rb=3.0, k=1.0)
    # domed shield: a squashed shell with a gold rim and ridges
    def shell_paint(lp, ln):
        out = none_arr(len(lp))
        ring = np.abs(np.hypot(lp[:, 0] / 12.0, (lp[:, 1]) / 12.0) - 0.6) < 0.06
        out[ring] = 'shelldk'
        out[np.abs(lp[:, 0]) < 0.6] = 'shelldk'
        return out
    m.add('ell', 'shell', c=(0, 15.5, 9.5), r=(12.5, 13.0, 4.2), k=0, paint=shell_paint)
    m.add('tor', 'rim', c=(0, 15.5, 10.0), R=rot_x(deg(90)), k=0, **{'r': 1.1}).p.update(R=11.8)
    m.add('sph', 'rim', c=(0, 15.5, 13.6), r=2.2, k=0)
    return m


# ---------------------------------------------------------------- C: Iron Pavise (tall brute, spiked iron pavise)
BULWARK_C_MATS = {
    'skin': dict(base='#8c6f6a'), 'toe': dict(base='#5e4a46'), 'cloth': dict(base='#4f5f7a'),
    'iron': dict(base='#6a7080', spec=True, spread=1.15), 'irondk': dict(base='#3d4150', spec=True),
    'spike': dict(base='#d6d9e2', spec=True), 'crest': dict(base='#c0463a'),
    'eye': dict(ramp=glow('#6a1010', '#ff5a3a', '#ffd0a0'), emit=True), 'hood': dict(base='#2e3444'),
}


def bulwark_c():
    m = Model()
    for s in (-1, 1):
        x = 5.0 * s
        m.add('ell', 'toe', c=(x, 2.2, 1.2), r=(4.0, 2.4, 4.8), k=0)
        m.add('cap', 'cloth', a=(x, 3.0, 0), b=(x * 0.8, 11.0, 0), ra=3.4, k=1.2)
    m.add('ell', 'cloth', c=(0, 18.0, -2.0), r=(10.0, 9.5, 8.0), k=2.5)
    # hood with a void face and two red eyes
    def face(lp, ln):
        out = none_arr(len(lp))
        out[spot(lp, 0, -5, 30, sx=1.0, sy=0.8)] = 'hood'
        for s in (-1, 1):
            out[spot(lp, 14 * s, -2, 6)] = 'eye'
        return out
    m.add('sph', 'iron', c=(0, 28.0, -1.0), r=6.2, k=1.5, paint=face)
    m.add('box', 'crest', c=(0, 33.0, -2.0), b=(0.9, 2.2, 5.0), r=0.8, k=0.5)
    for s in (-1, 1):
        m.add('cap', 'cloth', a=(8.0 * s, 22.0, -1.0), b=(7.0 * s, 17.0, 6.5), ra=3.0, rb=2.6, k=1.0)
    # tall pavise: iron slab with a dark centre stripe and spikes on top
    m.add('box', 'iron', c=(0, 17.0, 10.0), b=(10.0, 16.0, 1.3), r=0.9, k=0)
    m.add('box', 'irondk', c=(0, 17.0, 11.2), b=(2.0, 15.0, 0.4), r=0.3, k=0)
    for x in (-7.0, 0.0, 7.0):
        m.add('cap', 'spike', a=(x, 32.0, 10.0), b=(x, 37.5, 10.5), ra=1.4, rb=0.2, k=0)
    for y in (6.0, 28.0):
        for x in (-7.5, 7.5):
            m.add('sph', 'spike', c=(x, y, 11.6), r=0.9, k=0)
    return m


LOOKS = {
    'A': ('Door Shield', bulwark_a, BULWARK_A_MATS),
    'B': ('Shell Dome', bulwark_b, BULWARK_B_MATS),
    'C': ('Iron Pavise', bulwark_c, BULWARK_C_MATS),
}
