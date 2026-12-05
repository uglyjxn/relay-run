"""Tileable terrain materials for the map painter (0.26 map editor).

Each material is a seamless 256x256 texel tile (1 texel = 0.375 world units, so a tile covers 96 world units)
painted in style B (8 soft hue-shifted tones, AO, no outlines). Written to art/terrain/:
  <name>.png     albedo, alpha = height (0..1) used for height blending at material borders
  <name>_n.png   normal map (Y up, like the props)
The Godot side (scripts/map_paint.gd + shaders/terrain.gdshader) blends them by the painted terrain grid.
Usage: python3 materials.py OUTDIR [names]
"""
import sys, os
import numpy as np
from PIL import Image
from shade import ramp

N = 256
yy, xx = np.mgrid[0:N, 0:N].astype(float)


# ------------------------------------------------------------------ periodic noise
def pnoise(cell, seed):
    """value noise that wraps every N texels (cell must divide N)"""
    g = N // cell
    rng = np.random.default_rng(seed)
    grid = rng.random((g, g))
    fx = xx / cell; fy = yy / cell
    x0 = fx.astype(int); y0 = fy.astype(int); tx = fx - x0; ty = fy - y0
    tx = tx * tx * (3 - 2 * tx); ty = ty * ty * (3 - 2 * ty)
    x1 = (x0 + 1) % g; y1 = (y0 + 1) % g; x0 %= g; y0 %= g
    a = grid[y0, x0]; b = grid[y0, x1]; c = grid[y1, x0]; d = grid[y1, x1]
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def pfbm(cell, seed, oct=4):
    out = np.zeros((N, N)); amp = 1.0; tot = 0.0
    for i in range(oct):
        c = max(1, cell >> i)
        while N % c:
            c -= 1
        out += pnoise(c, seed + i * 13) * amp; tot += amp; amp *= 0.5
    return out / tot


def pvoronoi(n, seed, aspect=1.0, jitter=1.0):
    """wrapped Voronoi on a jittered grid of n x n cells: d1, d2 (texels), cell id"""
    rng = np.random.default_rng(seed)
    s = N / n
    pts = []
    for j in range(n):
        for i in range(n):
            pts.append(((i + 0.5 + (rng.random() - 0.5) * jitter) * s, (j + 0.5 + (rng.random() - 0.5) * jitter) * s))
    d1 = np.full((N, N), 1e9); d2 = np.full((N, N), 1e9); idx = np.zeros((N, N), int)
    for k, (px, py) in enumerate(pts):
        dx = np.abs(xx - px); dx = np.minimum(dx, N - dx)
        dy = np.abs(yy - py); dy = np.minimum(dy, N - dy) * aspect
        d = np.hypot(dx, dy)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d)); idx = np.where(closer, k, idx); d1 = np.where(closer, d, d1)
    return d1, d2, idx


def hashf(i, salt=0):
    v = np.sin(np.asarray(i, float) * 12.9898 + salt * 78.233 + 1.7) * 43758.5453
    return v - np.floor(v)


def pblur(a, r):
    """wrapped gaussian blur"""
    k = np.exp(-np.arange(-2 * r, 2 * r + 1) ** 2 / (2.0 * r * r)); k /= k.sum()
    out = sum(k[i] * np.roll(a, i - 2 * r, axis=1) for i in range(len(k)))
    return sum(k[i] * np.roll(out, i - 2 * r, axis=0) for i in range(len(k)))


def pgrad(h):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    return gx, gy


KEY = np.array([-0.5, -0.65, 0.58]); KEY /= np.linalg.norm(KEY)


def paint(lab, h, cols, var, strength=2.0, tones=8, light=0.18, base_v=0.37, var_k=0.08, spread=0.16, ao=0.6, hue=0.45):
    gx, gy = pgrad(h * strength)
    n = np.dstack([-gx, -gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    lam = np.clip(n @ KEY, 0, 1)
    cav = pblur(h, 3) - h
    v = base_v + light * lam - np.clip(cav, 0, None) * ao + var * var_k
    v = np.clip(v, 0, 0.999)
    out = np.zeros((N, N, 3), np.uint8)
    for i, base in enumerate(cols):
        m = lab == i
        if m.any():
            r = np.array(ramp(base, n=tones, spread=spread, hue_amt=hue))
            out[m] = r[np.clip((v[m] * tones).astype(int), 0, tones - 1)]
    return out, n


def save(out, name, rgb, h, n):
    hh = (h - h.min()) / max(1e-6, h.max() - h.min())
    Image.fromarray(np.dstack([rgb, (hh * 255).astype(np.uint8)]), 'RGBA').save(f'{out}/{name}.png')
    enc = np.dstack([n[..., 0] * 0.5 + 0.5, -n[..., 1] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5])
    Image.fromarray((enc * 255).astype(np.uint8)).save(f'{out}/{name}_n.png')
    print('material', name, flush=True)


def bevel(e, w):
    return np.clip(e / w, 0, 1) ** 0.6


# ------------------------------------------------------------------ materials
def grass():
    """calm painted grass: soft big tonal drifts, small sparse blade strokes"""
    big = pfbm(128, 1); mid = pfbm(32, 2); fine = pfbm(8, 3, 2)
    blades = pfbm(4, 4, 2)
    lab = np.zeros((N, N), int)
    lab[(blades > 0.74) & (mid > 0.5)] = 1
    lab[(blades < 0.2) & (mid < 0.45)] = 2
    h = mid * 0.25 + fine * 0.2 + blades * 0.25
    var = (big - 0.5) * 1.0 + (mid - 0.5) * 0.4
    return paint(lab, h, ['#5c7a4a', '#6a8652', '#517046'], var, strength=1.2, var_k=0.06, spread=0.12), h


def meadow():
    """lighter grass with tiny flowers (pale, low contrast so units stay readable)"""
    rgb, h = grass()
    rgb = rgb[0].copy(); n = grass()[0][1]
    rng = np.random.default_rng(5)
    for _ in range(46):
        x, y = rng.integers(0, N, 2); c = [(232, 222, 200), (236, 200, 120), (214, 170, 200)][rng.integers(0, 3)]
        for dx, dy in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)):
            rgb[(y + dy) % N, (x + dx) % N] = c if (dx, dy) == (0, 0) else tuple(int(v * 0.86) for v in c)
    return (rgb, n), h


def dirt():
    d1, d2, idx = pvoronoi(18, 11, jitter=0.9)
    big = pfbm(128, 12); fine = pfbm(8, 13, 2)
    peb = (d1 < 2.2) & (hashf(idx) > 0.55)
    lab = np.zeros((N, N), int); lab[big > 0.6] = 1; lab[peb] = 2
    h = fine * 0.3 + big * 0.3 + peb * 0.5 * (1 - d1 / 2.2)
    var = (big - 0.5) * 1.2 + (fine - 0.5) * 0.5
    return paint(lab, h, ['#8a7358', '#7e6a52', '#9a8a74'], var, strength=1.8), h


def sand():
    big = pfbm(128, 21); fine = pfbm(4, 22, 2)
    rip = np.sin((yy + pfbm(64, 23) * 30) * 2 * np.pi / 16) * 0.5 + 0.5   # wind ripples, wrap: 16 divides 256
    lab = np.zeros((N, N), int); lab[big > 0.62] = 1
    h = rip * 0.25 + fine * 0.2 + big * 0.2
    var = (big - 0.5) * 1.0 + (rip - 0.5) * 0.3
    return paint(lab, h, ['#c8b088', '#bca47e'], var, strength=1.5, base_v=0.42), h


def redsand():
    big = pfbm(128, 31); fine = pfbm(4, 32, 2)
    rip = np.sin((yy * 0.8 + xx * 0.25 + pfbm(64, 33) * 40) * 2 * np.pi / 32) * 0.5 + 0.5
    lab = np.zeros((N, N), int); lab[big > 0.6] = 1
    d1, d2, idx = pvoronoi(14, 34)
    peb = (d1 < 2.0) & (hashf(idx, 3) > 0.7); lab[peb] = 2
    h = rip * 0.2 + fine * 0.2 + big * 0.2 + peb * 0.4
    var = (big - 0.5) * 1.1
    return paint(lab, h, ['#b8805a', '#ac7452', '#8a5a44'], var, strength=1.5, base_v=0.40), h


def cobble():
    """rounded cobbles, the main road surface"""
    d1, d2, idx = pvoronoi(22, 41, aspect=1.0, jitter=0.7)
    e = (d2 - d1) * 0.5
    lab = np.zeros((N, N), int); lab[e < 1.1] = 1
    tone = hashf(idx)
    lab[(e >= 1.1) & (tone > 0.8)] = 2
    h = bevel(e, 3.5) * 0.7 + pfbm(8, 42, 2) * 0.15
    var = (tone - 0.5) * 0.5 + (pfbm(128, 43) - 0.5) * 1.0
    return paint(lab, h, ['#8c8274', '#6a6058', '#9a8a78'], var, strength=2.2), h


def flag():
    """big irregular flagstones for plazas (running bond, wraps)"""
    rng = np.random.default_rng(51)
    rows = 6; rh = N / rows
    edge = np.zeros((N, N)); sid = np.zeros((N, N), int)
    for r in range(rows):
        y0 = int(r * rh); y1 = int((r + 1) * rh)
        cuts = np.sort(rng.uniform(0, N, rng.integers(3, 5)))
        x = np.arange(N) + 0.5
        dist = np.full(N, 1e9); k = np.zeros(N, int)
        for c in cuts:
            d = np.abs(x - c); d = np.minimum(d, N - d); dist = np.minimum(dist, d)
        k = np.searchsorted(cuts, x)
        k[k == len(cuts)] = 0
        yv = np.arange(y0, y1)[:, None] + 0.5
        ey = np.minimum(yv - y0, y1 - yv)
        edge[y0:y1] = np.minimum(dist[None, :], ey)
        sid[y0:y1] = k[None, :] + r * 10
    worn = pfbm(32, 52) > 0.5
    lab = np.zeros((N, N), int); lab[(edge < 0.9) & worn] = 1
    h = bevel(edge, 4) * 0.6 + pfbm(64, 53) * 0.25 + pfbm(4, 54, 2) * 0.15
    var = (pfbm(128, 55) - 0.5) * 1.4 + (hashf(sid) - 0.5) * 0.3 + (pfbm(16, 56) - 0.5) * 0.4
    return paint(lab, h, ['#a39a8c', '#8a8378'], var), h


def tiles():
    """warm terracotta / sandstone plaza tiles in a diagonal pattern (sun courts)"""
    S = 32.0
    u = (xx + yy) / S; v = (xx - yy) / S
    fu = u - np.floor(u); fv = v - np.floor(v)
    e = np.minimum(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv)) * S * 0.7
    tid = (np.floor(u) * 7 + np.floor(v) * 3).astype(int)
    lab = np.zeros((N, N), int); lab[e < 1.0] = 1
    lab[(e >= 1.0) & ((np.floor(u) + np.floor(v)) % 4 == 0)] = 2
    h = bevel(e, 3) * 0.6 + pfbm(32, 61) * 0.2
    var = (hashf(tid) - 0.5) * 0.3 + (pfbm(128, 62) - 0.5) * 1.0
    return paint(lab, h, ['#c49a74', '#9a7a64', '#b88a6a'], var), h


def planks():
    """wooden deck (bridges, docks): boards running left-right"""
    bh = 16.0
    row = np.floor(yy / bh).astype(int)
    off = hashf(row, 2) * N
    L = 128.0
    fx = (xx + off) % L
    ex = np.minimum(fx, L - fx); ey = np.minimum(yy % bh, bh - yy % bh)
    e = np.minimum(ex, ey)
    lab = np.zeros((N, N), int); lab[e < 1.0] = 1
    grain = np.sin((yy * 1.7 + pfbm(32, 71) * 12) * 1.3) * 0.5 + 0.5
    lab[(e >= 1) & (grain > 0.86)] = 2
    nail = (np.abs(fx - 6) < 1.2) & (np.abs((yy % bh) - bh / 2) < 1.2)
    lab[nail] = 3
    h = bevel(e, 2.5) * 0.6 + grain * 0.1
    var = (hashf(row * 31 + np.floor((xx + off) / L).astype(int)) - 0.5) * 0.5 + (pfbm(64, 72) - 0.5) * 0.6
    return paint(lab, h, ['#9a6a42', '#5e4030', '#86593a', '#4a4650'], var, strength=2.0), h


def rock():
    """grey mountain rock surface (plateaus, ledges)"""
    d1, d2, idx = pvoronoi(6, 81, jitter=1.0)
    e = (d2 - d1) * 0.5
    big = pfbm(64, 82); fine = pfbm(4, 83, 2)
    lab = np.zeros((N, N), int); lab[e < 1.4] = 1; lab[(big > 0.62) & (e >= 1.4)] = 2
    h = bevel(e, 8) * 0.5 + big * 0.3 + fine * 0.2
    var = (hashf(idx) - 0.5) * 0.4 + (big - 0.5) * 1.0
    return paint(lab, h, ['#8a857c', '#6a6560', '#7a8070'], var, strength=2.0), h


def redrock():
    """calm sandstone mesa top: big soft slabs, faint cracks, wind-worn tone drifts"""
    d1, d2, idx = pvoronoi(3, 91, aspect=1.4, jitter=1.0)
    e = (d2 - d1) * 0.5
    big = pfbm(64, 92); fine = pfbm(4, 93, 2)
    lab = np.zeros((N, N), int); lab[(e < 1.0) & (pfbm(16, 94) > 0.45)] = 1; lab[(big > 0.64) & (e >= 1.0)] = 2
    h = bevel(e, 10) * 0.3 + big * 0.3 + fine * 0.2
    var = (hashf(idx) - 0.5) * 0.2 + (big - 0.5) * 0.9
    return paint(lab, h, ['#b8785a', '#9a6048', '#c4886a'], var, strength=1.6, var_k=0.06), h


def waterbed():
    """what the water shows through (the shader adds depth tint, shore foam and sparkles)"""
    big = pfbm(64, 101); fine = pfbm(8, 102, 2)
    caus = pvoronoi(10, 103)
    c = np.clip(1 - (caus[1] - caus[0]) / 3.0, 0, 1)
    lab = np.zeros((N, N), int); lab[c > 0.93] = 1
    h = big * 0.3 + fine * 0.1
    var = (big - 0.5) * 1.0
    return paint(lab, h, ['#3e7a88', '#5a9aa4'], var, strength=0.8, base_v=0.45, spread=0.12), h


def mud():
    big = pfbm(64, 111); fine = pfbm(4, 112, 2)
    pud = big > 0.64
    lab = np.zeros((N, N), int); lab[pud] = 1; lab[(fine > 0.7) & ~pud] = 2
    h = fine * 0.2 + (1 - pud) * 0.3
    var = (big - 0.5) * 1.0
    return paint(lab, h, ['#6a5a48', '#4e4a48', '#7a6a50'], var, strength=1.4), h


def snow():
    big = pfbm(128, 121); fine = pfbm(8, 122, 2)
    lab = np.zeros((N, N), int); lab[big > 0.6] = 1
    h = big * 0.4 + fine * 0.2
    var = (big - 0.5) * 0.8
    return paint(lab, h, ['#e4e8ee', '#d4dae6'], var, strength=1.2, base_v=0.5), h


def drift():
    """0.28: muted grey-blue snow (jan's calm-floor rule; plain snow renders almost white in the lit pass)"""
    big = pfbm(128, 123); fine = pfbm(8, 124, 2)
    lab = np.zeros((N, N), int); lab[big > 0.6] = 1
    h = big * 0.4 + fine * 0.2
    var = (big - 0.5) * 0.8
    return paint(lab, h, ['#a9b3c2', '#9ba6b8'], var, strength=1.2, base_v=0.5), h


# ---- vertical faces (cliffs, quay walls). x = across, y = down the face. Tile wraps.
def face_rock():
    strata = pfbm(64, 131, 3)
    band = np.sin((yy + strata * 40) * 2 * np.pi / 32) * 0.5 + 0.5
    crack = pvoronoi(5, 132, aspect=0.35)
    e = (crack[1] - crack[0]) * 0.5
    lab = np.zeros((N, N), int); lab[band > 0.7] = 1; lab[e < 1.4] = 2
    h = band * 0.4 + bevel(e, 6) * 0.5 + pfbm(4, 133, 2) * 0.1
    var = (pfbm(64, 134) - 0.5) * 1.0
    return paint(lab, h, ['#7a746c', '#6a645e', '#4e4a50'], var, strength=2.4), h


def face_red():
    strata = pfbm(64, 141, 3)
    band = np.sin((yy + strata * 20) * 2 * np.pi / 16) * 0.5 + 0.5
    lab = np.zeros((N, N), int); lab[band > 0.65] = 1; lab[band < 0.15] = 2
    crack = pvoronoi(6, 142, aspect=0.3); e = (crack[1] - crack[0]) * 0.5
    lab[e < 1.2] = 2
    h = band * 0.5 + bevel(e, 5) * 0.4
    var = (pfbm(64, 143) - 0.5) * 1.0
    return paint(lab, h, ['#a8684a', '#c08460', '#7a4638'], var, strength=2.4), h


def face_wall():
    """dressed stone blocks (quay walls, retaining walls)"""
    bh = 21.333333
    row = np.floor(yy / bh).astype(int)
    L = 42.666667
    fx = (xx + (row % 2) * L / 2) % L
    e = np.minimum(np.minimum(fx, L - fx), np.minimum(yy % bh, bh - yy % bh))
    bid = row * 7 + np.floor((xx + (row % 2) * L / 2) / L).astype(int)
    lab = np.zeros((N, N), int); lab[e < 1.2] = 1
    h = bevel(e, 3) * 0.7 + pfbm(8, 151, 2) * 0.15
    var = (hashf(bid) - 0.5) * 0.4 + (pfbm(64, 152) - 0.5) * 0.8
    return paint(lab, h, ['#8e867a', '#5e5850'], var, strength=2.2), h


def face_earth():
    big = pfbm(32, 161, 3); fine = pfbm(4, 162, 2)
    roots = (pfbm(8, 163, 2) > 0.7)
    lab = np.zeros((N, N), int); lab[big > 0.6] = 1; lab[roots] = 2
    h = big * 0.4 + fine * 0.3
    var = (big - 0.5) * 1.0
    return paint(lab, h, ['#7a6048', '#6a5240', '#5a4a3a'], var, strength=2.0), h


ALL = dict(grass=grass, meadow=meadow, dirt=dirt, sand=sand, redsand=redsand, cobble=cobble, flag=flag, tiles=tiles,
           planks=planks, rock=rock, redrock=redrock, water=waterbed, mud=mud, snow=snow, drift=drift,
           face_rock=face_rock, face_red=face_red, face_wall=face_wall, face_earth=face_earth)


# ---- 0.26 garden / lush materials
def gravel():
    d1, d2, idx = pvoronoi(40, 171, jitter=0.9)
    big = pfbm(128, 172); fine = pfbm(4, 173, 2)
    peb = (d1 < 1.7)
    lab = np.zeros((N, N), int); lab[big > 0.6] = 1; lab[peb & (hashf(idx) > 0.5)] = 2; lab[peb & (hashf(idx, 2) > 0.85)] = 3
    h = fine * 0.25 + big * 0.2 + peb * 0.5 * (1 - d1 / 1.7)
    var = (big - 0.5) * 1.0 + (fine - 0.5) * 0.4
    return paint(lab, h, ['#c2b49a', '#b6a88e', '#d4c8b0', '#9a8e7c'], var, strength=1.6, base_v=0.42), h


def lawn():
    """mown lawn: broad soft stripes (garden), very calm"""
    big = pfbm(128, 181); fine = pfbm(4, 182, 2)
    stripe = ((xx // 32) % 2).astype(int)
    lab = stripe.copy(); lab[(fine > 0.72)] = 2
    h = fine * 0.25 + big * 0.15
    var = (big - 0.5) * 0.8 + (fine - 0.5) * 0.4
    return paint(lab, h, ['#6e9a52', '#78a458', '#86b062'], var, strength=1.2, base_v=0.4), h


def hedge():
    """top of a clipped hedge: dense leaf clumps"""
    d1, d2, idx = pvoronoi(32, 191, jitter=1.0)
    e = (d2 - d1) * 0.5
    big = pfbm(64, 192)
    lab = np.zeros((N, N), int); lab[e < 1.2] = 1; lab[(hashf(idx) > 0.75) & (e >= 1.2)] = 2
    h = bevel(d1 * -1 + 6, 6) * 0 + np.clip(1 - d1 / 6.0, 0, 1) * 0.6 + big * 0.3
    var = (hashf(idx) - 0.5) * 0.5 + (big - 0.5) * 0.8
    return paint(lab, h, ['#4a7a42', '#2e5434', '#5e8e4a'], var, strength=2.6, base_v=0.40, ao=0.9), h


def face_hedge():
    d1, d2, idx = pvoronoi(28, 201, aspect=0.8, jitter=1.0)
    big = pfbm(64, 202)
    lab = np.zeros((N, N), int); lab[(d2 - d1) < 2.2] = 1; lab[(hashf(idx) > 0.7)] = 2
    h = np.clip(1 - d1 / 6.0, 0, 1) * 0.6 + big * 0.3
    var = (hashf(idx) - 0.5) * 0.5 + (big - 0.5) * 0.8
    return paint(lab, h, ['#3e6a3c', '#24442c', '#4e7e44'], var, strength=2.6, base_v=0.36, ao=1.0), h


def flowerbed(cols=None, seed=211):
    """a bed of low leaves packed with small blooms (soil only peeks through)"""
    big = pfbm(64, 212); fine = pfbm(4, 213, 2)
    d1, d2, idx = pvoronoi(36, seed, jitter=1.0)
    lab = np.zeros((N, N), int); lab[(d2 - d1) < 1.4] = 1; lab[(fine > 0.72)] = 2
    h = np.clip(1 - d1 / 5.0, 0, 1) * 0.5 + big * 0.2
    (rgb, n) = paint(lab, h, ['#4e7a46', '#3a5a3a', '#5a4636'], (hashf(idx) - 0.5) * 0.6, strength=2.0)
    rgb = rgb.copy()
    rng = np.random.default_rng(seed)
    cols = cols or [(232, 96, 112), (246, 216, 140), (196, 156, 232), (244, 170, 96)]
    for _ in range(2200):
        x, y = rng.integers(0, N, 2)
        c = cols[int(hashf(x // 40 + (y // 40) * 7, 5) * len(cols))]
        dk = tuple(int(v * 0.78) for v in c)
        rgb[y, x] = c; rgb[y, (x + 1) % N] = c; rgb[(y + 1) % N, x] = dk; rgb[(y + 1) % N, (x + 1) % N] = dk
    return (rgb, n), h


def roses():
    return flowerbed([(214, 64, 84), (236, 104, 120)], 221)


def tulips():
    return flowerbed([(248, 206, 96), (240, 150, 70), (250, 236, 190)], 231)


def planks_v():
    (rgb, n), h = planks()
    n2 = np.transpose(n, (1, 0, 2))[..., [1, 0, 2]]
    return (np.transpose(rgb, (1, 0, 2)).copy(), n2.copy()), h.T.copy()


def crops():
    """terraced field: rows of round leafy bushes on dark soil (rows run left-right)"""
    row = 32.0
    fy = yy % row
    d1, d2, idx = pvoronoi(16, 241, aspect=2.0, jitter=0.5)
    bushm = np.abs(fy - row / 2) < 10 - (pfbm(8, 242, 2) * 4)
    lab = np.where(bushm, 0, 2); lab[bushm & ((d2 - d1) < 1.6)] = 1
    h = np.where(bushm, np.clip(1 - np.abs(fy - row / 2) / 10, 0, 1) * 0.7, 0.0) + pfbm(8, 243, 2) * 0.15
    var = (hashf(idx) - 0.5) * 0.5 + (pfbm(64, 244) - 0.5) * 0.5
    return paint(lab, h, ['#5a8848', '#3c6038', '#6a5442'], var, strength=2.4, base_v=0.40), h


def mossrock():
    """big mossy slabs: the stone pad under a core on wild maps"""
    d1, d2, idx = pvoronoi(5, 251, jitter=0.9)
    e = (d2 - d1) * 0.5
    big = pfbm(64, 252); fine = pfbm(4, 253, 2)
    moss = (pfbm(32, 254) + (1 - np.clip(e / 6, 0, 1)) * 0.35) > 0.62
    lab = np.zeros((N, N), int); lab[e < 1.6] = 1; lab[moss & (e >= 1.6)] = 2; lab[moss & (e < 1.6)] = 3
    h = bevel(e, 7) * 0.6 + big * 0.2 + fine * 0.15
    var = (hashf(idx) - 0.5) * 0.35 + (big - 0.5) * 0.8
    return paint(lab, h, ['#9a948a', '#5e5a58', '#6a8a4e', '#4e6c40'], var, strength=2.2), h


def wheat():
    """ripe wheat field: golden rows of stalks"""
    row = 16.0
    fy = yy % row
    big = pfbm(64, 261); fine = pfbm(2, 262, 1)
    stalk = (np.sin(xx * 1.9 + pfbm(16, 263) * 9) > 0.2)
    lab = np.where(np.abs(fy - row / 2) < 6, 0, 1); lab[(lab == 0) & stalk & (fine > 0.55)] = 2
    h = np.clip(1 - np.abs(fy - row / 2) / 6, 0, 1) * 0.6 + fine * 0.2
    var = (big - 0.5) * 1.0
    return paint(lab, h, ['#d4b060', '#9a7a48', '#e8cc80'], var, strength=2.0, base_v=0.42), h


ALL.update(wheat=wheat, mossrock=mossrock, crops=crops, planks_v=planks_v, gravel=gravel, lawn=lawn, hedge=hedge, face_hedge=face_hedge, flowerbed=flowerbed, roses=roses, tulips=tulips)

if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    names = sys.argv[2].split(',') if len(sys.argv) > 2 else list(ALL)
    for nm in names:
        (rgb, n), h = ALL[nm]()
        save(out, nm, rgb, h, n)
