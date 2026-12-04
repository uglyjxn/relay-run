"""Calm map floors (round 2, jan: 'too busy', 'units must stand out', 'add lighting').
Each variant writes OUT/<name>/: floor.png (albedo, soft baked light), floor_n.png (normal map, Y up),
props/*.png (+_n, _glow), scene.json (props, lights, units) for the Godot renderer in ../mapview.
Usage: python3 maps2.py OUT [names]"""
import sys, os, json
import numpy as np
from PIL import Image
from mapgen import T, W, H, fbm, lane_coords, blur, normals, paint
from sdf import render, deg
from shade import shade, normal_map
import props as P

ALPHA_LANE = [[(-16, 96), (120, 96), (120, 280), (440, 280), (440, 188), (340, 188)]]
SWITCH_LANE = [[(-16, 80), (500, 80), (500, 160), (140, 160), (140, 250), (300, 250)]]
ys, xs = np.mgrid[0:H, 0:W]
WX = (xs + 0.5) * T; WY = (ys + 0.5) * T


# ------------------------------------------------------------------ helpers
def flags(seed, row_h=(30, 44), col_w=(38, 64), joint=1.3):
    """irregular running-bond flagstones in texels: returns edge distance, stone id"""
    rng = np.random.default_rng(seed)
    edge = np.zeros((H, W)); sid = np.zeros((H, W), int)
    y = -rng.uniform(0, row_h[0]); r = 0
    while y < H:
        h = rng.uniform(*row_h); y0, y1 = int(max(0, y)), int(min(H, y + h))
        if y1 > y0:
            br = [-rng.uniform(0, col_w[1])]
            while br[-1] < W:
                br.append(br[-1] + rng.uniform(*col_w))
            br = np.array(br)
            x = np.arange(W) + 0.5
            k = np.searchsorted(br, x) - 1
            ex = np.minimum(x - br[k], br[k + 1] - x)
            yy = np.arange(y0, y1)[:, None] + 0.5
            ey = np.minimum(yy - y, y + h - yy)
            edge[y0:y1] = np.minimum(ex[None, :], ey)
            sid[y0:y1] = (k[None, :] + r * 1000)
        y += h; r += 1
    return edge, sid

def hashf(i, salt=0):
    return ((np.asarray(i) * 2654435761 + salt * 97531) % 10007) / 10007.0

def bevel(edge, w=3.0):
    return np.clip(edge / w, 0, 1) ** 0.6

def save_floor(out, rgb, h, strength):
    Image.fromarray(rgb).save(f'{out}/floor.png')
    n = normals(blur(h, 1), strength)
    enc = np.dstack([n[..., 0] * 0.5 + 0.5, -n[..., 1] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5])
    Image.fromarray((enc * 255).astype(np.uint8)).save(f'{out}/floor_n.png')

_cache = {}
def lit_prop(out, key, fn, mats, size, yaw=0.0, sc=2.4, anchor=0.85):
    """render a prop once: painted (for preview), flat albedo, normal map, glow"""
    os.makedirs(f'{out}/props', exist_ok=True)
    if key in _cache:
        return _cache[key]
    W_, H_ = size if isinstance(size, tuple) else (size, size)
    b = render(fn(), W_, H_, yaw=deg(yaw), anchor=(0.5, anchor), scale=sc)
    shade(b, mats, 'painted', flat=True).save(f'{out}/props/{key}.png')
    normal_map(b).save(f'{out}/props/{key}_n.png')
    full = np.array(shade(b, mats, 'painted'))
    emit = np.isin(b['mat'], [k for k, v in mats.items() if v.get('emit')])
    if emit.any():
        g = full.copy(); g[~emit] = 0
        Image.fromarray(g).save(f'{out}/props/{key}_glow.png')
    _cache[key] = dict(tex=key, w=W_, h=H_, anchor=anchor, glow=bool(emit.any()))
    return _cache[key]

def lane_point(lane, f, off=0.0):
    L = [np.array(p, float) for p in lane]
    segs = list(zip(L[:-1], L[1:])); tot = sum(np.linalg.norm(b - a) for a, b in segs)
    d = f * tot
    for a, b in segs:
        l = np.linalg.norm(b - a)
        if d <= l:
            u = (b - a) / l; p = a + u * d + np.array([-u[1], u[0]]) * off
            return float(p[0]), float(p[1])
        d -= l
    return float(L[-1][0]), float(L[-1][1])

def units(lane, core):
    """same line-up for every variant so they compare fairly (world coords)"""
    items = [dict(k='core_s', x=core[0], y=core[1] + 6)]
    for k, f, off in (('ballista_se', 0.25, 34), ('bell_se', 0.45, -36), ('mortar_se', 0.62, 34), ('coil_se', 0.8, -34), ('cds_se', 0.35, -34)):
        x, y = lane_point(lane, f, off); items.append(dict(k=k, x=x, y=y))
    for k, f in (('grunt_e', 0.12), ('heavy_e', 0.2), ('mender_e', 0.3), ('sapper_e', 0.4), ('broodsack_e', 0.52), ('grunt_e', 0.6), ('breaker_se', 0.7)):
        x, y = lane_point(lane, f); items.append(dict(k=k, x=x, y=y))
    for k, f, off in (('chuddy_se', 0.5, 48), ('hunter_se', 0.47, 72), ('kestrel_s', 0.22, -60)):
        x, y = lane_point(lane, f, off); items.append(dict(k=k, x=x, y=y))
    for k, f, off in (('harrier_se', 0.33, 4), ('glimmer_s', 0.75, 6)):
        x, y = lane_point(lane, f, off); items.append(dict(k=k, x=x, y=y, hover=24))
    return items

def write_scene(out, name, props, lights, lane, core, sun=(-0.55, -0.75), night_tint=(0.30, 0.32, 0.52)):
    json.dump(dict(name=name, props=props, lights=lights, units=units(lane[0], core), T=T,
                   sun=sun, night_tint=night_tint), open(f'{out}/scene.json', 'w'), indent=1)
    print('built', name, flush=True)

def ring(cx, cy, r):
    return np.hypot(WX - cx, WY - cy) - r


# ================================================================== ALPHA A: Old Town Square (calm)
def alpha_town(OUT):
    out = f'{OUT}/alpha_town'; os.makedirs(out, exist_ok=True)
    core = (320, 188)
    dist, along, side, _ = lane_coords(ALPHA_LANE)
    edge, sid = flags(3, row_h=(48, 76), col_w=(56, 120))
    worn = fbm((H, W), 30, 6) > 0.47            # joints filled with grit in places: fewer lines
    lab = np.zeros((H, W), int); lab[(edge < 0.9) & worn] = 1
    h = bevel(edge, 4) * 0.6 + fbm((H, W), 40, 4) * 0.25 + fbm((H, W), 4, 7) * 0.15
    var = (fbm((H, W), 260, 5) - 0.5) * 1.4 + (hashf(sid) - 0.5) * 0.3 + (fbm((H, W), 14, 8) - 0.5) * 0.4
    # lane: long smooth slabs across the full width, low-contrast joints, sunk a little; pale kerb stones
    lane = dist < 15
    a = along / T; s = side / T
    sl = 38.0; fa = a % sl; le = np.minimum(fa, sl - fa)
    lab[lane] = 2; lab[lane & (le < 0.9)] = 3
    h[lane] = (bevel(le, 3) * 0.5 + fbm((H, W), 4, 10) * 0.15)[lane] - 0.15
    lid = np.floor(a / sl).astype(int)
    var[lane] = ((fbm((H, W), 120, 9) - 0.5) * 1.2 + (hashf(lid) - 0.5) * 0.3 + (fbm((H, W), 14, 11) - 0.5) * 0.35)[lane]
    kerb = (dist >= 15) & (dist < 18.5)
    lab[kerb] = 4; h[kerb] = 0.9 - (np.abs(dist - 16.75) / 1.75)[kerb] * 0.3
    kj = kerb & ((a % 30.0) < 1.0); lab[kj] = 1
    # core plaza: one lighter disc, single ring of kerb
    cr = ring(*core, 0) + 0
    disc = (cr < 33) & ~lane & ~kerb
    lab[disc] = 5; h[disc] = 0.7
    var[disc] = (fbm((H, W), 80, 12) - 0.5)[disc] * 0.8
    band = (np.abs(cr - 33) < 1.8) & ~lane & ~kerb
    lab[band] = 4; h[band] = 1.0
    # low wall top / bottom
    wall = (WY < 11) | (WY > 351)
    lab[wall] = 6; h[wall] = 1.2
    mats = ['#8a837a', '#77716a', '#7a5f54', '#6c544a', '#a39c90', '#958d82', '#6e6a70']
    rgb, _ = paint(lab, h, mats, strength=2.0, var=var, base_v=0.37, light=0.18, var_k=0.08, spread=0.16, ao=0.6)
    save_floor(out, rgb, h, 2.0)
    props, lights = [], []
    lamp = lit_prop(out, 'lamp', P.lamp, P.LAMP, (60, 140), sc=2.1)
    for (x, y) in [(150, 40), (380, 98), (580, 250), (30, 210), (600, 330), (220, 330), (520, 150)]:
        props.append(dict(lamp, x=x, y=y))
        lights.append(dict(x=x, y=y - 14, color='#ffc27a', energy=1.4, radius=150, height=60))
    cols = (('#a8483e', '#e8dfd2'), ('#4a6a9a', '#e8dfd2'), ('#b89a52', '#e8dfd2'), ('#5a8a56', '#e8dfd2'))
    for i, (x, y) in enumerate([(278, 32), (542, 32), (28, 330), (612, 342)]):
        props.append(dict(lit_prop(out, f'stall{i}', P.stall, P.stall_mats(*cols[i]), (120, 110), sc=2.4), x=x, y=y + 12))
    bar = lit_prop(out, 'barrel', P.barrel, P.BARREL, 64, sc=2.6); cr_ = lit_prop(out, 'crate', P.crate, P.CRATE, 64, yaw=25, sc=2.6)
    for p, (x, y) in zip((bar, cr_, bar), [(300, 40), (566, 44), (52, 336)]):
        props.append(dict(p, x=x, y=y))
    lights.append(dict(x=core[0], y=core[1] - 8, color='#a8d8ff', energy=1.0, radius=110, height=40))
    write_scene(out, 'Old Town Square', props, lights, ALPHA_LANE, core)


# ================================================================== ALPHA B: Sun Temple Plaza (calm)
def alpha_temple(OUT):
    out = f'{OUT}/alpha_temple'; os.makedirs(out, exist_ok=True)
    core = (320, 188)
    dist, along, side, _ = lane_coords(ALPHA_LANE)
    S = 30.0
    gx = np.floor(WX / S); gy = np.floor(WY / S)
    fx = WX / S - gx; fy = WY / S - gy
    e = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)) * S / T
    fid = (gx * 31 + gy * 17).astype(int)
    lab = np.zeros((H, W), int); lab[e < 1.1] = 1
    h = bevel(e, 3.5) * 0.7 + fbm((H, W), 60, 5) * 0.3
    var = (fbm((H, W), 240, 2) - 0.5) * 1.2 + (hashf(fid) - 0.5) * 0.2
    # lane: dark slate runner, smooth with long slabs, thin gold inlay at the border
    lane = dist < 15
    a = along / T
    sl = 40.0; fa = a % sl; le = np.minimum(fa, sl - fa)
    lab[lane] = 2; lab[lane & (le < 1.0)] = 3
    h[lane] = (bevel(le, 3) * 0.5)[lane] - 0.1
    var[lane] = ((fbm((H, W), 140, 8) - 0.5) * 1.2)[lane]
    border = (dist >= 15) & (dist < 18.5)
    lab[border] = 4; h[border] = 0.85
    lab[(dist >= 17.4) & (dist < 18.5)] = 5
    # sun disc around the core: plain, two inlay rings, 8 soft rays
    cr = ring(*core, 0); ang = np.arctan2(WY - core[1], WX - core[0])
    disc = (cr < 42) & ~lane & ~border
    lab[disc] = 6; h[disc] = 0.7
    rays = disc & (np.cos(ang * 8) > 0.7) & (cr > 24)
    lab[rays] = 7
    lab[disc & (np.abs(cr - 24) < 1.0)] = 5; lab[(np.abs(cr - 42) < 1.2) & ~lane & ~border] = 5
    var[disc] = 0
    wall = (WY < 11) | (WY > 351)
    lab[wall] = 8; h[wall] = 1.2
    mats = ['#a49a8a', '#8c8478', '#4e505e', '#43454f', '#8a8276', '#9a8a6a', '#ada494', '#a69c8a', '#746c64']
    rgb, _ = paint(lab, h, mats, strength=2.0, var=var, base_v=0.37, light=0.18, var_k=0.07, spread=0.16, ao=0.6)
    save_floor(out, rgb, h, 2.0)
    props, lights = [], []
    br = lit_prop(out, 'brazier', P.brazier, P.BRAZIER, (64, 110), sc=2.3)
    for (x, y) in [(150, 40), (380, 98), (580, 250), (30, 210), (600, 330), (220, 330), (520, 150)]:
        props.append(dict(br, x=x, y=y))
        lights.append(dict(x=x, y=y - 10, color='#ff9a50', energy=1.5, radius=150, height=50, flicker=True))
    for i, (x, y) in enumerate([(278, 32), (542, 32), (28, 330), (612, 342)]):
        props.append(dict(lit_prop(out, f'statue{i % 2}', P.statue, P.STATUE, (90, 120), yaw=(20 if i % 2 == 0 else -20), sc=2.6), x=x, y=y + 10))
    lights.append(dict(x=core[0], y=core[1] - 8, color='#ffd890', energy=1.0, radius=110, height=40))
    write_scene(out, 'Sun Temple Plaza', props, lights, ALPHA_LANE, core, night_tint=(0.32, 0.30, 0.50))


# ================================================================== SWITCHBACK A: Mountain Pass (calm)
def switch_pass(OUT):
    out = f'{OUT}/switch_pass'; os.makedirs(out, exist_ok=True)
    core = (320, 250)
    dist, along, side, _ = lane_coords(SWITCH_LANE)
    big = fbm((H, W), 300, 21); fine = fbm((H, W), 10, 22)
    lab = np.zeros((H, W), int); lab[big > 0.6] = 1
    h = fine * 0.35 + big * 0.4
    var = (big - 0.5) * 1.4 + (fbm((H, W), 60, 23) - 0.5) * 0.6
    # dirt road with soft edges: edge noise instead of a hard kerb
    wob = (fbm((H, W), 30, 30) - 0.5) * 6
    road = dist + wob < 15.5
    lab[road] = 2
    ruts = road & (np.abs(np.abs(side) - 6.5) < 1.1)
    lab[ruts] = 3
    h[road] = (fbm((H, W), 18, 31) * 0.25)[road] - ruts[road] * 0.25 - 0.2
    var[road] = ((fbm((H, W), 120, 32) - 0.5) * 1.2)[road]
    verge = (dist + wob >= 15.5) & (dist + wob < 18)
    lab[verge] = 4
    cr = ring(*core, 0)
    pad = (cr < 30)
    lab[pad] = 5; h[pad] = 0.6 + 0.2 * bevel(-(cr - 30), 4)[pad]
    lab[np.abs(cr - 30) < 1.6] = 6
    var[pad] = 0
    top = WY < 12 + (fbm((H, W), 40, 50) - 0.5) * 8; bot = WY > 350 + (fbm((H, W), 40, 51) - 0.5) * 8
    lab[top | bot] = 7; h[top | bot] = 1.2 + fine[top | bot] * 0.4
    mats = ['#647650', '#66734e', '#857258', '#7a6750', '#6a7650', '#8a857c', '#6e6a64', '#5c5a60']
    rgb, _ = paint(lab, h, mats, strength=1.8, var=var, base_v=0.37, light=0.18, var_k=0.08, spread=0.16, ao=0.5)
    save_floor(out, rgb, h, 1.8)
    props, lights = [], []
    pn = lit_prop(out, 'pine', P.pine, P.PINE, (90, 130), sc=3.2)
    for (x, y) in [(40, 30), (600, 26), (330, 345), (610, 330), (20, 340)]:
        props.append(dict(pn, x=x, y=y))
    for i, (x, y) in enumerate([(200, 28), (440, 30), (520, 345), (110, 345)]):
        props.append(dict(lit_prop(out, f'rock{i}', P.rock(i), P.ROCK, 72, sc=2.8), x=x, y=y))
    # lanterns on posts (minelamp prop) give the night light
    ml = lit_prop(out, 'minelamp', P.minelamp, P.MINELAMP, (70, 130), sc=2.4)
    for (x, y) in [(60, 120), (560, 120), (230, 205), (420, 205), (470, 310)]:
        props.append(dict(ml, x=x, y=y))
        lights.append(dict(x=x + 3, y=y - 12, color='#ffc27a', energy=1.4, radius=140, height=55))
    lights.append(dict(x=core[0], y=core[1] - 8, color='#a8d8ff', energy=1.0, radius=110, height=40))
    write_scene(out, 'Mountain Pass', props, lights, SWITCH_LANE, core, night_tint=(0.28, 0.32, 0.50))


# ================================================================== SWITCHBACK B: Crystal Quarry (calm)
def switch_quarry(OUT):
    out = f'{OUT}/switch_quarry'; os.makedirs(out, exist_ok=True)
    core = (320, 250)
    dist, along, side, _ = lane_coords(SWITCH_LANE)
    edge, sid = flags(31, row_h=(46, 70), col_w=(60, 110))
    lab = np.zeros((H, W), int); lab[edge < 1.0] = 1
    h = bevel(edge, 4) * 0.6 + fbm((H, W), 24, 33) * 0.4
    var = (fbm((H, W), 260, 34) - 0.5) * 1.4 + (hashf(sid) - 0.5) * 0.4
    bed = dist < 14
    a = along / T
    lab[bed] = 2; h[bed] = (fbm((H, W), 6, 60) * 0.3)[bed] - 0.2
    sleeper = bed & ((a % 14.0) < 5.0) & (np.abs(side) < 11.5)
    lab[sleeper] = 3; h[sleeper] = 0.5
    rail = bed & (np.abs(np.abs(side) - 6.0) < 1.0)
    lab[rail] = 4; h[rail] = 0.8
    var[bed] = ((fbm((H, W), 80, 61) - 0.5) * 0.8)[bed]
    cr = ring(*core, 0)
    pad = cr < 30
    lab[pad] = 5; h[pad] = 0.6; var[pad] = 0
    lab[np.abs(cr - 30) < 1.4] = 4
    # a few faint crystal veins, only near the edges of the field
    vein = (edge < 1.0) & (fbm((H, W), 160, 70) > 0.66) & (dist > 40) & (cr > 60)
    top = WY < 12 + (fbm((H, W), 40, 50) - 0.5) * 8; bot = WY > 350 + (fbm((H, W), 40, 51) - 0.5) * 8
    lab[top | bot] = 7; h[top | bot] = 1.2
    mats = ['#5c5a66', '#4e4c58', '#6a625a', '#5e4c3e', '#8a8e98', '#6a6874', '#8a7ad0', '#3e3c46']
    rgb, _ = paint(lab, h, mats, strength=1.8, var=var, base_v=0.39, light=0.18, var_k=0.07, spread=0.16, ao=0.5)
    save_floor(out, rgb, h, 1.8)
    props, lights = [], []
    ml = lit_prop(out, 'minelamp', P.minelamp, P.MINELAMP, (70, 130), sc=2.4)
    for (x, y) in [(60, 40), (560, 40), (600, 205), (40, 205), (230, 205), (420, 205), (470, 320)]:
        props.append(dict(ml, x=x, y=y))
        lights.append(dict(x=x + 3, y=y - 12, color='#ffc27a', energy=1.3, radius=140, height=55))
    for i, (x, y) in enumerate([(300, 32), (610, 330), (30, 330), (200, 345)]):
        props.append(dict(lit_prop(out, f'cryst{i}', P.crystals(i), P.CRYST, 72, sc=2.8), x=x, y=y))
        lights.append(dict(x=x, y=y - 6, color='#9a8aff', energy=1.1, radius=90, height=30))
    props.append(dict(lit_prop(out, 'cart', P.cart, P.CART, 90, yaw=20, sc=2.6), x=560, y=345))
    lights.append(dict(x=core[0], y=core[1] - 8, color='#a8d8ff', energy=1.0, radius=110, height=40))
    write_scene(out, 'Crystal Quarry', props, lights, SWITCH_LANE, core, night_tint=(0.26, 0.26, 0.44))


if __name__ == '__main__':
    OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
    which = sys.argv[2].split(',') if len(sys.argv) > 2 else ['alpha_town', 'alpha_temple', 'switch_pass', 'switch_quarry']
    for w in which:
        _cache.clear()
        globals()[w](OUT)
