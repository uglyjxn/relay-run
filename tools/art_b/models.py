"""Test units for the style study: Chuddy (runner), Grunt (foe), Harrier (flyer).
Units are pixels. Model faces +z (toward camera at yaw 0), y up, feet at y=0.
Each part is a separate primitive around a joint so it can be posed/animated later."""
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg


def sph_dir(lp):
    r = np.linalg.norm(lp, axis=-1, keepdims=True) + 1e-9
    return lp / r

def spot(lp, yaw_d, pitch_d, ang, sx=1.0, sy=1.0):
    """mask of points on a sphere-like part near a direction (angular ellipse)"""
    d = sph_dir(lp)
    yaw = np.degrees(np.arctan2(d[:, 0], d[:, 2]))
    pit = np.degrees(np.arcsin(np.clip(d[:, 1], -1, 1)))
    return ((yaw - yaw_d) / (ang * sx)) ** 2 + ((pit - pitch_d) / (ang * sy)) ** 2 < 1


# ======================================================================= CHUDDY
CHUDDY_MATS = {
    'skin':  dict(base='#2c2742', spread=0.55),
    'blush': dict(base='#2c2742', spread=0.55),
    'hair':  dict(base='#3a3050'),
    'hat':   dict(base='#d9473b'),
    'hatband': dict(base='#f3d9a8'),
    'pom':   dict(base='#f3ebe0', spread=0.7),
    'coat':  dict(base='#2a7f9a'),
    'coattrim': dict(base='#f0c35a'),
    'scarf': dict(base='#f0b13c'),
    'pants': dict(base='#3d3f6b'),
    'boot':  dict(base='#7b4a2c'),
    'sole':  dict(base='#3a2a2a'),
    'bag':   dict(base='#a8683a'),
    'strap': dict(base='#6b3f26'),
    'buckle': dict(base='#f5d77a', spec=True),
    'eye':   dict(ramp=['#8a5a10', '#ffc94a', '#ffd660', '#ffe07a', '#ffe894', '#ffefaa', '#fff4c0', '#fff8d6', '#fffbe8'], emit=True),
    'eyehi': dict(ramp=['#fffdf0'] * 9, emit=True),
    'mouth': dict(base='#2c2742', spread=0.55),
}


def chuddy(pose=None):
    m = Model()
    # boots + legs
    for s in (-1, 1):
        x = 3.6 * s
        m.add('ell', 'boot', c=(x, 2.4, 1.0), r=(3.3, 2.6, 4.2), k=0)
        m.add('ell', 'sole', c=(x, 0.6, 1.0), r=(3.4, 0.9, 4.3), k=0.6)
        m.add('cap', 'pants', c=(0, 0, 0), a=(x, 4.5, 0.0), b=(x * 0.8, 10.5, 0.0), ra=2.5, rb=3.0, k=1.0)
    # torso (chubby coat), slightly pear
    def coat_paint(lp, ln):
        out = np.full(len(lp), None, object)
        # front trim (zip line) and hem
        out[(np.abs(lp[:, 0]) < 0.9) & (lp[:, 2] > 2) & (lp[:, 1] < 6)] = 'coattrim'
        out[(lp[:, 1] < -6.3)] = 'coattrim'
        # strap diagonally across chest from left shoulder to right hip
        band = lp[:, 1] - (-0.9 * lp[:, 0] + 1.0)
        out[(np.abs(band) < 1.3) & (lp[:, 2] > -1)] = 'strap'
        out[(np.abs(band) < 1.3) & (lp[:, 2] > -1) & (np.abs(lp[:, 0] - 1.2) < 1.2) & (lp[:, 2] > 3)] = 'buckle'
        return out
    m.add('ell', 'coat', c=(0, 15.5, 0), r=(7.6, 7.6, 6.2), k=2.0, paint=coat_paint)
    m.add('ell', 'coat', c=(0, 11.5, 0), r=(8.2, 3.2, 6.6), k=2.5)  # flared hem
    # satchel on right hip
    m.add('box', 'bag', c=(7.6, 11.5, 1.0), R=rot_y(deg(10)) @ rot_z(deg(-8)), b=(2.4, 3.3, 3.6), r=1.4, k=0)
    m.add('box', 'strap', c=(7.6, 13.6, 1.0), R=rot_y(deg(10)) @ rot_z(deg(-8)), b=(2.6, 1.3, 3.8), r=1.0, k=0)
    # arms (upper+fore as one cap) + hands
    for s in (-1, 1):
        sh = np.array([7.0 * s, 19.0, 0.0])
        hand = np.array([10.0 * s, 11.0, 2.4])
        m.add('cap', 'coat', a=sh, b=hand + np.array([-0.3 * s, 2.0, -0.5]), ra=2.8, rb=2.6, k=0.6)
        m.add('cyl', 'coattrim', c=hand + np.array([-0.3 * s, 2.0, -0.4]), R=rot_z(deg(-20 * s)), h=0.8, r=2.7, rr=0.5, k=0)
        m.add('sph', 'skin', c=hand, r=2.3, k=0)
    # scarf: thick torus + tail at back
    m.add('tor', 'scarf', c=(0, 21.8, 0.2), R=rot_x(deg(-8)), k=0, **{'r': 2.4})
    m.prims[-1].p['R'] = 5.4
    m.add('cap', 'scarf', a=(-2.5, 21.5, -5.2), b=(-4.5, 13.5, -7.5), ra=2.0, rb=1.6, k=1.2)
    # head: one sphere with face + painted hair line (front fringe), separate back-hair volume
    def face(lp, ln):
        out = np.full(len(lp), None, object)
        d = sph_dir(lp)
        yaw = np.degrees(np.arctan2(d[:, 0], d[:, 2])); pit = np.degrees(np.arcsin(np.clip(d[:, 1], -1, 1)))
        # hair: above a wavy fringe line
        fringe = 14 + 6 * np.cos(np.radians(yaw * 5.0)) - np.clip(np.abs(yaw) - 40, 0, 99) * 0.6
        out[pit > fringe] = 'hair'
        for s in (-1, 1):
            out[spot(lp, 46 * s, -16, 9, sx=1.3, sy=0.75)] = 'blush'
            e = spot(lp, 22 * s, -1, 10, sx=0.95, sy=0.7)
            out[e] = 'eye'
            hi = spot(lp, 22 * s - 2.0, 0, 3.2)
            out[hi & e] = 'eyehi'
        out[spot(lp, 0, -27, 9, sx=1.2, sy=0.45)] = 'mouth'
        return out
    m.add('sph', 'skin', c=(0, 29.5, 0.6), r=9.0, k=1.0, paint=face)
    m.add('ell', 'scarf', c=(0, 25.8, 3.4), R=rot_x(deg(-10)), r=(8.0, 3.6, 6.4), k=0.8)  # scarf pulled up over the face
    m.add('ell', 'hair', c=(0, 30.0, -2.6), r=(9.4, 8.6, 7.6), k=0.6)
    # beanie: dome + folded cuff + pompom
    m.add('ell', 'hat', c=(0, 33.4, -0.6), R=rot_x(deg(-10)), r=(9.8, 8.0, 9.6), k=0)
    m.add('tor', 'hatband', c=(0, 31.4, 0.0), R=rot_x(deg(-10)), k=0, r=2.1)
    m.prims[-1].p['R'] = 8.4
    m.add('sph', 'pom', c=(0.0, 41.8, -3.0), r=3.3, k=0.3)
    return m


# ======================================================================= GRUNT
GRUNT_MATS = {
    'skin':  dict(base='#8d7bbf'),
    'belly': dict(base='#c9a7c9'),
    'ear':   dict(base='#a07fc2'),
    'earin': dict(base='#e48aa6'),
    'tusk':  dict(base='#f4ead0'),
    'helm':  dict(base='#6f7486', spec=True, spread=1.15),
    'rust':  dict(base='#b8633a'),
    'wrap':  dict(base='#6d8a4a'),
    'rope':  dict(base='#c29a5a'),
    'club':  dict(base='#9a6a3e'),
    'nail':  dict(base='#c8ccd6', spec=True),
    'eye':   dict(ramp=['#7a3a00', '#ffcf3a', '#ffd84f', '#ffe066', '#ffe680', '#ffec99', '#fff1b0', '#fff5c2', '#fff8d6']),
    'pupil': dict(ramp=['#20102a'] * 9),
    'mouth': dict(ramp=['#2a1030', '#3a1838', '#401c3e', '#452042', '#4a2446', '#4e2849', '#522b4c', '#552e4f', '#58304f']),
    'toe':   dict(base='#6f5ea3'),
    'brow':  dict(base='#5e4c8f'),
}


def grunt():
    m = Model()
    # stubby legs + big feet
    for s in (-1, 1):
        x = 5.2 * s
        m.add('ell', 'skin', c=(x, 2.4, 1.6), r=(4.2, 2.6, 5.2), k=0)
        m.add('cap', 'skin', a=(x, 3.0, 0), b=(x * 0.8, 8.5, 0), ra=3.4, k=1.2)
        for t in (-1.6, 0, 1.6):
            m.add('sph', 'toe', c=(x + t, 1.6, 6.0), r=1.3, k=0.6)
    # round body
    def body_paint(lp, ln):
        out = np.full(len(lp), None, object)
        bel = ((lp[:, 0] / 7.5) ** 2 + ((lp[:, 1] + 1.0) / 7.5) ** 2 < 1) & (lp[:, 2] > 3.5)
        out[bel] = 'belly'
        out[(lp[:, 1] < -3.6) & (lp[:, 1] > -7.6)] = 'wrap'
        out[(np.abs(lp[:, 1] + 3.8) < 0.7)] = 'rope'
        return out
    m.add('ell', 'skin', c=(0, 14.5, 0), r=(11.5, 10.0, 9.2), k=2.5, paint=body_paint)
    # arms: left holds club up on shoulder, right dangles
    m.add('cap', 'skin', a=(-9.5, 17.5, 0), b=(-13.0, 10.5, 2.5), ra=3.3, rb=3.0, k=1.2)
    m.add('sph', 'skin', c=(-13.2, 9.6, 3.0), r=3.0, k=0.6)
    m.add('cap', 'skin', a=(9.5, 17.5, 0), b=(12.5, 13.0, 4.5), ra=3.3, rb=3.0, k=1.2)
    m.add('sph', 'skin', c=(12.6, 12.8, 5.0), r=3.0, k=0.6)
    # club over right shoulder
    CA, CB = np.array([12.6, 12.0, 5.5]), np.array([17.0, 29.0, 3.0])
    m.add('cap', 'club', a=CA, b=CB, ra=1.5, rb=3.8, k=0)
    for t in (0.72, 0.86):
        p = CA + t * (CB - CA)
        m.add('sph', 'nail', c=p + np.array([2.2, 0, 2.0]), r=1.0, k=0)
        m.add('sph', 'nail', c=p + np.array([-2.4, 0.5, 1.5]), r=1.0, k=0)
    # head is merged into body top (no neck), with face
    def face(lp, ln):
        out = np.full(len(lp), None, object)
        for s in (-1, 1):
            e = spot(lp, 25 * s, 0, 17, sx=0.95, sy=0.9)
            out[e] = 'eye'
            out[spot(lp, 21 * s, -1, 6.5, sx=0.8, sy=1.3)] = 'pupil'
            # heavy brow
            out[spot(lp, 25 * s, 15, 16, sx=1.1, sy=0.35)] = 'brow'
        mo = spot(lp, 0, -22, 16, sx=1.8, sy=0.35)
        out[mo] = 'mouth'
        return out
    m.add('ell', 'skin', c=(0, 25.0, 1.5), r=(9.2, 8.0, 8.2), k=3.0, paint=face)
    # tusks
    for s in (-1, 1):
        m.add('cap', 'tusk', a=(3.8 * s, 21.8, 8.2), b=(4.6 * s, 25.0, 9.5), ra=1.4, rb=0.4, k=0)
    # big droopy ears
    for s in (-1, 1):
        def ear_paint(lp, ln, s=s):
            out = np.full(len(lp), None, object)
            out[(lp[:, 2] > 0.4) & (np.abs(lp[:, 1]) < 2.0) & (lp[:, 0] * s > -3.5)] = 'earin'
            return out
        m.add('ell', 'ear', c=(11.5 * s, 25.5, 0), R=rot_z(deg(-18 * s)) @ rot_y(deg(-15 * s)), r=(6.0, 3.0, 1.6), k=1.0,
              paint=ear_paint)
    # dented pot helmet + rim, with a rust patch
    def helm_paint(lp, ln):
        out = np.full(len(lp), None, object)
        out[((lp[:, 0] - 3) ** 2 + (lp[:, 2] - 4) ** 2 < 6) & (lp[:, 1] > 1)] = 'rust'
        return out
    m.add('ell', 'helm', c=(0.5, 31.0, -0.5), R=rot_z(deg(10)) @ rot_x(deg(-12)), r=(7.6, 5.0, 7.6), k=0, paint=helm_paint)
    m.add('cyl', 'helm', c=(0.4, 29.0, 0.0), R=rot_z(deg(10)) @ rot_x(deg(-12)), h=0.8, r=8.6, rr=0.6, k=0.3)
    m.add('sph', 'helm', c=(1.4, 35.8, -1.5), r=1.6, k=0.8)
    return m


# ======================================================================= HARRIER
HARRIER_MATS = {
    'feather': dict(base='#2d6f8a'),
    'wing':    dict(base='#3a5f9e'),
    'tip':     dict(base='#d6457a'),
    'belly':   dict(base='#f1dcae'),
    'beak':    dict(base='#f1b23c', spec=True),
    'claw':    dict(base='#4a3a3a'),
    'crest':   dict(base='#e85a6a'),
    'eye':     dict(ramp=['#2a0a10', '#ff6a3a', '#ff7a40', '#ff8a4a', '#ff9a55', '#ffaa66', '#ffbb77', '#ffcc88', '#ffdd99']),
    'pupil':   dict(ramp=['#14081c'] * 9),
    'eyehi':   dict(ramp=['#fff6e0'] * 9),
}

HOVER = 15.0

def flat_feather(m, mat, a, b, w, thick=0.9, k=0.3, paint=None, upv=None):
    """a flattened capsule-ish feather from a to b: ellipsoid along a->b"""
    a = np.asarray(a, float); b = np.asarray(b, float)
    ax = b - a; L = np.linalg.norm(ax); x = ax / L
    if upv is None:
        upv = np.array([0, 1.0, 0]) if abs(x[1]) < 0.9 else np.array([0, 0, 1.0])
    upv = np.asarray(upv, float); upv = upv - x * (upv @ x)
    z = np.cross(x, upv); z /= np.linalg.norm(z); y = np.cross(z, x)
    R = np.stack([x, y, z], 1)  # columns: local x along feather, y = flat normal
    return m.add('ell', mat, c=(a + b) / 2, R=R, r=(L / 2, thick, w), k=k, paint=paint)

def harrier(flap=0.0):
    """flap: -1 (down) .. 1 (up), wings posed from the shoulder joint"""
    m = Model()
    y0 = HOVER
    def body_paint(lp, ln):
        out = np.full(len(lp), None, object)
        out[(lp[:, 2] > 2.0) & (lp[:, 1] < 1.5)] = 'belly'
        return out
    m.add('ell', 'feather', c=(0, y0 + 7, 0), R=rot_x(deg(30)), r=(5.6, 6.0, 8.0), k=0, paint=body_paint)
    # head
    def face(lp, ln):
        out = np.full(len(lp), None, object)
        for s in (-1, 1):
            e = spot(lp, 40 * s, 12, 17, sx=0.85, sy=1.0)
            out[e] = 'eye'
            out[spot(lp, 42 * s, 10, 8, sx=0.8, sy=1.1)] = 'pupil'
            out[spot(lp, 36 * s, 17, 4)] = 'eyehi'
        out[(lp[:, 1] < -1.6) & (lp[:, 2] > 1.0)] = 'belly'
        return out
    m.add('sph', 'feather', c=(0, y0 + 13.8, 4.2), r=5.4, k=2.4, paint=face)
    # hooked beak
    m.add('cap', 'beak', a=(0, y0 + 13.3, 8.6), b=(0, y0 + 11.6, 12.2), ra=1.9, rb=0.9, k=0.4)
    m.add('cap', 'beak', a=(0, y0 + 11.6, 12.2), b=(0, y0 + 9.6, 11.6), ra=0.9, rb=0.4, k=0.4)
    # crest: two long swept plumes
    for x in (-1.3, 1.3):
        m.add('cap', 'crest', a=(x, y0 + 18.0, 3.0), b=(x * 2.6, y0 + 22.0, -5.5), ra=1.5, rb=0.5, k=0.8)
    # tail: 3 long feathers with coloured tips
    def tail_paint(lp, ln):
        out = np.full(len(lp), None, object)
        out[lp[:, 0] > 3.0] = 'tip'
        return out
    for a in (-20, 0, 20):
        R = rot_y(deg(a))
        tip = np.array([0, y0 + 2.0, -4.0]) + R @ np.array([0, -3.0, -13.0])
        flat_feather(m, 'wing', (0, y0 + 4.5, -4.0), tip, w=2.4, thick=0.9, k=0.4, paint=tail_paint)
    # wings: arm bone + covert + 5 primaries fanned from the wrist
    up = deg(38 + 30 * flap)
    WUP = np.array([0, 0.55, 0.85])
    for s in (-1, 1):
        sh = np.array([4.5 * s, y0 + 10.0, 0.5])
        Rw = rot_z(up * s)
        wrist = sh + Rw @ np.array([10.0 * s, 0, -1.5])
        m.add('cap', 'feather', a=sh, b=wrist, ra=2.6, rb=1.6, k=1.4)
        # covert (inner wing panel)
        flat_feather(m, 'feather', sh + Rw @ np.array([1.0 * s, -2.0, -0.5]), wrist + Rw @ np.array([0.0, -2.5, -0.5]), w=4.6, thick=1.3, k=0.8, upv=WUP)
        def prim_paint(lp, ln, L=0):
            out = np.full(len(lp), None, object)
            out[lp[:, 0] > L] = 'tip'
            return out
        for j, ang in enumerate((-8, 6, 20, 34, 48)):
            L = 13.0 - j * 1.4
            dirv = Rw @ rot_z(deg(-ang * s)) @ np.array([s, 0, 0])
            tip = wrist + dirv * L + np.array([0, 0, -0.6 * j])
            flat_feather(m, 'wing', wrist - dirv * 3.0 + np.array([0, 0, -0.5 * j]), tip, w=2.3, thick=0.8, k=0.25, upv=WUP,
                         paint=lambda lp, ln, L=L: prim_paint(lp, ln, L * 0.5 - 2.0))
    # dangling talons
    for s in (-1, 1):
        m.add('cap', 'claw', a=(2.4 * s, y0 + 2.5, 1.5), b=(2.8 * s, y0 - 1.5, 3.0), ra=1.2, rb=0.9, k=0.5)
        for t in (-1, 0, 1):
            m.add('sph', 'claw', c=(2.8 * s + t * 0.9, y0 - 2.4, 3.6 + abs(t) * -0.3), r=0.8, k=0.3)
    return m


# ======================================================================= props for the lighting demo
LAMP_MATS = {
    'iron':  dict(base='#3e4458', spec=True),
    'glass': dict(ramp=['#a8501a', '#ffb347', '#ffc65e', '#ffd677', '#ffe394', '#ffeeb2', '#fff6cf', '#fffbe6', '#ffffff'], emit=True),
    'stone': dict(base='#8a8590'),
}

def lamp():
    m = Model()
    m.add('cyl', 'stone', c=(0, 2.0, 0), h=2.0, r=5.0, rr=0.8)
    m.add('cyl', 'iron', c=(0, 22, 0), h=20, r=1.4, k=1.5)
    m.add('cyl', 'iron', c=(0, 41.5, 0), h=0.8, r=4.6, rr=0.4, k=0.5)
    m.add('box', 'glass', c=(0, 46.5, 0), b=(3.6, 4.4, 3.6), r=0.8)
    m.add('cap', 'iron', a=(0, 51.5, 0), b=(0, 55, 0), ra=4.8, rb=0.8, k=0.0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.add('cap', 'iron', a=(3.4 * sx, 42, 3.4 * sz), b=(3.4 * sx, 51, 3.4 * sz), ra=0.7)
    return m

CRATE_MATS = {'wood': dict(base='#9a6a3e'), 'band': dict(base='#5a4a5a', spec=True)}

def crate():
    m = Model()
    m.add('box', 'wood', c=(0, 9, 0), b=(10, 9, 9), r=1.2)
    for y in (3.0, 15.0):
        m.add('box', 'band', c=(0, y, 0), b=(10.4, 1.0, 9.4), r=0.5)
    return m
