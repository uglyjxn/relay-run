"""0.41 Last Stand towers from the hi-bit models (models_r3) with the merge looks: L1 = the round 3 design, L2 / L3 add
a crenellated stone ring, house banners (L2 blood red, L3 violet + gold) and a part that names the merge
(Ballista Twin Rack / Skewer, Bell Deep Toll / Death Knell, Mortar Cluster Shells / Hellfire, Coil Forked / Storm Crown,
C.D.S. Iron Cages / Gibbet, Prism Split Beam / Twin Sun, Spore Still Bloom / Blight, Kite Winch Twin Lines / Gallows).
Atlas keys: <kind>_dk (L1), <kind>_0_1_dk (L2), <kind>_0_2_dk (L3); layouts as tools/art_b/build_game.py."""
import numpy as np
from sdf import deg, rot_x, rot_y, rot_z, ELEV
import models_r3 as R
import anim_r3 as A
from models_r3 import bolt

V = np.array
UZ = 1.35
TSC = 0.85 * UZ
TOP = A.TOP
S_T = 96
ANCH = (0.5, 0.8)
AIM = 32
SWING = [-0.36, -0.24, -0.12, 0.0, 0.12, 0.24, 0.36]
LEVELS = {'_dk': 1, '_0_1_dk': 2, '_0_2_dk': 3}
LV_MATS = dict(lv2=dict(base='#7a1e2a'), lv3=dict(base='#4e2a72'), gold=dict(base='#d8a840', spec=True),
               rune=dict(ramp=['#5a1010', '#a02a1a', '#e0502a', '#ff8a4a', '#ffc080', '#ffe0b0', '#fff0d8', '#ffffff', '#ffffff'], emit=True),
               bone=dict(base='#e0d4b8'))


def mats(kind):
    return dict(R.TOWERS[kind][1], **LV_MATS)


def deco(m, lvl, top=TOP, r=13.0):
    """the merge-level dressing shared by every tower"""
    if lvl < 2:
        return
    for i in range(10):
        a = (i + 0.5) / 10 * 2 * np.pi
        if np.cos(a) > 0.85:          # leave the very front open
            continue
        c = V([np.sin(a) * (r - 1.4), top + 0.9, np.cos(a) * (r - 1.4)])
        m.add('box', 'stone', c=tuple(c), R=rot_y(a), b=(1.5, 1.1, 0.9), r=0.25)
        if lvl >= 3:
            m.add('cap', 'gold', a=tuple(c + [0, 1.0, 0]), b=tuple(c + [0, 2.6, 0]), ra=0.45, rb=0.1)
    cloth = 'lv2' if lvl == 2 else 'lv3'
    for s in (-1, 1):
        p0 = V([9.6 * s, top, -6.6])
        m.add('cap', 'wooddk', a=tuple(p0), b=tuple(p0 + [0, 17.0, 0]), ra=0.45)
        m.add('sph', 'gold' if lvl >= 3 else 'brass', c=tuple(p0 + [0, 17.4, 0]), r=0.7)
        m.add('box', cloth, c=tuple(p0 + [-1.9 * s, 13.2, 0]), b=(1.6, 3.4, 0.2), r=0.15)
        m.add('box', 'gold' if lvl >= 3 else 'wooddk', c=tuple(p0 + [-1.9 * s, 9.6, 0]), b=(1.6, 0.3, 0.25), r=0.1)
    if lvl >= 3:
        m.add('tor', 'gold', c=(0, top - 0.15, 0), r=0.35).p['R'] = r - 0.6
        for a in (-0.5, 0.0, 0.5):
            m.add('box', 'rune', c=(np.sin(a) * (r + 0.2), 2.4, np.cos(a) * (r + 0.2)), R=rot_y(a), b=(0.9, 0.9, 0.3), r=0.15)


def ballista(aim, lvl, load=0):
    m = R.ballista_t(aim)
    top = TOP
    Ra = rot_y(aim)
    P = lambda v: V([0, top + 9.0, 0]) + Ra @ V(v, float)
    if lvl >= 2:                     # Twin Rack: a second, lighter bow above the first, with its own bolt
        for s in (-1, 1):
            a = P((0, 3.6, 7.6)); b = P((10.0 * s, 5.8, 2.8))
            m.add('cap', 'wood', a=tuple(a), b=tuple(b), ra=1.2, rb=0.7)
            m.add('sph', 'brass', c=tuple(b), r=0.9)
            m.add('cap', 'string', a=tuple(b), b=tuple(P((0, 4.6, -5.0))), ra=0.3)
        if load == 0:
            bolt(m, P((0, 5.2, -5.0)), P((0, 6.2, 11.4)), ra=0.6)
    if lvl >= 3:                     # Skewer: an iron ram spike through the shield, red-hot tip
        m.add('cap', 'iron', a=tuple(P((0, 4.0, 10.0))), b=tuple(P((0, 4.2, 16.0))), ra=1.0, rb=0.2)
        m.add('sph', 'rune', c=tuple(P((0, 4.2, 15.6))), r=0.5)
    if load > 0:                     # fired: the loaded bolts are gone (row 1 with a flash, row 2 reloading)
        m.prims = [p for p in m.prims if not (p.mat in ('shaft', 'tip', 'fletch') and A.centre(p)[1] > top + 7)]
        if load == 1:
            m.add('sph', 'flame', c=tuple(P((0, 4.6, 14.6))), r=1.8)
    deco(m, lvl)
    return m


def ballista_tip(aim):
    return V([0, TOP + 9.0, 0]) + rot_y(aim) @ V([0, 4.6, 14.0])


def mortar(aim, lvl):
    m = R.mortar_t(aim)
    top = TOP
    if lvl >= 2:                     # Cluster Shells: a bigger shell pile + a crate of small shells
        for (x, y, z) in ((7.4, 1.4, -5.4), (8.8, 1.4, -3.6), (8.0, 3.2, -4.4), (-8.4, 5.2, 6.2)):
            m.add('sph', 'shell', c=(x, top + y, z), r=1.4)
        m.add('box', 'wooddk', c=(-4.0, top + 1.4, -8.4), b=(2.4, 1.4, 1.6), r=0.3)
    if lvl >= 3:                     # Hellfire: burning pots round the bed
        for a in (2.2, 3.1, 4.0):
            c = V([np.sin(a) * 9.6, top + 0.8, np.cos(a) * 9.6])
            m.add('cyl', 'iron', c=tuple(c), h=0.8, r=1.2, rr=0.3)
            m.add('cap', 'flame', a=tuple(c + [0, 0.6, 0]), b=tuple(c + [0.2, 3.4, 0]), ra=1.0, rb=0.15)
        m.add('tor', 'rune', c=(0, top + 3.6, 0), r=0.35).p['R'] = 6.2
    deco(m, lvl)
    return m


def mortar_mouth(aim):
    MR = rot_y(aim) @ rot_x(deg(32))
    return V([0, TOP + 8.0, 0]) + MR @ V([0, 9.6, 0])


def bell(lvl, swing=0.0):
    m = R.bell_t()
    top = TOP
    piv = (0, top + 19.0, 0)
    for pr in A._sel(m, lambda c, mm: mm == 'bell' or (mm == 'iron' and c[1] < top + 10 and abs(c[0]) < 2)):
        A._move(pr, rot_z(-swing), piv)
    if lvl >= 2:                     # Deep Toll: brass roof rim + a small warning bell on the yoke
        for a in (0, 90, 180, 270):
            m.add('box', 'brass', c=tuple(rot_y(deg(a)) @ V([0, top + 21.6, 7.4])), R=rot_y(deg(a)), b=(7.6, 0.35, 0.35), r=0.15)
        m.add('cap', 'bell', a=(5.0, top + 17.4, 0), b=(5.0, top + 15.0, 0), ra=0.7, rb=1.4)
    if lvl >= 3:                     # Death Knell: horned skull on the roof peak
        m.add('sph', 'bone', c=(0, top + 30.6, 0.6), r=1.6)
        m.add('sph', 'rune', c=(0, top + 30.6, 2.0), r=0.45)
        for s in (-1, 1):
            m.add('cap', 'bone', a=(1.2 * s, top + 31.4, 0.4), b=(3.6 * s, top + 34.0, -0.4), ra=0.6, rb=0.15)
    deco(m, lvl)
    return m


def coil(lvl, t=None):
    m = A.tower_frame('coil', R.coil_t, t) if t is not None else R.coil_t()
    top = TOP
    if lvl >= 2:                     # Forked Coil: two side prongs with little orbs
        for s in (-1, 1):
            m.add('cap', 'brass', a=(3.6 * s, top + 12.8, -1.0), b=(8.4 * s, top + 19.0, -1.6), ra=0.5, rb=0.3)
            m.add('sph', 'orb', c=(8.6 * s, top + 19.6, -1.6), r=1.3)
    if lvl >= 3:                     # Storm Crown: a gold spiked crown round the orb
        for a in np.linspace(0, 2 * np.pi, 7, endpoint=False):
            m.add('cap', 'gold', a=(np.sin(a) * 5.0, top + 24.4, np.cos(a) * 5.0), b=(np.sin(a) * 6.6, top + 29.0, np.cos(a) * 6.6), ra=0.5, rb=0.1)
        m.add('tor', 'gold', c=(0, top + 24.4, 0), r=0.45).p['R'] = 5.0
    deco(m, lvl)
    return m


def framed(kind, lvl, t):
    base = {'cds': R.cds_t, 'prism': R.prism_t, 'spore': R.spore_t, 'winch': R.winch_t}[kind]
    m = A.tower_frame(kind, base, t)
    top = TOP
    if kind == 'cds':
        if lvl >= 2:                 # Iron Cages: a hanging cage on a hook arm
            m.add('cap', 'wooddk', a=(-9.0, top, -3.0), b=(-9.0, top + 15.0, -3.0), ra=0.6)
            m.add('cap', 'wooddk', a=(-9.0, top + 15.0, -3.0), b=(-4.6, top + 15.0, -3.0), ra=0.45)
            m.add('cap', 'iron', a=(-4.6, top + 15.0, -3.0), b=(-4.6, top + 13.0, -3.0), ra=0.2)
            m.add('box', 'cage', c=(-4.6, top + 11.4, -3.0), b=(1.6, 1.8, 1.6), r=0.3)
            m.add('box', 'cage', c=(-4.6, top + 11.4, -3.0), b=(1.3, 1.5, 1.9), r=0.1, sub=True)
        if lvl >= 3:                 # Gibbet: a red ember glowing in the cage, spikes on the hopper roof
            m.add('sph', 'rune', c=(-4.6, top + 11.2, -3.0), r=0.8)
            for x in (-5.0, -1.6, 1.6, 5.0):
                m.add('cap', 'iron', a=(x, top + 13.0, 4.6), b=(x, top + 15.4, 5.6), ra=0.4, rb=0.05)
    if kind == 'prism':
        if lvl >= 2:                 # Split Beam: a second crystal on the obelisk
            m.add('cap', 'prism', a=(-2.0, top + 11.0, -1.0), b=(-5.6, top + 19.0, -2.0), ra=1.4, rb=0.2)
        if lvl >= 3:                 # Twin Sun: a third crystal and a gold halo
            m.add('cap', 'prism', a=(2.0, top + 11.0, -1.0), b=(5.6, top + 19.0, -2.0), ra=1.4, rb=0.2)
            m.add('tor', 'gold', c=(0, top + 22.0, -0.4), R=rot_x(deg(80)), r=0.35).p['R'] = 6.0
    if kind == 'spore':
        if lvl >= 2:                 # Bloom: a ring of big toadstools
            for (x, z, h, r) in ((-8.6, -2.0, 4.6, 2.4), (-2.0, -8.6, 3.6, 2.0), (6.6, -6.0, 3.0, 1.8)):
                m.add('cap', 'stem', a=(x, top, z), b=(x, top + h, z), ra=0.8)
                m.add('ell', 'capm', c=(x, top + h, z), r=(r, r * 0.55, r))
        if lvl >= 3:                 # Blight: glowing pustules on the still, a second jar
            for (x, y, z) in ((-3.4, 8.0, 4.0), (2.4, 9.4, 4.4), (-4.6, 4.4, 3.6), (0.0, 3.8, 5.6)):
                m.add('sph', 'glass', c=(x, top + y, z), r=0.8)
            m.add('cyl', 'glass', c=(-7.6, top + 9.0, 1.0), h=1.8, r=1.5, rr=0.5)
            m.add('cap', 'copper', a=(-2.0, top + 12.6, 0), b=(-7.4, top + 11.0, 1.0), ra=0.6)
    if kind == 'winch':
        if lvl >= 2:                 # Twin Lines: a second, smaller kite
            m.add('cap', 'line', a=(0, top + 13.4, 0), b=(6.0, top + 27.0, -4.0), ra=0.3)
            m.add('box', 'kite', c=(6.0, top + 28.6, -4.0), R=rot_z(deg(-12)) @ rot_x(deg(-20)) @ rot_z(deg(45)), b=(2.8, 2.8, 0.2), r=0.1)
            m.add('cap', 'cloth', a=(6.0, top + 25.0, -4.0), b=(7.6, top + 20.0, -3.6), ra=0.25)
        if lvl >= 3:                 # Gallows: a crossbeam with a hanging hook
            m.add('cap', 'wooddk', a=(-10.0, top, 4.0), b=(-10.0, top + 18.0, 4.0), ra=0.7)
            m.add('cap', 'wooddk', a=(-10.6, top + 18.0, 4.0), b=(-4.0, top + 18.0, 4.0), ra=0.6)
            m.add('cap', 'wooddk', a=(-10.0, top + 13.0, 4.0), b=(-7.0, top + 18.0, 4.0), ra=0.35)
            m.add('cap', 'rope', a=(-4.6, top + 18.0, 4.0), b=(-4.6, top + 13.6, 4.0), ra=0.25)
            m.add('tor', 'iron', c=(-4.6, top + 12.8, 4.0), R=rot_z(deg(90)), r=0.25).p['R'] = 0.9
    deco(m, lvl)
    return m


FRAME_T = {'cds': [0.0, 0.3, 0.55, 0.8], 'prism': [0.0, 0.35, 0.5, 0.7], 'spore': [0.0, 0.35, 0.5, 0.7], 'winch': [0.0, 0.35, 0.5, 0.75]}
MUZZLE = {'cds': (0, TOP + 0.4, 10.0), 'prism': (0, TOP + 19.0, 0), 'spore': (8.2, TOP + 11.0, 1.2), 'winch': (-4.0, TOP + 33.0, -6.0)}


def project(pt, S=S_T, anchor=ANCH, scale=TSC, yaw=0.0):
    up = np.array([0, np.cos(ELEV), -np.sin(ELEV)])
    c, s = np.cos(yaw), np.sin(yaw)
    Ry = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    X = Ry @ np.asarray(pt, float)
    return [anchor[0] * S + X[0] * scale, anchor[1] * S - (X @ up) * scale]


def _aim_a(col):
    th = col / AIM * 2 * np.pi
    return float(np.arctan2(np.cos(th) * np.sin(ELEV), np.sin(th)))


# model builders must be picklable (module-level) for the process pool
def mk_ballista(aim, lvl, load):
    return ballista(aim, lvl, load)


def mk_mortar(aim, lvl):
    return mortar(aim, lvl)


def mk_bell(lvl, swing):
    return bell(lvl, swing)


def mk_coil(lvl):
    return coil(lvl)


def mk_framed(kind, lvl, t):
    return framed(kind, lvl, t)


def plan_towers(only):
    plan, jobs = {}, []
    def want(k):
        return only is None or k in only
    def job(key, r, c, fn, kw, kind):
        jobs.append((key, r, c, dict(kind='model', fn=fn, kw=kw, mats=mats(kind), S=S_T, yaw=0, anchor=ANCH, sc=TSC)))
    for suf, lvl in LEVELS.items():
        k = 'ballista' + suf
        if want(k):
            plan[k] = dict(kind='aim', S=S_T, anchor=ANCH, pivot=project((0, TOP + 9.0, 0)),
                           muzzle=[project(ballista_tip(_aim_a(c))) for c in range(AIM)])
            for c in range(AIM):
                for r in range(3):
                    job(k, r, c, mk_ballista, dict(aim=_aim_a(c), lvl=lvl, load=r), 'ballista')
        k = 'mortar' + suf
        if want(k):
            plan[k] = dict(kind='aim', S=S_T, anchor=ANCH, pivot=project((0, TOP + 9.0, 0)),
                           muzzle=[project(mortar_mouth(_aim_a(c))) for c in range(AIM)])
            for c in range(AIM):
                job(k, 0, c, mk_mortar, dict(aim=_aim_a(c), lvl=lvl), 'mortar')
        k = 'bell' + suf
        if want(k):
            plan[k] = dict(kind='swing', S=S_T, anchor=ANCH, swing=SWING, pivot=project((0, TOP + 19.0, 0)),
                           muzzle=[project((0, TOP + 8.0, 0))])
            for c, sw in enumerate(SWING):
                job(k, 0, c, mk_bell, dict(lvl=lvl, swing=sw), 'bell')
        k = 'coil' + suf
        if want(k):
            cx, cy = project((0, TOP + 20.0, 0)); rr = 3.6 * TSC
            plan[k] = dict(kind='still', S=S_T, anchor=ANCH, pivot=[cx, cy], muzzle=[[cx, cy]],
                           orb=[cx - rr, cy - rr, round(2 * rr), round(2 * rr)])
            job(k, 0, 0, mk_coil, dict(lvl=lvl), 'coil')
        for kind, ts in FRAME_T.items():
            k = kind + suf
            if not want(k):
                continue
            mz = project(MUZZLE[kind])
            plan[k] = dict(kind='frames', S=S_T, anchor=ANCH, pivot=mz, muzzle=[mz])
            for c, t in enumerate(ts):
                job(k, 0, c, mk_framed, dict(kind=kind, lvl=lvl, t=t), kind)
    return plan, jobs
