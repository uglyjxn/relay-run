"""Export the style-B art for the game as atlases + meta.json (art/hd2/ in the repo).
Units: rows = facing directions, cols = walk frames (runners: + 2 dash frames).
Towers: cols = aim steps (ballista, mortar) / swing steps (bell) / dispense frames (cds); rows = reload frames (ballista).
Usage: python3 build_game.py OUTDIR [names]"""
import sys, os, json, time
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from sdf import render, deg, ELEV, Model, rot_z, rot_x
from shade import shade
import models as A, models2 as M, models3 as T, models4 as B4
from models2 import glow
import anim
import cliffmoves as CM
import models5 as F5
import models6 as T6
import models7 as R7
import models8 as M8
import coins as CN

SC = 1.45          # unit model scale (texels per model unit); game texel = 0.375 world
TSC = 1.7          # towers (a bit bigger than the units' scale so they read at their zone size)
CSC = 1.9          # core
DIRS = {'s': 0, 'se': 45, 'e': 90, 'ne': 135, 'n': 180}
FDIRS = {'s': 0, 'se': 45, 'n': 180}
# 0.38 smooth 360 movement: runners get 16 facings (9 rendered, the west half mirrored)
RDIRS = {'s': 0, 'sse': 22.5, 'se': 45, 'ese': 67.5, 'e': 90, 'ene': 112.5, 'ne': 135, 'nne': 157.5, 'n': 180}
AIM = 32
SWING = [-0.36, -0.24, -0.12, 0.0, 0.12, 0.24, 0.36]

WALKERS = {  # game key: (rig name, model fn, mats, canvas)
    # 0.33 (jan's picks 2026-12-06, models8): Chuddy A bolt beanie, Kestrel B coil pack, Lamplighter B bell staff, Warden A mortar helm
    'player': ('chuddy', M8.chuddy_a, M8.CHUDDY8, 96), 'kestrel': ('kestrel', M8.kestrel_b, M8.KESTREL8, 104),
    'lamplighter': ('lamplighter', M8.lamp_b, M8.LAMP8, 120), 'warden': ('warden', M8.warden_a, M8.WARDEN8, 104),
    'grunt': ('grunt', A.grunt, A.GRUNT_MATS, 104), 'heavy': ('heavy', M.heavy, M.HEAVY_MATS, 120),
    'mender': ('mender', M.mender, M.MENDER_MATS, 88), 'hunter': ('hunter', M.hunter, M.HUNTER_MATS, 104),
    'sapper': ('sapper', M.sapper, M.SAPPER_MATS, 88), 'broodsack': ('broodsack', M.broodsack, M.BROOD_MATS, 112),
    'mite': ('mite', M.mite, M.BROOD_MATS, 40), 'breaker': ('breaker', M.breaker, M.BREAKER_MATS, 200),
    'bulwark': ('bulwark', B4.bulwark_b, B4.BULWARK_B_MATS, 112),   # 0.25, jan's pick B Shell Dome
}
RUNNERS = ('player', 'kestrel', 'lamplighter', 'warden', 'vesper', 'bracken', 'rook', 'latch')
# 0.32 runner workshop (models7): rendered bigger so they match the first four runners' height
R7_SCALE = {'vesper': 1.12 * 1.2, 'bracken': 1.12 * 1.2, 'rook': 1.12 * 1.2, 'latch': 1.12 * 1.2}
for _k, (_fn, _mats, _rig) in R7.RUNNERS.items():
    WALKERS[_k] = (_k, _fn, _mats, 128)
FLYERS = {'harrier': (A.harrier, A.HARRIER_MATS, 112, 'flap'), 'darter': (M.darter, M.DARTER_MATS, 88, 'flap'),
          'glimmer': (M.glimmer, M.GLIM_MATS, 96, 't')}
# 0.28 ChatGPT foes (models5): base walk / flap, *_tell = 2 action poses, kilnback_open / tollwing_loaded = alternate loops
# 0.28 towers from the ChatGPT concepts (models6): 4 activation frames per look (0 idle, 1 wind-up, 2 fire, 3 recover)
T6_TOWERS = {'prism': (T6.prism_relay, T6.PRISM_MATS, -12, 6.4 + 1.2 + 23.7),
             'spore': (T6.spore_still, T6.STILL_MATS, 17, 5.6 + 1.2 + 12.0),
             'winch': (T6.kite_winch, T6.WINCH_MATS, -14, 5.8 + 1.2 + 24.0)}
F5_SCALE = {'kilnback': 1.15 * 1.2, 'standardbearer': 1.2, 'threadkeeper': 1.3, 'tollwing': 1.3}
LOOKS = {'': None, '_0_1': (0, 1), '_0_2': (0, 2), '_1_1': (1, 1), '_1_2': (1, 2), '_2_1': (2, 1), '_2_2': (2, 2)}   # 0.36: third path

KEG_MATS = {'keg': dict(base='#9a6a3e'), 'hoop': dict(base='#4a4f62', spec=True), 'fuse': dict(base='#d8c49a'),
            'spark': dict(ramp=glow('#a03010', '#ff9a2a', '#ffe080'), emit=True)}
def keg():
    m = Model()
    m.add('cyl', 'keg', c=(0, 6.0, 0), h=6.0, r=4.6, rr=1.2)
    for y in (2.6, 9.4):
        m.add('cyl', 'hoop', c=(0, y, 0), h=0.6, r=4.8, rr=0.3)
    m.add('cap', 'fuse', a=(1.0, 12.0, 0), b=(2.5, 15.5, 1.0), ra=0.5)
    m.add('sph', 'spark', c=(2.6, 16.0, 1.0), r=1.4)
    return m


def project(pt, W, H, anchor, scale, yaw=0.0):
    """texel position of a model-space point in a render (same camera as sdf.render)"""
    f = np.array([0, -np.sin(ELEV), -np.cos(ELEV)]); up = np.array([0, np.cos(ELEV), -np.sin(ELEV)])
    c, s = np.cos(yaw), np.sin(yaw)
    Ry = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    X = Ry @ np.asarray(pt, float)
    return anchor[0] * W + X[0] * scale, anchor[1] * H - (X @ up) * scale


def _job(args):
    kind, payload = args
    fn, kw, mats, S, yaw, sc, anchor = payload
    b = render(fn(**kw) if not isinstance(fn, Model) else fn, S, S, yaw=deg(yaw), anchor=anchor, scale=sc)
    return np.array(shade(b, mats, 'painted'))


def _posed(rig, fn, ph, amount=1.0, lean=0.0):
    if rig in R7.POSES:
        return R7.POSES[rig](fn(), ph, amount, lean)
    return anim.pose(fn(), rig, ph, amount, lean)


# 0.27 cliff moves (jan's picks: climb B "jump and mantle", hop down C "scree slide", ledge dash B "vault"):
# one strip per runner, <runner>_cliff@0-5 mantle (back view), @6-8 slide (front view, 8 = skid stop), @9-11 vault (back view)
CLIFF = [('c2', i) for i in range(6)] + [('h3', i) for i in range(3)] + [('v2', i) for i in range(3)]
CLIFF_PARTS = {'mantle': [0, 6], 'slide': [6, 3], 'vault': [9, 3]}


def _cliffpose(rig, fn, fset, i):
    p = CM.FRAMES[fset][1][i]
    return anim.pose(fn(), rig, p[1], p[2], p[3]) if isinstance(p, tuple) else CM.pose2(fn(), rig, **p)


def _freepose(rig, fn, p):
    return CM.pose2(fn(), rig, **p)


def sheet(cells, rows, cols, sym_x=True, pad=1):
    """cells[r][c] = RGBA array (all same canvas). Crop to the union bbox (symmetric about the canvas centre in x
    so a mirrored sprite keeps its feet in place). Returns image, cell w/h, crop offset (x0, y0)."""
    S_h, S_w = cells[0][0].shape[:2]
    alpha = np.zeros((S_h, S_w), bool)
    for r in cells:
        for c in r:
            alpha |= c[..., 3] > 0
    ys, xs = np.nonzero(alpha)
    y0, y1 = max(0, ys.min() - pad), min(S_h, ys.max() + 1 + pad)
    cx = S_w / 2
    half = int(np.ceil(max(cx - xs.min(), xs.max() + 1 - cx))) + pad
    x0, x1 = int(cx - half), int(cx + half)
    w, h = x1 - x0, y1 - y0
    out = np.zeros((h * rows, w * cols, 4), np.uint8)
    for ri, r in enumerate(cells):
        for ci, c in enumerate(r):
            src = np.zeros((h, w, 4), np.uint8)
            sx0, sx1 = max(0, x0), min(S_w, x1)
            src[:, sx0 - x0:sx1 - x0] = c[y0:y1, sx0:sx1]
            out[ri * h:(ri + 1) * h, ci * w:(ci + 1) * w] = src
    return Image.fromarray(out), w, h, (x0, y0)


def build(OUT, only=None, workers=4):
    os.makedirs(OUT, exist_ok=True)
    meta_path = f'{OUT}/meta.json'
    meta = json.load(open(meta_path)) if os.path.exists(meta_path) else {}
    jobs = []   # (atlas, row, col, job)
    plan = {}
    def want(k):
        return only is None or k in only
    for key, (rig, fn, mats, S) in WALKERS.items():
        if not want(key):
            continue
        cols = 6 if key in RUNNERS else 4
        udirs = RDIRS if key in RUNNERS else DIRS
        plan[key] = dict(kind='unit', dirs=list(udirs), cols=cols, frames=4, dash=2 if key in RUNNERS else 0, S=S, anchor=(0.5, 0.88))
        for r, (dn, yaw) in enumerate(udirs.items()):
            for c in range(cols):
                if c < 4:
                    kw = dict(rig=rig, fn=fn, ph=c / 4.0)
                else:
                    kw = dict(rig=rig, fn=fn, ph=0.25 + 0.5 * (c - 4), amount=1.5, lean=14.0)
                jobs.append((key, r, c, (_posed, kw, mats, S, yaw, SC * R7_SCALE.get(key, 1.0), (0.5, 0.88))))
    for key in R7.IDLE:   # 0.32: standing-still view (Rook lands)
        if not want(key + '_idle'):
            continue
        rig, fn, mats, S = WALKERS[key]
        plan[key + '_idle'] = dict(kind='unit', dirs=list(RDIRS), cols=1, frames=1, dash=0, S=S, anchor=(0.5, 0.88))
        for r, (dn, yaw) in enumerate(RDIRS.items()):
            jobs.append((key + '_idle', r, 0, (anim.pose, dict(model=fn(), name=rig, phase=0.0, amount=0.0), mats, S, yaw, SC * R7_SCALE[key], (0.5, 0.88))))
    for key in RUNNERS:
        ck = key + '_cliff'
        if not want(ck):
            continue
        rig, fn, mats, _ = WALKERS[key]
        plan[ck] = dict(kind='frames', cols=len(CLIFF), rows=1, S=CM.S, anchor=(0.5, CM.ANCH), sc=SC, parts=CLIFF_PARTS)
        for c, (fset, i) in enumerate(CLIFF):
            yaw = CM.YAW[CM.FRAMES[fset][0]]
            jobs.append((ck, 0, c, (_cliffpose, dict(rig=rig, fn=fn, fset=fset, i=i), mats, CM.S, yaw, SC * R7_SCALE.get(key, 1.0), (0.5, CM.ANCH))))
    for key, (fn, mats, S, par) in FLYERS.items():
        if not want(key):
            continue
        plan[key] = dict(kind='unit', dirs=list(FDIRS), cols=4, frames=4, dash=0, S=S, anchor=(0.5, 0.88))
        vals = [1.0, 0.3, -1.0, 0.3] if par == 'flap' else [0.0, 0.25, 0.5, 0.75]
        for r, (dn, yaw) in enumerate(FDIRS.items()):
            for c, v in enumerate(vals):
                jobs.append((key, r, c, (fn, {par: v}, mats, S, yaw, SC, (0.5, 0.88))))
    for key, (fn, mats, air) in F5.ENEMIES.items():
        dirs = FDIRS if air else DIRS
        sets = [(key, [(c / 4, 0) for c in range(4)]), (key + '_tell', [(0.0, 1), (0.25, 2)])]
        if key in ('kilnback', 'tollwing'):
            sets.append((key + ('_open' if key == 'kilnback' else '_loaded'), [(c / 4, 2) for c in range(4)]))
        for ak, states in sets:
            if not want(ak):
                continue
            plan[ak] = dict(kind='unit', dirs=list(dirs), cols=len(states), frames=len(states), dash=0, S=136, anchor=(0.5, 0.82))
            for r, (dn, yaw) in enumerate(dirs.items()):
                for c, (ph, st) in enumerate(states):
                    jobs.append((ak, r, c, (fn, dict(phase=ph, state=st), mats, 136, yaw, SC * F5_SCALE[key], (0.5, 0.82))))
    for tk, (fn, mats, yaw, _top) in T6_TOWERS.items():
        for suf, lk in LOOKS.items():
            if not want(tk + suf):
                continue
            plan[tk + suf] = dict(kind='frames', cols=4, rows=1, S=128, anchor=(0.5, 0.88), sc=TSC, yaw=yaw)
            for c in range(4):
                jobs.append((tk + suf, 0, c, (fn, dict(phase=c, look=lk), mats, 128, yaw, TSC, (0.5, 0.88))))
    if want('keg'):
        plan['keg'] = dict(kind='still', cols=1, S=40, anchor=(0.5, 0.88))
        jobs.append(('keg', 0, 0, (keg, {}, KEG_MATS, 40, 20, SC, (0.5, 0.88))))
    if want('core'):
        plan['core'] = dict(kind='still', cols=1, S=128, anchor=(0.5, 0.9), sc=CSC)
        jobs.append(('core', 0, 0, (T.core, {}, T.CORE_MATS, 128, 0, CSC, (0.5, 0.9))))
    e = np.sin(ELEV)
    for suf, lk in LOOKS.items():
        # ballista: 32 aim steps x 3 reload frames; mortar: 32 aim steps
        for tw, fn, mats, S in (('ballista', T.ballista, T.BALLISTA_MATS, 104), ('mortar', T.mortar, T.MORTAR_MATS, 104)):
            key = tw + suf
            if not want(key) and not want(tw):
                continue
            rows = 3 if tw == 'ballista' else 1
            plan[key] = dict(kind='aim', cols=AIM, rows=rows, S=S, anchor=(0.5, 0.86))
            for c in range(AIM):
                th = c / AIM * 2 * np.pi
                a = float(np.arctan2(np.cos(th) * e, np.sin(th)))
                for r in range(rows):
                    kw = dict(aim=a, look=lk)
                    if tw == 'ballista':
                        kw['load'] = r
                    jobs.append((key, r, c, (fn, kw, mats, S, 0, TSC, (0.5, 0.86))))
        if want('bell' + suf) or want('bell'):
            plan['bell' + suf] = dict(kind='swing', cols=len(SWING), rows=1, S=112, anchor=(0.5, 0.88), swing=SWING)
            for c, sw in enumerate(SWING):
                jobs.append(('bell' + suf, 0, c, (T.bell, dict(look=lk, swing=-sw), T.BELL_MATS, 112, 0, TSC, (0.5, 0.88))))
        if want('coil' + suf) or want('coil'):
            plan['coil' + suf] = dict(kind='still', cols=1, rows=1, S=120, anchor=(0.5, 0.9))
            jobs.append(('coil' + suf, 0, 0, (T.coil, dict(look=lk), T.COIL_MATS, 120, 0, TSC, (0.5, 0.9))))
        if want('cds' + suf) or want('cds'):
            plan['cds' + suf] = dict(kind='frames', cols=4, rows=1, S=120, anchor=(0.5, 0.88))
            for c in range(4):
                jobs.append(('cds' + suf, 0, c, (T.cds, dict(look=lk, frame=c), T.CDS_MATS, 120, 0, TSC, (0.5, 0.88))))
    for t in CN.TIERS:   # 0.38 coins (jan's pick, coins.PICK): 8-frame spin / sway per value tier
        ck = 'coin_%d' % t
        if not want(ck):
            continue
        plan[ck] = dict(kind='frames', cols=CN.FRAMES, rows=1, S=CN.S, anchor=(0.5, 0.82), sc=CN.SC)
        for c in range(CN.FRAMES):
            jobs.append((ck, 0, c, (CN.model, dict(look=CN.PICK, tier=t), CN.mats(CN.PICK, t), CN.S, CN.yaw_of(CN.PICK, t, c), CN.SC, (0.5, 0.82))))
    t0 = time.time()
    with ProcessPoolExecutor(workers) as ex:
        res = list(ex.map(_job, [(j[0], j[3]) for j in jobs], chunksize=4))
    print(f'{len(jobs)} renders in {time.time() - t0:.0f}s', flush=True)
    grid = {}
    for (key, r, c, _), img in zip(jobs, res):
        grid.setdefault(key, {})[(r, c)] = img
    for key, P in plan.items():
        g = grid[key]
        rows = 1 + max(r for r, c in g); cols = 1 + max(c for r, c in g)
        cells = [[g[(r, c)] for c in range(cols)] for r in range(rows)]
        im, w, h, (x0, y0) = sheet(cells, rows, cols)
        im.save(f'{OUT}/{key}.png')
        S = P['S']; ax, ay = P['anchor']
        sc = P.get('sc', SC if P['kind'] in ('unit',) or key == 'keg' else TSC)
        m = dict(w=w, h=h, rows=rows, cols=cols, kind=P['kind'],
                 foot=[S * ax - x0, S * ay - y0])     # texel of the model origin (feet / tower base centre) in a cell
        if P['kind'] == 'unit':
            m.update(dirs=P['dirs'], frames=P['frames'], dash=P['dash'])
        if P['kind'] == 'swing':
            m['swing'] = P['swing']
        if 'parts' in P:
            m['parts'] = P['parts']
        tw = key.split('_')[0]
        lk = LOOKS.get('_' + key.split('_', 1)[1]) if '_' in key else None
        top = {'cds': 2 * 2.6 + 1.2, 'core': 2 * 3.0 + 1.2}.get(tw, 2 * 3.2 + 1.2)
        def pr(pt):
            x, y = project(pt, S, S, P['anchor'], sc)
            return [round(x - x0, 2), round(y - y0, 2)]
        if tw == 'ballista':   # bolt tip per aim step; head pivot = turntable top
            m['pivot'] = pr((0, top + 9.0, 0))
            tips = []
            for c in range(AIM):
                th = c / AIM * 2 * np.pi; a = float(np.arctan2(np.cos(th) * e, np.sin(th)))
                tips.append(pr(np.array([0, top + 9.0, 0]) + np.array([np.sin(a), 0, np.cos(a)]) * 15.0 + np.array([0, 5.8, 0])))
            m['muzzle'] = tips
        if tw == 'mortar':
            m['pivot'] = pr((0, top + 9.0, 0))
            mz = []
            for c in range(AIM):
                th = c / AIM * 2 * np.pi; a = float(np.arctan2(np.cos(th) * e, np.sin(th)))
                tilt = deg(24) if (lk and lk[0] == 1) else deg(40)
                length = 18.0 if (lk and lk[0] == 1) else 16.0
                d = np.array([np.sin(a) * np.sin(tilt), np.cos(tilt), np.cos(a) * np.sin(tilt)])
                mz.append(pr(np.array([0, top + 9.0, 0]) + d * length))
            m['muzzle'] = mz
        if tw == 'bell':
            m['pivot'] = pr((0, top + 20.0, 0)); m['muzzle'] = [pr((0, top + 8.0, 0))]
        if tw == 'coil':
            r_ = 4.0 + (0.8 if lk and lk[0] == 0 else 0) + (0.6 if lk == (0, 2) else 0) + (0.5 if lk == (2, 2) else 0)
            cxy = pr((0, top + 30.0, 0)); rr = r_ * sc
            m['orb'] = [round(cxy[0] - rr), round(cxy[1] - rr), round(2 * rr), round(2 * rr)]
            m['muzzle'] = [cxy]; m['pivot'] = cxy
        if tw == 'cds':
            m['muzzle'] = [pr((3.0, top + 5.0, 7.0))]; m['pivot'] = pr((0, top + 12.0, 0))
        if tw == 'core':
            m['pivot'] = pr((0, top + 16.0, 0))
        if tw in T6_TOWERS:   # 0.28: where beams / spores / tethers leave the tower
            yy = T6_TOWERS[tw][3]
            pt = {'prism': (0, yy, 0.65), 'spore': (0, yy, 0), 'winch': (3.2, yy, -2.0)}[tw]
            x, y = project(pt, S, S, P['anchor'], sc, deg(T6_TOWERS[tw][2]))
            m['muzzle'] = [[round(x - x0, 2), round(y - y0, 2)]]
            m['pivot'] = m['muzzle'][0]
        meta[key] = m
        print(key, im.size, flush=True)
    json.dump(meta, open(meta_path, 'w'), indent=0, sort_keys=True, default=lambda o: o.item())


if __name__ == '__main__':
    only = set(sys.argv[2].split(',')) if len(sys.argv) > 2 else None
    build(sys.argv[1], only)
