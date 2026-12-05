"""The other 11 units (style B). Same conventions as models.py: pixels, faces +z, feet at y=0,
one primitive per part around joints so they can be posed later."""
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg
from models import spot, sph_dir, flat_feather

EYE_DARK = ['#1a1030', '#241838', '#2a1d40', '#33224a', '#3a2850', '#3e2b55', '#43305b', '#48345f', '#4c3862']
WHITE = lambda c='#fffbe8': [c] * 9

def glow(*cols):
    """emissive ramp: dark edge then bright"""
    base = list(cols)
    return base + [base[-1]] * (9 - len(base))

def none_arr(n):
    return np.full(n, None, object)


def human_face(m, c, r, mats_eye='eye', blush=True, eye_pitch=-4, eye_yaw=25, eye_size=15, mouth=True, paint_extra=None):
    def face(lp, ln):
        out = none_arr(len(lp))
        if paint_extra is not None:
            paint_extra(lp, ln, out)
        for s in (-1, 1):
            if blush:
                out[spot(lp, 46 * s, -16, 9, sx=1.3, sy=0.75)] = 'blush'
            e = spot(lp, eye_yaw * s, eye_pitch, eye_size, sx=0.62, sy=1.15)
            out[e] = mats_eye
            hi = spot(lp, eye_yaw * s - 2.5, eye_pitch + 6, 5.2)
            out[hi & e] = 'eyehi'
        if mouth:
            out[spot(lp, 0, -27, 9, sx=1.2, sy=0.45)] = 'mouth'
        return out
    return m.add('sph', 'skin', c=c, r=r, k=1.0, paint=face)


def legs_boots(m, x=3.6, boot='boot', pants='pants', hip=10.5, boot_r=(3.3, 2.6, 4.2), leg_r=(2.5, 3.0)):
    for s in (-1, 1):
        xx = x * s
        m.add('ell', boot, c=(xx, 2.4, 1.0), r=boot_r, k=0)
        m.add('cap', pants, a=(xx, 4.5, 0.0), b=(xx * 0.8, hip, 0.0), ra=leg_r[0], rb=leg_r[1], k=1.0)


# ======================================================================= KESTREL
KESTREL_MATS = {
    'skin': dict(base='#2c2742', spread=0.55), 'blush': dict(base='#2c2742', spread=0.55), 'hair': dict(base='#3f6a78'),
    'cape': dict(base='#d0603a'), 'capein': dict(base='#f2c879'), 'shirt': dict(base='#efe3cc'),
    'pants': dict(base='#2c6470'), 'boot': dict(base='#5b3a2e'), 'belt': dict(base='#7a4a2a'),
    'goggle': dict(base='#7a5534'), 'lens': dict(ramp=glow('#2d6f8a', '#6fd6e8', '#9ff0f6', '#c8fbff'), spec=True),
    'feather': dict(base='#f0d9a0'), 'eye': dict(ramp=glow('#1a6a8a', '#6ff0ff', '#b8faff', '#e8ffff'), emit=True),
    'eyehi': dict(ramp=WHITE('#ffffff'), emit=True), 'mouth': dict(base='#2c2742', spread=0.55),
}

def kestrel():
    m = Model()
    # slim legs, light boots
    legs_boots(m, x=3.0, hip=12.0, boot_r=(2.6, 2.4, 3.8), leg_r=(2.0, 2.4))
    # slim torso
    def shirt_paint(lp, ln):
        out = none_arr(len(lp))
        out[np.abs(lp[:, 1] + 3.6) < 1.0] = 'belt'
        return out
    m.add('ell', 'shirt', c=(0, 16.5, 0), r=(5.2, 6.6, 4.4), k=1.5, paint=shirt_paint)
    # short wing-cape over the shoulders, open at the front
    def cape_paint(lp, ln):
        out = none_arr(len(lp))
        out[(ln[:, 2] > 0.6) & (np.abs(lp[:, 0]) < 2.6)] = 'shirt'
        # feathered scallop hem
        hem = -2.2 + 1.2 * np.cos(np.arctan2(lp[:, 0], lp[:, 2]) * 7)
        out[lp[:, 1] < hem] = 'capein'
        return out
    m.add('ell', 'cape', c=(0, 18.6, -1.2), r=(7.8, 6.2, 5.6), k=0, paint=cape_paint)
    
    # arms
    for s in (-1, 1):
        sh = np.array([6.0 * s, 19.0, 0.0]); hand = np.array([7.6 * s, 11.5, 2.0])
        m.add('cap', 'cape' if s < 0 else 'shirt', a=sh, b=hand + np.array([0, 1.5, -0.3]), ra=2.0, rb=1.7, k=0.5)
        m.add('sph', 'skin', c=hand, r=1.8, k=0)
    # deep falcon hood: the face is a dark hollow with two glowing eyes
    m.add('ell', 'cape', c=(0, 24.6, 2.4), R=rot_x(deg(-10)), r=(7.0, 3.4, 5.6), k=0.8)  # high collar
    m.add('ell', 'hair', c=(0, 30.0, -0.6), r=(9.8, 9.6, 9.8), k=1.0)
    m.add('ell', 'hair', c=(0, 28.4, 9.6), r=(6.0, 6.2, 5.4), k=0.8, sub=True)            # hood opening
    human_face(m, (0, 29.0, -1.2), 7.6, eye_size=11, eye_pitch=0, eye_yaw=20, blush=False, mouth=False)
    m.add('cap', 'hair', a=(0, 37.0, 5.0), b=(0, 34.6, 10.6), ra=2.6, rb=0.5, k=1.2)      # beak peak over the face
    for s_ in (-1, 1):
        m.add('cap', 'hair', a=(5.0 * s_, 37.0, -1.0), b=(7.5 * s_, 42.0, -4.0), ra=1.8, rb=0.4, k=1.0)  # feather tufts
    m.add('cap', 'hair', a=(0, 31.0, -9.0), b=(0, 24.0, -10.5), ra=3.4, rb=2.2, k=1.5)    # hood tail
    # goggles strapped round the hood
    m.add('tor', 'goggle', c=(0, 34.4, -0.4), R=rot_x(deg(-14)), k=0, r=0.9)
    m.prims[-1].p['R'] = 9.6
    for s_ in (-1, 1):
        m.add('cyl', 'goggle', c=(5.6 * s_, 35.4, 7.4), R=rot_x(deg(65)) @ rot_z(deg(-30 * s_)), h=1.0, r=2.3, rr=0.5, k=0)
        m.add('sph', 'lens', c=(5.9 * s_, 35.9, 8.1), r=1.6, k=0)
    flat_feather(m, 'feather', (7.5, 37.0, -2.0), (11.5, 44.0, -6.0), w=1.6, thick=0.7, k=0)
    return m


# ======================================================================= LAMPLIGHTER
LAMP_MATS = {
    'skin': dict(base='#2c2742', spread=0.55), 'blush': dict(base='#2c2742', spread=0.55), 'beard': dict(base='#e6e0d8'),
    'coat': dict(base='#6a4b8c'), 'coattrim': dict(base='#e0b15a'), 'scarf': dict(base='#2f7c6a'),
    'hat': dict(base='#3b3352'), 'hatband': dict(base='#c0573a'), 'boot': dict(base='#4a3330'),
    'pants': dict(base='#3d3f55'), 'pole': dict(base='#8a5a34'), 'iron': dict(base='#3e4458', spec=True),
    'flame': dict(ramp=glow('#c0601e', '#ffb347', '#ffd677', '#ffeeb2', '#fffbe6'), emit=True),
    'glasses': dict(ramp=glow('#7a4a10', '#ffb347', '#ffd677'), emit=True), 'eye': dict(ramp=glow('#7a4a10', '#ffb347', '#ffd677', '#fff0c0'), emit=True),
    'eyehi': dict(ramp=WHITE(), emit=True), 'mouth': dict(base='#2c2742', spread=0.55), 'nose': dict(base='#2c2742', spread=0.55),
}

def lamplighter():
    m = Model()
    legs_boots(m, x=3.4, hip=9.0)
    # long coat flaring to the knees
    def coat_paint(lp, ln):
        out = none_arr(len(lp))
        out[(np.abs(lp[:, 0]) < 0.9) & (lp[:, 2] > 2)] = 'coattrim'
        for y in (3.0, 0.0, -3.0):
            out[(np.abs(lp[:, 0] - 1.8) < 0.8) & (np.abs(lp[:, 1] - y) < 0.8) & (lp[:, 2] > 3)] = 'coattrim'
        return out
    m.add('ell', 'coat', c=(0, 16.0, 0), r=(7.4, 9.0, 6.0), k=2.0, paint=coat_paint)
    m.add('cap', 'coat', a=(0, 12.0, 0), b=(0, 5.5, -0.5), ra=6.6, rb=8.2, k=2.5)
    # scarf
    m.add('tor', 'scarf', c=(0, 22.6, 0.0), R=rot_x(deg(-8)), k=0, r=2.2)
    m.prims[-1].p['R'] = 4.8
    m.add('cap', 'scarf', a=(2.5, 22.0, 4.5), b=(3.4, 15.0, 6.0), ra=1.8, rb=1.6, k=0.8)
    # left arm holds the lantern pole, right arm rests
    hand_l = np.array([-8.8, 17.0, 4.0])
    m.add('cap', 'coat', a=(-6.6, 20.0, 0), b=hand_l + np.array([0.5, 1.5, -1.0]), ra=2.6, rb=2.3, k=0.6)
    m.add('sph', 'skin', c=hand_l, r=2.0, k=0)
    m.add('cap', 'coat', a=(6.6, 20.0, 0), b=(8.4, 11.5, 1.6), ra=2.6, rb=2.3, k=0.6)
    m.add('sph', 'skin', c=(8.6, 10.6, 2.0), r=2.0, k=0)
    # staff with a hook and hanging lantern, held low and out past the brim
    m.add('cap', 'pole', a=(-9.0, 1.0, 4.2), b=(-9.0, 30.0, 4.2), ra=0.9, k=0)
    m.add('cap', 'iron', a=(-9.0, 30.0, 4.2), b=(-18.0, 31.0, 6.0), ra=0.7, k=0.4)
    m.add('cap', 'iron', a=(-18.0, 31.0, 6.0), b=(-18.0, 28.5, 6.0), ra=0.5, k=0.3)
    m.add('box', 'flame', c=(-18.0, 24.2, 6.0), b=(2.4, 3.2, 2.4), r=0.8)
    m.add('cap', 'iron', a=(-18.0, 28.0, 6.0), b=(-18.0, 29.2, 6.0), ra=2.8, rb=0.8, k=0)
    m.add('cyl', 'iron', c=(-18.0, 20.8, 6.0), h=0.6, r=2.8, rr=0.3, k=0)
    # head with round glasses and a big white beard
    human_face(m, (0, 29.5, 0.6), 7.8, eye_size=9, eye_pitch=-4, eye_yaw=22, mouth=False, blush=False)
    m.add('ell', 'beard', c=(0, 24.6, 3.8), r=(6.4, 5.4, 4.6), k=1.2)
    m.add('ell', 'beard', c=(0, 21.0, 5.0), r=(3.6, 4.0, 3.0), k=1.5)
    for s in (-1, 1):
        m.add('ell', 'beard', c=(2.6 * s, 26.8, 7.4), R=rot_z(deg(-20 * s)), r=(2.8, 1.2, 1.4), k=0.6)  # moustache
    # wide-brim hat
    m.add('ell', 'hat', c=(0, 34.2, 1.2), R=rot_x(deg(6)), r=(16.5, 1.3, 16.5), k=0)
    m.add('tor', 'hat', c=(0, 33.6, 1.2), R=rot_x(deg(6)), k=0.8, r=1.2)
    m.prims[-1].p['R'] = 15.5
    def hat_paint(lp, ln):
        out = none_arr(len(lp))
        out[np.abs(lp[:, 1] + 1.6) < 1.3] = 'hatband'
        return out
    m.add('cyl', 'hat', c=(0, 39.6, 0.6), R=rot_x(deg(-4)), h=5.2, r=7.6, rr=2.0, k=1.0, paint=hat_paint)
    return m


# ======================================================================= WARDEN
WARDEN_MATS = {
    'skin': dict(base='#c98a6a'), 'steel': dict(base='#8c96a8', spec=True), 'dark': dict(base='#4a4f62'),
    'tabard': dict(base='#3f6b45'), 'trim': dict(base='#e0b65a'), 'plume': dict(base='#c8413e'),
    'shield': dict(base='#2f5f9a'), 'boss': dict(base='#e0b65a', spec=True), 'boot': dict(base='#4a3a34'),
    'pants': dict(base='#4a4258'), 'slit': dict(ramp=['#120a18'] * 9), 'leather': dict(base='#7a4a2c'),
    'eye': dict(ramp=glow('#5a3a10', '#ffd060', '#fff0a8')),
}

def warden():
    m = Model()
    legs_boots(m, x=4.6, hip=10.0, boot_r=(3.8, 3.0, 4.6), leg_r=(3.0, 3.5))
    # broad armoured torso with tabard
    def tab_paint(lp, ln):
        out = none_arr(len(lp))
        out[(np.abs(lp[:, 0]) < 4.6) & (lp[:, 2] > 0) & (lp[:, 1] < 3.0)] = 'tabard'
        out[(np.abs(np.abs(lp[:, 0]) - 4.6) < 0.7) & (lp[:, 2] > 0) & (lp[:, 1] < 3.0)] = 'trim'
        out[(np.abs(lp[:, 1] + 1.0) < 1.0) & (lp[:, 2] > 0)] = 'leather'
        return out
    m.add('ell', 'steel', c=(0, 16.5, 0), r=(9.6, 8.6, 7.2), k=2.0, paint=tab_paint)
    m.add('ell', 'tabard', c=(0, 10.5, 0.5), r=(8.4, 3.4, 6.8), k=2.0)
    # pauldrons
    for s in (-1, 1):
        m.add('ell', 'steel', c=(9.0 * s, 21.0, 0), R=rot_z(deg(-25 * s)), r=(5.0, 3.6, 5.2), k=0)
        m.add('ell', 'trim', c=(9.6 * s, 19.0, 0), R=rot_z(deg(-25 * s)), r=(4.8, 1.0, 5.0), k=0.4)
    # right arm with gauntlet, left arm carries a big round shield in front
    m.add('cap', 'dark', a=(10.0, 19.0, 0), b=(11.0, 11.0, 2.0), ra=2.8, rb=2.6, k=0.5)
    m.add('sph', 'steel', c=(11.2, 10.0, 2.4), r=3.0, k=0)
    m.add('cap', 'dark', a=(-10.0, 19.0, 0), b=(-10.0, 13.0, 5.0), ra=2.8, rb=2.6, k=0.5)
    def shield_paint(lp, ln):
        out = none_arr(len(lp))
        r = np.hypot(lp[:, 0], lp[:, 1])
        out[(r > 6.2)] = 'trim'
        out[(np.abs(lp[:, 0]) < 1.0) & (r < 6.2)] = 'trim'
        out[(np.abs(lp[:, 1]) < 1.0) & (r < 6.2)] = 'trim'
        return out
    Rs = rot_y(deg(-30)) @ rot_x(deg(8))
    m.add('cyl', 'shield', c=(-11.5, 14.0, 6.0), R=Rs @ rot_x(deg(90)), h=1.2, r=7.6, rr=1.0, k=0,
          paint=lambda lp, ln: shield_paint(lp[:, [0, 2, 1]], ln))
    m.add('sph', 'boss', c=(-11.5, 14.0, 6.0) + Rs @ np.array([0, 0, 1.6]), r=2.0, k=0)
    # great helm with eye slit and a tall plume
    def helm_paint(lp, ln):
        out = none_arr(len(lp))
        slit = (np.abs(lp[:, 1] + 0.2) < 0.9) & (lp[:, 2] > 3.5) & (np.abs(lp[:, 0]) < 5.0)
        out[slit] = 'slit'
        for s in (-1, 1):
            out[slit & (np.abs(lp[:, 0] - 2.4 * s) < 0.9)] = 'eye'
        out[(np.abs(lp[:, 0]) < 0.8) & (lp[:, 2] > 2) & (lp[:, 1] > 1.2)] = 'trim'
        return out
    m.add('cap', 'steel', c=(0, 28.0, 0.4), a=(0, -2.0, 0.0), b=(0, 3.0, -0.4), ra=7.0, rb=6.6, k=1.5, paint=helm_paint)
    m.add('cyl', 'trim', c=(0, 25.4, 0.4), h=0.8, r=7.4, rr=0.4, k=0)
    m.add('cap', 'plume', a=(0, 37.0, 0.0), b=(0, 38.0, -6.0), ra=2.6, rb=1.8, k=0)
    m.add('cap', 'plume', a=(0, 38.0, -6.0), b=(0, 33.0, -11.0), ra=1.8, rb=1.0, k=0.8)
    m.add('cyl', 'trim', c=(0, 36.6, 0.0), h=1.2, r=1.4, k=0.4)
    return m


# ======================================================================= HEAVY
HEAVY_MATS = {
    'hide': dict(base='#5f6f8f'), 'belly': dict(base='#9aa3b8'), 'rock': dict(base='#8a8274'),
    'moss': dict(base='#6d9a4a'), 'horn': dict(base='#e8dcc0'), 'band': dict(base='#9a5a32'),
    'eye': dict(ramp=glow('#7a2a00', '#ff8a3a', '#ffc070', '#ffe4a8'), emit=True), 'mouth': dict(ramp=['#2a1830'] * 9),
    'tooth': dict(ramp=WHITE('#f4ead0')), 'nail': dict(base='#3a3446'),
}

def heavy():
    m = Model()
    for s in (-1, 1):
        m.add('cap', 'hide', a=(7.5 * s, 3.0, 1.0), b=(7.0 * s, 10.0, 0), ra=4.6, rb=4.2, k=1.0)
        m.add('ell', 'hide', c=(7.5 * s, 2.4, 2.8), r=(5.0, 2.8, 5.6), k=1.0)
        for t in (-2.2, 0, 2.2):
            m.add('sph', 'nail', c=(7.5 * s + t, 1.4, 7.8), r=1.2, k=0.3)
    # massive hunched body
    def body_paint(lp, ln):
        out = none_arr(len(lp))
        out[(lp[:, 2] > 5.0) & (lp[:, 1] < 4.0) & (np.abs(lp[:, 0]) < 9)] = 'belly'
        return out
    m.add('ell', 'hide', c=(0, 18.0, 0), r=(15.0, 12.0, 11.0), k=3.0, paint=body_paint)
    # stone slabs grown on the back + moss
    def rock_paint(lp, ln):
        out = none_arr(len(lp))
        out[ln[:, 1] > 0.75] = 'moss'
        return out
    for (x, y, z, rx, ry, rz, a) in ((-6, 27, -5, 7, 4.5, 6, 20), (6, 28, -4, 6.5, 5, 6, -15), (0, 31, -7, 6, 4, 5, 5), (-10, 21, -7, 4.5, 4, 4, 35), (10, 22, -7, 5, 4, 4, -30)):
        m.add('ell', 'rock', c=(x, y, z), R=rot_z(deg(a)) @ rot_x(deg(-20)), r=(rx, ry, rz), k=0.5, paint=rock_paint)
    # huge arms reaching the ground (knuckle walker)
    for s in (-1, 1):
        m.add('cap', 'hide', a=(13.0 * s, 23.0, 0), b=(16.0 * s, 9.0, 5.0), ra=5.4, rb=4.6, k=1.5)
        m.add('ell', 'hide', c=(16.0 * s, 4.6, 6.0), r=(5.4, 4.6, 5.0), k=1.0)
        m.add('cyl', 'band', c=(15.4 * s, 12.0, 4.2), R=rot_z(deg(12 * s)) @ rot_x(deg(20)), h=1.2, r=4.9, rr=0.5, k=0)
    # small head sunk in the shoulders
    def face(lp, ln):
        out = none_arr(len(lp))
        for s in (-1, 1):
            out[spot(lp, 28 * s, 6, 11, sx=1.0, sy=0.7)] = 'eye'
        mo = spot(lp, 0, -20, 22, sx=1.4, sy=0.3)
        out[mo] = 'mouth'
        for s in (-1, 1):
            out[spot(lp, 12 * s, -18, 5)] = 'tooth'
        return out
    m.add('sph', 'hide', c=(0, 24.0, 8.5), r=6.4, k=2.5, paint=face)
    for s in (-1, 1):
        m.add('cap', 'horn', a=(4.8 * s, 28.0, 8.0), b=(10.0 * s, 32.0, 9.0), ra=1.8, rb=0.5, k=0.5)
    return m


# ======================================================================= MENDER
MENDER_MATS = {
    'robe': dict(base='#c7b4d6'), 'robedk': dict(base='#7a5f9a'), 'skin': dict(base='#7fb8a0'),
    'leaf': dict(base='#5f9a52'), 'staff': dict(base='#9a6a3e'),
    'orb': dict(ramp=glow('#1f7a5a', '#6ff0b0', '#b8ffd8', '#efffef'), emit=True),
    'eye': dict(ramp=glow('#1f5a4a', '#bfffe0', '#ffffff')), 'sash': dict(base='#e0b65a'), 'blush': dict(base='#e08aa0'),
}

def mender():
    m = Model()
    # bell-shaped robe, no visible legs
    def robe_paint(lp, ln):
        out = none_arr(len(lp))
        out[lp[:, 1] < -6.5] = 'robedk'
        out[np.abs(lp[:, 1] - 3.0) < 0.9] = 'sash'
        return out
    m.add('cap', 'robe', c=(0, 9.5, 0), a=(0, 6.5, 0), b=(0, -6.5, 0), ra=5.2, rb=8.4, k=0, paint=robe_paint)
    # little frog-like head with leaf hood
    def face(lp, ln):
        out = none_arr(len(lp))
        for s in (-1, 1):
            out[spot(lp, 30 * s, 6, 12, sx=0.8, sy=1.1)] = 'eye'
            out[spot(lp, 48 * s, -14, 8, sx=1.3, sy=0.7)] = 'blush'
        return out
    m.add('ell', 'skin', c=(0, 23.0, 1.0), r=(6.6, 5.4, 6.0), k=1.5, paint=face)
    # leaf hood: two big leaves cupping the head + a stem
    for s in (-1, 1):
        flat_feather(m, 'leaf', (0.5 * s, 22.0, -5.0), (5.0 * s, 32.0, 1.0), w=4.6, thick=1.0, k=0.4,
                     upv=np.array([s * 0.8, 0.2, 0.6]))
    m.add('cap', 'leaf', a=(0, 28.0, -2.0), b=(1.5, 33.5, -5.0), ra=0.8, rb=0.5, k=0.5)
    # sleeves + hands
    for s in (-1, 1):
        m.add('cap', 'robe', a=(4.5 * s, 15.0, 0), b=(7.4 * s, 10.5, 3.0), ra=2.0, rb=2.6, k=0.6)
        m.add('sph', 'skin', c=(7.6 * s, 9.6, 3.8), r=1.7, k=0)
    # crooked staff with a glowing orb held in a curl
    m.add('cap', 'staff', a=(7.8, 1.0, 4.5), b=(8.2, 26.0, 4.0), ra=0.9, k=0)
    m.add('tor', 'staff', c=(8.4, 29.5, 4.0), R=rot_x(deg(90)), k=0, r=0.8)
    m.prims[-1].p['R'] = 3.0
    m.add('sph', 'orb', c=(8.4, 29.5, 4.0), r=2.2, k=0)
    return m


# ======================================================================= SAPPER
SAPPER_MATS = {
    'fur': dict(base='#8a6248'), 'muzzle': dict(base='#d8b496'), 'nose': dict(base='#e07a8a'),
    'band': dict(base='#c8413e'), 'keg': dict(base='#9a6a3e'), 'hoop': dict(base='#4a4f62', spec=True),
    'fuse': dict(base='#d8c49a'), 'spark': dict(ramp=glow('#c0601e', '#ffb347', '#fff0a0', '#ffffff'), emit=True),
    'goggle': dict(base='#5a4030'), 'lens': dict(ramp=glow('#7a5a10', '#f0c040', '#fff0a0'), spec=True),
    'claw': dict(base='#f0e6d0'), 'vest': dict(base='#4f6a54'),
}

def sapper():
    m = Model()
    # stubby legs, mole feet
    for s in (-1, 1):
        m.add('ell', 'fur', c=(4.0 * s, 2.0, 1.5), r=(3.0, 2.2, 4.0), k=0)
        for t in (-1.2, 0, 1.2):
            m.add('sph', 'claw', c=(4.0 * s + t, 1.0, 5.2), r=0.8, k=0.3)
    # pear body with vest
    def body_paint(lp, ln):
        out = none_arr(len(lp))
        out[(lp[:, 2] > 2.5) & (np.abs(lp[:, 0]) < 4.5) & (lp[:, 1] < 3.0)] = 'muzzle'
        out[(lp[:, 1] > -1.0) & (lp[:, 1] < 6.0) & ~((lp[:, 2] > 2.5) & (np.abs(lp[:, 0]) < 2.6))] = 'vest'
        return out
    m.add('ell', 'fur', c=(0, 11.0, 0), r=(7.4, 8.0, 6.6), k=1.5, paint=body_paint)
    # powder keg strapped to the back + lit fuse
    m.add('cyl', 'keg', c=(0, 15.0, -7.0), R=rot_z(deg(90)), h=6.0, r=4.6, rr=1.2, k=0)
    for x in (-4.4, 4.4):
        m.add('cyl', 'hoop', c=(x, 15.0, -7.0), R=rot_z(deg(90)), h=0.6, r=4.8, rr=0.3, k=0)
    m.add('cap', 'fuse', a=(3.0, 19.5, -7.5), b=(5.0, 24.0, -6.0), ra=0.5, k=0)
    m.add('sph', 'spark', c=(5.2, 24.6, -5.8), r=1.4, k=0)
    # digging arms with big claws
    for s in (-1, 1):
        m.add('cap', 'fur', a=(6.0 * s, 14.0, 0), b=(8.0 * s, 8.0, 3.5), ra=2.2, rb=2.6, k=0.6)
        for t in (-1, 0, 1):
            m.add('cap', 'claw', a=(8.0 * s + t * 1.0, 7.0, 5.0), b=(8.4 * s + t * 1.2, 4.6, 6.4), ra=0.7, rb=0.3, k=0.3)
    # head: pointed mole snout, goggles, bandana
    m.add('sph', 'fur', c=(0, 20.5, 1.0), r=5.6, k=2.0)
    m.add('cap', 'muzzle', a=(0, 19.5, 4.0), b=(0, 18.2, 9.0), ra=3.0, rb=1.4, k=1.2)
    m.add('sph', 'nose', c=(0, 18.3, 9.8), r=1.4, k=0.4)
    m.add('tor', 'band', c=(0, 22.2, 0.6), R=rot_x(deg(-12)), k=0, r=1.4)
    m.prims[-1].p['R'] = 5.4
    m.add('cap', 'band', a=(0, 22.6, -5.5), b=(-2.0, 18.0, -8.5), ra=1.0, rb=0.6, k=0.4)
    for s in (-1, 1):
        m.add('cyl', 'goggle', c=(2.6 * s, 22.6, 4.4), R=rot_x(deg(70)), h=1.0, r=2.1, rr=0.5, k=0)
        m.add('sph', 'lens', c=(2.6 * s, 22.9, 5.2), r=1.5, k=0)
    for s in (-1, 1):
        m.add('ell', 'fur', c=(5.2 * s, 24.0, -1.0), r=(1.6, 1.6, 1.0), k=0.5)  # little ears
    return m


# ======================================================================= BROODSACK (+ MITE)
BROOD_MATS = {
    'sack': dict(base='#b46a8c'), 'vein': dict(base='#7a3a6a'), 'spot': dict(base='#e8c86a'),
    'egg': dict(ramp=glow('#a8a040', '#e8f08a', '#f6ffc0', '#ffffff'), emit=True),
    'leg': dict(base='#5a3a5a'), 'mouth': dict(ramp=['#2a1020'] * 9), 'eye': dict(ramp=glow('#5a1a10', '#ffb060', '#fff0c0')),
    'skin': dict(base='#8a5a7a'),
}

def broodsack():
    m = Model()
    # six spindly legs
    for s in (-1, 1):
        for z, a in ((5.0, 30), (0.0, 0), (-5.0, -30)):
            knee = np.array([13.0 * s, 9.0, z * 1.3])
            m.add('cap', 'leg', a=(7.0 * s, 9.0, z), b=knee, ra=1.4, rb=1.1, k=0.4)
            m.add('cap', 'leg', a=knee, b=(15.0 * s, 0.6, z * 1.6), ra=1.1, rb=0.6, k=0.3)
    # big translucent egg sack: eggs show through as glowing dots
    def sack_paint(lp, ln):
        out = none_arr(len(lp))
        d = sph_dir(lp)
        cells = (np.sin(d[:, 0] * 7) * np.sin(d[:, 1] * 7 + 1.3) * np.sin(d[:, 2] * 7 + 0.7))
        out[cells > 0.55] = 'egg'
        out[np.abs(np.sin(np.arctan2(lp[:, 0], lp[:, 2]) * 5)) < 0.1] = 'vein'
        out[spot(lp, 40, 40, 7)] = 'spot'; out[spot(lp, -55, 20, 6)] = 'spot'; out[spot(lp, 150, 30, 8)] = 'spot'
        return out
    m.add('ell', 'sack', c=(0, 19.0, -3.0), R=rot_x(deg(-15)), r=(12.0, 11.0, 12.5), k=0, paint=sack_paint)
    # small head in front with a hungry mouth
    def face(lp, ln):
        out = none_arr(len(lp))
        out[spot(lp, 0, -12, 20, sx=1.2, sy=0.45)] = 'mouth'
        for s in (-1, 1):
            for (yw, pt, r) in ((20, 14, 7), (44, 22, 5), (8, 30, 4)):
                out[spot(lp, yw * s, pt, r)] = 'eye'
        return out
    m.add('ell', 'skin', c=(0, 11.5, 10.5), r=(6.8, 5.6, 5.8), k=2.0, paint=face)
    return m

def mite():
    m = Model()
    for s in (-1, 1):
        for z in (2.0, -0.5, -3.0):
            m.add('cap', 'leg', a=(2.5 * s, 3.5, z), b=(6.0 * s, 0.4, z * 1.5), ra=0.7, rb=0.4, k=0.2)
    def sp(lp, ln):
        out = none_arr(len(lp))
        out[spot(lp, 0, 60, 30)] = 'spot'
        return out
    m.add('ell', 'sack', c=(0, 4.5, -1.0), r=(4.0, 3.2, 4.6), k=0, paint=sp)
    def face(lp, ln):
        out = none_arr(len(lp))
        for s in (-1, 1):
            out[spot(lp, 25 * s, 10, 12)] = 'eye'
        return out
    m.add('sph', 'skin', c=(0, 4.0, 3.8), r=2.4, k=1.0, paint=face)
    return m


# ======================================================================= HUNTER (after the game icon)
# A blocky green critter: one boxy head-body with pointed ear-horns on the top corners, big square
# eyes, pink cheeks, a small mouth with one tooth and two stubby legs. Leans forward, ready to lunge.
HUNTER_MATS = {
    'skin': dict(base='#9cc46a'), 'skinlt': dict(base='#d2e49a'), 'skindk': dict(base='#5f7a48'),
    'eye': dict(ramp=['#24201c'] * 9), 'eyehi': dict(ramp=WHITE('#fffdf0'), emit=True),
    'blush': dict(base='#ec9aa4'), 'mouth': dict(ramp=['#2a221c'] * 9), 'tooth': dict(ramp=WHITE('#f4ead0')),
    'foot': dict(base='#4a4c4e'), 'claw': dict(base='#e8dcc0'),
}

def hunter():
    m = Model()
    lean = rot_x(deg(10))
    C = np.array([0, 17.0, 0.5])
    def face(lp, ln):
        out = none_arr(len(lp))
        front = ln[:, 2] > 0.55
        top = ln[:, 1] > 0.7
        out[top] = 'skinlt'
        for s in (-1, 1):
            e = front & (np.abs(lp[:, 0] - 5.0 * s) < 2.7) & (np.abs(lp[:, 1] - 2.6) < 2.6)
            out[e] = 'eye'
            hi = front & (np.abs(lp[:, 0] - (5.0 * s + 0.9 * s)) < 1.0) & (np.abs(lp[:, 1] - 2.6) < 1.0)
            out[hi] = 'eyehi'
            out[front & (np.abs(lp[:, 0] - 7.6 * s) < 1.9) & (np.abs(lp[:, 1] + 1.8) < 0.9)] = 'blush'
        out[front & (np.abs(lp[:, 0]) < 1.6) & (np.abs(lp[:, 1] + 1.6) < 0.8)] = 'mouth'
        out[front & (np.abs(lp[:, 0] - 0.4) < 0.8) & (np.abs(lp[:, 1] + 3.0) < 0.6)] = 'tooth'
        return out
    m.add('box', 'skin', c=C, R=lean, b=(11.0, 10.5, 8.0), r=3.2, k=0, paint=face)
    # pointed ear-horns rising from the top corners
    for s in (-1, 1):
        base = C + lean @ np.array([8.6 * s, 9.0, -1.0])
        tip = C + lean @ np.array([11.6 * s, 17.0, -2.0])
        m.add('cap', 'skin', a=base, b=tip, ra=2.6, rb=0.6, k=1.4)
    # two stubby legs with dark feet and little claws
    for s in (-1, 1):
        m.add('cap', 'skindk', a=(5.0 * s, 7.5, 0), b=(5.2 * s, 2.8, 0.5), ra=2.8, rb=2.6, k=0.8)
        m.add('ell', 'foot', c=(5.2 * s, 1.6, 1.6), r=(3.4, 1.8, 4.0), k=0.6)
        for t in (-1.2, 1.2):
            m.add('cap', 'claw', a=(5.2 * s + t, 1.6, 5.0), b=(5.2 * s + t, 0.8, 6.6), ra=0.6, rb=0.2, k=0)
    # small clawed arms held forward, ready to grab
    for s in (-1, 1):
        sh = C + lean @ np.array([10.0 * s, -2.0, 2.0])
        hand = sh + np.array([2.0 * s, -3.0, 5.0])
        m.add('cap', 'skin', a=sh, b=hand, ra=2.0, rb=1.6, k=1.0)
        for t in (-0.9, 0.9):
            m.add('cap', 'claw', a=hand + np.array([t, -0.5, 1.0]), b=hand + np.array([t * 1.2, -2.0, 2.4]), ra=0.5, rb=0.2, k=0)
    return m


# ======================================================================= DARTER (small fast flyer)
DARTER_MATS = {
    'shell': dict(base='#3a5aa0'), 'stripe': dict(base='#f0c040'),
    'glowtail': dict(ramp=glow('#a0401a', '#ff8a3a', '#ffc070', '#fff0c0'), emit=True),
    'wing': dict(base='#cfe6f2'), 'eye': dict(ramp=glow('#4a1010', '#ff5a5a', '#ffd0c0')),
    'leg': dict(base='#1f2440'), 'sting': dict(base='#e8e0d0'),
}
D_HOVER = 18.0

def darter(flap=0.0):
    m = Model(); y0 = D_HOVER
    # pointed abdomen with stripes and a glowing tail-bomb
    def ab_paint(lp, ln):
        out = none_arr(len(lp))
        out[np.sin(lp[:, 2] * 1.1) > 0.45] = 'stripe'
        out[lp[:, 2] < -4.5] = 'glowtail'
        return out
    m.add('ell', 'shell', c=(0, y0 + 3.0, -5.0), R=rot_x(deg(-20)), r=(4.0, 3.8, 7.0), k=0, paint=ab_paint)
    m.add('cap', 'sting', a=(0, y0 + 0.5, -11.5), b=(0, y0 - 1.5, -14.0), ra=0.9, rb=0.2, k=0.3)
    # thorax + head
    m.add('sph', 'shell', c=(0, y0 + 5.0, 1.5), r=3.6, k=1.0)
    def face(lp, ln):
        out = none_arr(len(lp))
        for s in (-1, 1):
            out[spot(lp, 40 * s, 10, 24, sx=0.8, sy=0.9)] = 'eye'
        return out
    m.add('sph', 'shell', c=(0, y0 + 6.0, 5.5), r=3.2, k=1.0, paint=face)
    for s in (-1, 1):
        m.add('cap', 'leg', a=(1.5 * s, y0 + 9.0, 6.5), b=(3.5 * s, y0 + 13.0, 9.0), ra=0.4, rb=0.3, k=0)
        for z in (3.0, 0.5):
            m.add('cap', 'leg', a=(2.0 * s, y0 + 3.0, z), b=(4.0 * s, y0 - 1.0, z + 1.0), ra=0.5, rb=0.4, k=0.2)
    # two pairs of pale buzzing wings, raised
    up = deg(35 + 25 * flap)
    for s in (-1, 1):
        for j, (L, w, back) in enumerate(((12.0, 3.4, 0.0), (9.0, 2.6, -3.0))):
            base = np.array([2.0 * s, y0 + 7.5, 1.0 + back])
            tip = base + rot_z(up * s) @ np.array([L * s, 0, -2.0 - j * 2])
            flat_feather(m, 'wing', base, tip, w=w, thick=0.5, k=0, upv=np.array([0, 0.5, 0.9]))
    return m


# ======================================================================= GLIMMER (phasing flyer)
GLIM_MATS = {
    'bell': dict(base='#9a86e0'),
    'core': dict(ramp=glow('#3a8aa0', '#8af0ff', '#d8ffff', '#ffffff'), emit=True),
    'frill': dict(base='#e48ad0'), 'tendril': dict(base='#9a7ae0'), 'eye': dict(ramp=['#1a1040'] * 9),
}
G_HOVER = 18.0

def glimmer(t=0.0):
    m = Model(); y0 = G_HOVER
    def bell_paint(lp, ln):
        out = none_arr(len(lp))
        out[spot(lp, 0, 50, 18)] = 'core'
        for s in (-1, 1):
            out[spot(lp, 24 * s, -6, 10, sx=0.7, sy=1.2)] = 'eye'
        a = np.degrees(np.arctan2(lp[:, 0], lp[:, 2]))
        out[(lp[:, 1] < -1.5) & (np.cos(np.radians(a * 8)) > 0.2)] = 'frill'
        return out
    m.add('ell', 'bell', c=(0, y0 + 10.0, 0), r=(8.6, 7.4, 8.6), k=0, paint=bell_paint)
    m.add('tor', 'frill', c=(0, y0 + 5.0, 0), k=0.8, r=1.6)
    m.prims[-1].p['R'] = 7.4
    # trailing tendrils, gently curled
    for i in range(6):
        a = deg(i * 60 + 30)
        r0 = 4.5
        p0 = np.array([np.sin(a) * r0, y0 + 4.0, np.cos(a) * r0])
        p1 = p0 + np.array([np.sin(a) * 1.5, -6.0, np.cos(a) * 1.5])
        p2 = p1 + np.array([np.sin(a + 1.2) * 2.0, -6.0, np.cos(a + 1.2) * 2.0])
        m.add('cap', 'tendril', a=p0, b=p1, ra=1.1, rb=0.8, k=0.4)
        m.add('cap', 'tendril', a=p1, b=p2, ra=0.8, rb=0.4, k=0.4)
    # two little moth wings on top
    for s in (-1, 1):
        flat_feather(m, 'frill', (3.0 * s, y0 + 14.0, -1.0), (10.0 * s, y0 + 20.0, -3.0), w=3.2, thick=0.6, k=0.3,
                     upv=np.array([0, 0.4, 0.9]))
    return m


# ======================================================================= THE BREAKER (boss)
# A giant chieftain of the Grunt/Heavy kind: same purple-blue hide, pot-iron war helm, tusks,
# droopy ears, mossy stones grown on the shoulders (like the Heavy), green belly wrap (like the Grunt)
# and a huge stone-headed maul.
BREAKER_MATS = {
    'skin': dict(base='#4b3f66'), 'belly': dict(base='#5f4f78'), 'ear': dict(base='#54466e'), 'earin': dict(base='#7a3a4e'),
    'helm': dict(base='#3a3c4a', spec=True, spread=1.2), 'rust': dict(base='#6a2a2a'), 'brass': dict(base='#4a4c5a', spec=True),
    'horn': dict(base='#b8ac98'), 'tusk': dict(base='#d8ccb0'), 'wrap': dict(base='#4a2230'), 'rope': dict(base='#2a2a34'),
    'rock': dict(base='#353845', spec=True), 'moss': dict(base='#353845', spec=True), 'handle': dict(base='#3a2a26'), 'band': dict(base='#2a2c36', spec=True),
    'spike': dict(base='#8a8f9c', spec=True),
    'eye': dict(ramp=glow('#4a0a0a', '#d0201a', '#ff4a2a', '#ff9a6a'), emit=True), 'pupil': dict(ramp=glow('#4a0a0a', '#d0201a', '#ff4a2a', '#ff9a6a'), emit=True),
    'mouth': dict(ramp=['#140a14'] * 9), 'toe': dict(base='#3a3050'), 'brow': dict(base='#2e2640'),
    'rune': dict(ramp=glow('#4a0a0a', '#b0201a', '#ff4a2a'), emit=True),
}

def breaker():
    m = Model()
    # thick stumpy legs, big feet with toes
    for s in (-1, 1):
        x = 11.0 * s
        m.add('ell', 'skin', c=(x, 3.6, 2.6), r=(7.4, 4.0, 8.6), k=0)
        m.add('cap', 'skin', a=(x, 4.0, 0), b=(x * 0.85, 15.0, 0), ra=6.4, rb=6.8, k=2.0)
        for t in (-3.0, 0, 3.0):
            m.add('sph', 'toe', c=(x + t, 2.4, 10.4), r=2.0, k=0.8)
    # huge round body with belly, belt wrap and a rope
    def body_paint(lp, ln):
        out = none_arr(len(lp))
        bel = ((lp[:, 0] / 13.0) ** 2 + ((lp[:, 1] + 2.0) / 13.0) ** 2 < 1) & (lp[:, 2] > 6.0)
        out[bel] = 'belly'
        out[(lp[:, 1] < -7.0) & (lp[:, 1] > -13.5)] = 'wrap'
        out[np.abs(lp[:, 1] + 7.3) < 1.1] = 'rope'
        # glowing war-paint stripes on the chest
        for x in (-6.0, 6.0):
            out[(np.abs(lp[:, 0] - x) < 1.0) & (lp[:, 1] > 6) & (lp[:, 1] < 12) & (lp[:, 2] > 4)] = 'rune'
        return out
    m.add('ell', 'skin', c=(0, 30.0, 0), r=(21.0, 18.0, 16.0), k=4.0, paint=body_paint)
    # spiked iron pauldrons and a back plate
    for sgn in (-1, 1):
        m.add('ell', 'rock', c=(16.0 * sgn, 45.0, -3.0), R=rot_z(deg(-25 * sgn)), r=(9.0, 6.0, 9.0), k=0.8)
        for (dx, dz) in ((-3.0, -3.0), (2.0, 1.0), (5.0, -5.0)):
            p = np.array([16.0 * sgn + dx * sgn, 50.5, -3.0 + dz])
            m.add('cap', 'spike', a=p - np.array([0, 1.5, 0]), b=p + np.array([3.0 * sgn, 6.0, -1.0]), ra=1.8, rb=0.2, k=0)
    m.add('ell', 'rock', c=(0, 42.0, -11.0), r=(13.0, 9.0, 4.0), k=1.0)
    # left arm hangs with a big fist, right arm rests the maul on the shoulder
    m.add('cap', 'skin', a=(-18.0, 38.0, 0), b=(-24.0, 20.0, 5.0), ra=6.0, rb=5.4, k=2.0)
    m.add('sph', 'skin', c=(-24.5, 16.5, 6.5), r=5.6, k=1.0)
    m.add('cyl', 'band', c=(-23.0, 24.0, 4.0), R=rot_z(deg(-18)) @ rot_x(deg(15)), h=1.6, r=5.8, rr=0.6, k=0)
    m.add('cap', 'skin', a=(18.0, 38.0, 0), b=(23.0, 26.0, 9.0), ra=6.0, rb=5.4, k=2.0)
    m.add('sph', 'skin', c=(23.0, 24.5, 10.0), r=5.4, k=1.0)
    m.add('cyl', 'band', c=(21.6, 30.0, 6.0), R=rot_z(deg(25)) @ rot_x(deg(40)), h=1.6, r=5.6, rr=0.6, k=0)
    # maul: wooden haft from the fist up past the shoulder, stone head banded with iron
    HA, HB = np.array([23.0, 22.0, 11.0]), np.array([20.0, 60.0, -2.0])
    m.add('cap', 'handle', a=HA, b=HB, ra=1.8, rb=2.2, k=0)
    def mh(lp, ln):
        out = none_arr(len(lp))
        out[np.abs(lp[:, 0]) < 1.4] = 'band'
        return out
    MR = rot_x(deg(-18))
    m.add('box', 'rock', c=HB + np.array([0, 3.0, 0]), R=MR, b=(9.0, 6.5, 6.5), r=2.0, k=0, paint=mh)
    for v in ((0, 7.5, 0), (0, 0, 7.5), (0, 0, -7.5), (-10.5, 0, 0), (10.5, 0, 0)):
        d = np.array(v, float); n_ = d / np.linalg.norm(d)
        m.add('cap', 'spike', a=HB + np.array([0, 3.0, 0]) + MR @ (d * 0.7), b=HB + np.array([0, 3.0, 0]) + MR @ (d + n_ * 3.5), ra=2.0, rb=0.2, k=0)
    # head sunk into the body with a heavy brow and a big underbite with tusks
    def face(lp, ln):
        out = none_arr(len(lp))
        d = sph_dir(lp)
        yaw = np.degrees(np.arctan2(d[:, 0], d[:, 2])); pit = np.degrees(np.arcsin(np.clip(d[:, 1], -1, 1)))
        for s in (-1, 1):
            # slanted: inner end lower
            e = (np.abs(yaw - 24 * s) < 14) & (np.abs(pit - (2 + (yaw * s - 24) * 0.3)) < 4.8)
            out[e] = 'eye'
            br = (np.abs(yaw - 24 * s) < 17) & (np.abs(pit - (9 + (yaw * s - 24) * 0.45)) < 3.0)
            out[br] = 'brow'
        mo = (np.abs(yaw) < 34) & (np.abs(pit + 20) < 3.2)
        out[mo] = 'mouth'
        fang = mo & (np.abs(((yaw + 60) % 9) - 4.5) < 1.6) & (pit > -21)
        out[fang] = 'tusk'
        return out
    m.add('ell', 'skin', c=(0, 46.0, 7.0), r=(12.0, 10.0, 10.0), k=4.0, paint=face)
    for s in (-1, 1):
        m.add('cap', 'tusk', a=(5.5 * s, 41.0, 15.6), b=(7.6 * s, 49.0, 17.6), ra=2.4, rb=0.5, k=0)
    # droopy ears like the Grunt's
    for s in (-1, 1):
        def ear_paint(lp, ln, s=s):
            out = none_arr(len(lp))
            out[(lp[:, 2] > 0.6) & (np.abs(lp[:, 1]) < 2.6) & (lp[:, 0] * s > -4.5)] = 'earin'
            return out
        m.add('ell', 'ear', c=(15.0 * s, 47.0, 4.0), R=rot_z(deg(-20 * s)) @ rot_y(deg(-15 * s)), r=(8.0, 3.8, 2.0), k=1.2, paint=ear_paint)
    # war helm: the Grunt's dented pot, grown into a horned iron crown
    def helm_paint(lp, ln):
        out = none_arr(len(lp))
        out[((lp[:, 0] + 4) ** 2 + (lp[:, 2] - 5) ** 2 < 9) & (lp[:, 1] > 1)] = 'rust'
        return out
    Rh = rot_z(deg(-6)) @ rot_x(deg(-10))
    m.add('ell', 'helm', c=(0, 54.5, 5.0), R=Rh, r=(11.0, 6.8, 10.5), k=0, paint=helm_paint)
    m.add('cyl', 'brass', c=(0, 51.5, 5.2), R=Rh, h=1.0, r=12.0, rr=0.6, k=0.3)
    for i in range(5):
        a = deg(-60 + 30 * i)
        p = np.array([np.sin(a) * 9.0, 58.0 + (2.0 if i == 2 else 0), 5.0 + np.cos(a) * 8.0])
        m.add('cap', 'spike', a=p - np.array([0, 2, 0]), b=p + np.array([0, 4.0 if i != 2 else 6.0, 0]), ra=1.8, rb=0.2, k=0)
    for s in (-1, 1):
        m.add('cap', 'horn', a=(10.0 * s, 54.0, 4.0), b=(17.0 * s, 60.0, 3.0), ra=3.0, rb=1.8, k=0.8)
        m.add('cap', 'horn', a=(17.0 * s, 60.0, 3.0), b=(21.0 * s, 69.0, 0.0), ra=1.8, rb=0.3, k=0.8)
    return m
