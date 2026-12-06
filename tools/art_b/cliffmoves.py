"""0.27 cliff moves: climb up a ledge, hop down, ledge dash (vault). Poses for the four runners, several looks per move
so jan can pick (preview page), then the picked ones go into the game atlases.
Usage: python3 cliffmoves.py OUTDIR  -> OUTDIR/<runner>.png (one row of frames per runner) + OUTDIR/moves.json"""
import sys, os, json, copy
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from sdf import render, deg, rot_x, rot_z
from shade import shade
import models as A, models2 as M
import anim

SC = 1.45
S = 160                 # canvas; feet at (S/2, S*ANCH)
ANCH = 0.7
RUNNERS = {'player': ('chuddy', A.chuddy, A.CHUDDY_MATS), 'kestrel': ('kestrel', M.kestrel, M.KESTREL_MATS),
           'lamplighter': ('lamplighter', M.lamplighter, M.LAMP_MATS), 'warden': ('warden', M.warden, M.WARDEN_MATS)}
# 0.33: the game strips come from build_game.WALKERS (jan's picked models8 looks); this table only feeds the 0.27 preview page
# arm that carries something long: raise it less (lamplighter's pole)
ARM_DAMP = {'lamplighter': {'armL': 0.55}}


def part(pr, cfg):
    g = anim.part_of(pr, cfg)
    if g in ('legL', 'legR') and abs(anim.centre(pr)[0]) < 0.6:
        return 'body'          # coat skirt in the middle stays with the body
    return g


def pose2(model, rig, legL=0.0, legR=0.0, liftL=0.0, liftR=0.0, armL=0.0, armR=0.0, sprL=0.0, sprR=0.0,
          pitch=0.0, roll=0.0, crouch=0.0):
    """Free pose. legs / arms: forward swing in degrees (arms 180 = straight up), spr = sideways spread,
    lift = raise a foot (model units), pitch = whole-body forward tip about the hips (+ = into the facing),
    crouch = lower the body over the legs (model units)."""
    cfg = anim.RIG[rig]
    m = copy.deepcopy(model)
    damp = ARM_DAMP.get(rig, {})
    hip = cfg['hip']
    for pr in m.prims:
        g = part(pr, cfg)
        if g in ('legL', 'legR'):
            sg = -1 if g == 'legL' else 1
            a = legL if g == 'legL' else legR
            lift = liftL if g == 'legL' else liftR
            anim.move(pr, rot_x(-deg(a)), (sg * cfg['legx'], hip, 0), (0, lift, 0))
        elif g in ('armL', 'armR'):
            sg = -1 if g == 'armL' else 1
            a = (armL if g == 'armL' else armR) * damp.get(g, 1.0)
            sp = (sprL if g == 'armL' else sprR) * damp.get(g, 1.0)
            Rg = rot_z(deg(sp * sg)) @ rot_x(-deg(a))
            anim.move(pr, Rg, (sg * cfg['arm_x'], cfg['sh'], 0), (0, -crouch, 0))
        else:
            anim.move(pr, np.eye(3), (0, 0, 0), (0, -crouch, 0))
    if pitch or roll:
        Rb = rot_z(deg(roll)) @ rot_x(deg(pitch))
        for pr in m.prims:
            anim.move(pr, Rb, (0, hip * 0.9, 0), (0, 0, 0))
    return m


def tuck(p=0.0, **kw):
    d = dict(legL=85, legR=85, liftL=4, liftR=4, armL=80, armR=80, sprL=10, sprR=10, crouch=2.0, pitch=p)
    d.update(kw)
    return d


# ---------------------------------------------------------------- frame sets: name -> (facing, [pose dicts or ('walk', ph, amt, lean)])
FRAMES = {
    # walking (approach / leave) + the existing dash look
    'walk_n': ('n', [('walk', i / 4, 1.0, 0.0) for i in range(4)]),
    'walk_s': ('s', [('walk', i / 4, 1.0, 0.0) for i in range(4)]),
    'dash_n': ('n', [('walk', 0.25, 1.5, 14.0), ('walk', 0.75, 1.5, 14.0)]),
    'stand_s': ('s', [dict()]),
    'stand_n': ('n', [dict()]),
    # ---- climb up (back to the camera). Arms go up sideways so they show beside the hat / hood.
    'c1': ('n', [dict(armL=0, sprL=128, armR=20, sprR=60, liftR=3.5, legR=30, roll=-9, pitch=8),
                 dict(armL=20, sprL=110, armR=20, sprR=110, liftL=1.5, liftR=1.5, pitch=8, crouch=1.0),
                 dict(armR=0, sprR=128, armL=20, sprL=60, liftL=3.5, legL=30, roll=9, pitch=8),
                 dict(armL=20, sprL=110, armR=20, sprR=110, liftL=1.5, liftR=1.5, pitch=8, crouch=1.0)]),
    'c2': ('n', [dict(armL=-20, sprL=30, armR=-20, sprR=30, legL=25, legR=25, crouch=3.5, pitch=16),     # crouch
                 dict(armL=15, sprL=125, armR=15, sprR=125, legL=-12, legR=-8),                         # leap and grab
                 dict(armL=0, sprL=118, armR=0, sprR=118, legL=10, legR=-6, liftL=1, crouch=-1.0),   # hang
                 dict(armL=20, sprL=105, armR=20, sprR=105, legL=40, legR=0, liftL=2, pitch=12),      # pull
                 dict(armL=40, sprL=55, armR=40, sprR=55, legL=70, liftL=4.0, legR=-14, pitch=28, roll=8, crouch=1.5),  # knee over
                 dict(armL=10, sprL=35, armR=10, sprR=35, legL=30, legR=-10, pitch=10)]),               # rise
    'c3': ('n', [dict(armL=60, sprL=110, armR=50, sprR=45, legL=50, liftL=2.5, legR=-20, pitch=55, crouch=2.0, roll=-7),
                 dict(armL=55, sprL=75, armR=55, sprR=75, legL=15, legR=15, pitch=55, crouch=2.5),
                 dict(armL=50, sprL=45, armR=60, sprR=110, legL=-20, legR=50, liftR=2.5, pitch=55, crouch=2.0, roll=7),
                 dict(armL=55, sprL=75, armR=55, sprR=75, legL=15, legR=15, pitch=55, crouch=2.5)]),
    # ---- hop down (facing the camera)
    'h1': ('s', [dict(legR=35, liftR=1.5, sprL=45, sprR=45, pitch=8),
                 dict(armL=0, sprL=128, armR=0, sprR=128, legL=18, liftL=1.5, legR=-10),
                 dict(armL=20, sprL=75, armR=20, sprR=75, legL=20, legR=20, crouch=3.5, pitch=12)]),   # land
    'h2': ('s', [dict(armL=-30, armR=-30, sprL=20, sprR=20, legL=20, legR=20, crouch=3.0, pitch=16),
                 tuck(10),
                 dict(armL=10, sprL=135, armR=10, sprR=135, legL=5, legR=5),
                 dict(armL=20, sprL=70, armR=20, sprR=70, legL=25, legR=25, crouch=4.0, pitch=16)]),
    'h3': ('s', [dict(legL=50, liftL=1.2, legR=8, armL=20, armR=20, sprL=80, sprR=95, pitch=-16, roll=-4),
                 dict(legL=44, liftL=1.6, legR=12, armL=20, armR=20, sprL=95, sprR=80, pitch=-14, roll=4),
                 dict(legL=20, legR=-10, armL=10, armR=10, sprL=55, sprR=55, pitch=6, crouch=2.0)]),   # skid stop
    'h4': ('s', [dict(armL=-30, armR=-30, sprL=20, sprR=20, legL=20, legR=20, crouch=3.0, pitch=16),
                 tuck(90), tuck(180), tuck(270),
                 dict(armL=10, sprL=130, armR=10, sprR=130, legL=10, legR=10, pitch=8),
                 dict(armL=20, sprL=70, armR=20, sprR=70, legL=25, legR=25, crouch=4.0, pitch=16)]),
    # ---- ledge dash / vault (back to the camera)
    'v1': ('n', [dict(legL=65, liftL=3, legR=-35, armL=50, sprL=35, armR=-40, sprR=35, pitch=28, roll=-4),
                 dict(legR=65, liftR=3, legL=-35, armR=50, sprR=35, armL=-40, sprL=35, pitch=28, roll=4),
                 ('walk', 0.25, 1.6, 20.0)]),
    'v2': ('n', [dict(armL=60, sprL=50, armR=60, sprR=50, legL=-25, legR=-20, pitch=50),
                 dict(armL=40, sprL=60, armR=40, sprR=60, legL=85, liftL=4, legR=80, liftR=4, pitch=30, crouch=1.5),
                 dict(armL=-20, sprL=30, armR=-20, sprR=30, legL=40, legR=-15, pitch=16)]),
    'v3': ('n', [tuck(40, armL=20, sprL=120, armR=20, sprR=120), tuck(130), tuck(220), tuck(310),
                 dict(armL=10, sprL=80, armR=10, sprR=80, legL=25, legR=-10, pitch=14)]),
    'v4': ('n', [dict(armL=0, sprL=125, armR=0, sprR=125, legL=-30, legR=-22, pitch=58),
                 dict(armL=0, sprL=118, armR=0, sprR=128, legL=-26, legR=-30, pitch=64, roll=4),
                 dict(armL=-25, sprL=40, armR=-25, sprR=40, legL=45, legR=-10, pitch=20, crouch=2.0)]),
}
YAW = {'n': 180, 's': 0}


def _job(args):
    rname, fset, i = args
    rig, fn, mats = RUNNERS[rname]
    facing, poses = FRAMES[fset]
    p = poses[i]
    if isinstance(p, tuple):
        m = anim.pose(fn(), rig, p[1], p[2], p[3])
    else:
        m = pose2(fn(), rig, **p)
    b = render(m, S, S, yaw=deg(YAW[facing]), anchor=(0.5, ANCH), scale=SC)
    return rname, fset, i, np.array(shade(b, mats, 'painted'))


def build(OUT):
    os.makedirs(OUT, exist_ok=True)
    jobs = [(r, f, i) for r in RUNNERS for f, (_, ps) in FRAMES.items() for i in range(len(ps))]
    idx = {}
    order = []
    for f, (_, ps) in FRAMES.items():
        idx[f] = [len(order) + i for i in range(len(ps))]
        order += [(f, i) for i in range(len(ps))]
    cells = {r: [None] * len(order) for r in RUNNERS}
    with ProcessPoolExecutor(4) as ex:
        for r, f, i, img in ex.map(_job, jobs):
            cells[r][order.index((f, i))] = img
    # one atlas per runner, cols = 16
    cols = 16
    rows = (len(order) + cols - 1) // cols
    for r in RUNNERS:
        at = np.zeros((rows * S, cols * S, 4), np.uint8)
        for k, img in enumerate(cells[r]):
            at[(k // cols) * S:(k // cols + 1) * S, (k % cols) * S:(k % cols + 1) * S] = img
        Image.fromarray(at).save(f'{OUT}/{r}.png', optimize=True)
    json.dump(dict(S=S, foot=[S / 2, S * ANCH], cols=cols, sets=idx), open(f'{OUT}/moves.json', 'w'))


if __name__ == '__main__':
    build(sys.argv[1])
