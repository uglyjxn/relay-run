"""Smooth walk + attack animation for the round 3+ models (models_r3). jan 2026-12-14: "the walk and attack
animations, make them smooth".

Every primitive of a model is sorted into a rig group by per-model rules (first match wins, then a position
fallback): legL, legR, armL, armR, head, cape, body. A pose is a dict of joint values; groups move rigidly, so the
SDF stays exact and paint stays attached. Frames are posed with eased keyframes (attack) or continuous phase
curves with secondary motion (walk: head and cape lag behind the body bob).

Pose keys (degrees / model units):
  legL, legR   swing (+ = forward), liftL, liftR (foot lift)
  armL, armR   fwd (+ = raise forward), armLz, armRz (raise sideways, + = out)
  lean (+ = forward, about the feet), twist (+ = turn to the unit's left), roll (side sway), dy (body up)
  nod (+ = head down), hide (list of prim predicates hidden in this frame, e.g. a fired bolt)
"""
import copy
import numpy as np
from sdf import rot_x, rot_y, rot_z, deg

V = np.array


def centre(pr):
    c = np.asarray(pr.c, float)
    if pr.kind == 'cap':
        mid = (np.asarray(pr.p['a'], float) + np.asarray(pr.p['b'], float)) / 2
        return c + pr.R @ mid
    return c


# ------------------------------------------------------------------ rigs (model units, feet at y 0, +z = front)
def _rig(hip, legx, sh, neck, arm_x, arm_y, head_y, rules=(), walk=None, cape=('cape', 'capein')):
    return dict(hip=hip, legx=legx, sh=sh, neck=neck, arm_x=arm_x, arm_y=arm_y, head_y=head_y, rules=list(rules),
                walk=dict(dict(A=24, B=20, bob=1.0, roll=1.5, lift=1.4, lean=4), **(walk or {})), cape=cape)


RIGS = {
    'chuddy': _rig(11.0, 3.4, (6.6, 19.0, 0.4), (0, 21.5, 0.5), 7.0, (10.0, 20.0), 22.6,
                   rules=[('body', lambda c, m: m in ('strap', 'shaft', 'tip', 'fletch') and abs(c[0]) < 5),
                          ('body', lambda c, m: m == 'hood' and c[1] < 23)]),

    'grunt': _rig(9.5, 3.5, (7.0, 17.0, 1.0), (0, 19.0, 2.0), 7.5, (4.0, 18.5), 19.0,
                  rules=[('armR', lambda c, m: m in ('wood', 'spike')), ('body', lambda c, m: m in ('rope', 'cloth'))],
                  walk=dict(A=22, B=16, bob=1.2, roll=3.0, lean=8)),
    'heavy': _rig(10.0, 6.4, (10.6, 20.0, 2.0), (0, 20.5, 6.0), 9.5, (0.0, 21.0), 99.0,
                  rules=[('head', lambda c, m: m in ('hide', 'horn', 'eye', 'mouth') and c[1] > 20.5 and c[2] > 5.5),
                         ('body', lambda c, m: m in ('spike', 'rock', 'iron') and c[1] > 15 and abs(c[0]) < 9)],
                  walk=dict(A=16, B=22, bob=1.4, roll=2.5, lean=3)),
    'breaker': _rig(14.0, 6.2, (12.6, 28.0, 0.0), (0, 31.0, 3.0), 13.2, (11.0, 29.0), 32.5,
                    rules=[('armR', lambda c, m: m in ('handle', 'rock', 'band') and c[0] > 5 and c[1] > 22),
                           ('body', lambda c, m: m in ('helm', 'spike', 'chain', 'wrap', 'bone', 'handle', 'rivet', 'void')
                            and not (m == 'helm' and c[1] > 36)),
                           ('armL', lambda c, m: m == 'band' and c[0] < -13 and c[1] < 14)],
                    walk=dict(A=15, B=10, bob=2.0, roll=3.5, lift=2.0, lean=3)),
}


RIGS['chuddy']['flash'] = [((-10.0, 17.2, 11.0), 1.6, 'eye'), ((-10.0, 17.4, 13.6), 0.9, 'eyehi')]
RIGS['chuddy']['rules'].insert(0, ('armL', lambda c, m: m in ('eye', 'eyehi') and c[0] < -8))


def group_of(pr, rig):
    if getattr(pr, 'tag', None):          # 0.42: parts tagged when the model was built (ember_anim feet)
        return pr.tag
    c = centre(pr); m = pr.mat
    for g, f in rig['rules']:
        if f(c, m):
            return g
    if m in rig['cape']:
        return 'cape'
    x, y, z = c
    if abs(x) > rig['arm_x'] and rig['arm_y'][0] <= y <= rig['arm_y'][1]:
        return 'armR' if x > 0 else 'armL'
    if y > rig['head_y']:
        return 'head'
    if y < rig['hip'] and abs(x) > 1.2:
        return 'legR' if x > 0 else 'legL'
    return 'body'


def _move(pr, Rg, pivot, t=(0, 0, 0)):
    pivot = np.asarray(pivot, float)
    pr.c = Rg @ (np.asarray(pr.c, float) - pivot) + pivot + np.asarray(t, float)
    pr.R = Rg @ pr.R


def pose(model, name, P):
    rig = RIGS[name]
    m = copy.deepcopy(model)
    if P.get('flash', 0) > 0.3 and 'flash' in rig:      # muzzle flash / impact spark, rides with its group
        for (c, r, mat) in rig['flash']:
            m.add('sph', mat, c=c, r=r * min(1.0, P['flash']))
    hide = P.get('hide', ())
    keep = []
    sh = V(rig['sh'], float)
    # body transform (applied to everything above the hips): bob, lean about the feet, twist, roll
    Rb = rot_y(deg(P.get('twist', 0))) @ rot_x(deg(P.get('lean', 0))) @ rot_z(deg(P.get('roll', 0)))
    tb = V([0, P.get('dy', 0), 0], float)
    for pr in m.prims:
        c = centre(pr)
        if any(h(c, pr.mat) for h in hide):
            continue
        g = group_of(pr, rig)
        if g in ('legL', 'legR'):
            s = -1 if g == 'legL' else 1
            k = 'L' if s < 0 else 'R'
            _move(pr, rot_x(-deg(P.get('leg' + k, 0))), (s * rig['legx'], rig['hip'], 0), (0, P.get('lift' + k, 0), 0))
            keep.append(pr); continue
        if g in ('armL', 'armR'):
            s = -1 if g == 'armL' else 1
            k = 'L' if s < 0 else 'R'
            piv = V([s * sh[0], sh[1], sh[2]])
            _move(pr, rot_z(-deg(P.get('arm' + k + 'z', 0) * s)) @ rot_x(-deg(P.get('arm' + k, 0))), piv)
        elif g == 'head':
            _move(pr, rot_x(deg(P.get('nod', 0))) @ rot_y(deg(P.get('look', 0))), rig['neck'], (0, P.get('hdy', 0), 0))
        elif g == 'cape':
            _move(pr, rot_x(-deg(P.get('cape', 0))), rig.get('cape_piv', (0, rig['sh'][1] + 1.0, -2.0)))
        _move(pr, Rb, (0, 0, 0), tb)
        keep.append(pr)
    m.prims = keep
    return m


# ------------------------------------------------------------------ walk: continuous phase, secondary lag
def walk_pose(name, phase):
    w = RIGS[name]['walk']
    ph = 2 * np.pi * phase
    s = np.sin(ph)
    lag = 2 * np.pi * (phase - 0.09)
    P = dict(legL=-w['A'] * s, legR=w['A'] * s, armL=w['B'] * s, armR=-w['B'] * s,
             dy=w['bob'] * (np.abs(np.cos(ph)) - 0.6),                     # high when the legs pass, low at full stride
             roll=w['roll'] * np.sin(ph), lean=w['lean'],
             nod=1.5 * np.cos(2 * lag), hdy=-0.4 * w['bob'] * (np.abs(np.cos(lag)) - 0.6),
             cape=-6 - 5 * np.abs(np.cos(lag)))
    # lift the foot of the leg that is moving forward (its swing velocity > 0)
    P['liftL'] = w['lift'] * max(0.0, -np.cos(ph)) ** 1.2
    P['liftR'] = w['lift'] * max(0.0, np.cos(ph)) ** 1.2
    if name in WALK_EXTRA:                 # 0.42: hops, glides, flaps (ember_anim)
        for k, v in WALK_EXTRA[name](phase % 1.0).items():
            P[k] = P.get(k, 0.0) + v
    return P


WALK_EXTRA = {}


# ------------------------------------------------------------------ attacks: eased keyframes
def _ease(t):
    return t * t * (3 - 2 * t)


def keyed(keys, t):
    """keys: list of (time 0..1, pose dict, ease) -> pose at t. Missing keys count as 0. ease 'in' / 'out' / 'io'."""
    for (t0, p0, _), (t1, p1, e) in zip(keys, keys[1:]):
        if t0 <= t <= t1:
            u = (t - t0) / max(t1 - t0, 1e-6)
            u = {'in': u ** 2.2, 'out': 1 - (1 - u) ** 2.2, 'io': _ease(u), 'lin': u}[e]
            out = {}
            for k in set(p0) | set(p1):
                if k == 'hide':
                    continue
                out[k] = p0.get(k, 0.0) * (1 - u) + p1.get(k, 0.0) * u
            out['hide'] = p1.get('hide', ()) if u > 0.5 else p0.get('hide', ())
            return out
    return dict(keys[-1][1])


_LOADED = lambda c, m: m in ('shaft', 'tip', 'fletch') and c[0] < -7      # the bolt on Chuddy's arm-ballista
_ST = (lambda c, m: False,)

ATTACKS = {
    # Chuddy: raise the arm-ballista, settle, snap (recoil + bolt gone), reload, lower
    'chuddy': [(0.00, dict(), 'io'),
               (0.25, dict(armL=62, armLz=30, twist=-32, lean=-2, nod=-3, look=10, legL=8, legR=-8, cape=-4), 'out'),
               (0.40, dict(armL=64, armLz=32, twist=-34, lean=-3, nod=-4, look=12, legL=8, legR=-8, cape=-5), 'io'),
               (0.45, dict(armL=80, armLz=36, twist=-26, lean=-9, nod=-6, look=10, legL=8, legR=-8, cape=-16, dy=0.5, flash=1.0, hide=(_LOADED,)), 'out'),
               (0.55, dict(armL=70, armLz=34, twist=-30, lean=-6, nod=-5, look=10, legL=8, legR=-8, cape=-10, flash=0.5, hide=(_LOADED,)), 'io'),
               (0.68, dict(armL=64, armLz=32, twist=-32, lean=-3, nod=-3, look=10, legL=8, legR=-8, cape=-6, hide=(_LOADED,)), 'io'),
               (0.85, dict(armL=24, armLz=10, armR=24, twist=-10, legL=3, legR=-3, cape=-4), 'io'),
               (1.00, dict(), 'io')],
    # Grunt: lift the nail club high behind the head, hold, slam down in front, bounce, recover
    'grunt': [(0.00, dict(lean=6), 'io'),
              (0.30, dict(armR=165, armRz=6, armL=-20, lean=-10, twist=12, dy=0.8, nod=-8, legL=10, legR=-6), 'out'),
              (0.40, dict(armR=172, armRz=6, armL=-24, lean=-12, twist=14, dy=1.0, nod=-10, legL=10, legR=-6), 'io'),
              (0.50, dict(armR=40, armRz=0, armL=20, lean=18, twist=-10, dy=-1.4, nod=10, legL=12, legR=-8), 'in'),
              (0.60, dict(armR=30, armL=16, lean=20, twist=-8, dy=-1.8, nod=12, legL=12, legR=-8), 'out'),
              (0.80, dict(armR=14, armL=6, lean=10, dy=-0.6, nod=4, legL=5, legR=-3), 'io'),
              (1.00, dict(lean=6), 'io')],
    # Heavy: rear up on the back legs with both fists high, then a double-fist ground slam
    'heavy': [(0.00, dict(), 'io'),
              (0.35, dict(lean=-22, armL=95, armR=95, armLz=10, armRz=10, dy=2.0, nod=-12, legL=-8, legR=-8), 'out'),
              (0.45, dict(lean=-25, armL=105, armR=105, armLz=12, armRz=12, dy=2.4, nod=-14, legL=-9, legR=-9), 'io'),
              (0.54, dict(lean=12, armL=-8, armR=-8, dy=-1.6, nod=10, legL=4, legR=4), 'in'),
              (0.66, dict(lean=14, armL=-12, armR=-12, dy=-2.0, nod=12, legL=4, legR=4), 'out'),
              (0.84, dict(lean=4, armL=-3, armR=-3, dy=-0.4, nod=3), 'io'),
              (1.00, dict(), 'io')],
    # Breaker: hoist the maul back off the shoulder, hold, swing it over and down in front, heavy follow-through
    'breaker': [(0.00, dict(), 'io'),
                (0.32, dict(armR=34, armRz=10, armL=50, armLz=6, lean=-12, twist=22, dy=1.2, nod=-8, legL=8, legR=-6), 'out'),
                (0.44, dict(armR=40, armRz=12, armL=55, armLz=6, lean=-14, twist=26, dy=1.4, nod=-10, legL=8, legR=-6), 'io'),
                (0.54, dict(armR=-125, armRz=-4, armL=70, lean=18, twist=-14, dy=-2.4, nod=12, legL=12, legR=-8, flash=1.0), 'in'),
                (0.66, dict(armR=-132, armRz=-4, armL=66, lean=20, twist=-16, dy=-3.0, nod=14, legL=12, legR=-8, flash=0.6), 'out'),
                (0.86, dict(armR=-50, armL=24, lean=6, twist=-4, dy=-0.8, nod=4, legL=4, legR=-2), 'io'),
                (1.00, dict(), 'io')],
}


def attack_pose(name, t):
    return keyed(ATTACKS[name], t)


# ------------------------------------------------------------------ round 6 (jan 2A: animate every unit)
_back = lambda *mats: (lambda c, m: m in mats and c[2] < -4.5)
RIGS.update({
    'kestrel': _rig(11.0, 3.2, (6.8, 19.2, 0.2), (0, 21.5, 0.5), 7.0, (10.0, 20.0), 22.6,
                    rules=[('body', _back('copper', 'cap_', 'iron', 'orb', 'scarf'))]),
    'lamplighter': _rig(4.0, 2.6, (5.6, 20.0, 0.0), (0, 22.5, 0.5), 6.2, (11.0, 20.0), 23.0,
                        rules=[('armR', lambda c, m: m in ('staff', 'iron', 'glass', 'bronze', 'flame') and c[0] > 7)],
                        walk=dict(A=14, B=12, bob=0.7, roll=1.5, lift=1.0, lean=2)),
    'warden': _rig(10.0, 4.0, (8.0, 18.0, 0.0), (0, 22.0, 0.5), 9.0, (8.0, 19.0), 23.0,
                   rules=[('body', _back('mortar', 'shell', 'brass', 'fuse', 'leather'))],
                   walk=dict(A=18, B=12, bob=1.0, roll=2.5, lean=3)),
    'vesper': _rig(0.0, 3.0, (5.2, 19.6, 0.0), (0, 22.5, 0.5), 5.8, (11.0, 24.0), 23.5,
                   rules=[('armL', lambda c, m: m in ('prism', 'brass', 'flame') and c[0] < -7 and c[1] > 27),
                          ('body', lambda c, m: m == 'prism')],
                   walk=dict(A=0, B=8, bob=1.4, roll=2.0, lift=0, lean=2)),
    'bracken': _rig(8.6, 3.0, (6.4, 15.0, 0.6), (0, 18.0, 1.0), 7.0, (8.0, 15.5), 18.5,
                    rules=[('body', _back('copper', 'glass'))],
                    walk=dict(A=26, B=22, bob=1.2, roll=3.0, lean=3)),
    'rook': _rig(11.5, 2.7, (6.4, 19.2, 0.0), (0, 22.0, 0.5), 7.0, (12.0, 21.5), 23.0,
                 rules=[('cape', lambda c, m: m in ('kite', 'kite2') or (m == 'wood' and c[2] < -4) or (m == 'coatdk' and c[1] < 12)
                         or (m == 'scarf' and c[2] < -3)),
                        ('body', lambda c, m: m in ('wood', 'rope'))],
                 walk=dict(A=10, B=14, bob=2.0, roll=2.0, lift=0.6, lean=6)),
    'latch': _rig(11.0, 3.4, (6.8, 18.6, 0.6), (0, 21.5, 1.0), 7.2, (10.0, 19.0), 21.5,
                  rules=[('body', _back('cage', 'wood', 'leather'))],
                  walk=dict(A=20, B=16, bob=1.1, roll=2.5, lean=7)),
    'mender': _rig(0.0, 3.0, (4.8, 17.0, 0.0), (0, 19.0, 0.5), 5.4, (10.0, 17.5), 19.5,
                   rules=[('armR', lambda c, m: m in ('staff', 'orb') and c[0] > 5)],
                   walk=dict(A=0, B=8, bob=1.6, roll=2.0, lift=0, lean=3)),
    'hunter': _rig(4.0, 4.6, (6.0, 12.0, 0.0), (0, 17.0, 0.0), 99.0, (0.0, 0.0), 17.0,
                   rules=[('body', lambda c, m: m == 'claw' and c[2] > 7), ('cape', lambda c, m: m in ('skindk', 'leaf'))],
                   walk=dict(A=30, B=0, bob=2.0, roll=3.0, lift=2.0, lean=4)),
    'sapper': _rig(4.0, 3.2, (6.2, 13.0, 1.0), (0, 15.0, 1.5), 6.6, (0.0, 13.5), 15.5,
                   rules=[('body', _back('keg', 'hoop', 'fuse', 'spark')), ('armR', lambda c, m: m in ('wooddk', 'iron') and c[0] > 6)],
                   walk=dict(A=28, B=20, bob=1.0, roll=3.5, lean=6)),
    'harrier': _rig(-99.0, 0.0, (3.0, 17.0, 1.0), (0, 18.0, 6.0), 99.0, (0.0, 0.0), 99.0,
                    walk=dict(A=0, B=0, bob=2.0, roll=4.0, lift=0, lean=0)),
    'darter': _rig(-99.0, 0.0, (1.6, 16.0, 0.0), (0, 18.0, 4.0), 99.0, (0.0, 0.0), 99.0,
                   walk=dict(A=0, B=0, bob=1.4, roll=3.0, lift=0, lean=0)),
})
RIGS['hunter']['cape_piv'] = (0, 6.0, -6.0)
RIGS['kestrel']['flash'] = [((10.6, 9.6, 7.0), 2.4, 'orb'), ((10.8, 9.0, 9.4), 1.2, 'eyehi')]
RIGS['kestrel']['rules'].insert(0, ('armR', lambda c, m: m in ('orb', 'eyehi') and c[0] > 9 and c[1] < 12))
RIGS['lamplighter']['flash'] = [((12.6, 35.4, 3.2), 3.4, 'flame')]
RIGS['warden']['flash'] = [((4.8, 37.4, -11.0), 3.2, 'fuse'), ((5.0, 40.0, -12.0), 2.0, 'fuse')]
RIGS['vesper']['flash'] = [((-8.6, 32.0, 4.0), 4.6, 'prism')]
RIGS['bracken']['flash'] = [((8.8, 9.0, 5.0), 2.4, 'glass')]
RIGS['bracken']['rules'].insert(0, ('armR', lambda c, m: m == 'glass' and c[0] > 7))
RIGS['mender']['flash'] = [((7.0, 30.4, 3.0), 4.0, 'orb')]
RIGS['sapper']['flash'] = [((3.4, 20.0, -7.6), 2.0, 'spark')]

# flyers flap through the model's own flap parameter (wings are built for it); walk = one flap per cycle
FLAP = {'harrier': lambda ph: 0.5 + 0.45 * np.sin(2 * np.pi * ph), 'darter': lambda ph: 0.5 + 0.5 * np.sin(4 * np.pi * ph)}

ATTACKS.update({
    # Kestrel: raise the coil gauntlet, charge (orb swells), discharge with a flash, shake it off
    'kestrel': [(0.00, dict(), 'io'),
                (0.30, dict(armR=70, armRz=20, twist=26, lean=-2, look=-10, legL=-6, legR=6, flash=0.4), 'out'),
                (0.42, dict(armR=74, armRz=22, twist=28, lean=-3, look=-12, legL=-6, legR=6, flash=0.7), 'io'),
                (0.48, dict(armR=86, armRz=24, twist=22, lean=-8, look=-10, legL=-6, legR=6, flash=1.0, dy=0.4), 'out'),
                (0.62, dict(armR=78, armRz=22, twist=26, lean=-5, look=-10, legL=-6, legR=6, flash=0.6), 'io'),
                (0.85, dict(armR=24, armRz=6, twist=8, legL=-2, legR=2), 'io'),
                (1.00, dict(), 'io')],
    # Lamplighter: lean back, swing the lantern pole forward so its bell rings, the lamp flares
    'lamplighter': [(0.00, dict(), 'io'),
                    (0.32, dict(armR=-22, lean=-6, twist=14, nod=-6, legL=4, legR=-4), 'out'),
                    (0.42, dict(armR=-26, lean=-7, twist=16, nod=-7, legL=4, legR=-4), 'io'),
                    (0.52, dict(armR=34, lean=8, twist=-8, nod=6, legL=6, legR=-6, flash=1.0), 'in'),
                    (0.62, dict(armR=26, lean=6, twist=-6, nod=4, legL=6, legR=-6, flash=0.8), 'out'),
                    (0.72, dict(armR=34, lean=7, twist=-7, nod=5, legL=6, legR=-6, flash=0.5), 'io'),
                    (1.00, dict(), 'io')],
    # Warden: squat, brace behind the shield, the back mortar booms (flash + recoil)
    'warden': [(0.00, dict(), 'io'),
               (0.34, dict(dy=-1.6, lean=10, armL=40, armLz=10, armR=20, nod=6, legL=10, legR=-10), 'out'),
               (0.44, dict(dy=-1.8, lean=12, armL=44, armLz=10, armR=22, nod=7, legL=10, legR=-10), 'io'),
               (0.50, dict(dy=-0.6, lean=-8, armL=36, armLz=10, armR=10, nod=-6, legL=10, legR=-10, flash=1.0), 'out'),
               (0.64, dict(dy=-1.0, lean=2, armL=38, armLz=10, armR=14, legL=10, legR=-10, flash=0.5), 'io'),
               (0.86, dict(armL=12, legL=3, legR=-3), 'io'),
               (1.00, dict(), 'io')],
    # Vesper: lift the prism hand high, the prism blazes, the robe sways back
    'vesper': [(0.00, dict(), 'io'),
               (0.34, dict(armL=30, armLz=12, lean=-6, dy=1.0, nod=-8, roll=-3, flash=0.4), 'out'),
               (0.48, dict(armL=36, armLz=14, lean=-8, dy=1.6, nod=-10, roll=-4, flash=1.0), 'io'),
               (0.64, dict(armL=34, armLz=14, lean=-7, dy=1.4, nod=-9, roll=-4, flash=0.9), 'io'),
               (0.86, dict(armL=8, lean=-2, dy=0.4, flash=0.3), 'io'),
               (1.00, dict(), 'io')],
    # Bracken: wind the arm back, lob a glowing spore bottle overhand
    'bracken': [(0.00, dict(), 'io'),
                (0.34, dict(armR=-60, armL=30, twist=24, lean=-8, legL=10, legR=-8, nod=-6, flash=1.0), 'out'),
                (0.44, dict(armR=-66, armL=34, twist=26, lean=-9, legL=10, legR=-8, nod=-7, flash=1.0), 'io'),
                (0.54, dict(armR=150, armL=-10, twist=-18, lean=12, dy=0.6, legL=12, legR=-10, nod=6), 'in'),
                (0.66, dict(armR=120, armL=-6, twist=-14, lean=10, legL=12, legR=-10, nod=5), 'out'),
                (0.86, dict(armR=30, twist=-4, lean=3, legL=4, legR=-3), 'io'),
                (1.00, dict(), 'io')],
    # Rook: kite pulls up (hover rises), then a hard yank on the line, wings snap
    'rook': [(0.00, dict(), 'io'),
             (0.30, dict(dy=2.0, armR=60, lean=-6, cape=-18, legL=-10, legR=-6, nod=-6), 'out'),
             (0.42, dict(dy=2.4, armR=64, lean=-7, cape=-22, legL=-12, legR=-8, nod=-7), 'io'),
             (0.52, dict(dy=0.4, armR=-30, armL=20, lean=12, cape=6, legL=8, legR=10, nod=8), 'in'),
             (0.64, dict(dy=0.8, armR=-24, armL=16, lean=10, cape=2, legL=6, legR=8, nod=6), 'out'),
             (1.00, dict(), 'io')],
    # Latch: heave the trap up with both arms, slam it down, the cage on the back bounces
    'latch': [(0.00, dict(lean=7), 'io'),
              (0.34, dict(armL=150, armR=150, armLz=-6, armRz=-6, lean=-8, dy=0.8, nod=-8, legL=6, legR=-6), 'out'),
              (0.44, dict(armL=158, armR=158, armLz=-6, armRz=-6, lean=-10, dy=1.0, nod=-9, legL=6, legR=-6), 'io'),
              (0.54, dict(armL=40, armR=40, lean=22, dy=-1.6, nod=10, legL=10, legR=-8), 'in'),
              (0.64, dict(armL=30, armR=30, lean=24, dy=-1.9, nod=12, legL=10, legR=-8), 'out'),
              (0.86, dict(armL=10, armR=10, lean=12, dy=-0.4, legL=3, legR=-3), 'io'),
              (1.00, dict(lean=7), 'io')],
    # Mender: rise, staff up, a healing pulse from the orb
    'mender': [(0.00, dict(), 'io'),
               (0.34, dict(dy=1.4, armR=40, armRz=14, lean=-6, nod=-6, flash=0.3), 'out'),
               (0.50, dict(dy=2.0, armR=48, armRz=16, lean=-8, nod=-8, flash=1.0), 'io'),
               (0.66, dict(dy=1.8, armR=44, armRz=16, lean=-7, nod=-7, flash=0.8), 'io'),
               (1.00, dict(), 'io')],
    # Hunter: crouch, pounce (airborne, stretched forward), land with a squash
    'hunter': [(0.00, dict(), 'io'),
               (0.30, dict(dy=-1.6, lean=14, legL=-16, legR=-16, nod=8, cape=-8), 'out'),
               (0.40, dict(dy=-1.8, lean=16, legL=-18, legR=-18, nod=9, cape=-10), 'io'),
               (0.52, dict(dy=7.0, lean=28, legL=-30, legR=-30, liftL=4, liftR=4, nod=-10, cape=34), 'out'),
               (0.66, dict(dy=1.0, lean=22, legL=20, legR=20, liftL=1, liftR=1, nod=6, cape=24), 'in'),
               (0.74, dict(dy=-1.4, lean=12, legL=10, legR=10, nod=10, cape=8), 'out'),
               (1.00, dict(), 'io')],
    # Sapper: shovel up, stab it into the ground, fuse spark flares
    'sapper': [(0.00, dict(lean=6), 'io'),
               (0.34, dict(armR=150, armL=60, lean=-8, dy=0.6, nod=-6, flash=0.6), 'out'),
               (0.44, dict(armR=158, armL=64, lean=-9, dy=0.8, nod=-7, flash=0.8), 'io'),
               (0.54, dict(armR=-10, armL=20, lean=20, dy=-1.2, nod=10, flash=1.0), 'in'),
               (0.68, dict(armR=-4, armL=16, lean=18, dy=-1.2, nod=9, flash=0.6), 'out'),
               (1.00, dict(lean=6), 'io')],
    # Harrier: climb, fold the wings, dive and pull out
    'harrier': [(0.00, dict(), 'io'),
                (0.30, dict(dy=3.0, lean=-14, _flap=0.95), 'out'),
                (0.42, dict(dy=3.4, lean=-16, _flap=1.0), 'io'),
                (0.56, dict(dy=-6.0, lean=34, _flap=0.15), 'in'),
                (0.70, dict(dy=-4.0, lean=10, _flap=0.9), 'out'),
                (1.00, dict(_flap=0.5), 'io')],
    # Darter: hover back, then a straight sting lunge with the tail glowing
    'darter': [(0.00, dict(), 'io'),
               (0.34, dict(dy=1.6, lean=-20, twist=0), 'out'),
               (0.46, dict(dy=1.8, lean=-24), 'io'),
               (0.56, dict(dy=-2.6, lean=36), 'in'),
               (0.70, dict(dy=-2.0, lean=30), 'out'),
               (1.00, dict(), 'io')],
})


def model_kw(name, kind, t):
    """extra kwargs for the model function (flyers' wing flap)"""
    if name not in FLAP:
        return {}
    if kind == 'walk':
        return dict(flap=float(FLAP[name](t)))
    P = attack_pose(name, t)
    f = P.get('_flap', 0.0)
    return dict(flap=float(f if f else FLAP[name](t * 3)))


# ------------------------------------------------------------------ towers: attack cycles (t 0..1), built on the model
TOP = 7.6                                   # MH.plinth_hb deck height
TNA = 16


def _pulse(t, t0, t1):
    """0 -> 1 -> 0 bump between t0 and t1 (smooth)"""
    if t <= t0 or t >= t1:
        return 0.0
    u = (t - t0) / (t1 - t0)
    return float(np.sin(np.pi * u) ** 2)


def _env(t, t0, t1):
    """0 before t0, eased 0..1 between, 1 after"""
    return float(_ease(np.clip((t - t0) / max(t1 - t0, 1e-6), 0, 1)))


def _sel(m, f):
    return [pr for pr in m.prims if f(centre(pr), pr.mat)]


FX_MATS = {'smoke': dict(base='#5a5664')}


def tower_frame(name, fn, t):
    """returns the posed tower model for attack time t (0..1). Motion: anticipation, a fast release, settle."""
    m = fn()
    top = TOP
    if name == 'ballista':
        aim = deg(-35); Ra = rot_y(aim)
        back = Ra @ V([0, 0, -1.0])
        draw = _env(t, 0.0, 0.42) * (1 - _env(t, 0.46, 0.50))          # winch the string back, release
        recoil = _pulse(t, 0.46, 0.75) * 1.8
        head = _sel(m, lambda c, mm: c[1] > top + 6 and np.hypot(c[0], c[2]) < 15 and not (mm in ('shaft', 'tip', 'fletch') and c[0] > 5)
                    and mm not in ('cloth',) and not (mm == 'wooddk' and abs(c[0] + 6) < 1))
        for pr in head:
            _move(pr, np.eye(3), (0, 0, 0), back * 1.6 * recoil)
        loaded = _sel(m, lambda c, mm: mm in ('shaft', 'tip', 'fletch') and c[1] > top + 8)
        for pr in loaded:
            _move(pr, np.eye(3), (0, 0, 0), back * 2.6 * draw)
        if 0.46 <= t < 0.60:                                           # the bolt leaves the rail
            fly = (t - 0.46) / 0.14
            for pr in loaded:
                _move(pr, np.eye(3), (0, 0, 0), -back * (2.6 * draw + 4 + 22 * fly))
        elif 0.60 <= t < 0.85:
            ids = {id(p) for p in loaded}; m.prims = [p for p in m.prims if id(p) not in ids]
        for pr in _sel(m, lambda c, mm: mm == 'string'):
            _move(pr, np.eye(3), (0, 0, 0), back * 1.8 * draw)
        f = _pulse(t, 0.44, 0.62)
        if f > 0.2:
            tip = V([0, top + 9.0, 0]) + Ra @ V([0, 4.6, 15.0])
            m.add('sph', 'flame', c=tuple(tip), r=2.4 * f)
    elif name == 'bell':
        sw = 26 * np.exp(-3.2 * max(t - 0.38, 0)) * np.sin(2 * np.pi * 2.2 * max(t - 0.38, 0))
        sw += -14 * _pulse(t, 0.0, 0.40) * (t < 0.38)                  # pulled back first
        piv = (0, top + 19.0, 0)
        for pr in _sel(m, lambda c, mm: mm == 'bell' or (mm == 'iron' and c[1] < top + 10 and abs(c[0]) < 2)):
            _move(pr, rot_z(deg(sw)), piv)
        for pr in _sel(m, lambda c, mm: mm == 'rope'):
            _move(pr, rot_z(deg(sw * 0.4)), piv)
        r = _env(t, 0.40, 0.95)
        if 0.40 < t < 0.95:                                            # the toll: a widening glowing ring on the deck
            m.add('tor', 'flame', c=(0, top + 0.6, 0), r=0.5 * (1 - r) + 0.15).p['R'] = 7 + 16 * r
    elif name == 'mortar':
        squat = _pulse(t, 0.25, 0.48) * 0.6 + _pulse(t, 0.48, 0.70) * 1.6
        barrel = _sel(m, lambda c, mm: mm in ('iron', 'shell', 'brass', 'iron2') and c[1] > top + 2.5 and abs(c[0]) < 7)
        for pr in barrel:
            _move(pr, np.eye(3), (0, 0, 0), (0, -squat, 0))
        MR = rot_y(deg(30)) @ rot_x(deg(32))
        mouth = V([0, top + 8.0, 0]) + MR @ V([0, 9.6, 0])
        f = _pulse(t, 0.46, 0.64)
        if f > 0.2:
            m.add('sph', 'flame', c=tuple(mouth), r=3.0 * f)
        for i in range(3):                                              # smoke puffs rise after the shot
            u = _env(t, 0.50 + i * 0.06, 0.98)
            if 0 < u < 1:
                m.add('sph', 'smoke', c=tuple(mouth + V([np.sin(i * 2.1) * 2 * u, 5 * u + i, np.cos(i * 2.1) * 2 * u])), r=1.6 + 1.6 * u * (1 - 0.5 * u))
    elif name == 'coil':
        ch = _env(t, 0.0, 0.45)
        spin = 360 * t * 1.5
        rings = _sel(m, lambda c, mm: mm == 'copper' and c[1] > top + 14)
        for i, pr in enumerate(rings):
            _move(pr, rot_y(deg(spin * (1 if i % 2 else -1))), (0, 0, 0), (0, 0.8 * np.sin(2 * np.pi * (t * 2 + i / 3)), 0))
        for pr in _sel(m, lambda c, mm: mm == 'orb' and c[1] > top + 19 and np.hypot(c[0], c[2]) > 1.5):
            _move(pr, rot_y(deg(70 * np.floor(t * 8))), (0, 0, 0))
        f = ch * (1 - _env(t, 0.5, 0.56)) * 0.6 + _pulse(t, 0.46, 0.66) * 1.2
        if f > 0.15:
            m.add('sph', 'orb', c=(0, top + 20.0, 0), r=3.6 + 2.6 * f)
    elif name == 'cds':
        drop = _env(t, 0.20, 0.62)
        cage = _sel(m, lambda c, mm: mm == 'cage' and abs(c[0]) < 1.5 and c[2] > -1)
        path = lambda u: V([0, 0, 0]) + V([0, -9.0 * u, 0]) if u < 0.6 else V([0, -5.4 - 10 * (u - 0.6), 9.0 * (u - 0.6) / 0.4])
        if t < 0.70:
            for pr in cage:
                _move(pr, np.eye(3), (0, 0, 0), path(drop) * 0.6 + V([0, 0.6 * _pulse(t, 0.05, 0.2), 0]))
        else:                                                          # the next cage drops in from above
            for pr in cage:
                _move(pr, np.eye(3), (0, 0, 0), (0, 6 * (1 - _env(t, 0.70, 0.95)), 0))
        for pr in _sel(m, lambda c, mm: mm in ('wood', 'iron') and c[0] > 6.5):
            _move(pr, rot_x(deg(-180 * drop)), (7.2, top + 7.0, 0))
        f = _pulse(t, 0.55, 0.75)
        if f > 0.2:
            m.add('sph', 'smoke', c=(0, top + 0.4, 10.0), r=2.6 * f)
    elif name == 'prism':
        f = _env(t, 0.1, 0.45)
        for s in (-1, 1):
            for pr in _sel(m, lambda c, mm: mm == 'mirror' and np.sign(c[0]) == s):
                _move(pr, rot_x(deg(-20 * f)) @ rot_y(deg(-12 * s * f)), (6.0 * s, top + 8.6, 2.0))
        for pr in _sel(m, lambda c, mm: mm == 'prism'):
            _move(pr, np.eye(3), (0, 0, 0), (0, 1.2 * np.sin(2 * np.pi * t) + 0.8 * f, 0))
        b = _pulse(t, 0.42, 0.86)
        if b > 0.15:
            m.add('sph', 'prism', c=(0, top + 19.0 + 0.8 * f, 0), r=2.0 + 2.4 * b)
            m.add('cap', 'prism', a=(0, top + 19.0, 0), b=(-14.0, top + 21.0, 16.0), ra=0.9 * b, rb=0.5 * b)
    elif name == 'spore':
        sq = _pulse(t, 0.15, 0.45) - 0.6 * _pulse(t, 0.45, 0.60)
        for pr in _sel(m, lambda c, mm: mm in ('copper', 'iron', 'glass') and c[1] > top + 4):
            _move(pr, np.eye(3), (0, 0, 0), (0, -1.0 * sq, 0))
        jar = V([8.2, top + 10.0, 1.2])
        f = _pulse(t, 0.44, 0.62)
        if f > 0.2:
            m.add('sph', 'glass', c=tuple(jar + V([0, 1, 0])), r=2.6 * f + 1.0)
        for i in range(4):
            u = _env(t, 0.46 + i * 0.05, 0.98)
            if 0 < u < 1:
                m.add('sph', 'glass', c=tuple(jar + V([np.sin(i * 1.7) * 6 * u, 3 + 8 * u, np.cos(i * 1.7) * 5 * u])), r=(1.4 - 0.2 * i) * (1 - 0.6 * u) + 0.3)
    elif name == 'winch':
        reel = _env(t, 0.25, 0.50) * (1 - _env(t, 0.62, 1.0))
        kite = _sel(m, lambda c, mm: (mm in ('kite', 'cloth') or (mm == 'wood' and c[1] > top + 20)))
        for pr in kite:
            _move(pr, rot_z(deg(25 * reel)), (-4.0, top + 34.0, -6.0), (2.0 * reel, -9.0 * reel, 3.0 * reel))
        for pr in _sel(m, lambda c, mm: mm == 'line'):
            _move(pr, rot_z(deg(-10 * reel)), (0, top + 13.4, 0))
        for pr in _sel(m, lambda c, mm: mm == 'iron' and c[0] > 6):
            _move(pr, rot_x(deg(-360 * reel)), (7.8, top + 10.0, 0))
    return m



# ------------------------------------------------------------------ round 7 (0.41, Last Stand build): the redesigned foes
# (models_r3b). Spider / beast legs are grouped by side with rules (their knees sit above the hip line).
_side = lambda mats, s: (lambda c, m: m in mats and c[0] * s > 0.5)
RIGS.update({
    'broodsack': _rig(13.0, 3.0, (0, 0, 0), (0, 14.0, 7.0), 99.0, (0, 0), 99.0,
                      rules=[('legL', _side(('leg', 'joint'), -1)), ('legR', _side(('leg', 'joint'), 1))],
                      walk=dict(A=12, B=0, bob=0.8, roll=2.0, lift=0.8, lean=0)),
    'mite': _rig(3.4, 1.4, (0, 0, 0), (0, 3.6, 2.4), 99.0, (0, 0), 99.0,
                 rules=[('legL', _side(('leg',), -1)), ('legR', _side(('leg',), 1))],
                 walk=dict(A=18, B=0, bob=0.5, roll=3.0, lift=0.6, lean=0)),
    'threadkeeper': _rig(10.0, 2.6, (0, 0, 0), (0, 10.4, 6.0), 99.0, (0, 0), 99.0,
                         rules=[('legL', _side(('leg', 'joint'), -1)), ('legR', _side(('leg', 'joint'), 1))],
                         walk=dict(A=12, B=0, bob=0.7, roll=2.0, lift=0.8, lean=0)),
    'kilnback': _rig(6.6, 4.4, (0, 0, 0), (0, 9.0, 7.0), 99.0, (0, 0), 99.0,
                     rules=[('legL', lambda c, m: m in ('hide', 'claw') and c[1] < 6.9 and abs(c[0]) > 3 and (c[0] < 0) == (c[2] > 0)),
                            ('legR', lambda c, m: m in ('hide', 'claw') and c[1] < 6.9 and abs(c[0]) > 3 and (c[0] < 0) != (c[2] > 0)),
                            ('head', lambda c, m: m in ('hide', 'nose', 'eye', 'horn', 'tusk') and c[2] > 7.5)],
                     walk=dict(A=22, B=0, bob=0.8, roll=1.5, lift=1.0, lean=0)),
    'bulwark': _rig(9.5, 4.6, (7.0, 18.0, 1.0), (0, 20.0, 1.5), 99.0, (0, 0), 19.6,
                    rules=[('body', lambda c, m: m in ('shell', 'rim', 'rivet', 'chain') or (m == 'hide' and c[2] > 7)),
                           ('legL', lambda c, m: m in ('hide', 'iron') and c[1] < 9.6 and c[0] < -2),
                           ('legR', lambda c, m: m in ('hide', 'iron') and c[1] < 9.6 and c[0] > 2)],
                    walk=dict(A=16, B=0, bob=1.2, roll=3.0, lean=6)),
    'standardbearer': _rig(10.0, 2.8, (5.2, 18.4, 0.0), (0, 21.5, 0.5), 4.6, (6.0, 46.0), 21.5,
                           rules=[('armR', lambda c, m: m in ('wood', 'bronze', 'cloth', 'hem', 'stripe', 'active', 'eye') and c[0] > 5.5),
                                  ('armL', lambda c, m: c[0] < -4.6 and 6 < c[1] < 19.5)],
                           walk=dict(A=20, B=10, bob=1.0, roll=2.0, lean=4)),
    'glimmer': _rig(-99.0, 0.0, (0, 0, 0), (0, 18.0, 0.0), 99.0, (0, 0), 99.0,
                    walk=dict(A=0, B=0, bob=1.6, roll=3.0, lift=0, lean=0)),
    'tollwing': _rig(-99.0, 0.0, (0, 0, 0), (0, 18.0, 2.0), 99.0, (0, 0), 99.0,
                     walk=dict(A=0, B=0, bob=1.8, roll=3.0, lift=0, lean=0)),
})
RIGS['broodsack']['flash'] = [((0.0, 10.6, 12.8), 1.4, 'eye')]
RIGS['mite']['flash'] = [((0.0, 2.0, 4.8), 0.8, 'eye')]
RIGS['threadkeeper']['flash'] = [((0.0, 15.6, -3.6), 3.6, 'thread')]
RIGS['kilnback']['flash'] = [((0.0, 11.0, -9.6), 2.6, 'hot'), ((2.4, 22.0, -4.0), 1.6, 'hot')]
RIGS['glimmer']['flash'] = [((0.0, 19.6, 0.0), 4.2, 'core')]
RIGS['standardbearer']['flash'] = [((6.8, 21.2, 2.4), 1.8, 'active')]
FLAP['tollwing'] = lambda ph: 0.5 + 0.45 * np.sin(2 * np.pi * ph)

ATTACKS.update({
    # Broodsack: rear the front up, then drive the fangs down
    'broodsack': [(0.00, dict(), 'io'),
                  (0.34, dict(lean=-14, dy=1.6, legL=-6, legR=-6), 'out'),
                  (0.44, dict(lean=-16, dy=1.8, legL=-6, legR=-6, flash=0.4), 'io'),
                  (0.54, dict(lean=16, dy=-1.2, legL=8, legR=8, flash=1.0), 'in'),
                  (0.68, dict(lean=12, dy=-1.0, legL=6, legR=6, flash=0.5), 'out'),
                  (1.00, dict(), 'io')],
    'mite': [(0.00, dict(), 'io'),
             (0.30, dict(lean=-12, dy=-0.4, legL=-10, legR=-10), 'out'),
             (0.48, dict(lean=18, dy=2.4, legL=14, legR=14, flash=1.0), 'out'),
             (0.66, dict(lean=10, dy=0.2, legL=4, legR=4, flash=0.4), 'in'),
             (1.00, dict(), 'io')],
    'threadkeeper': [(0.00, dict(), 'io'),
                     (0.34, dict(lean=-12, dy=1.4, legL=-8, legR=-8, flash=0.5), 'out'),
                     (0.46, dict(lean=-14, dy=1.6, legL=-8, legR=-8, flash=1.0), 'io'),
                     (0.56, dict(lean=14, dy=-1.0, legL=8, legR=8, flash=0.8), 'in'),
                     (0.70, dict(lean=10, dy=-0.8, legL=6, legR=6, flash=0.4), 'out'),
                     (1.00, dict(), 'io')],
    # Kilnback: lower the head, the kiln flares, ram forward
    'kilnback': [(0.00, dict(), 'io'),
                 (0.34, dict(lean=-8, dy=0.6, nod=10, legL=-10, legR=-10, flash=0.5), 'out'),
                 (0.44, dict(lean=-10, dy=0.8, nod=14, legL=-12, legR=-12, flash=0.8), 'io'),
                 (0.54, dict(lean=12, dy=-0.6, nod=-6, legL=14, legR=14, flash=1.0), 'in'),
                 (0.68, dict(lean=10, dy=-0.4, nod=-4, legL=10, legR=10, flash=0.6), 'out'),
                 (1.00, dict(), 'io')],
    # Bulwark: pull the shield back, then a hard shield bash
    'bulwark': [(0.00, dict(lean=6), 'io'),
                (0.34, dict(lean=-12, twist=16, dy=0.6, nod=-6, legL=8, legR=-8), 'out'),
                (0.44, dict(lean=-14, twist=18, dy=0.8, nod=-7, legL=8, legR=-8), 'io'),
                (0.54, dict(lean=22, twist=-8, dy=-1.4, nod=8, legL=12, legR=-10), 'in'),
                (0.68, dict(lean=20, twist=-6, dy=-1.2, nod=7, legL=12, legR=-10), 'out'),
                (1.00, dict(lean=6), 'io')],
    # Standardbearer: raise the banner high, chop it down like a pike
    'standardbearer': [(0.00, dict(), 'io'),
                       (0.34, dict(armR=30, armRz=8, lean=-8, twist=14, nod=-6, legL=8, legR=-6, flash=0.4), 'out'),
                       (0.44, dict(armR=36, armRz=8, lean=-9, twist=16, nod=-7, legL=8, legR=-6, flash=0.6), 'io'),
                       (0.54, dict(armR=-62, armRz=0, armL=20, lean=16, twist=-10, dy=-1.0, nod=8, legL=12, legR=-8, flash=1.0), 'in'),
                       (0.68, dict(armR=-56, armL=16, lean=14, twist=-8, dy=-0.8, nod=7, legL=12, legR=-8, flash=0.5), 'out'),
                       (1.00, dict(), 'io')],
    # Glimmer: swell, the core flashes, a sting drop
    'glimmer': [(0.00, dict(), 'io'),
                (0.36, dict(dy=2.4, lean=-10, flash=0.6), 'out'),
                (0.50, dict(dy=2.8, lean=-12, flash=1.0), 'io'),
                (0.62, dict(dy=-3.0, lean=20, flash=0.8), 'in'),
                (1.00, dict(), 'io')],
    # Tollwing: climb, wings folded, swoop for the coins
    'tollwing': [(0.00, dict(), 'io'),
                 (0.30, dict(dy=3.0, lean=-14, _flap=0.95), 'out'),
                 (0.42, dict(dy=3.4, lean=-16, _flap=1.0), 'io'),
                 (0.56, dict(dy=-6.0, lean=30, _flap=0.15), 'in'),
                 (0.70, dict(dy=-4.0, lean=10, _flap=0.9), 'out'),
                 (1.00, dict(_flap=0.5), 'io')],
})
