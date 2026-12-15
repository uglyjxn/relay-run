"""0.41 (jan 2026-12-14): the Last Stand art from the hi-bit models as game atlases.

Same atlas layout as tools/art_b/build_game.py (rows = facings, cols = frames; towers: aim / swing / frames / still),
plus `texel` 0.75 (one art px = 2 screen px at 1708x960, the size jan approved on the mock-up pages) and, for units,
`fps_k` (8-frame walks) and `atk` (attack frames after the walk). Foes and towers get their Last Stand keys
(<key>_dk, <kind>_0_1_dk = merge L2, <kind>_0_2_dk = L3), runners <runner>_ls, the keep `keep`.

Usage: python3 build_stand.py OUTDIR [key,key,...]      (then tools/art_b/install_game.py OUTDIR REPO)
HB_WORKERS=n sets the number of render processes (default 4).
Every cell is cached in OUTDIR/cells/<key>/<row>_<col>.png, so a stopped build resumes where it was."""
import sys, os, json, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b')]
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from sdf import deg, ELEV
from hibit import shade_hb, render_ss
import models_r3 as R
import models_r3b as RB
import anim_r3 as A
import ember_anim as EA

UZ = 1.35                 # the mock-up camera (round 2+)
USC = 0.725 * UZ          # unit model scale, art px per model unit
TSC = 0.85 * UZ           # towers
TEXEL = 0.75
DIRS = {'s': 0, 'se': 45, 'e': 90, 'ne': 135, 'n': 180}
FDIRS = {'s': 0, 'se': 45, 'n': 180}
RDIRS = {'s': 0, 'sse': 22.5, 'se': 45, 'ese': 67.5, 'e': 90, 'ene': 112.5, 'ne': 135, 'nne': 157.5, 'n': 180}
NW, NA = 8, 6             # walk frames, attack frames
FLY = ('harrier', 'darter', 'glimmer', 'tollwing') + EA.FLY

# game foe key: (rig name, model fn, mats, size k, canvas, base kwargs)
FOES = {}
for _k, _v in R.FOES.items():
    FOES[_k] = (_k, _v[0], _v[1], _v[2] if len(_v) > 2 else 1.0, {'heavy': 180, 'breaker': 330}.get(_k, 110 if _k in FLY else 80), {})
for _k, (_fn, _m) in RB.FOES_B.items():
    if _k != 'keg':
        FOES[_k] = (_k, _fn, _m, 1.0, 110 if _k in FLY else 96, {})
# 0.42 Emberbrook foes (ChatGPT's models): rig name = ChatGPT code, bosses at x2 (jan: Breaker size)
EMBER = {}
for _k, (_code, _sk, _S) in EA.FOES.items():
    _m = EA.make(_code)
    FOES[_k] = (_code, _m, EA.mats_of(_m()), _sk, _S, {})
    EMBER[_code] = _k
# alternate looks: game key -> (foe, extra kwargs, kind) ; kind 'loop' = full walk + attack, 'tell' = 2 held poses
ALTS = {'kilnback_open': ('kilnback', dict(cracked=True), 'loop'), 'tollwing_loaded': ('tollwing', dict(loaded=True), 'loop'),
        'kilnback_tell': ('kilnback', dict(cracked=True), 'tell'), 'standardbearer_tell': ('standardbearer', dict(rally=True), 'tell'),
        'threadkeeper_tell': ('threadkeeper', dict(active=True), 'tell'), 'tollwing_tell': ('tollwing', dict(loaded=False), 'tell')}
RUNNER_KEYS = {'chuddy': 'player', 'kestrel': 'kestrel', 'lamplighter': 'lamplighter', 'warden': 'warden',
               'vesper': 'vesper', 'bracken': 'bracken', 'rook': 'rook', 'latch': 'latch'}


def _anchor(name):
    name = EMBER.get(name, name)
    return (0.5, 0.9) if name in FLY else ((0.5, 0.79) if name in ('bellbelow', 'abbess') else (0.5, 0.82))


def unit_model(name, fn, base, kind, t):
    """posed model of a unit: kind 'walk' (t = phase), 'atk' (t = 0..1), 'idle'"""
    kw = dict(base)
    if kind == 'idle':
        P = {}
        t = 0.0
    elif kind == 'walk':
        P = A.walk_pose(name, t)
    else:
        P = A.attack_pose(name, t)
    if name == 'glimmer':
        kw['t'] = t
    elif name in A.FLAP:
        kw.update(A.model_kw(name, 'walk' if kind == 'idle' else kind, t))
    return A.pose(fn(**kw), name, P)


def _job(a):
    path, spec = a
    if os.path.exists(path):
        return path
    kind = spec['kind']
    if kind == 'pix':                       # a hand-pixel prop (props2d): final size, albedo only
        import props2d as Q
        c, foot = getattr(Q, spec['fn'])(**spec['kw'])
        a, n, e = c.finish()
        os.makedirs(os.path.dirname(path), exist_ok=True)
        a.save(path)
        return path
    if kind == 'unit':
        m = unit_model(spec['name'], spec['fn'], spec['kw'], spec['pose'], spec['t'])
        S = spec['S']
        b = render_ss(m, S, S, yaw=deg(spec['yaw']), anchor=spec['anchor'], scale=spec['sc'], ss=spec.get('ss', 3),
                      priority=spec.get('prio'))
    else:
        m = spec['fn'](**spec['kw'])
        S = spec['S']
        b = render_ss(m, S, S, yaw=deg(spec['yaw']), anchor=spec['anchor'], scale=spec['sc'], ss=spec.get('ss', 3))
    al, n, e = shade_hb(b, spec['mats'], 'hades')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + '.tmp.png'
    al.save(tmp)
    os.replace(tmp, path)
    return path


def plan_units(only):
    plan, jobs = {}, []
    def want(k):
        return only is None or k in only
    def add_unit(gkey, name, fn, mats, k, S, base, dirs, cols):
        S = int(S * UZ) + 2
        anc = _anchor(name)
        plan[gkey] = dict(kind='unit', dirs=list(dirs), S=S, anchor=anc, sc=USC * k)
        for r, (dn, yaw) in enumerate(dirs.items()):
            for c, (pose, t) in enumerate(cols):
                jobs.append((gkey, r, c, dict(kind='unit', name=name, fn=fn, kw=base, mats=mats, pose=pose, t=t, S=S, yaw=yaw,
                                               anchor=anc, sc=USC * k, ss=3 if k < 2 else (1 if name in EMBER else (2 if k < 3 else 1)),
                                               prio=EA.E.LIGHT if name in EMBER else None)))
    loop = [('walk', i / NW) for i in range(NW)] + [('atk', (i + 0.5) / NA) for i in range(NA)]
    for key, (name, fn, mats, k, S, base) in FOES.items():
        gk = key + '_dk'
        if not want(gk):
            continue
        add_unit(gk, name, fn, mats, k, S, base, FDIRS if EMBER.get(name, name) in FLY else DIRS, loop)
        plan[gk].update(frames=NW, atk=NA)
    for key, (name, extra, kind) in ALTS.items():
        gk = key + '_dk'
        if not want(gk):
            continue
        _, fn, mats, k, S, base = FOES[name]
        base = dict(base, **extra)
        cols = loop if kind == 'loop' else [('atk', 0.40), ('atk', 0.46)]
        add_unit(gk, name, fn, mats, k, S, base, FDIRS if name in FLY else DIRS, cols)
        plan[gk].update(frames=NW if kind == 'loop' else 2, atk=NA if kind == 'loop' else 0)
        if kind == 'tell':
            plan[gk]['fps_k'] = 1.0
    # runners on the keep: 9 views, a still pose + the attack (they never walk in Last Stand)
    rloop = [('idle', 0.0)] + [('atk', (i + 0.5) / NA) for i in range(NA)]
    for name, gkey in RUNNER_KEYS.items():
        gk = gkey + '_ls'
        if not want(gk):
            continue
        fn, mats = R.RUNNERS[name][:2]
        add_unit(gk, name, fn, mats, 1.0, 80, {}, RDIRS, rloop)
        plan[gk].update(frames=1, atk=NA, fps_k=1.0)
    return plan, jobs


def plan_keep(only):
    """the tall round keep (props2d.keep_tall, jan's Booster-Pack-like pick): one still cell, foot from the painter"""
    if only is not None and 'keep' not in only:
        return {}, []
    import props2d as Q
    c, foot = Q.keep_tall(lit=True)
    a = c.finish()[0]
    S = a.width
    return ({'keep': dict(kind='still', S=S, anchor=(foot[0] / a.width, foot[1] / a.height), sq=(a.width, a.height),
                          deck=Q.KEEP_TALL_DECK)},
            [('keep', 0, 0, dict(kind='pix', fn='keep_tall', kw=dict(lit=True), S=S))])


def sheet(cells, rows, cols, pad=1):
    """crop all cells to their union box, symmetric about the canvas centre in x (mirrored views keep their feet)"""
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


def build(OUT, only=None, workers=None, planners=None):
    workers = workers or int(os.environ.get('HB_WORKERS', '4'))
    import stand_towers as ST
    planners = planners or [plan_units, ST.plan_towers, plan_keep]
    os.makedirs(OUT, exist_ok=True)
    meta_path = f'{OUT}/meta.json'
    meta = json.load(open(meta_path)) if os.path.exists(meta_path) else {}
    plan, jobs = {}, []
    for pf in planners:
        p, j = pf(only)
        plan.update(p); jobs += j
    todo = [(f'{OUT}/cells/{k}/{r:02d}_{c:02d}.png', spec) for k, r, c, spec in jobs]
    left = [t for t in todo if not os.path.exists(t[0])]
    print(f'{len(todo)} cells, {len(left)} to render', flush=True)
    t0 = time.time()
    # big models last-ish but spread, so one slow atlas does not hold a worker at the end
    left.sort(key=lambda t: -t[1].get('S', 0))
    with ProcessPoolExecutor(workers) as ex:
        for i, _ in enumerate(ex.map(_job, left, chunksize=1)):
            if i % 50 == 0:
                print(f'  {i}/{len(left)} {time.time() - t0:.0f}s', flush=True)
    for key, P in plan.items():
        cs = [(r, c) for k, r, c, _ in jobs if k == key]
        rows = 1 + max(r for r, c in cs); cols = 1 + max(c for r, c in cs)
        cells = [[np.array(Image.open(f'{OUT}/cells/{key}/{r:02d}_{c:02d}.png').convert('RGBA')) for c in range(cols)] for r in range(rows)]
        im, w, h, (x0, y0) = sheet(cells, rows, cols)
        im.save(f'{OUT}/{key}.png')
        S = P['S']; ax, ay = P['anchor']
        SW, SH = P.get('sq', (S, S))
        m = dict(w=w, h=h, rows=rows, cols=cols, kind=P['kind'], texel=TEXEL, foot=[SW * ax - x0, SH * ay - y0])
        if 'deck' in P:
            m['deck'] = P['deck']
        if P['kind'] == 'unit':
            m.update(dirs=P['dirs'], frames=P['frames'], dash=0, atk=P.get('atk', 0), fps_k=P.get('fps_k', P['frames'] / 4.0))
        for f in ('swing', 'pivot', 'muzzle', 'orb', 'parts'):
            if f in P:
                v = P[f]
                if f == 'orb':
                    m[f] = [round(v[0] - x0), round(v[1] - y0), v[2], v[3]]
                elif f == 'muzzle':
                    m[f] = [[round(x - x0, 2), round(y - y0, 2)] for x, y in v]
                elif f == 'pivot':
                    m[f] = [round(v[0] - x0, 2), round(v[1] - y0, 2)]
                else:
                    m[f] = v
        meta[key] = m
        print(key, im.size, flush=True)
    json.dump(meta, open(meta_path, 'w'), indent=0, sort_keys=True, default=lambda o: o.item())


if __name__ == '__main__':
    only = set(sys.argv[2].split(',')) if len(sys.argv) > 2 else None
    build(sys.argv[1], only)
