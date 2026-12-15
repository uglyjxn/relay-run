"""Round 3 model redesigns (jan 2026-12-14: "new designs, same identity"). Every unit keeps its role, main colour and
tower prop, but gets a new silhouette, outfit and parts. Runners keep void faces with glowing eyes (jan's rule).
Same SDF Model API as tools/art_b (model units: runners ~44 tall, feet at y 0, +z = front)."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b')]
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg
from models import spot
from models2 import glow, none_arr, WHITE

V = np.array


def eyes_paint(yaw=20, pitch=-2, ang=9, sx=0.8, sy=0.75, mat='eye', slit=False):
    def face(lp, ln):
        out = none_arr(len(lp))
        for s in (-1, 1):
            e = spot(lp, yaw * s, pitch, ang, sx=sx * (1.6 if slit else 1), sy=sy * (0.45 if slit else 1))
            out[e] = mat
            out[spot(lp, yaw * s - 2.5, pitch + 1, ang * 0.35) & e] = 'eyehi'
        return out
    return face


BASE = {
    'void': dict(base='#1c1626', spread=.5), 'eyehi': dict(ramp=WHITE('#fffbe8'), emit=True),
    'boot': dict(base='#3e3846'), 'sole': dict(base='#2a2632'), 'leather': dict(base='#7a5038'),
    'belt': dict(base='#5a3a2c'), 'trim': dict(base='#d2a25c', spec=True), 'iron': dict(base='#5a6076', spec=True),
    'pants': dict(base='#4e4a5c'), 'glove': dict(base='#8a6448'),
}


def legs(m, x=3.4, hip=11.0, boot_h=1.0, tall_boot=False, pants='pants'):
    for s in (-1, 1):
        xx = x * s
        m.add('ell', 'boot', c=(xx, 2.2, 1.2), r=(3.1, 2.4, 4.3), k=0)
        m.add('ell', 'sole', c=(xx, 0.5, 1.2), r=(3.2, 0.8, 4.4), k=0.5)
        if tall_boot:
            m.add('cap', 'boot', a=(xx, 3.0, 0.2), b=(xx * 0.95, 7.5, 0.0), ra=2.7, rb=2.9, k=0.8)
            m.add('tor', 'boot', c=(xx * 0.95, 7.6, 0.0), r=0.8).p['R'] = 2.8
        m.add('cap', pants, a=(xx, 4.5, 0.0), b=(xx * 0.85, hip, 0.0), ra=2.3, rb=2.8, k=1.0)


def arm(m, s, sh, hand, mat, r0=2.5, r1=2.2, glove='glove', cuff=None):
    sh = V(sh, float); hand = V(hand, float)
    m.add('cap', mat, a=tuple(sh), b=tuple(hand + V([-0.3 * s, 1.8, -0.3])), ra=r0, rb=r1, k=0.6)
    if cuff:
        m.add('cyl', cuff, c=tuple(hand + V([-0.3 * s, 1.9, -0.3])), R=rot_z(deg(-18 * s)), h=0.9, r=r1 + 0.4, rr=0.4, k=0)
    m.add('sph', glove, c=tuple(hand), r=2.1, k=0)


def belt(m, y, rx, rz, mat='belt', buckle='trim'):
    m.add('cyl', mat, c=(0, y, 0), h=1.0, r=1.0, k=0)          # placeholder replaced below (scaled ellipse ring)
    m.prims.pop()
    m.add('ell', mat, c=(0, y, 0), r=(rx, 1.1, rz), k=0)
    if buckle:
        m.add('box', buckle, c=(0, y, rz - 0.2), b=(1.3, 1.1, 0.5), r=0.3, k=0)


def bolt(m, a, b, ra=0.7):
    a = V(a, float); b = V(b, float); d = (b - a) / np.linalg.norm(b - a)
    m.add('cap', 'shaft', a=tuple(a), b=tuple(b), ra=ra)
    m.add('cap', 'tip', a=tuple(b - d * 0.8), b=tuple(b + d * 3.0), ra=ra * 1.9, rb=0.2)
    side = np.cross(d, (0, 0, 1.0)); side = side / max(np.linalg.norm(side), 1e-6)
    for s in (-1, 1):
        m.add('cap', 'fletch', a=tuple(a + d * 0.4 + side * s * 0.3), b=tuple(a + d * 2.6 + side * s * 1.5), ra=0.5, rb=0.3)


# ================================================================================================ RUNNERS
CHUDDY = dict(BASE, hood=dict(base='#a8343e'), cape=dict(base='#8a2a36'), capein=dict(base='#4a2030'),
              jerkin=dict(base='#8a6040'), strap=dict(base='#5a3a2c'), wood=dict(base='#a8703e'), wooddk=dict(base='#6e4428'),
              shaft=dict(base='#c8a070'), tip=dict(base='#c8ccd6', spec=True), fletch=dict(base='#d04a40'),
              string=dict(ramp=WHITE('#efe6cf')), eye=dict(ramp=glow('#8a5a10', '#ffc94a', '#ffe07a', '#fff4c0'), emit=True))


def chuddy():
    """Bolt scout: pointed crimson hood + short cape that flares out, leather jerkin with a bandolier of bolts,
    an arm-ballista strapped to the left forearm, tall boots"""
    m = Model()
    legs(m, tall_boot=True)
    m.add('ell', 'jerkin', c=(0, 15.0, 0.2), r=(6.6, 6.4, 5.2), k=2.0)
    m.add('ell', 'jerkin', c=(0, 11.0, 0.3), r=(7.0, 2.8, 5.6), k=2.0)
    belt(m, 11.6, 7.1, 5.7)
    # bandolier with three bolts across the chest
    def band(lp, ln):
        out = none_arr(len(lp))
        bnd = lp[:, 1] - (0.85 * lp[:, 0] + 15.0)
        out[(np.abs(bnd) < 1.1) & (lp[:, 2] > -1)] = 'strap'
        return out
    m.add('ell', 'jerkin', c=(0, 15.0, 0.6), r=(6.4, 6.0, 5.0), k=0.5, paint=band)
    for i, x in enumerate((-3.0, -0.6, 1.8)):
        bolt(m, (x, 12.2 + 0.85 * x, 5.4), (x + 0.6, 17.8 + 0.85 * x, 5.4), ra=0.45)
    # cape: wide flare behind, cut short
    m.add('ell', 'cape', c=(0, 15.5, -3.2), r=(8.6, 8.0, 3.2), k=1.0)
    m.add('ell', 'cape', c=(0, 11.0, -4.2), r=(9.6, 3.6, 2.8), k=2.0)
    m.add('ell', 'cape', c=(0, 20.5, -0.5), r=(7.6, 2.6, 6.2), k=1.5)      # shoulder mantle
    # arms; left forearm carries the arm-ballista
    arm(m, -1, (-6.6, 19.0, 0.4), (-9.6, 11.8, 3.6), 'jerkin', cuff='strap')
    arm(m, 1, (6.6, 19.0, 0.4), (9.2, 11.8, 2.4), 'jerkin', cuff='strap')
    m.add('box', 'wooddk', c=(-10.0, 14.2, 4.6), R=rot_x(deg(-30)), b=(1.4, 1.2, 4.0), r=0.5)
    for s in (-1, 1):
        m.add('cap', 'wood', a=(-10.0, 15.6, 7.6), b=(-10.0 + 5.2 * s, 16.8, 5.4), ra=0.9, rb=0.6)
        m.add('cap', 'string', a=(-10.0 + 5.2 * s, 16.8, 5.4), b=(-10.0, 15.8, 2.6), ra=0.25)
    bolt(m, (-10.0, 15.9, 2.6), (-10.0, 17.0, 9.0), ra=0.5)
    # head: void face in a pointed hood
    m.add('sph', 'void', c=(0, 27.0, 1.0), r=7.6, k=0.5, paint=eyes_paint(22, -4, 10))
    m.add('ell', 'hood', c=(0, 27.8, -0.6), r=(8.8, 8.6, 8.6), k=0)
    m.add('sph', 'void', c=(0, 26.6, 6.0), r=6.4, sub=True, k=0.6)        # hood opening
    m.add('sph', 'void', c=(0, 26.6, 2.6), r=6.9, k=0, paint=eyes_paint(24, -6, 11))
    m.add('cap', 'hood', a=(0, 33.0, -4.0), b=(0.6, 40.5, -9.0), ra=4.2, rb=0.6, k=1.6)   # hood point flops back
    m.add('ell', 'hood', c=(0, 21.8, 0.6), r=(7.4, 2.6, 6.4), k=1.0)
    return m


KESTREL = dict(BASE, jacket=dict(base='#c0703a'), jacketdk=dict(base='#7a3e2c'), copper=dict(base='#c87a44', spec=True),
               goggle=dict(base='#5a6076', spec=True), lens=dict(ramp=glow('#1a6a7a', '#3ad0e0', '#8af4ff', '#e0ffff'), emit=True),
               orb=dict(ramp=glow('#1a6a7a', '#3ad0e0', '#8af4ff', '#e0ffff'), emit=True), cap_=dict(base='#6a3a2c'),
               scarf=dict(base='#e0c890'), eye=dict(ramp=glow('#1a6a7a', '#3ad0e0', '#8af4ff', '#e0ffff'), emit=True))


def kestrel():
    """Arc tinkerer: copper flight jacket with a high collar, aviator cap with big goggles pushed up, a coil tank on
    the back with a glowing orb on a mast, a coil gauntlet on the right hand"""
    m = Model()
    legs(m, x=3.2)
    m.add('ell', 'jacket', c=(0, 15.2, 0), r=(6.8, 6.8, 5.4), k=2.0)
    m.add('ell', 'jacketdk', c=(0, 10.6, 0), r=(7.0, 2.6, 5.6), k=1.6)
    belt(m, 11.8, 7.0, 5.6, buckle='copper')
    for x in (-4.5, 4.5):
        m.add('box', 'leather', c=(x, 10.6, 4.2), b=(1.6, 1.8, 1.0), r=0.4)      # pouches
    m.add('ell', 'jacketdk', c=(0, 21.2, 0.4), r=(6.6, 2.6, 6.0), k=1.2)          # high collar
    arm(m, -1, (-6.8, 19.2, 0.2), (-9.4, 12.0, 2.6), 'jacket', cuff='copper')
    arm(m, 1, (6.8, 19.2, 0.2), (10.0, 12.6, 3.4), 'jacket')
    # coil gauntlet: copper rings round the right forearm, orb in the palm
    for i in range(3):
        m.add('tor', 'copper', c=(9.2 + i * 0.25, 14.6 - i * 1.0, 2.4 + i * 0.3), R=rot_z(deg(-18)), r=0.55).p['R'] = 2.6
    m.add('sph', 'orb', c=(10.4, 11.4, 4.8), r=1.3, k=0)
    # back tank + mast + orb
    m.add('cyl', 'copper', c=(0, 16.0, -6.4), h=4.6, r=3.4, rr=1.0)
    for y in (13.0, 16.0, 19.0):
        m.add('tor', 'cap_', c=(0, y, -6.4), r=0.6).p['R'] = 3.5
    m.add('cap', 'iron', a=(1.6, 20.0, -6.8), b=(5.0, 37.0, -8.0), ra=0.6, rb=0.5)
    m.add('sph', 'orb', c=(5.2, 39.0, -8.1), r=2.6, k=0)
    m.add('tor', 'copper', c=(5.2, 39.0, -8.1), R=rot_x(deg(80)), r=0.4).p['R'] = 2.6
    # head: aviator cap with ear flaps, goggles up on the brow
    m.add('sph', 'void', c=(0, 27.0, 1.0), r=7.4, k=0.5, paint=eyes_paint(22, -6, 10))
    m.add('ell', 'cap_', c=(0, 29.0, -0.4), r=(8.0, 6.6, 8.0), k=0)
    m.add('sph', 'void', c=(0, 25.8, 5.8), r=6.4, sub=True, k=0.5)
    m.add('sph', 'void', c=(0, 26.4, 2.0), r=6.9, k=0, paint=eyes_paint(24, -8, 11))
    for s in (-1, 1):
        m.add('ell', 'cap_', c=(6.8 * s, 24.4, 0.2), r=(1.6, 4.2, 3.0), k=0.8)
        m.add('cyl', 'goggle', c=(3.0 * s, 33.0, 4.8), R=rot_x(deg(55)), h=0.9, r=2.4, rr=0.4, k=0)
        m.add('cyl', 'lens', c=(3.0 * s, 33.5, 5.5), R=rot_x(deg(70)), h=0.3, r=1.7, k=0)
    m.add('tor', 'goggle', c=(0, 32.0, 0.0), R=rot_x(deg(-22)), r=0.6).p['R'] = 7.4
    m.add('ell', 'scarf', c=(0, 21.6, 2.4), r=(6.0, 2.0, 5.0), k=0.8)
    m.add('cap', 'scarf', a=(4.0, 21.4, -3.0), b=(9.0, 18.0, -7.0), ra=1.4, rb=1.0)
    return m


LAMP = dict(BASE, coat=dict(base='#3e5a9a'), coatdk=dict(base='#2a3a6a'), bronze=dict(base='#c08a3a', spec=True),
            staff=dict(base='#6e4428'), flame=dict(ramp=glow('#a04a10', '#ff9a3a', '#ffd070', '#fff4c0'), emit=True),
            glass=dict(ramp=glow('#8a5a10', '#ffb040', '#ffe08a', '#fffbe0'), emit=True),
            eye=dict(ramp=glow('#8a5a10', '#ffc94a', '#ffe07a', '#fff4c0'), emit=True))


def lamplighter():
    """Bell keeper: very tall and thin, a long blue coat to the ground with a split hem, the head is a bronze BELL
    (a bell-shaped helm with the eye slit as its mouth), a long lantern pole with a small bell under the lamp"""
    m = Model()
    for s in (-1, 1):
        m.add('ell', 'boot', c=(2.6 * s, 1.8, 1.6), r=(2.4, 1.8, 3.6), k=0)
    # long coat: tapered cone, split at the front
    m.add('cap', 'coat', a=(0, 3.0, 0), b=(0, 22.0, 0), ra=7.4, rb=4.8, k=0)
    m.add('box', 'coatdk', c=(0, 5.0, 6.6), b=(0.8, 4.0, 1.4), r=0.3, sub=True)
    for y in (12.0, 15.0, 18.0):
        m.add('sph', 'bronze', c=(0, y, 5.6 - (y - 12) * 0.12), r=0.7, k=0)
    m.add('ell', 'coatdk', c=(0, 21.4, 0), r=(6.8, 2.2, 5.6), k=1.0)          # shoulder cape
    m.add('ell', 'belt', c=(0, 13.2, 0), r=(6.0, 1.0, 5.3), k=0)
    arm(m, -1, (-5.6, 20.0, 0), (-7.6, 12.2, 3.0), 'coat', r0=2.0, r1=1.8)
    arm(m, 1, (5.6, 20.0, 0), (8.0, 14.6, 3.2), 'coat', r0=2.0, r1=1.8)
    # bell helm
    m.add('sph', 'void', c=(0, 26.6, 0.6), r=5.6, k=0)
    m.add('cap', 'bronze', a=(0, 24.0, 0), b=(0, 31.0, 0), ra=7.0, rb=5.4, k=0.6)
    m.add('sph', 'bronze', c=(0, 31.2, 0), r=5.4, k=1.0)
    m.add('tor', 'bronze', c=(0, 23.6, 0), r=1.2).p['R'] = 7.6
    m.add('tor', 'bronze', c=(0, 30.0, 0), r=0.5).p['R'] = 5.6
    m.add('box', 'void', c=(0, 27.2, 6.2), b=(5.2, 1.3, 3.0), r=0.4, sub=True)        # eye slit
    m.add('ell', 'void', c=(0, 27.2, 3.8), r=(5.2, 1.6, 2.4), k=0, paint=eyes_paint(26, 0, 12, slit=True))
    m.add('cap', 'bronze', a=(0, 35.0, 0), b=(0, 37.6, 0), ra=1.4, rb=1.0)
    m.add('tor', 'bronze', c=(0, 38.0, 0), R=rot_x(deg(90)), r=0.6).p['R'] = 1.4
    # lantern pole in the right hand, longer than the keeper
    m.add('cap', 'staff', a=(8.4, 1.0, 3.4), b=(8.0, 40.0, 3.2), ra=0.7)
    m.add('cap', 'staff', a=(8.0, 39.0, 3.2), b=(12.6, 41.0, 3.2), ra=0.6)
    m.add('cap', 'iron', a=(12.6, 41.0, 3.2), b=(12.6, 38.6, 3.2), ra=0.3)
    m.add('cyl', 'iron', c=(12.6, 37.8, 3.2), h=0.5, r=2.0, rr=0.2)
    m.add('cyl', 'glass', c=(12.6, 35.4, 3.2), h=2.0, r=1.6, rr=0.3)
    m.add('cyl', 'iron', c=(12.6, 33.0, 3.2), h=0.5, r=2.0, rr=0.2)
    m.add('cap', 'bronze', a=(12.6, 31.6, 3.2), b=(12.6, 29.0, 3.2), ra=0.6, rb=1.6)    # the small bell
    return m


WARDEN = dict(BASE, plate=dict(base='#6a7088', spec=True), platedk=dict(base='#4a4e62', spec=True), brass=dict(base='#c8a050', spec=True),
              tabard=dict(base='#2e4a8a'), mortar=dict(base='#3e4252', spec=True), shell=dict(base='#2a2a34', spec=True),
              fuse=dict(ramp=glow('#a04a10', '#ff9a3a', '#ffd070', '#fff4c0'), emit=True),
              eye=dict(ramp=glow('#8a3a10', '#ff8a3a', '#ffc070', '#fff0c0'), emit=True))


def warden():
    """Siege warden: wide and low, heavy pauldrons, a short MORTAR barrel on the right shoulder (fuse lit), a
    tower shield on the left arm, a round kettle helm with a glowing eye slit, short tabard"""
    m = Model()
    legs(m, x=4.0, hip=10.0)
    m.add('ell', 'plate', c=(0, 14.6, 0), r=(8.2, 6.8, 6.2), k=2.0)
    def tab(lp, ln):
        out = none_arr(len(lp))
        out[(np.abs(lp[:, 0]) < 3.2) & (lp[:, 2] > 2) & (lp[:, 1] < 0.5)] = 'tabard'
        return out
    m.add('ell', 'plate', c=(0, 14.6, 0.2), r=(8.0, 6.6, 6.0), k=0.5, paint=tab)
    m.add('box', 'tabard', c=(0, 8.0, 5.4), b=(3.2, 3.6, 0.6), r=0.4)
    belt(m, 10.6, 8.2, 6.2, buckle='brass')
    for s in (-1, 1):
        m.add('ell', 'platedk', c=(8.0 * s, 19.6, 0), r=(4.6, 3.0, 5.0), k=0.8)
        for i in range(3):
            m.add('sph', 'brass', c=(8.6 * s + i * 1.2 * s - 1.2 * s, 21.6, 2.8), r=0.45, k=0)
    arm(m, -1, (-8.0, 18.0, 0), (-10.4, 11.0, 3.0), 'platedk', r0=2.8, r1=2.6)
    arm(m, 1, (8.0, 18.0, 0), (10.6, 11.6, 3.0), 'platedk', r0=2.8, r1=2.6)
    # tower shield on the left arm
    m.add('box', 'plate', c=(-12.8, 12.6, 3.4), R=rot_y(deg(-18)), b=(0.8, 7.6, 4.6), r=0.8)
    m.add('box', 'brass', c=(-13.6, 12.6, 3.6), R=rot_y(deg(-18)), b=(0.3, 7.0, 0.8), r=0.2)
    m.add('box', 'brass', c=(-13.6, 14.6, 3.6), R=rot_y(deg(-18)), b=(0.3, 0.8, 4.0), r=0.2)
    # shoulder mortar
    MR = rot_z(deg(-12)) @ rot_x(deg(-18))           # big mortar carried on the back, mouth up behind the helm
    m.add('cyl', 'mortar', c=(3.0, 27.0, -8.0), R=MR, h=7.0, r=4.4, rr=0.8, k=0)
    m.add('cyl', 'shell', c=(4.6, 34.0, -10.4), R=MR, h=2.0, r=3.2, sub=True)
    m.add('tor', 'brass', c=(4.5, 33.6, -10.2), R=MR, r=0.9).p['R'] = 4.4
    m.add('tor', 'brass', c=(2.4, 24.0, -7.0), R=MR, r=0.9).p['R'] = 4.4
    m.add('sph', 'shell', c=(4.3, 33.6, -10.0), r=2.4, k=0)
    m.add('cap', 'leather', a=(7.0, 21.0, 3.0), b=(-5.0, 12.0, 5.6), ra=0.8)       # strap across
    m.add('cap', 'fuse', a=(4.3, 35.6, -10.0), b=(5.6, 37.6, -10.6), ra=0.45)
    # kettle helm
    m.add('sph', 'void', c=(0, 25.2, 1.0), r=6.0, k=0.5)
    m.add('ell', 'plate', c=(0, 27.4, 0), r=(7.0, 6.4, 7.0), k=0)
    m.add('box', 'void', c=(0, 25.8, 6.0), b=(4.6, 1.0, 2.6), r=0.3, sub=True)
    m.add('ell', 'void', c=(0, 25.8, 3.4), r=(4.8, 1.4, 2.8), k=0, paint=eyes_paint(24, 0, 12, slit=True))
    m.add('cyl', 'platedk', c=(0, 28.8, 0), h=0.5, r=8.0, rr=0.4, k=0)           # brim
    m.add('box', 'brass', c=(0, 29.8, 6.2), b=(0.5, 2.6, 0.8), r=0.2)
    return m


VESPER = dict(BASE, robe=dict(base='#6a3e9a'), robedk=dict(base='#3e2a5e'), prism=dict(ramp=glow('#5a3a9a', '#b08aff', '#e0c8ff', '#ffffff'), emit=True),
              brass=dict(base='#c8a050', spec=True), eye=dict(ramp=glow('#5a3a9a', '#b08aff', '#e0c8ff', '#ffffff'), emit=True))


def vesper():
    """Prism seer: a cowled violet robe that widens into a bell, crystal shards growing from the shoulders,
    a prism floating above the raised left hand inside a brass ring"""
    m = Model()
    m.add('cap', 'robe', a=(0, 1.5, 0), b=(0, 21.0, 0), ra=8.2, rb=5.0, k=0)
    m.add('ell', 'robedk', c=(0, 1.4, 0), r=(8.4, 1.4, 8.4), k=0.6)
    def trim(lp, ln):
        out = none_arr(len(lp))
        out[(np.abs(lp[:, 0]) < 1.0) & (lp[:, 2] > 0)] = 'brass'
        return out
    m.add('cap', 'robe', a=(0, 1.6, 0.1), b=(0, 20.8, 0.1), ra=8.1, rb=4.9, k=0.2, paint=trim)
    for s in (-1, 1):
        for i, (dx, dy, a) in enumerate(((5.6, 21.6, 30), (7.0, 20.2, 58), (4.2, 22.8, 6))):
            m.add('cap', 'prism', a=(dx * s, dy, -0.6), b=((dx + 4.4 * np.sin(deg(a))) * s, dy + 6.2 * np.cos(deg(a)), -1.2), ra=1.4, rb=0.25)
    arm(m, -1, (-5.2, 19.6, 0), (-8.0, 25.0, 3.6), 'robe', r0=2.0, r1=2.4)
    arm(m, 1, (5.2, 19.6, 0), (7.0, 12.4, 3.0), 'robe', r0=2.0, r1=2.4)
    m.add('tor', 'brass', c=(-8.6, 32.0, 4.0), R=rot_x(deg(75)), r=0.6).p['R'] = 4.2
    m.add('cap', 'prism', a=(-8.6, 28.4, 4.0), b=(-8.6, 32.0, 4.0), ra=0.2, rb=2.6)
    m.add('cap', 'prism', a=(-8.6, 32.0, 4.0), b=(-8.6, 36.4, 4.0), ra=2.6, rb=0.2)
    m.add('sph', 'void', c=(0, 26.0, 1.0), r=6.6, k=0.4, paint=eyes_paint(22, -4, 10))
    m.add('ell', 'robedk', c=(0, 27.2, -0.6), r=(7.8, 8.4, 8.0), k=0)
    m.add('ell', 'void', c=(0, 25.8, 5.6), r=(5.2, 6.0, 4.0), sub=True, k=0.6)
    m.add('sph', 'void', c=(0, 25.8, 2.0), r=6.0, k=0, paint=eyes_paint(24, -4, 11))
    m.add('cap', 'robedk', a=(0, 33.0, -2.0), b=(0, 37.0, -1.0), ra=3.4, rb=0.4, k=1.4)
    return m


BRACKEN = dict(BASE, cloak=dict(base='#4e6a34'), cloakdk=dict(base='#344a26'), capm=dict(base='#b0483a'), dots=dict(base='#f0e0c8'),
               gill=dict(base='#d8b890'), glass=dict(ramp=glow('#4a7a20', '#9ad040', '#d0f080', '#f4ffd0'), emit=True),
               copper=dict(base='#c87a44', spec=True), eye=dict(ramp=glow('#4a7a20', '#9ad040', '#d0f080', '#f4ffd0'), emit=True))


def bracken():
    """Spore forager: short and round, a huge red toadstool cap as the hat (spotted, gills under the brim), a mossy
    leaf cloak, a copper flask still on the back with a glowing spore bottle"""
    m = Model()
    legs(m, x=3.0, hip=8.6)
    m.add('ell', 'cloak', c=(0, 12.0, 0), r=(7.6, 7.2, 6.4), k=2.0)
    def leaves(lp, ln):
        out = none_arr(len(lp))
        row = np.floor((lp[:, 1] + 20) / 2.4).astype(int)
        scal = np.sin(lp[:, 0] * 1.3 + row * 1.7) > 0.4
        out[scal & ((lp[:, 1] + 20) % 2.4 < 0.8)] = 'cloakdk'
        return out
    m.add('ell', 'cloak', c=(0, 12.0, 0.1), r=(7.5, 7.1, 6.3), k=0.4, paint=leaves)
    arm(m, -1, (-6.4, 15.0, 0.6), (-8.6, 9.6, 3.4), 'cloak')
    arm(m, 1, (6.4, 15.0, 0.6), (8.6, 9.6, 3.4), 'cloak')
    m.add('cyl', 'copper', c=(0, 13.4, -6.6), h=3.6, r=3.0, rr=1.2)
    m.add('cap', 'copper', a=(2.2, 16.0, -6.6), b=(5.6, 19.6, -7.0), ra=0.6)
    m.add('cyl', 'glass', c=(-2.6, 18.2, -6.4), h=2.0, r=1.3, rr=0.5)
    m.add('sph', 'void', c=(0, 20.0, 1.2), r=6.2, k=0.4, paint=eyes_paint(20, -2, 10))
    # toadstool cap
    def spots(lp, ln):
        out = none_arr(len(lp))
        for (a, b) in ((0, 2), (3.4, -1.6), (-3.8, 0.2), (1.8, 4.2), (-2.0, -4.0), (5.0, 3.0), (-5.2, 3.6)):
            out[((lp[:, 0] - a) ** 2 + (lp[:, 2] - b) ** 2 < 1.7) & (lp[:, 1] > 1.0)] = 'dots'
        out[lp[:, 1] < -0.4] = 'gill'
        return out
    m.add('ell', 'capm', c=(0, 26.8, 0), r=(11.6, 5.4, 11.0), k=0, paint=spots)
    m.add('ell', 'capm', c=(0, 22.6, 0), r=(11.4, 2.0, 10.8), sub=True, k=1.0)
    return m


ROOK = dict(BASE, coat=dict(base='#2a8a8a'), coatdk=dict(base='#1e5e66'), scarf=dict(base='#e8d0a0'), kite=dict(base='#e0c060'),
            kite2=dict(base='#c84a3a'), wood=dict(base='#a8703e'), rope=dict(base='#d8c49a'),
            eye=dict(ramp=glow('#1a6a7a', '#3ad0e0', '#8af4ff', '#e0ffff'), emit=True))


def rook():
    """Kite rider (hovers): teal flight coat with long tails, a long scarf streaming back, a diamond kite on a frame
    on the back like wings, a winch reel at the hip with the line running up to the kite, round flight helmet"""
    m = Model()
    for s in (-1, 1):
        m.add('ell', 'boot', c=(2.8 * s, 4.0, 0.6), r=(2.4, 2.4, 3.2), k=0)
        m.add('cap', 'pants', a=(2.8 * s, 5.4, 0), b=(2.6 * s, 11.0, 0), ra=2.0, rb=2.6, k=1.0)
    m.add('ell', 'coat', c=(0, 15.6, 0), r=(6.4, 6.6, 5.2), k=2.0)
    for s in (-1, 1):
        m.add('cap', 'coatdk', a=(2.6 * s, 11.0, -3.6), b=(4.0 * s, 4.0, -6.0), ra=2.0, rb=0.8, k=0.4)   # coat tails
    belt(m, 11.6, 6.6, 5.4)
    m.add('cyl', 'wood', c=(-7.4, 11.2, 1.0), R=rot_z(deg(90)), h=1.2, r=2.4, rr=0.4)    # winch reel
    m.add('tor', 'rope', c=(-7.4, 11.2, 1.0), R=rot_z(deg(90)), r=0.7).p['R'] = 1.7
    arm(m, -1, (-6.4, 19.2, 0), (-8.6, 13.2, 3.0), 'coat')
    arm(m, 1, (6.4, 19.2, 0), (9.0, 21.0, 2.4), 'coat')                      # waving the line hand up
    # kite on the back: two big diamond panels like wings
    for s in (-1, 1):
        m.add('box', 'kite' if s < 0 else 'kite2', c=(6.4 * s, 22.0, -6.6), R=rot_z(deg(-35 * s)) @ rot_y(deg(10 * s)), b=(5.6, 5.6, 0.25), r=0.15)
    m.add('cap', 'wood', a=(-11.6, 22.0, -6.4), b=(11.6, 22.0, -6.4), ra=0.4)
    m.add('cap', 'wood', a=(0, 14.0, -6.4), b=(0, 32.0, -6.4), ra=0.4)
    m.add('cap', 'rope', a=(-7.4, 11.6, 2.4), b=(0, 32.0, -6.2), ra=0.2)
    m.add('sph', 'void', c=(0, 26.4, 1.0), r=6.6, k=0.4, paint=eyes_paint(22, -4, 10))
    m.add('ell', 'coatdk', c=(0, 28.4, -0.4), r=(7.4, 6.4, 7.6), k=0)
    m.add('sph', 'void', c=(0, 25.6, 5.6), r=5.8, sub=True, k=0.4)
    m.add('sph', 'void', c=(0, 26.0, 2.0), r=6.2, k=0, paint=eyes_paint(24, -6, 11))
    m.add('ell', 'scarf', c=(0, 21.6, 1.4), r=(6.0, 2.0, 5.6), k=0.8)
    m.add('cap', 'scarf', a=(-3.0, 21.6, -4.0), b=(-12.0, 25.0, -10.0), ra=1.6, rb=1.0)
    return m


LATCH = dict(BASE, apron=dict(base='#9a4a34'), aprondk=dict(base='#6a3026'), cage=dict(base='#5a5868', spec=True),
             brass=dict(base='#d0a04a', spec=True), wood=dict(base='#8a6040'), hat=dict(base='#4a3a34'),
             eye=dict(ramp=glow('#8a3a10', '#ff8a3a', '#ffc070', '#fff0c0'), emit=True))


def latch():
    """Cage trapper: a stooped figure under a big iron CAGE carried like a backpack (a little critter-less trap
    door at the front), heavy leather apron, huge padlock on the belt, wide flat hat with a key on a cord"""
    m = Model()
    legs(m, x=3.4, tall_boot=True)
    m.add('ell', 'apron', c=(0, 14.4, 0.6), r=(7.0, 6.8, 5.6), k=2.0)
    m.add('box', 'aprondk', c=(0, 8.4, 5.2), b=(4.6, 4.2, 0.6), r=0.4)
    belt(m, 11.4, 7.2, 5.8, buckle=None)
    m.add('box', 'brass', c=(3.4, 9.6, 6.2), b=(1.8, 1.6, 0.8), r=0.4)            # padlock
    m.add('tor', 'brass', c=(3.4, 11.4, 6.2), R=rot_x(deg(90)), r=0.4).p['R'] = 1.2
    arm(m, -1, (-6.8, 18.6, 0.6), (-9.4, 11.0, 3.6), 'apron', r0=2.6, r1=2.8, cuff='leather')
    arm(m, 1, (6.8, 18.6, 0.6), (9.4, 11.0, 3.6), 'apron', r0=2.6, r1=2.8, cuff='leather')
    # back cage: frame + bars + roof ring
    cz = -8.0
    m.add('box', 'wood', c=(0, 13.0, cz), b=(6.0, 0.8, 4.4), r=0.3)
    m.add('box', 'wood', c=(0, 27.0, cz), b=(6.0, 0.8, 4.4), r=0.3)
    for x in np.linspace(-5.4, 5.4, 5):
        for z in (cz - 3.8, cz + 3.8):
            m.add('cap', 'cage', a=(x, 13.0, z), b=(x, 27.0, z), ra=0.35)
    for z in np.linspace(cz - 3.8, cz + 3.8, 4):
        for x in (-5.4, 5.4):
            m.add('cap', 'cage', a=(x, 13.0, z), b=(x, 27.0, z), ra=0.35)
    m.add('tor', 'cage', c=(0, 28.4, cz), R=rot_x(deg(90)), r=0.5).p['R'] = 1.6
    for s in (-1, 1):
        m.add('cap', 'leather', a=(4.0 * s, 22.0, -2.6), b=(4.0 * s, 13.0, 4.0), ra=0.7)
    m.add('sph', 'void', c=(0, 24.0, 2.2), r=6.2, k=0.4, paint=eyes_paint(22, -4, 10))
    m.add('cyl', 'hat', c=(0, 27.6, 2.0), R=rot_x(deg(-8)), h=0.5, r=9.4, rr=0.4, k=0)
    m.add('cyl', 'hat', c=(0, 29.6, 1.8), R=rot_x(deg(-8)), h=2.0, r=4.6, rr=1.0, k=0.6)
    m.add('cap', 'leather', a=(-5.0, 27.2, 5.8), b=(-6.6, 21.0, 6.4), ra=0.25)
    m.add('box', 'brass', c=(-6.6, 20.0, 6.4), b=(0.5, 1.4, 0.3), r=0.2)
    return m


RUNNERS = {'chuddy': (chuddy, CHUDDY), 'kestrel': (kestrel, KESTREL), 'lamplighter': (lamplighter, LAMP),
           'warden': (warden, WARDEN), 'vesper': (vesper, VESPER), 'bracken': (bracken, BRACKEN), 'rook': (rook, ROOK),
           'latch': (latch, LATCH)}


# ================================================================================================ TOWERS
import models_hb as MH

TB = MH.mats_for(dict(BASE, stone=dict(base='#8a8478'), stonedk=dict(base='#6a6458'), stonetop=dict(base='#a09a8c'), wood=dict(base='#a0683e'), wooddk=dict(base='#6a4430'),
                      brass=dict(base='#c8a050', spec=True), rope=dict(base='#d8c49a'), cloth=dict(base='#8a2a36')))


def T(**kw):
    return dict(TB, **kw)


def ballista_t(aim=deg(-35)):
    """Ballista: a big crossbow on a wooden turret drum with a slanted iron shield plate at the front, a rack of
    spare bolts on the drum side, red pennant on a pole"""
    m = Model(); top = MH.plinth_hb(m)
    m.add('cyl', 'wooddk', c=(0, top + 3.0, 0), h=3.0, r=7.0, rr=0.8)
    for a in np.linspace(0, 2 * np.pi, 10, endpoint=False):
        m.add('box', 'iron', c=(np.sin(a) * 7.1, top + 3.0, np.cos(a) * 7.1), R=rot_y(a), b=(0.5, 3.0, 0.3), r=0.1)
    m.add('tor', 'iron', c=(0, top + 5.8, 0), r=0.6).p['R'] = 7.0
    R = rot_y(aim)
    P = lambda v: V([0, top + 9.0, 0]) + R @ V(v, float)
    m.add('box', 'wood', c=P((0, 0.6, 1.0)), R=R @ rot_x(deg(-12)), b=(2.0, 1.6, 12.0), r=0.7)
    for s in (-1, 1):
        a = P((0, 1.6, 8.4)); b = P((13.0 * s, 3.6, 2.6))
        m.add('cap', 'wooddk', a=tuple(a), b=tuple(b), ra=1.8, rb=1.0)
        m.add('cap', 'iron', a=tuple(a + (b - a) * 0.3), b=tuple(a + (b - a) * 0.6), ra=2.0, rb=1.6)
        m.add('sph', 'brass', c=tuple(b), r=1.3)
        m.add('cap', 'string', a=tuple(b), b=tuple(P((0, 2.4, -7.0))), ra=0.35)
    m.add('box', 'iron', c=P((0, 4.2, 10.4)), R=R @ rot_x(deg(-30)), b=(5.6, 3.6, 0.6), r=0.4)    # shield plate
    bolt(m, P((0, 3.2, -7.0)), P((0, 4.6, 12.6)), ra=0.8)
    for i, x in enumerate((-1.2, 0.0, 1.2)):
        bolt(m, (6.6 + x * 0.3, top + 2.0, -3.0 + x * 2.0), (6.6 + x * 0.3, top + 12.0, -2.4 + x * 2.0), ra=0.45)
    m.add('cap', 'wooddk', a=(-6.0, top, -4.0), b=(-6.0, top + 22.0, -4.0), ra=0.5)
    m.add('box', 'cloth', c=(-3.4, top + 19.6, -4.0), b=(2.6, 1.8, 0.2), r=0.1)
    return m


BALLISTA_T = T(string=dict(ramp=WHITE('#efe6cf')), shaft=dict(base='#c8a070'), tip=dict(base='#c8ccd6', spec=True), fletch=dict(base='#d04a40'))


def bell_t():
    """Bell: a small timber belfry: four posts, cross braces, a steep shingled roof, the big bronze bell hanging
    inside with its clapper and rope"""
    m = Model(); top = MH.plinth_hb(m)
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.add('box', 'wooddk', c=(6.0 * sx, top + 11.0, 6.0 * sz), b=(1.0, 11.0, 1.0), r=0.3)
    for sz in (-1, 1):
        m.add('cap', 'wood', a=(-6.0, top + 2.0, 6.0 * sz), b=(6.0, top + 10.0, 6.0 * sz), ra=0.5)
    m.add('box', 'wood', c=(0, top + 20.6, 0), b=(7.2, 0.8, 7.2), r=0.3)
    m.add('box', 'wood', c=(0, top + 19.0, 0), b=(7.0, 0.6, 1.0), r=0.2)             # yoke
    # roof: pyramid of 4 slabs
    for a in (0, 90, 180, 270):
        Rr = rot_y(deg(a)) @ rot_x(deg(-48))
        m.add('box', 'roof', c=tuple(rot_y(deg(a)) @ V([0, top + 25.0, 4.4])), R=Rr, b=(8.6, 0.6, 6.4), r=0.3)
    m.add('cap', 'brass', a=(0, top + 28.0, 0), b=(0, top + 32.0, 0), ra=0.5, rb=0.2)
    # bell
    m.add('cap', 'bell', a=(0, top + 9.0, 0), b=(0, top + 16.0, 0), ra=5.0, rb=3.4, k=0.8)
    m.add('sph', 'bell', c=(0, top + 16.0, 0), r=3.4, k=1.0)
    m.add('tor', 'bell', c=(0, top + 8.8, 0), r=0.8).p['R'] = 5.2
    m.add('sph', 'iron', c=(0, top + 9.0, 0), r=1.2)
    m.add('cap', 'rope', a=(3.0, top + 11.0, 2.0), b=(5.0, top + 2.0, 5.0), ra=0.35)
    return m


BELL_T = T(bell=dict(base='#c8903a', spec=True), roof=dict(base='#3e5a9a'))


def mortar_t(aim=deg(30)):
    """Mortar: a squat iron mortar on a stone half-ring bed, iron hoops and a brass muzzle, a pyramid of shells and
    a smoking fuse stick beside it"""
    m = Model(); top = MH.plinth_hb(m)
    m.add('cyl', 'stone', c=(0, top + 1.6, 0), h=1.6, r=8.6, rr=0.8)
    m.add('cyl', 'stone', c=(0, top + 3.4, 0), h=0.6, r=6.0, rr=0.3, sub=True)
    MR = rot_y(aim) @ rot_x(deg(32))
    m.add('sph', 'iron', c=(0, top + 6.0, 0), r=5.2, k=0)
    m.add('cyl', 'iron', c=tuple(V([0, top + 8.0, 0]) + MR @ V([0, 3.4, 0])), R=MR, h=5.2, r=4.4, rr=0.6, k=1.4)
    m.add('cyl', 'shell', c=tuple(V([0, top + 8.0, 0]) + MR @ V([0, 8.2, 0])), R=MR, h=1.6, r=3.2, sub=True)
    m.add('tor', 'brass', c=tuple(V([0, top + 8.0, 0]) + MR @ V([0, 8.2, 0])), R=MR, r=0.9).p['R'] = 4.4
    m.add('tor', 'iron2', c=tuple(V([0, top + 8.0, 0]) + MR @ V([0, 3.0, 0])), R=MR, r=0.9).p['R'] = 4.8
    for (x, y, z) in ((-8.6, 1.4, 5.4), (-6.4, 1.4, 6.8), (-7.6, 3.4, 6.0)):
        m.add('sph', 'shell', c=(x, top + y, z), r=1.5)
    m.add('cap', 'wooddk', a=(8.0, top, 5.0), b=(8.6, top + 7.0, 5.6), ra=0.4)
    m.add('sph', 'flame', c=(8.6, top + 7.4, 5.6), r=0.8)
    return m


MORTAR_T = T(shell=dict(base='#2a2a34', spec=True), iron=dict(base='#4a4e5e', spec=True))


def coil_t():
    """Coil: a stone pillar wrapped in copper windings, three floating rings and a big crackling orb on a crown of
    brass prongs"""
    m = Model(); top = MH.plinth_hb(m)
    m.add('cyl', 'stone', c=(0, top + 6.0, 0), h=6.0, r=3.6, rr=0.6)
    for i in range(7):
        m.add('tor', 'copper', c=(0, top + 2.0 + i * 1.5, 0), r=0.6).p['R'] = 3.9
    m.add('cyl', 'iron', c=(0, top + 12.8, 0), h=0.8, r=4.4, rr=0.3)
    for a in np.linspace(0, 2 * np.pi, 5, endpoint=False):
        m.add('cap', 'brass', a=(np.sin(a) * 3.0, top + 13.4, np.cos(a) * 3.0), b=(np.sin(a) * 4.4, top + 18.0, np.cos(a) * 4.4), ra=0.5, rb=0.25)
    for i, (y, R0) in enumerate(((top + 16.0, 6.6), (top + 20.0, 5.6), (top + 23.6, 4.4))):
        m.add('tor', 'copper', c=(0, y, 0), R=rot_x(deg(14 * (i - 1))), r=0.7).p['R'] = R0 + 1.4
    m.add('sph', 'orb', c=(0, top + 20.0, 0), r=3.6)
    for a in (0.5, 2.4, 4.3):
        m.add('cap', 'orb', a=(np.sin(a) * 3.0, top + 20.0, np.cos(a) * 3.0), b=(np.sin(a) * 6.4, top + 22.4, np.cos(a) * 6.4), ra=0.3)
    return m


COIL_T = T(copper=dict(base='#c87a44', spec=True), orb=dict(ramp=glow('#1a6a7a', '#3ad0e0', '#8af4ff', '#e0ffff'), emit=True))


def cds_t():
    """C.D.S.: a wooden hopper house stacked with iron cages, a chute at the front that drops them, a crank wheel
    and a padlocked door"""
    m = Model(); top = MH.plinth_hb(m)
    m.add('box', 'wood', c=(0, top + 6.0, -1.0), b=(6.4, 6.0, 5.6), r=0.5)
    m.add('box', 'wooddk', c=(0, top + 12.4, -1.0), R=rot_x(deg(0)), b=(7.2, 0.6, 6.4), r=0.3)
    for i, (x, z) in enumerate(((-3.0, -2.6), (2.6, -3.0), (0, 0.4))):
        cy = top + 15.6
        m.add('box', 'cage', c=(x, cy, z), b=(2.6, 2.6, 2.6), r=0.4)
        for bx in (-1.2, 0.0, 1.2):
            m.add('box', 'cage', c=(x + bx, cy, z), b=(0.4, 2.0, 3.0), r=0.1, sub=True)
        m.add('box', 'cage', c=(x, cy, z), b=(2.2, 2.2, 2.2), r=0.1, sub=True)
    m.add('box', 'wooddk', c=(0, top + 3.4, 6.0), R=rot_x(deg(28)), b=(3.2, 0.5, 3.4), r=0.2)   # chute
    m.add('cyl', 'wood', c=(7.2, top + 7.0, 0), R=rot_z(deg(90)), h=0.6, r=3.0, rr=0.3)
    m.add('cyl', 'iron', c=(7.2, top + 7.0, 0), R=rot_z(deg(90)), h=0.9, r=0.8)
    m.add('box', 'brass', c=(-2.6, top + 6.6, 4.8), b=(1.0, 1.0, 0.5), r=0.3)
    return m


CDS_T = T(cage=dict(base='#8a8a9a', spec=True))


def prism_t():
    """Prism Relay: a tall violet crystal held in a brass claw on a slim stone obelisk, two tilted mirror plates"""
    m = Model(); top = MH.plinth_hb(m)
    m.add('cap', 'stone', a=(0, top, 0), b=(0, top + 12.0, 0), ra=3.6, rb=2.6)
    m.add('cyl', 'brass', c=(0, top + 12.6, 0), h=0.6, r=3.4, rr=0.3)
    for a in np.linspace(0, 2 * np.pi, 4, endpoint=False):
        m.add('cap', 'brass', a=(np.sin(a) * 2.6, top + 12.8, np.cos(a) * 2.6), b=(np.sin(a) * 3.0, top + 17.0, np.cos(a) * 3.0), ra=0.45, rb=0.3)
    m.add('cap', 'prism', a=(0, top + 12.6, 0), b=(0, top + 18.0, 0), ra=0.6, rb=2.8)
    m.add('cap', 'prism', a=(0, top + 18.0, 0), b=(0, top + 26.0, 0), ra=2.8, rb=0.3)
    for s in (-1, 1):
        m.add('cap', 'iron', a=(6.0 * s, top, 2.0), b=(6.0 * s, top + 7.0, 2.0), ra=0.4)
        m.add('box', 'mirror', c=(6.0 * s, top + 8.6, 2.0), R=rot_y(deg(30 * s)) @ rot_x(deg(-30)), b=(2.0, 2.0, 0.3), r=0.2)
    return m


PRISM_T = T(prism=dict(ramp=glow('#3a2470', '#6a46b8', '#9a72e8', '#c8a8ff', '#efe0ff'), emit=True), mirror=dict(base='#b8c8e0', spec=True))


def spore_t():
    """Spore Still: a pot-bellied copper still with a swan-neck pipe, toadstools growing out of the base, a glowing
    green spore jar on the pipe end"""
    m = Model(); top = MH.plinth_hb(m)
    m.add('sph', 'copper', c=(0, top + 6.0, 0), r=6.0, k=0)
    m.add('cyl', 'copper', c=(0, top + 12.2, 0), h=1.4, r=2.4, rr=0.5, k=1.0)
    m.add('tor', 'iron', c=(0, top + 5.0, 0), r=0.6).p['R'] = 6.0
    m.add('cap', 'copper', a=(0, top + 13.2, 0), b=(3.6, top + 16.4, 0), ra=0.8)
    m.add('cap', 'copper', a=(3.6, top + 16.4, 0), b=(8.0, top + 12.0, 1.0), ra=0.8)
    m.add('cyl', 'glass', c=(8.2, top + 10.0, 1.2), h=2.4, r=2.0, rr=0.6)
    for (x, z, h, r) in ((-6.0, 4.0, 4.0, 2.6), (-4.0, 6.4, 2.6, 1.8), (5.0, 5.6, 2.2, 1.6)):
        m.add('cap', 'stem', a=(x, top, z), b=(x, top + h, z), ra=0.7)
        m.add('ell', 'capm', c=(x, top + h, z), r=(r, r * 0.55, r))
    m.add('sph', 'flame', c=(0, top + 1.0, 6.2), r=1.0)
    return m


SPORE_T = T(copper=dict(base='#c87a44', spec=True), glass=dict(ramp=glow('#4a7a20', '#9ad040', '#d0f080', '#f4ffd0'), emit=True),
            stem=dict(base='#e8d8b8'), capm=dict(base='#b0483a'))


def winch_t():
    """Kite Winch: a big wooden rope drum on an A-frame with a crank, the line runs up to a diamond kite flying
    above the tower"""
    m = Model(); top = MH.plinth_hb(m)
    for s in (-1, 1):
        m.add('cap', 'wooddk', a=(6.4 * s, top, -2.0), b=(5.0 * s, top + 11.0, 0), ra=0.8)
        m.add('cap', 'wooddk', a=(6.4 * s, top, 2.0), b=(5.0 * s, top + 11.0, 0), ra=0.8)
    m.add('cyl', 'wood', c=(0, top + 10.0, 0), R=rot_z(deg(90)), h=4.4, r=3.4, rr=0.5)
    for x in (-4.0, 4.0):
        m.add('cyl', 'iron', c=(x, top + 10.0, 0), R=rot_z(deg(90)), h=0.4, r=3.8, rr=0.2)
    m.add('cyl', 'rope', c=(0, top + 10.0, 0), R=rot_z(deg(90)), h=3.6, r=3.6, rr=0.4)
    m.add('cap', 'iron', a=(5.4, top + 10.0, 0), b=(7.8, top + 10.0, 0), ra=0.4)
    m.add('cap', 'iron', a=(7.8, top + 10.0, 0), b=(7.8, top + 6.6, 2.0), ra=0.4)
    m.add('cap', 'line', a=(0, top + 13.4, 0), b=(-4.0, top + 32.0, -6.0), ra=0.4)
    KR = rot_z(deg(15)) @ rot_x(deg(-20))
    m.add('box', 'kite', c=(-4.0, top + 34.0, -6.0), R=KR @ rot_z(deg(45)), b=(4.0, 4.0, 0.2), r=0.1)
    m.add('cap', 'wood', a=tuple(V([-4.0, top + 34.0, -6.0]) + KR @ V([0, -5.6, 0])), b=tuple(V([-4.0, top + 34.0, -6.0]) + KR @ V([0, 5.6, 0])), ra=0.25)
    m.add('cap', 'cloth', a=tuple(V([-4.0, top + 34.0, -6.0]) + KR @ V([0, -5.6, 0])), b=(-2.0, top + 24.0, -5.0), ra=0.3)
    return m


WINCH_T = T(kite=dict(base='#e0c060'), cloth=dict(base='#c84a3a'), line=dict(base='#f0e4c0'), rope=dict(base='#b09060'))

TOWERS = {'ballista': (ballista_t, BALLISTA_T), 'bell': (bell_t, BELL_T), 'mortar': (mortar_t, MORTAR_T), 'coil': (coil_t, COIL_T),
          'cds': (cds_t, CDS_T), 'prism': (prism_t, PRISM_T), 'spore': (spore_t, SPORE_T), 'winch': (winch_t, WINCH_T)}


# ================================================================================================ FOES
FB = dict(BASE, eye=dict(ramp=glow('#7a2a00', '#ff8a3a', '#ffc070', '#ffe4a8'), emit=True), tusk=dict(ramp=WHITE('#f0e4c8')),
          mouth=dict(ramp=['#2a1830'] * 9), rope=dict(base='#b09060'), cloth=dict(base='#6a5040'), wood=dict(base='#8a5a3a'),
          wooddk=dict(base='#5a3a2a'), spike=dict(base='#9a9eaa', spec=True))


def F(**kw):
    return dict(FB, **kw)


def _brute_head(m, c, r, eyes_y=0.0, tusks=True, ears=True, mat='skin'):
    c = V(c, float)
    def face(lp, ln):
        out = none_arr(len(lp))
        for s in (-1, 1):
            out[spot(lp, 26 * s, -4 + eyes_y, 9, sx=0.9, sy=0.6)] = 'eye'
        out[spot(lp, 0, -32, 16, sx=1.6, sy=0.35)] = 'mouth'
        return out
    m.add('ell', mat, c=tuple(c), r=(r * 1.1, r * 0.9, r), k=1.0, paint=face)
    m.add('ell', mat, c=tuple(c + V([0, -r * 0.45, r * 0.35])), r=(r * 0.95, r * 0.5, r * 0.75), k=1.4)   # jaw
    if tusks:
        for s in (-1, 1):
            m.add('cap', 'tusk', a=tuple(c + V([r * 0.45 * s, -r * 0.55, r * 0.8])), b=tuple(c + V([r * 0.6 * s, -r * 0.05, r * 1.05])), ra=0.8, rb=0.25)
    if ears:
        for s in (-1, 1):
            m.add('cap', mat, a=tuple(c + V([r * 0.9 * s, r * 0.1, -0.5])), b=tuple(c + V([r * 1.7 * s, r * 0.5, -1.5])), ra=1.4, rb=0.3, k=0.6)


def grunt_f():
    """Grunt: hunched, long arms, a dented cooking-pot helm with a ladle-handle, rope belt + rag loincloth, a nail
    club dragged in the right hand, big tusks"""
    m = Model()
    for s in (-1, 1):
        m.add('ell', 'skin', c=(3.6 * s, 2.2, 1.4), r=(2.8, 2.2, 3.8), k=0)
        m.add('cap', 'skin', a=(3.4 * s, 3.4, 0), b=(3.6 * s, 9.0, 0), ra=2.4, rb=2.8, k=1.0)
    m.add('ell', 'skin', c=(0, 13.6, -0.6), R=rot_x(deg(18)), r=(7.6, 6.8, 6.2), k=2.0)
    m.add('ell', 'belly', c=(0, 12.6, 3.0), r=(5.2, 4.6, 3.2), k=1.0)
    m.add('ell', 'rope', c=(0, 9.6, 0.4), r=(7.0, 1.0, 5.8), k=0)
    m.add('box', 'cloth', c=(0, 6.8, 5.2), R=rot_x(deg(-8)), b=(3.0, 3.0, 0.4), r=0.3)
    arm(m, -1, (-7.0, 17.0, 1.0), (-9.6, 7.0, 4.0), 'skin', r0=2.6, r1=2.4, glove='skin')
    arm(m, 1, (7.0, 17.0, 1.0), (9.8, 6.6, 3.8), 'skin', r0=2.6, r1=2.4, glove='skin')
    m.add('cap', 'wood', a=(9.8, 6.0, 4.0), b=(11.6, 1.0, 12.0), ra=1.0, rb=2.2)
    for t in (0.6, 0.8, 0.95):
        p = V([9.8, 6.0, 4.0]) + (V([11.6, 1.0, 12.0]) - V([9.8, 6.0, 4.0])) * t
        m.add('cap', 'spike', a=tuple(p), b=tuple(p + V([1.6, 1.4, 0])), ra=0.35, rb=0.1)
    _brute_head(m, (0, 22.6, 5.6), 5.8)
    m.add('cap', 'helm', a=(0, 26.4, 3.6), b=(0, 30.0, 3.0), ra=6.0, rb=5.6, k=0.3)
    m.add('tor', 'helm', c=(0, 26.4, 3.6), r=0.8).p['R'] = 6.2
    m.add('sph', 'helm', c=(-2.0, 29.0, 8.4), r=1.6, sub=True, k=0.6)          # dent
    m.add('cap', 'helm', a=(5.4, 29.0, 3.2), b=(10.6, 31.4, 1.8), ra=0.7)       # handle
    return m


GRUNT_F = F(skin=dict(base='#8070b4'), belly=dict(base='#b898c0'), helm=dict(base='#6f7486', spec=True))


def heavy_f():
    """Heavy: a wide slate-blue brute on all fours-ish, knuckles down, a ridge of stone plates grown on its back,
    iron collar with a broken chain, small head sunk between the shoulders, horns"""
    m = Model()
    for s in (-1, 1):
        m.add('cap', 'hide', a=(6.6 * s, 2.6, -1.0), b=(6.2 * s, 9.0, -1.0), ra=4.0, rb=4.0, k=1.0)
        m.add('ell', 'nail', c=(6.6 * s, 1.0, 1.6), r=(3.4, 1.2, 3.0), k=0.6)
    m.add('ell', 'hide', c=(0, 16.0, -1.0), R=rot_x(deg(25)), r=(11.4, 9.4, 9.6), k=3.0)
    m.add('ell', 'belly', c=(0, 13.6, 5.0), r=(7.6, 6.0, 4.0), k=1.6)
    for s in (-1, 1):
        m.add('cap', 'hide', a=(10.6 * s, 20.0, 2.0), b=(13.0 * s, 4.0, 6.0), ra=4.6, rb=3.6, k=1.0)
        m.add('ell', 'nail', c=(13.0 * s, 2.2, 6.6), r=(3.6, 2.0, 3.6), k=0.6)
    for (x, y, z, r) in ((0, 26.0, -5.0, 4.6), (-5.6, 24.0, -6.0, 3.6), (5.6, 24.4, -6.0, 3.8), (-2.6, 21.0, -9.0, 3.4), (3.0, 20.6, -9.6, 3.0)):
        m.add('box', 'rock', c=(x, y, z), R=rot_x(deg(30)) @ rot_y(deg(x * 7)), b=(r, r * 0.6, r * 0.8), r=1.0)
    m.add('tor', 'iron', c=(0, 21.0, 4.6), R=rot_x(deg(-30)), r=1.2).p['R'] = 5.6
    for i in range(3):
        m.add('tor', 'iron', c=(3.0 + i * 1.6, 17.6 - i * 2.2, 9.6), R=rot_y(deg(90 * i)), r=0.5).p['R'] = 1.2
    # round 5 (jan: bigger AND more detailed): iron bracers with rivets, chain round the right arm, scar stripes,
    # more stone plates down the spine, a spiked collar, toe nails
    for s in (-1, 1):
        m.add('cyl', 'iron', c=(12.4 * s, 8.0, 5.4), R=rot_z(deg(-8 * s)), h=2.0, r=4.0, rr=0.5)
        for a in np.linspace(-1.2, 1.2, 5):
            m.add('sph', 'rivet', c=(12.4 * s + np.sin(a) * 4.0, 8.0, 5.4 + np.cos(a) * 4.0), r=0.45)
        for t in (-1, 0, 1):
            m.add('ell', 'horn', c=(6.6 * s + t * 1.6, 0.8, 4.4), r=(0.7, 0.5, 0.8))
    for i in range(4):
        m.add('tor', 'chain', c=(11.6, 14.0 - i * 1.6, 4.0 + i * 0.4), R=rot_y(deg(60 * i)) @ rot_x(deg(80)), r=0.45).p['R'] = 1.1
    def scars(lp, ln):
        out = none_arr(len(lp))
        out[(np.abs(lp[:, 1] - 0.6 * lp[:, 0] - 2.0) < 0.5) & (lp[:, 2] > 3) & (lp[:, 0] > 1) & (lp[:, 0] < 6)] = 'scar'
        out[(np.abs(lp[:, 1] - 0.6 * lp[:, 0] + 0.6) < 0.5) & (lp[:, 2] > 3) & (lp[:, 0] > 2) & (lp[:, 0] < 7)] = 'scar'
        return out
    m.add('ell', 'belly', c=(0, 13.6, 5.1), r=(7.5, 5.9, 3.9), k=0.4, paint=scars)
    for (x, y, z, r) in ((0, 18.0, -11.0, 2.6), (-3.6, 15.0, -11.2, 2.2), (3.4, 15.4, -11.0, 2.0)):
        m.add('box', 'rock', c=(x, y, z), R=rot_x(deg(55)), b=(r, r * 0.55, r * 0.8), r=0.7)
    for a in np.linspace(-1.0, 1.0, 6):
        m.add('cap', 'spike', a=(np.sin(a) * 5.6, 21.0 + np.cos(a) * 0.5, 4.6 + np.cos(a) * 1.6), b=(np.sin(a) * 7.4, 22.4, 6.0 + np.cos(a) * 2.6), ra=0.5, rb=0.1)
    _brute_head(m, (0, 22.4, 7.6), 4.6, tusks=False, ears=False, mat='hide')
    for s in (-1, 1):
        m.add('cap', 'horn', a=(3.4 * s, 25.0, 7.0), b=(7.8 * s, 28.6, 5.4), ra=1.3, rb=0.3)
    return m


HEAVY_F = F(rivet=dict(base='#a0a4ae', spec=True), chain=dict(base='#6a6e7a', spec=True), scar=dict(base='#c8b4b0'), hide=dict(base='#5a6a8c'), belly=dict(base='#8e98b0'), rock=dict(base='#7a7468'), horn=dict(base='#e0d4b8'), nail=dict(base='#3a3446'))


def mender_f():
    """Mender: a floating hooded healer in a pale lavender robe with a leaf mantle, a crooked staff with a green
    orb caged in roots, no feet (the robe hem drifts)"""
    m = Model()
    m.add('cap', 'robe', a=(0, 3.0, 0), b=(0, 18.0, 0), ra=7.0, rb=4.6, k=0)
    m.add('ell', 'robedk', c=(0, 2.8, 0), r=(7.0, 1.2, 7.0), k=0.4)
    for a in np.linspace(0, 2 * np.pi, 7, endpoint=False):
        m.add('ell', 'leaf', c=(np.sin(a) * 5.4, 18.6, np.cos(a) * 5.0), R=rot_y(a) @ rot_x(deg(-50)), r=(2.2, 0.6, 3.4), k=0)
    m.add('ell', 'sash', c=(0, 11.0, 0), r=(6.0, 0.9, 5.6), k=0)
    arm(m, -1, (-4.8, 17.0, 0), (-7.0, 11.0, 3.0), 'robe', r0=1.8, r1=2.2, glove='skin')
    arm(m, 1, (4.8, 17.0, 0), (7.4, 13.6, 3.2), 'robe', r0=1.8, r1=2.2, glove='skin')
    m.add('cap', 'staff', a=(7.6, 0.6, 3.6), b=(8.2, 26.0, 3.0), ra=0.6)
    m.add('cap', 'staff', a=(8.2, 26.0, 3.0), b=(6.2, 29.0, 3.0), ra=0.5)
    m.add('sph', 'orb', c=(7.0, 30.4, 3.0), r=2.0)
    for a in (0.3, 2.4, 4.4):
        m.add('cap', 'staff', a=(8.0, 27.4, 3.0), b=(7.0 + np.sin(a) * 2.4, 32.4, 3.0 + np.cos(a) * 2.4), ra=0.3)
    m.add('sph', 'void', c=(0, 23.0, 1.0), r=5.4, k=0.3, paint=eyes_paint(22, -4, 10))
    m.add('ell', 'robe', c=(0, 24.0, -0.4), r=(6.4, 6.8, 6.6), k=0)
    m.add('sph', 'void', c=(0, 22.6, 4.6), r=4.8, sub=True, k=0.4)
    m.add('sph', 'void', c=(0, 22.8, 1.6), r=5.0, k=0, paint=eyes_paint(24, -4, 11))
    m.add('cap', 'robe', a=(0, 29.0, -2.0), b=(0, 32.0, -6.0), ra=2.4, rb=0.4, k=1.2)
    return m


MENDER_F = F(robe=dict(base='#c0b0d4'), robedk=dict(base='#7a5f9a'), skin=dict(base='#7fb8a0'), leaf=dict(base='#5f9a52'),
             staff=dict(base='#9a6a3e'), sash=dict(base='#e0b65a'),
             orb=dict(ramp=glow('#1f7a5a', '#6ff0b0', '#b8ffd8', '#efffef'), emit=True),
             eye=dict(ramp=glow('#1f7a5a', '#6ff0b0', '#b8ffd8', '#efffef'), emit=True))


def hunter_f():
    """Hunter (keeps the icon look jan asked for: blocky green critter, pointed ears, square eyes, blush, one tooth)
    redesigned around it: a crouched pounce stance, a bone-tooth necklace, a leaf tail, notched ear, claw feet"""
    m = Model()
    lean = rot_x(deg(14))
    for s in (-1, 1):
        m.add('box', 'foot', c=(4.6 * s, 1.6, 2.0), b=(2.4, 1.6, 3.2), r=0.8)
        for t in (-1, 0, 1):
            m.add('cap', 'claw', a=(4.6 * s + t * 1.2, 1.0, 5.0), b=(4.6 * s + t * 1.2, 0.6, 6.4), ra=0.45, rb=0.15)
    def face(lp, ln):
        out = none_arr(len(lp))
        for s in (-1, 1):
            e = (np.abs(lp[:, 0] - 3.6 * s) < 1.9) & (np.abs(lp[:, 1] - 2.6) < 2.1) & (lp[:, 2] > 4)
            out[e] = 'eye'
            out[e & (lp[:, 0] * s < 3.2) & (lp[:, 1] > 3.4)] = 'eyehi'
            out[(np.abs(lp[:, 0] - 6.4 * s) < 1.5) & (np.abs(lp[:, 1] + 1.2) < 0.8) & (lp[:, 2] > 4)] = 'blush'
        out[(np.abs(lp[:, 0]) < 3.0) & (np.abs(lp[:, 1] + 3.2) < 0.5) & (lp[:, 2] > 5)] = 'mouth'
        out[(np.abs(lp[:, 0] - 1.0) < 0.6) & (lp[:, 1] < -3.2) & (lp[:, 1] > -4.6) & (lp[:, 2] > 5)] = 'tooth'
        return out
    m.add('box', 'skin', c=(0, 12.0, 0.6), R=lean, b=(8.0, 8.4, 6.6), r=3.0, paint=face)
    m.add('box', 'skinlt', c=(0, 7.0, 4.0), R=lean, b=(5.4, 3.0, 2.4), r=2.0, k=1.0)
    for s in (-1, 1):
        m.add('cap', 'skin', a=(5.6 * s, 18.4, 0), b=(9.4 * s, 26.6, -1.0), ra=2.6, rb=0.4, k=1.2)
        m.add('cap', 'skinlt', a=(5.8 * s, 19.0, 1.4), b=(8.6 * s, 24.6, 0.6), ra=1.2, rb=0.2, k=0)
    m.add('sph', 'skin', c=(8.2, 23.6, -0.6), r=1.0, sub=True, k=0.3)          # notch
    m.add('tor', 'cord', c=(0, 5.8, 3.0), R=rot_x(deg(20)), r=0.4).p['R'] = 6.0
    for x in (-3.0, -1.0, 1.0, 3.0):
        m.add('cap', 'claw', a=(x, 5.0, 8.4), b=(x * 1.1, 3.2, 9.0), ra=0.55, rb=0.15)
    m.add('cap', 'skindk', a=(0, 6.0, -6.0), b=(0, 12.0, -13.0), ra=1.6, rb=0.6, k=0.8)
    m.add('ell', 'leaf', c=(0, 13.0, -14.0), R=rot_x(deg(40)), r=(2.6, 0.6, 3.6))
    return m


HUNTER_F = F(skin=dict(base='#9cc46a'), skinlt=dict(base='#d2e49a'), skindk=dict(base='#5f7a48'), eye=dict(ramp=['#24201c'] * 9),
             blush=dict(base='#ec9aa4'), mouth=dict(ramp=['#2a221c'] * 9), tooth=dict(ramp=WHITE('#f4ead0')), foot=dict(base='#4a4c4e'),
             claw=dict(base='#e8dcc0'), cord=dict(base='#8a5a3a'), leaf=dict(base='#5f9a52'))


def sapper_f():
    """Sapper: a mole in a miner's helmet with a lamp, a padded vest, a powder keg on its back with a lit fuse,
    a little shovel in its paw"""
    m = Model()
    for s in (-1, 1):
        m.add('ell', 'fur', c=(3.2 * s, 2.0, 1.4), r=(2.6, 2.0, 3.4), k=0)
        for t in (-1, 0, 1):
            m.add('cap', 'claw', a=(3.2 * s + t * 0.9, 1.2, 4.0), b=(3.2 * s + t * 0.9, 0.8, 5.4), ra=0.4, rb=0.15)
    m.add('ell', 'fur', c=(0, 10.0, 0), r=(7.0, 7.4, 6.0), k=2.0)
    m.add('ell', 'vest', c=(0, 10.4, 0.6), r=(7.2, 5.0, 5.8), k=0.4)
    m.add('cyl', 'keg', c=(0, 12.4, -7.2), R=rot_x(deg(10)), h=4.0, r=3.6, rr=0.8)
    for y in (-2.4, 2.4):
        m.add('tor', 'hoop', c=tuple(V([0, 12.4, -7.2]) + rot_x(deg(10)) @ V([0, y, 0])), R=rot_x(deg(10)), r=0.5).p['R'] = 3.7
    m.add('cap', 'fuse', a=(1.4, 16.8, -6.4), b=(3.2, 19.6, -7.4), ra=0.35)
    m.add('sph', 'spark', c=(3.4, 20.0, -7.6), r=0.9)
    arm(m, -1, (-6.2, 13.0, 1.0), (-7.6, 7.6, 4.4), 'fur', r0=2.0, r1=2.0, glove='muzzle')
    arm(m, 1, (6.2, 13.0, 1.0), (7.6, 7.6, 4.4), 'fur', r0=2.0, r1=2.0, glove='muzzle')
    m.add('cap', 'wooddk', a=(7.6, 7.6, 4.4), b=(8.6, 1.0, 7.0), ra=0.45)
    m.add('ell', 'iron', c=(8.8, 0.8, 7.4), r=(1.6, 0.4, 2.0))
    m.add('ell', 'fur', c=(0, 18.4, 1.6), r=(5.0, 4.4, 5.0), k=1.6)
    m.add('ell', 'muzzle', c=(0, 16.8, 6.0), r=(2.6, 2.0, 2.8), k=1.0)
    m.add('sph', 'nose', c=(0, 17.4, 8.6), r=1.2)
    m.add('cap', 'helm', a=(0, 20.0, 1.0), b=(0, 23.0, 1.0), ra=5.4, rb=4.8, k=0.3)
    m.add('cyl', 'helm', c=(0, 20.2, 1.4), h=0.4, r=6.6, rr=0.3)
    m.add('cyl', 'lens', c=(0, 21.8, 6.2), R=rot_x(deg(80)), h=0.7, r=1.6, rr=0.3)
    return m


SAPPER_F = F(fur=dict(base='#8a6248'), muzzle=dict(base='#d8b496'), nose=dict(base='#e07a8a'), keg=dict(base='#9a6a3e'),
             hoop=dict(base='#4a4f62', spec=True), fuse=dict(base='#d8c49a'), vest=dict(base='#4f6a54'), claw=dict(base='#f0e6d0'),
             spark=dict(ramp=glow('#c0601e', '#ffb347', '#fff0a0', '#ffffff'), emit=True), helm=dict(base='#c8a040', spec=True),
             lens=dict(ramp=glow('#7a5a10', '#f0c040', '#fff0a0', '#fffbe0'), emit=True))


def harrier_f(flap=0.3):
    """Harrier: a lean teal raptor, long swept wings with pink tips, a crest of three plumes, a cream belly with
    dark bars, hooked yellow beak and talons pulled up"""
    m = Model(); y0 = 16.0
    m.add('ell', 'feather', c=(0, y0, 0), R=rot_x(deg(-20)), r=(4.0, 4.4, 7.2), k=0)
    def bars(lp, ln):
        out = none_arr(len(lp))
        out[(np.sin(lp[:, 2] * 1.6) > 0.6) & (lp[:, 1] < 0)] = 'feather'
        return out
    m.add('ell', 'belly', c=(0, y0 - 1.6, 1.0), R=rot_x(deg(-20)), r=(3.2, 3.0, 5.6), k=1.0, paint=bars)
    m.add('sph', 'feather', c=(0, y0 + 2.6, 7.4), r=3.2, k=1.4, paint=eyes_paint(40, 4, 9))
    m.add('cap', 'beak', a=(0, y0 + 2.6, 9.6), b=(0, y0 + 1.0, 12.6), ra=1.2, rb=0.3)
    for i, a in enumerate((-20, 0, 20)):
        m.add('cap', 'tip', a=(0, y0 + 5.0, 6.4), b=(np.sin(deg(a)) * 2.0, y0 + 9.4, 2.4 + i * 0.4), ra=0.8, rb=0.2)
    up = 8.0 * np.sin(flap * np.pi)
    for s in (-1, 1):
        m.add('cap', 'wing', a=(3.0 * s, y0 + 1.0, 1.0), b=(12.0 * s, y0 + 2.0 + up * 0.4, -1.0), ra=2.2, rb=1.6, k=0.6)
        m.add('cap', 'wing', a=(12.0 * s, y0 + 2.0 + up * 0.4, -1.0), b=(19.0 * s, y0 + up, -5.0), ra=1.6, rb=0.9)
        m.add('cap', 'tip', a=(17.0 * s, y0 + up * 0.9, -4.0), b=(21.0 * s, y0 + up, -7.0), ra=1.0, rb=0.2)
        m.add('cap', 'claw', a=(1.6 * s, y0 - 3.0, -1.0), b=(1.8 * s, y0 - 5.0, 1.0), ra=0.6, rb=0.3)
    m.add('cap', 'feather', a=(0, y0 - 0.4, -6.0), b=(0, y0 - 2.0, -12.0), ra=2.0, rb=3.0)
    m.add('cap', 'tip', a=(0, y0 - 2.0, -11.0), b=(0, y0 - 2.4, -13.4), ra=2.6, rb=1.0)
    return m


HARRIER_F = F(feather=dict(base='#2d6f8a'), wing=dict(base='#3a5f9e'), tip=dict(base='#d6457a'), belly=dict(base='#f1dcae'),
              beak=dict(base='#f1b23c', spec=True), claw=dict(base='#4a3a3a'),
              eye=dict(ramp=glow('#7a5a10', '#ffc94a', '#ffe07a', '#fff4c0'), emit=True))


def darter_f(flap=0.4):
    """Darter: a fat blue wasp-bomb, yellow-striped abdomen ending in a glowing fuse sting, four glassy wings,
    goggle eyes, dangling legs"""
    m = Model(); y0 = 16.0
    def stripes(lp, ln):
        out = none_arr(len(lp))
        out[np.sin(lp[:, 2] * 1.4) > 0.3] = 'stripe'
        return out
    m.add('ell', 'shell', c=(0, y0 - 1.0, -4.6), R=rot_x(deg(25)), r=(4.2, 4.0, 5.6), k=0, paint=stripes)
    m.add('sph', 'glowtail', c=(0, y0 - 3.4, -9.6), r=1.6)
    m.add('ell', 'shell', c=(0, y0 + 1.0, 1.4), r=(3.4, 3.2, 3.2), k=1.0)
    m.add('sph', 'shell', c=(0, y0 + 2.2, 4.8), r=3.0, k=1.0)
    for s in (-1, 1):
        m.add('sph', 'eye', c=(1.8 * s, y0 + 3.0, 6.8), r=1.6)
        m.add('cap', 'leg', a=(1.6 * s, y0 - 1.6, 1.0), b=(2.6 * s, y0 - 6.0, 2.0), ra=0.4, rb=0.25)
        m.add('cap', 'leg', a=(1.6 * s, y0 - 1.6, -0.6), b=(2.8 * s, y0 - 6.4, -1.0), ra=0.4, rb=0.25)
        up = 5.0 * np.sin(flap * np.pi)
        for k, (dx, dz) in enumerate(((6.0, 1.6), (5.0, -2.4))):
            m.add('ell', 'wing', c=(dx * s, y0 + 3.2 + up * 0.5 * (1 - 0.3 * k), dz), R=rot_z(deg(-15 * s)), r=(5.6 - k, 0.3, 2.6 - 0.6 * k))
        m.add('cap', 'leg', a=(0.8 * s, y0 + 4.6, 6.0), b=(2.4 * s, y0 + 7.6, 7.6), ra=0.25)
    return m


DARTER_F = F(shell=dict(base='#3a5aa0'), stripe=dict(base='#f0c040'), wing=dict(base='#cfe6f2'), leg=dict(base='#1f2440'),
             glowtail=dict(ramp=glow('#a0401a', '#ff8a3a', '#ffc070', '#fff0c0'), emit=True),
             eye=dict(ramp=glow('#4a1010', '#ff5a5a', '#ffd0c0', '#fff0e0'), emit=True))


def breaker_f():
    """The Breaker (boss): a giant dark-indigo Grunt/Heavy chief (jan's rule: spiked iron, no plants). New: a horned
    great-helm with a red slit, spiked pauldrons with chains, a stone-headed maul on the shoulder, iron belly plate,
    war-paint stripes"""
    m = Model()
    for s in (-1, 1):
        m.add('cap', 'skin', a=(6.4 * s, 3.0, 0), b=(6.0 * s, 13.0, 0), ra=4.6, rb=5.0, k=1.2)
        m.add('ell', 'band', c=(6.6 * s, 1.6, 1.6), r=(4.6, 1.8, 5.4), k=0.6)
    m.add('ell', 'skin', c=(0, 24.0, -0.6), R=rot_x(deg(10)), r=(12.6, 11.0, 9.4), k=3.0)
    def paint(lp, ln):
        out = none_arr(len(lp))
        out[(np.abs(lp[:, 0]) < 6.0) & (lp[:, 1] < 2.0) & (lp[:, 1] > -8.0) & (lp[:, 2] > 3)] = 'helm'
        out[(np.abs(np.abs(lp[:, 0]) - 8.0) < 0.8) & (lp[:, 1] > 1) & (lp[:, 2] > 2)] = 'rust'
        return out
    m.add('ell', 'skin', c=(0, 24.0, -0.4), R=rot_x(deg(10)), r=(12.4, 10.8, 9.2), k=0.5, paint=paint)
    m.add('ell', 'band', c=(0, 15.4, 0), r=(10.6, 1.6, 8.6), k=0)
    m.add('box', 'helm', c=(0, 15.4, 8.6), b=(2.6, 2.0, 0.6), r=0.4)
    for s in (-1, 1):
        m.add('ell', 'helm', c=(12.0 * s, 31.0, 0), r=(6.0, 3.8, 6.6), k=0.6)
        for a in (-0.6, 0.0, 0.6):
            m.add('cap', 'spike', a=(13.0 * s, 33.4, a * 6.0), b=(16.6 * s, 37.4, a * 7.0), ra=1.0, rb=0.15)
        m.add('cap', 'chain', a=(12.0 * s, 28.4, 5.6), b=(4.0 * s, 20.0, 9.0), ra=0.6)
    arm(m, -1, (-12.6, 28.0, 0), (-15.4, 13.4, 4.0), 'skin', r0=4.6, r1=4.2, glove='band')
    arm(m, 1, (12.6, 28.0, 0), (14.0, 26.0, 7.0), 'skin', r0=4.6, r1=4.2, glove='band')
    # maul over the right shoulder
    m.add('cap', 'handle', a=(14.0, 24.0, 8.4), b=(9.0, 40.0, -6.0), ra=1.0)
    m.add('box', 'rock', c=(8.4, 42.0, -7.8), R=rot_x(deg(-40)), b=(5.4, 4.0, 4.0), r=1.4)
    m.add('box', 'band', c=(8.4, 42.0, -7.8), R=rot_x(deg(-40)), b=(5.6, 4.2, 1.0), r=0.4)
    # round 5 (jan: really big, with detail to match): skull belt, tattered loincloth, chains across the chest,
    # knuckle plates, a trophy pole on the back with a torn banner and skulls, rivets on the belly plate
    for i, a in enumerate(np.linspace(-1.1, 1.1, 5)):
        sk = (np.sin(a) * 10.4, 15.2, np.cos(a) * 8.6 + 0.6)
        m.add('sph', 'bone', c=sk, r=1.3, k=0)
        m.add('sph', 'void', c=(sk[0] - 0.45, sk[1] + 0.1, sk[2] + 1.0), r=0.35, k=0)
        m.add('sph', 'void', c=(sk[0] + 0.45, sk[1] + 0.1, sk[2] + 1.0), r=0.35, k=0)
    for x in (-4.0, 0.0, 4.0):
        m.add('box', 'wrap', c=(x, 10.4, 8.0), R=rot_z(deg(x * 2)), b=(1.8, 4.0, 0.4), r=0.3)
    for s in (-1, 1):
        m.add('cap', 'chain', a=(-11.0 * s, 31.0, 4.0), b=(9.0 * s, 17.0, 9.2), ra=0.55)
    for x in (-1.6, 0.0, 1.6):
        m.add('sph', 'rivet', c=(x * 2.0, 18.0, 9.6), r=0.5)
    m.add('box', 'band', c=(-15.4, 12.0, 6.6), b=(2.6, 1.0, 1.6), r=0.4)
    m.add('cap', 'handle', a=(-6.0, 22.0, -9.0), b=(-8.0, 56.0, -11.0), ra=0.8)
    m.add('box', 'wrap', c=(-11.0, 50.0, -11.0), R=rot_z(deg(-4)), b=(3.0, 5.0, 0.3), r=0.2)
    m.add('cap', 'handle', a=(-8.0, 55.0, -11.0), b=(-14.0, 55.0, -11.0), ra=0.4)
    for y in (46.0, 41.0):
        m.add('sph', 'bone', c=(-7.8, y, -10.0), r=1.6)
    # head + horned great helm
    m.add('ell', 'skin', c=(0, 36.4, 4.6), r=(6.6, 5.8, 6.0), k=2.0)
    for s in (-1, 1):
        m.add('cap', 'tusk', a=(3.0 * s, 33.0, 9.4), b=(4.4 * s, 37.0, 11.0), ra=1.0, rb=0.3)
    m.add('cap', 'helm', a=(0, 37.0, 4.4), b=(0, 43.4, 4.0), ra=6.8, rb=5.4, k=0.4)
    m.add('box', 'eye', c=(0, 38.4, 10.6), b=(4.0, 0.7, 1.0), r=0.3)
    for s in (-1, 1):
        m.add('cap', 'horn', a=(5.6 * s, 41.0, 4.0), b=(11.0 * s, 45.0, 2.0), ra=1.8, rb=1.0)
        m.add('cap', 'horn', a=(11.0 * s, 45.0, 2.0), b=(12.0 * s, 50.0, 3.0), ra=1.0, rb=0.2)
    return m


BREAKER_F = F(bone=dict(base='#d8ccb0'), wrap=dict(base='#4a2230'), rivet=dict(base='#9a9eaa', spec=True), skin=dict(base='#4b3f66'), helm=dict(base='#3a3c4a', spec=True, spread=1.2), rust=dict(base='#7a2a2a'),
              band=dict(base='#2a2c36', spec=True), horn=dict(base='#b8ac98'), tusk=dict(base='#d8ccb0'), rock=dict(base='#353845', spec=True),
              handle=dict(base='#3a2a26'), chain=dict(base='#6a6e7a', spec=True), spike=dict(base='#8a8f9c', spec=True),
              eye=dict(ramp=glow('#4a0a0a', '#d0201a', '#ff4a2a', '#ff9a6a'), emit=True))

FOES = {'grunt': (grunt_f, GRUNT_F), 'heavy': (heavy_f, HEAVY_F, 2.0), 'mender': (mender_f, MENDER_F), 'hunter': (hunter_f, HUNTER_F),
        'sapper': (sapper_f, SAPPER_F), 'harrier': (harrier_f, HARRIER_F), 'darter': (darter_f, DARTER_F), 'breaker': (breaker_f, BREAKER_F, 3.0)}
