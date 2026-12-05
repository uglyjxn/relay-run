"""Auto-rig for the SDF units: sort each primitive into a part (legL/legR/armL/armR/body/spider legs)
by where it sits, then pose parts with rigid transforms (pivot + rotation + offset).
Rigid moves keep the SDF exact and paints stay attached (local coords don't change)."""
import copy
import numpy as np
from sdf import rot_x, rot_y, rot_z, deg

# per unit: hip (legs below), legx (leg pivot x), arm_x (|x| beyond = arm), arm_y (y range), sh (shoulder y),
# keep (materials that never leave the body), A leg swing deg, B arm swing deg, bob px, spider (root list)
RIG = {
    'chuddy': dict(hip=10.5, legx=3.6, arm_x=6.0, arm_y=(8, 21), sh=19, keep=('bag', 'strap'), A=26, B=24, bob=1.0),
    'kestrel': dict(hip=12.0, legx=3.0, arm_x=4.8, arm_y=(9, 21), sh=19, A=28, B=26, bob=1.0),
    'lamplighter': dict(hip=9.0, legx=3.4, arm_x=6.0, arm_y=(0, 22), sh=20, A=22, B=10, bob=0.8),
    'warden': dict(hip=10.0, legx=4.6, arm_x=8.5, arm_y=(4, 24), sh=21, A=20, B=12, bob=0.8),
    'grunt': dict(hip=8.5, legx=4.4, arm_x=9.0, arm_y=(5, 20), sh=17.5, A=22, B=14, bob=1.0),
    'heavy': dict(hip=10.5, legx=7.5, arm_x=12.0, arm_y=(0, 25), sh=23, A=16, B=10, bob=1.2),
    'mender': dict(hip=None, arm_x=4.0, arm_y=(8, 30), sh=15, A=0, B=10, bob=0.8, sway=4),
    'sapper': dict(hip=5.0, legx=4.0, arm_x=5.5, arm_y=(3, 15), sh=14, A=26, B=20, bob=0.8),
    'hunter': dict(hip=8.0, legx=5.2, arm_x=7.5, arm_y=(0, 20), sh=14, A=28, B=26, bob=1.2),
    'breaker': dict(hip=16.0, legx=8.0, arm_x=16.0, arm_y=(0, 41), sh=38, A=16, B=8, bob=1.6),
    'broodsack': dict(spider=dict(root_y=9.0, root_x=7.0), A=18, bob=0.8),
    'mite': dict(spider=dict(root_y=3.5, root_x=2.5), A=22, bob=0.4),
    # 0.25 Bulwark: the shield and the arms holding it stay put; only the legs walk
    'bulwark': dict(hip=8.5, legx=4.6, arm_x=99.0, arm_y=(0, 0), sh=17.5, keep=('shell', 'shelldk', 'rim'), A=18, B=0, bob=1.0),
}


def centre(pr):
    c = np.asarray(pr.c, float)
    if pr.kind == 'cap':
        mid = (np.asarray(pr.p['a'], float) + np.asarray(pr.p['b'], float)) / 2
        return c + pr.R @ mid
    return c


def part_of(pr, cfg):
    x, y, z = centre(pr)
    if pr.mat in cfg.get('keep', ()):
        return 'body'
    if 'spider' in cfg:
        sp = cfg['spider']
        if pr.mat == 'leg':
            # tripod gait: left-front, right-middle, left-back move together
            idx = int(np.round(z / 3.0))
            return 'spA' if (int(x > 0) + idx) % 2 == 0 else 'spB'
        return 'body'
    ax = cfg.get('arm_x')
    if ax is not None and abs(x) > ax and cfg['arm_y'][0] <= y <= cfg['arm_y'][1]:
        return 'armR' if x > 0 else 'armL'
    if cfg.get('hip') is not None and y < cfg['hip']:
        return 'legR' if x > 0 else 'legL'
    return 'body'


def move(pr, Rg, pivot, t):
    pivot = np.asarray(pivot, float)
    pr.c = Rg @ (np.asarray(pr.c, float) - pivot) + pivot + np.asarray(t, float)
    pr.R = Rg @ pr.R


def pose(model, name, phase=0.0, amount=1.0, lean=0.0):
    """walk pose. phase 0..1 (4 frames: 0, .25, .5, .75). amount scales swings (dash = 1.6).
    lean: forward lean in degrees (whole body about the feet)."""
    cfg = RIG[name]
    m = copy.deepcopy(model)
    ph = phase * 2 * np.pi
    s = np.sin(ph); c = np.cos(ph)
    A = deg(cfg.get('A', 20) * amount); B = deg(cfg.get('B', 15) * amount)
    bob = cfg.get('bob', 1.0) * amount
    body_y = bob * (abs(c) - 0.5) * 2 * 0.5      # up on passing (s=0), down at full stride
    groups = {}
    for pr in m.prims:
        groups.setdefault(part_of(pr, cfg), []).append(pr)
    for g, prims in groups.items():
        for pr in prims:
            if g in ('legL', 'legR'):
                sg = -1 if g == 'legL' else 1
                ang = A * s * sg
                lift = max(0.0, -np.sin(ph) * sg) * 1.4 * amount   # foot moving forward lifts
                move(pr, rot_x(-ang), (sg * cfg['legx'], cfg['hip'], 0), (0, lift, 0))
            elif g in ('armL', 'armR'):
                sg = -1 if g == 'armL' else 1
                ang = -B * s * sg
                move(pr, rot_x(-ang), (sg * cfg['arm_x'], cfg['sh'], 0), (0, body_y, 0))
            elif g in ('spA', 'spB'):
                sp = cfg['spider']; sg = 1 if g == 'spA' else -1
                ang = A * s * sg
                x0 = np.sign(centre(pr)[0]) * sp['root_x']
                lift = max(0.0, s * sg) * 1.0 * amount
                move(pr, rot_y(ang), (x0, sp['root_y'], 0), (0, lift, 0))
            else:
                sway = deg(cfg.get('sway', 0) * amount) * s
                move(pr, rot_z(sway), (0, 0, 0), (0, body_y, 0))
    if lean:
        for pr in m.prims:
            move(pr, rot_x(deg(lean)), (0, 0, 0), (0, 0, 0))
    return m


def debug_groups(model, name):
    cfg = RIG[name]
    return [(i, pr.kind, pr.mat, np.round(centre(pr), 1).tolist(), part_of(pr, cfg)) for i, pr in enumerate(model.prims)]
