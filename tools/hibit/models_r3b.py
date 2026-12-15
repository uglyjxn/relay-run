"""Round 6 redesigns (jan 2026-12-14, Last Stand build): the eight foes that had no round 3 design yet, plus the keg.
Same rules as models_r3: new silhouettes and parts, same identity (role, main colour, gimmick). Model units, feet at
y 0, +z = front."""
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg
from models2 import glow, none_arr, WHITE
from models import spot
from models_r3 import F, arm, eyes_paint

V = np.array


# ------------------------------------------------------------------ Broodsack: a bloated egg sac on stilt legs
def broodsack_f(burst=0.0):
    """a swollen, veined egg sac slung under a small spider body, six stilt legs, glowing mite shapes inside the sac,
    a ring of bone hooks round the sac mouth"""
    m = Model()
    for s in (-1, 1):
        for z, a in ((4.5, 28), (0.0, 0), (-4.5, -28)):
            root = V([3.0 * s, 13.0, z * 0.6 + 6.0])
            knee = V([10.0 * s, 18.0 + abs(z) * 0.1, z * 1.4 + 4.0])
            foot = V([12.6 * s, 0.6, z * 1.8 + 2.0])
            m.add('cap', 'leg', a=tuple(root), b=tuple(knee), ra=0.8, rb=0.6)
            m.add('cap', 'leg', a=tuple(knee), b=tuple(foot), ra=0.6, rb=0.25)
            m.add('sph', 'joint', c=tuple(knee), r=0.9)
    def veins(lp, ln):
        out = none_arr(len(lp))
        a = np.arctan2(lp[:, 0], lp[:, 2])
        out[(np.abs(np.sin(a * 5 + lp[:, 1] * 0.25)) < 0.12)] = 'vein'
        for (x, y, z) in ((2.5, 1.5, 6.0), (-3.0, -1.5, 5.6), (0.5, -3.8, 6.0), (4.6, -2.0, 4.0)):
            out[((lp[:, 0] - x) ** 2 + (lp[:, 1] - y) ** 2 < 2.2) & (lp[:, 2] > 2.5)] = 'egg'
        return out
    sw = 1.0 + 0.15 * burst
    m.add('ell', 'sac', c=(0, 10.0, -2.0), r=(9.4 * sw, 8.6 * sw, 9.0 * sw), k=0, paint=veins)
    m.add('ell', 'body', c=(0, 14.0, 7.0), r=(4.0, 3.0, 3.6), k=1.6)
    m.add('sph', 'body', c=(0, 13.6, 10.0), r=2.6, k=1.0, paint=eyes_paint(26, 0, 7, mat='eye'))
    for s in (-1, 1):
        m.add('cap', 'hook', a=(1.2 * s, 12.0, 11.6), b=(1.6 * s, 9.8, 12.8), ra=0.5, rb=0.15)     # fangs
    for a in np.linspace(0, 2 * np.pi, 7, endpoint=False):
        p = V([np.sin(a) * 5.4, 2.6, np.cos(a) * 5.4 - 1.0])
        m.add('cap', 'hook', a=tuple(p), b=tuple(p + V([np.sin(a) * 1.2, -1.6, np.cos(a) * 1.2])), ra=0.45, rb=0.1)
    return m


BROOD_F = F(sac=dict(base='#d47aa4'), vein=dict(base='#7a3a62'), body=dict(base='#4a2c44'), leg=dict(base='#3a2436'),
            joint=dict(base='#6a4a62', spec=True), hook=dict(ramp=WHITE('#e8dcc4')),
            egg=dict(ramp=glow('#7a2a5a', '#ff7ab8', '#ffc0e0', '#fff0f8'), emit=True),
            eye=dict(ramp=glow('#7a2a10', '#ff6a3a', '#ffb070', '#ffe0c0'), emit=True))


def mite_f():
    """a pink hatchling: round body with a glowing back spot, six needle legs, two big front fangs"""
    m = Model()
    for s in (-1, 1):
        for z in (2.0, 0.0, -2.0):
            m.add('cap', 'leg', a=(1.4 * s, 3.4, z * 0.7), b=(4.6 * s, 0.4, z * 1.4), ra=0.45, rb=0.2)
    m.add('ell', 'sac', c=(0, 3.6, -0.4), r=(2.8, 2.4, 3.0), k=0)
    m.add('sph', 'egg', c=(0, 5.6, -0.8), r=1.0)
    m.add('sph', 'body', c=(0, 3.6, 2.4), r=1.7, k=0.6, paint=eyes_paint(26, 0, 9, mat='eye'))
    for s in (-1, 1):
        m.add('cap', 'hook', a=(0.7 * s, 2.8, 3.6), b=(0.9 * s, 1.4, 4.6), ra=0.35, rb=0.1)
    return m


MITE_F = BROOD_F


# ------------------------------------------------------------------ Glimmer: a lantern jellyfish ghost
def glimmer_f(t=0.0):
    """a violet bell with a lantern core showing through, pink frill ears, a ring of drifting ribbon tendrils,
    two hollow eyes; floats"""
    m = Model(); y0 = 18.0
    def bell(lp, ln):
        out = none_arr(len(lp))
        out[spot(lp, 0, 40, 22)] = 'core'
        out[(np.abs(np.sin(np.arctan2(lp[:, 0], lp[:, 2]) * 4)) < 0.10) & (lp[:, 1] > -1)] = 'rib'
        return out
    m.add('ell', 'bell', c=(0, y0 + 3.0, 0), r=(6.4, 5.4, 6.4), k=0, paint=bell)
    m.add('ell', 'bell', c=(0, y0 - 1.0, 0), r=(6.8, 1.6, 6.8), k=1.2)
    m.add('ell', 'bell', c=(0, y0 - 2.4, 0), r=(5.6, 1.8, 5.6), sub=True, k=0.6)
    m.add('sph', 'core', c=(0, y0 + 1.6, 0), r=2.6)
    for s in (-1, 1):
        m.add('cap', 'frill', a=(4.6 * s, y0 + 6.0, -0.6), b=(8.0 * s, y0 + 9.4, -1.4), ra=1.8, rb=0.4, k=0.8)
        m.add('sph', 'eye', c=(2.2 * s, y0 + 3.4, 5.8), r=1.2)
    for i, a in enumerate(np.linspace(0, 2 * np.pi, 8, endpoint=False)):
        w = np.sin(t * 2 * np.pi + i) * 1.2
        p0 = V([np.sin(a) * 4.6, y0 - 2.0, np.cos(a) * 4.6])
        p1 = p0 + V([np.sin(a) * 0.8 + w, -6.0, np.cos(a) * 0.8])
        p2 = p1 + V([-w * 0.8, -5.0, 0])
        m.add('cap', 'tendril', a=tuple(p0), b=tuple(p1), ra=0.7, rb=0.5)
        m.add('cap', 'tendril', a=tuple(p1), b=tuple(p2), ra=0.5, rb=0.15)
    return m


GLIMMER_F = F(bell=dict(base='#7a62c0'), rib=dict(base='#5a4498'), frill=dict(base='#d87ac0'), tendril=dict(base='#8a6ad0'),
              eye=dict(ramp=['#140c2a'] * 9), core=dict(ramp=glow('#2a7a90', '#7ae8ff', '#d0ffff', '#ffffff'), emit=True))


# ------------------------------------------------------------------ Bulwark: the shell-dome shield bearer
def bulwark_f():
    """a hunched slate brute carrying a huge riveted dome shield in front (blocks bolts from the front), a horned
    iron skullcap peeking over its rim, chains from the shield to its shoulders"""
    m = Model()
    for s in (-1, 1):
        m.add('cap', 'hide', a=(4.6 * s, 2.6, -1.0), b=(4.4 * s, 9.0, -1.0), ra=2.8, rb=3.0, k=1.0)
        m.add('ell', 'iron', c=(4.6 * s, 1.4, 0.4), r=(3.0, 1.4, 3.8), k=0.4)
    m.add('ell', 'hide', c=(0, 14.6, -2.6), R=rot_x(deg(20)), r=(8.4, 7.6, 7.0), k=2.0)
    for (x, y, z) in ((0, 20.0, -8.0), (-4.0, 18.0, -8.6), (4.0, 18.0, -8.6)):
        m.add('box', 'stone', c=(x, y, z), R=rot_x(deg(35)), b=(2.4, 1.6, 2.0), r=0.6)
    # head + horned skullcap over the shield rim
    m.add('ell', 'hide', c=(0, 21.6, 1.8), r=(4.2, 3.8, 4.0), k=1.2, paint=eyes_paint(24, -6, 9, mat='eye', slit=True))
    m.add('ell', 'iron', c=(0, 23.6, 1.2), r=(4.6, 2.8, 4.6), k=0)
    for s in (-1, 1):
        m.add('cap', 'horn', a=(3.6 * s, 24.4, 1.0), b=(6.6 * s, 27.4, -0.6), ra=1.0, rb=0.2)
    # dome shield: a shallow spherical cap facing front, rim, boss, rivets
    sh = V([0, 12.0, 7.6])
    m.add('ell', 'shell', c=tuple(sh), r=(9.4, 10.0, 3.0), k=0)
    m.add('ell', 'shell', c=tuple(sh - V([0, 0, 2.2])), r=(9.0, 9.6, 2.4), sub=True, k=0.4)
    m.add('tor', 'rim', c=tuple(sh - V([0, 0, 0.6])), R=rot_x(deg(90)), r=0.8).p['R'] = 9.2
    m.add('sph', 'rim', c=tuple(sh + V([0, 0, 2.8])), r=1.8)
    for a in np.linspace(0, 2 * np.pi, 10, endpoint=False):
        m.add('sph', 'rivet', c=tuple(sh + V([np.sin(a) * 7.0, np.cos(a) * 7.4, 1.6])), r=0.5)
    def scratches(lp, ln):
        out = none_arr(len(lp))
        out[(np.abs(lp[:, 1] - 0.5 * lp[:, 0] - 3) < 0.35) & (lp[:, 0] > 1) & (lp[:, 0] < 6)] = 'shelldk'
        out[(np.abs(lp[:, 1] + 0.8 * lp[:, 0] + 2) < 0.35) & (lp[:, 0] < -1) & (lp[:, 0] > -6)] = 'shelldk'
        return out
    m.add('ell', 'shell', c=tuple(sh + V([0, 0, 0.1])), r=(9.3, 9.9, 2.95), k=0.2, paint=scratches)
    for s in (-1, 1):
        m.add('cap', 'chain', a=(7.4 * s, 18.0, 6.0), b=(6.0 * s, 19.6, -1.0), ra=0.5)
        m.add('sph', 'hide', c=(8.0 * s, 13.0, 8.6), r=1.8)                       # fists gripping the rim
    return m


BULWARK_F = F(hide=dict(base='#5a6e86'), stone=dict(base='#6e6a60'), iron=dict(base='#3e4252', spec=True), horn=dict(base='#d8ccb0'),
              shell=dict(base='#7a6aa8', spec=True), shelldk=dict(base='#4a3e68'), rim=dict(base='#c8a050', spec=True),
              rivet=dict(base='#d0b070', spec=True), chain=dict(base='#6a6e7a', spec=True))


# ------------------------------------------------------------------ Kilnback: a walking kiln beast
def kilnback_f(cracked=False):
    """a low clay-red beast with a domed kiln on its back: stacked brick bands, a chimney puffing, a glowing firebox
    mouth at the rear; cracked = the kiln has split (at half health), lava light pours out and it sprints"""
    m = Model()
    for s in (-1, 1):
        for z in (4.6, -4.6):
            m.add('cap', 'hide', a=(4.4 * s, 2.0, z), b=(4.0 * s, 6.6, z * 0.8), ra=1.8, rb=2.2, k=0.8)
            m.add('ell', 'claw', c=(4.6 * s, 0.9, z + 0.8), r=(1.8, 0.9, 2.0), k=0.4)
    m.add('ell', 'hide', c=(0, 8.6, 0), r=(6.0, 3.8, 8.4), k=1.6)
    # head: a long snout with a glowing eye and an ash-dusted brow
    m.add('ell', 'hide', c=(0, 9.0, 9.6), R=rot_x(deg(-10)), r=(3.4, 2.8, 4.0), k=1.4, paint=eyes_paint(40, 6, 8, mat='eye'))
    m.add('ell', 'nose', c=(0, 8.4, 13.4), r=(1.6, 1.2, 1.2), k=0.6)
    # kiln dome: brick bands
    def bricks(lp, ln):
        out = none_arr(len(lp))
        band = np.floor((lp[:, 2] + 20) / 2.2)
        off = (band % 2) * 1.3
        out[((lp[:, 2] + 20) % 2.2 < 0.45) | (((lp[:, 0] + off + 20) % 2.6 < 0.4) & (lp[:, 1] > -1))] = 'mortar'
        if cracked:
            out[(np.abs(lp[:, 0] - 0.6 * np.sin(lp[:, 2] * 1.3)) < 0.55) & (lp[:, 1] > 0)] = 'hot'
        return out
    m.add('ell', 'clay', c=(0, 13.2, -1.0), r=(6.8, 5.4, 8.0), k=0.6, paint=bricks)
    m.add('cyl', 'clay', c=(2.4, 19.0, -4.0), h=1.8, r=1.4, rr=0.3)
    m.add('cyl', 'mortar', c=(2.4, 20.6, -4.0), h=0.4, r=1.7, rr=0.2)
    m.add('cyl', 'hot', c=(2.4, 21.0, -4.0), h=0.2, r=1.0)
    # firebox mouth at the back, iron door ajar
    m.add('ell', 'hot', c=(0, 11.0, -8.8), r=(2.6, 2.0, 0.8))
    m.add('box', 'iron', c=(2.6, 11.0, -8.6), R=rot_y(deg(-35)), b=(1.6, 2.0, 0.3), r=0.2)
    if cracked:
        for (x, z) in ((-2.4, 2.0), (1.6, -3.4), (0.0, 5.0)):
            m.add('sph', 'hot', c=(x, 17.6, z), r=1.0)
    return m


KILN_F = F(hide=dict(base='#5a3a3c'), claw=dict(base='#2a2028'), nose=dict(base='#2a2028'), clay=dict(base='#a24a3a'),
           mortar=dict(base='#4a2a2a'), iron=dict(base='#3a3a44', spec=True),
           hot=dict(ramp=glow('#7a1a10', '#ff5a1a', '#ffb040', '#fff0a0'), emit=True),
           eye=dict(ramp=glow('#7a2a10', '#ffa040', '#ffe080', '#fff8d0'), emit=True))


# ------------------------------------------------------------------ Standardbearer: the war-drum herald
def standardbearer_f(rally=False):
    """a gaunt herald in a red tabard and a tall bone-white mask, a long war banner on a pike over the shoulder with
    a horned finial and a lantern; rally = the banner raised high, lantern blazing"""
    m = Model()
    for s in (-1, 1):
        m.add('ell', 'boot', c=(2.8 * s, 1.8, 1.2), r=(2.2, 1.8, 3.2), k=0)
        m.add('cap', 'wrap', a=(2.8 * s, 3.2, 0), b=(2.6 * s, 10.0, 0), ra=1.8, rb=2.2, k=1.0)
    m.add('ell', 'cloth', c=(0, 14.6, 0), r=(5.6, 6.4, 4.4), k=2.0)
    m.add('box', 'cloth', c=(0, 8.6, 4.0), R=rot_x(deg(-6)), b=(2.6, 4.6, 0.4), r=0.3)
    m.add('box', 'stripe', c=(0, 9.0, 4.5), R=rot_x(deg(-6)), b=(0.7, 4.0, 0.1), r=0.1)
    m.add('ell', 'wrap', c=(0, 19.6, 0), r=(5.4, 1.8, 4.6), k=1.0)                    # mantle
    arm(m, -1, (-5.2, 18.4, 0), (-6.6, 11.6, 3.0), 'cloth', r0=1.6, r1=1.6, glove='wrap')
    hand = (6.2, 20.0 if rally else 15.0, 3.4)
    arm(m, 1, (5.2, 18.4, 0), hand, 'cloth', r0=1.6, r1=1.6, glove='wrap')
    # mask: tall narrow bone face, slit eyes, hood behind
    m.add('ell', 'void', c=(0, 24.0, 0), r=(4.0, 4.4, 4.0), k=0)
    m.add('ell', 'mask', c=(0, 25.0, 2.6), r=(3.0, 5.4, 1.8), k=0, paint=eyes_paint(20, 2, 9, mat='eye', slit=True))
    m.add('cap', 'wrap', a=(0, 26.0, -1.6), b=(0, 30.6, -3.6), ra=3.6, rb=0.6, k=1.2)
    # pike + banner
    top = 44.0 if rally else 38.0
    m.add('cap', 'wood', a=(6.4, 0.4 if not rally else 6.0, 3.6), b=(6.8, top, 2.4), ra=0.6)
    m.add('cap', 'bronze', a=(6.8, top, 2.4), b=(6.8, top + 3.0, 2.4), ra=0.8, rb=0.1)
    for s in (-1, 1):
        m.add('cap', 'bronze', a=(6.8, top - 0.6, 2.4), b=(6.8 + 2.6 * s, top + 1.6, 2.4), ra=0.4, rb=0.1)
    m.add('box', 'cloth', c=(11.2, top - 6.4, 2.0), b=(4.2, 5.6, 0.25), r=0.15)
    m.add('box', 'hem', c=(11.2, top - 12.2, 2.0), b=(4.2, 0.6, 0.3), r=0.1)
    m.add('box', 'stripe', c=(11.2, top - 6.4, 2.3), b=(0.7, 4.8, 0.1), r=0.1)
    m.add('cap', 'wood', a=(6.8, top - 0.6, 2.4), b=(15.4, top - 0.6, 2.2), ra=0.35)
    m.add('cyl', 'bronze', c=(6.8, top - 15.6, 2.4), h=0.4, r=1.2, rr=0.2)
    m.add('cyl', 'active' if rally else 'eye', c=(6.8, top - 16.8, 2.4), h=1.0, r=0.9, rr=0.2)
    return m


STANDARD_F = F(cloth=dict(base='#8a2a3e'), hem=dict(base='#d0a050'), stripe=dict(base='#d0a050'), mask=dict(base='#e0d2b0'),
               wrap=dict(base='#3a3244'), boot=dict(base='#2a2430'), void=dict(base='#1a1420'), bronze=dict(base='#a87a44', spec=True),
               wood=dict(base='#5a4034'), active=dict(ramp=glow('#a02a1a', '#ff6a3a', '#ffc070', '#fff0c0'), emit=True),
               eye=dict(ramp=glow('#7a5a10', '#ffd060', '#fff0a0', '#fffbe0'), emit=True))


# ------------------------------------------------------------------ Threadkeeper: the spool spider
def threadkeeper_f(active=False):
    """a long-legged teal weaver with a porcelain mask face, a big glowing thread spool on its back that pays out a
    line; active = spool spinning bright"""
    m = Model()
    for s in (-1, 1):
        for z, a in ((4.2, 30), (1.4, 10), (-1.4, -10), (-4.2, -30)):
            root = V([2.6 * s, 10.0, z * 0.5])
            knee = V([9.6 * s, 15.0, z * 1.5])
            foot = V([12.0 * s, 0.5, z * 2.0])
            m.add('cap', 'leg', a=tuple(root), b=tuple(knee), ra=0.8, rb=0.7)
            m.add('cap', 'leg', a=tuple(knee), b=tuple(foot), ra=0.7, rb=0.25)
            m.add('sph', 'joint', c=tuple(knee), r=0.9)
    m.add('ell', 'body', c=(0, 10.4, -0.8), r=(4.8, 3.6, 5.6), k=1.0)
    m.add('ell', 'body', c=(0, 10.0, 4.6), r=(3.2, 2.8, 2.6), k=1.2)
    m.add('ell', 'mask', c=(0, 10.6, 7.0), r=(2.6, 2.6, 1.2), k=0.4, paint=eyes_paint(26, 6, 9, mat='eye'))
    for x in (-1.0, 0.0, 1.0):
        m.add('sph', 'eye', c=(x * 1.4, 12.2 + abs(x) * -0.3, 7.6), r=0.35)
    # spool
    sp = V([0, 15.6, -3.6])
    m.add('cyl', 'rim', c=tuple(sp), R=rot_z(deg(90)), h=3.4, r=3.0, rr=0.6)
    m.add('cyl', 'thread', c=tuple(sp), R=rot_z(deg(90)), h=2.8, r=3.2 if active else 2.9, rr=0.5)
    for s in (-1, 1):
        m.add('cyl', 'rim', c=tuple(sp + V([3.4 * s, 0, 0])), R=rot_z(deg(90)), h=0.4, r=3.6, rr=0.2)
    m.add('cap', 'thread', a=tuple(sp + V([0, -2.6, -2.0])), b=(0, 6.0, -9.0), ra=0.25)
    return m


WEAVER_F = F(leg=dict(base='#3a2e48'), joint=dict(base='#5a4a6a', spec=True), body=dict(base='#2e5a66'), mask=dict(base='#c8d4d0'),
             rim=dict(base='#b08a5a', spec=True), thread=dict(ramp=glow('#2a5a70', '#5ac8e0', '#b0f4f0', '#f0ffff'), emit=True),
             eye=dict(ramp=glow('#2a4a70', '#6ac0ff', '#c0f0ff', '#f0ffff'), emit=True))


# ------------------------------------------------------------------ Tollwing: the coin-thief bat
def tollwing_f(flap=0.4, loaded=False):
    """a purple bat-winged collector with a brass beak mask and a hanging coin purse (fat and glinting when it has
    stolen gold), tattered wing membranes; flies"""
    m = Model(); y0 = 17.0
    m.add('ell', 'body', c=(0, y0, 0), r=(3.6, 4.4, 3.4), k=0)
    m.add('sph', 'body', c=(0, y0 + 4.6, 1.4), r=3.0, k=1.2)
    for s in (-1, 1):
        m.add('cap', 'body', a=(1.8 * s, y0 + 6.6, 1.0), b=(3.6 * s, y0 + 10.4, 0.0), ra=1.2, rb=0.2, k=0.4)      # ears
    m.add('ell', 'mask', c=(0, y0 + 4.2, 3.6), r=(2.2, 1.6, 1.6), k=0.6, paint=eyes_paint(30, 10, 9, mat='eye'))
    m.add('cap', 'beak', a=(0, y0 + 3.6, 4.8), b=(0, y0 + 2.0, 7.6), ra=0.9, rb=0.2)
    up = 8.0 * (flap - 0.5) * 2
    for s in (-1, 1):
        sh = V([3.0 * s, y0 + 2.6, -0.4])
        el = V([9.0 * s, y0 + 4.0 + up * 0.5, -1.4])
        tip = V([16.0 * s, y0 + 1.0 + up, -3.0])
        m.add('cap', 'bone', a=tuple(sh), b=tuple(el), ra=0.8, rb=0.6)
        m.add('cap', 'bone', a=tuple(el), b=tuple(tip), ra=0.6, rb=0.2)
        for k, f in enumerate((0.0, 0.5, 1.0)):
            p = el + (tip - el) * f
            m.add('cap', 'wing', a=tuple(p), b=tuple(V([4.0 * s + 6.0 * s * f, y0 - 4.0 + up * 0.3 * f, -1.0])), ra=0.3)
        m.add('box', 'wing', c=tuple((sh + el + tip) / 3 + V([0, -2.2, 0])), R=rot_z(deg(-12 * s + up * 2 * s)), b=(6.0, 3.0, 0.2), r=0.2)
    m.add('cap', 'brass', a=(0, y0 - 3.4, 1.0), b=(0, y0 - 5.0, 1.2), ra=0.3)
    m.add('sph', 'bag', c=(0, y0 - 6.4 - (0.6 if loaded else 0), 1.2), r=2.6 if loaded else 1.8)
    if loaded:
        for (x, z) in ((-1.2, 2.6), (1.0, 2.4), (0.0, 3.2)):
            m.add('cyl', 'brass', c=(x, y0 - 4.4, 1.0 + z * 0.3), R=rot_x(deg(70)), h=0.2, r=0.8, rr=0.1)
    return m


TOLL_F = F(body=dict(base='#4a3a66'), wing=dict(base='#7a4a72'), bone=dict(base='#2e2440'), mask=dict(base='#c89a50', spec=True),
           beak=dict(base='#a07a40', spec=True), brass=dict(base='#e0b050', spec=True), bag=dict(base='#6a4434'),
           eye=dict(ramp=glow('#5a2a6a', '#d08aff', '#f0d0ff', '#ffffff'), emit=True))


# ------------------------------------------------------------------ the Sapper's keg
def keg_f():
    """a squat powder keg with iron hoops, a skull brand and a sputtering fuse"""
    m = Model()
    m.add('cyl', 'keg', c=(0, 4.0, 0), h=4.0, r=3.8, rr=1.0)
    for y in (1.6, 6.4):
        m.add('tor', 'hoop', c=(0, y, 0), r=0.5).p['R'] = 3.9
    def brand(lp, ln):
        out = none_arr(len(lp))
        out[((lp[:, 0]) ** 2 + (lp[:, 1] - 0.6) ** 2 < 2.2) & (lp[:, 2] > 2)] = 'mark'
        return out
    m.add('cyl', 'keg', c=(0, 4.0, 0.05), h=3.9, r=3.8, rr=1.0, k=0.2, paint=brand)
    m.add('cap', 'fuse', a=(0.8, 8.0, 0), b=(2.0, 10.4, 0.6), ra=0.3)
    m.add('sph', 'spark', c=(2.2, 10.8, 0.7), r=0.9)
    return m


KEG_F = F(keg=dict(base='#8a5a36'), hoop=dict(base='#3e4252', spec=True), mark=dict(base='#3a2420'), fuse=dict(base='#d8c49a'),
          spark=dict(ramp=glow('#c0601e', '#ffb347', '#fff0a0', '#ffffff'), emit=True))


FOES_B = {'broodsack': (broodsack_f, BROOD_F), 'mite': (mite_f, MITE_F), 'glimmer': (glimmer_f, GLIMMER_F),
          'bulwark': (bulwark_f, BULWARK_F), 'kilnback': (kilnback_f, KILN_F), 'standardbearer': (standardbearer_f, STANDARD_F),
          'threadkeeper': (threadkeeper_f, WEAVER_F), 'tollwing': (tollwing_f, TOLL_F), 'keg': (keg_f, KEG_F)}
# alternate states shown on the sheet (the game draws them from their own atlases)
ALT_B = {'kilnback': dict(cracked=True), 'standardbearer': dict(rally=True), 'threadkeeper': dict(active=True),
         'tollwing': dict(loaded=True), 'broodsack': dict(burst=1.0)}
