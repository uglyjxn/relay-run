"""Hi-bit ground painter (2026-12-14 mock-ups): paints a top-down 3/4 ground at art resolution (1 art px = 2 screen
px) the way a pixel artist would: every material has its own short hue-shifted ramp, tones sit in clusters (no noise),
cobbles are single stones with a lit top-left edge and a dark bottom-right edge, grass is tufts and clumps, dirt has
pebbles and cracks, borders are ragged clumps instead of soft blends. Also returns a height map so Godot can light the
ground with a normal map.

ground.paint(spec) -> dict(albedo=uint8 HxWx3, height=float HxW, lab=int HxW material ids, names=[...])
"""
import numpy as np
from scipy import ndimage as ndi
from scipy.spatial import cKDTree
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hibit import hb_ramp


def vnoise(H, W, scale, rng, octaves=3):
    out = np.zeros((H, W))
    amp = 1.0; tot = 0
    for o in range(octaves):
        s = max(1, int(scale / (2 ** o)))
        g = rng.random((H // s + 2, W // s + 2))
        g = ndi.zoom(g, s, order=3)[:H, :W]
        out += g * amp; tot += amp; amp *= 0.5
    out /= tot
    return (out - out.min()) / (np.ptp(out) + 1e-9)


def quant(v, n, cuts=None):
    if cuts is None:
        cuts = np.linspace(0, 1, n + 1)[1:-1]
    return np.digitize(v, cuts)


def clean(idx, passes=2):
    """majority filter for single stray pixels"""
    for _ in range(passes):
        nb = np.stack([np.roll(idx, s, a) for a in (0, 1) for s in (1, -1)])
        same = (nb == idx[None]).sum(0)
        mode = np.where((nb[0] == nb[1]) | (nb[0] == nb[2]) | (nb[0] == nb[3]), nb[0],
                        np.where((nb[1] == nb[2]) | (nb[1] == nb[3]), nb[1], nb[2]))
        idx = np.where(same == 0, mode, idx)
    return idx


def shape_mask(H, W, shape, rng, warp=0.0):
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    if warp:
        xx = xx + (vnoise(H, W, 24, rng, 2) - 0.5) * 2 * warp
        yy = yy + (vnoise(H, W, 24, rng, 2) - 0.5) * 2 * warp
    k = shape[0]
    if k == 'ellipse':
        (cx, cy), (rx, ry) = shape[1], shape[2]
        return ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1
    if k == 'path':
        pts, w = shape[1], shape[2]
        d = np.full((H, W), 1e9)
        for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
            dx, dy = x1 - x0, y1 - y0
            t = np.clip(((xx - x0) * dx + (yy - y0) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
            d = np.minimum(d, np.hypot(xx - x0 - t * dx, yy - y0 - t * dy))
        return d <= w / 2
    if k == 'rect':
        x0, y0, x1, y1 = shape[1:]
        return (xx >= x0) & (xx < x1) & (yy >= y0) & (yy < y1)
    raise ValueError(k)


# ------------------------------------------------------------------------------------------------ materials
def _cobble(H, W, mask, ramp, rng, size=7.0, flat=False):
    """single stones: Voronoi cells, each with its own tone, lit top-left rim, dark bottom-right rim, mortar gaps"""
    ys, xs = np.nonzero(mask)
    if len(ys) == 0:
        return None
    y0, y1, x0, x1 = ys.min() - 8, ys.max() + 8, xs.min() - 8, xs.max() + 8
    n = int((y1 - y0) * (x1 - x0) / (size * size * 0.75))
    pts = np.c_[rng.uniform(y0, y1, n), rng.uniform(x0, x1, n)]
    sq = np.array([1.35, 1.0])   # stones wider than tall (3/4 view)
    # relax once for evener stones
    tree = cKDTree(pts * sq)
    yy, xx = np.mgrid[0:H, 0:W]
    P = np.c_[yy[mask], xx[mask]]
    d, i = tree.query(P * sq, k=2)
    cell = np.full((H, W), -1); cell[mask] = i[:, 0]
    edge = np.zeros((H, W)); edge[mask] = d[:, 1] - d[:, 0]
    cy = np.zeros((H, W)); cx = np.zeros((H, W))
    cy[mask] = P[:, 0] - pts[i[:, 0], 0]; cx[mask] = P[:, 1] - pts[i[:, 0], 1]
    tone = rng.choice([2, 3, 3, 3, 3, 4], size=n)
    idx = np.zeros((H, W), int)
    idx[mask] = tone[i[:, 0]]
    gap = mask & (edge < 1.15)
    # lit rim: pixel whose upper or left neighbour is a different cell (stone edge facing up-left)
    up = np.roll(cell, 1, 0); lf = np.roll(cell, 1, 1); dn = np.roll(cell, -1, 0); rt = np.roll(cell, -1, 1)
    lit = mask & ~gap & ((up != cell) | (lf != cell))
    dark = mask & ~gap & ((dn != cell) | (rt != cell))
    lit = lit & ~np.roll(gap, -1, 0) | (mask & ~gap & np.roll(gap, 1, 0))
    dark = mask & ~gap & (np.roll(gap, -1, 0) | np.roll(gap, -1, 1))
    idx[lit] = np.minimum(idx[lit] + 1, 5)
    idx[dark] = np.maximum(idx[dark] - 1, 1)
    idx[gap] = 1
    h = np.zeros((H, W))
    rr = np.hypot(cx / size, cy / size)
    h[mask] = np.clip(1.0 - rr[mask] * 1.4, 0, 1) * 2.2 + 0.6
    h[gap] = 0
    # a few cracked / missing stones
    return idx, h


def _soil(H, W, mask, rng, pebbles=0.004, ruts=None):
    v = vnoise(H, W, 30, rng, 3)
    idx = quant(v, 3, [0.22, 0.80]) + 2        # 2..4, mostly 3
    idx = clean(idx)
    h = v * 0.6
    # pebbles: 2-3 px stones, lit top, dark bottom, shadow pixel under
    n = int(mask.sum() * pebbles)
    ys, xs = np.nonzero(mask)
    pick = rng.integers(0, len(ys), n) if len(ys) else []
    for p in pick:
        y, x = ys[p], xs[p]
        w = rng.integers(1, 3)
        if y + 2 >= H or x + w + 1 >= W:
            continue
        idx[y, x:x + w + 1] = 5; idx[y + 1, x:x + w + 1] = 4; idx[y + 2, x:x + w + 1] = 1
        h[y:y + 2, x:x + w + 1] += 1.2
    # cracks: short dark zigzags
    for _ in range(int(mask.sum() / 2500)):
        y, x = ys[rng.integers(0, len(ys))], xs[rng.integers(0, len(xs))]
        for s in range(rng.integers(4, 9)):
            if 0 <= y < H and 0 <= x < W:
                idx[y, x] = 1; h[y, x] -= 0.6
            x += rng.choice([1, 1, -1]); y += rng.choice([0, 0, 1])
    return idx * mask, h * mask


TUFT = [  # tuft stamps: 0 = none, 1 = shadow, 2 = mid, 3 = light, 4 = tip highlight
    ["..4.4..", ".33.33.", "3223223", ".11111."],
    [".4...", "34.4.", "23.33", "11211"],
    ["...4...", ".4.3.4.", ".3.3.3.", "3223322", ".11111."],
    ["4.4", "333", "121"],
]


def _grass(H, W, mask, rng, density=0.012, flowers=0.0, edge_boost=None):
    v = vnoise(H, W, 26, rng, 3)
    v2 = vnoise(H, W, 9, rng, 2)
    idx = quant(v * 0.75 + v2 * 0.25, 3, [0.30, 0.82]) + 2
    idx = clean(idx)
    h = v * 0.8
    # raised clumps (3/4 view): scalloped blobs with a lit top band and a shadow row under them
    c = vnoise(H, W, 14, rng, 2) * 0.7 + vnoise(H, W, 5, rng, 1) * 0.3
    clump = (c > 0.64) & mask
    clump = ndi.binary_opening(clump, np.ones((2, 2), bool))
    top = clump & ~np.roll(clump, 1, 0)
    top2 = clump & ~np.roll(clump, 2, 0) & ~top
    under = ~clump & np.roll(clump, 1, 0) & mask
    under2 = ~clump & np.roll(clump, 2, 0) & mask & ~under
    idx[clump] = 3
    idx[top2] = 4
    idx[top] = 5
    idx[under] = 1
    idx[under2] = np.minimum(idx[under2], 2)
    h = h + clump * 1.2
    ys, xs = np.nonzero(mask)
    dens = density
    n = int(len(ys) * dens)
    for p in rng.integers(0, len(ys), n) if len(ys) else []:
        y, x = ys[p], xs[p]
        if edge_boost is not None and rng.random() > edge_boost[y, x]:
            continue
        st = TUFT[rng.integers(0, len(TUFT))]
        hh, ww = len(st), len(st[0])
        for j, row in enumerate(st):
            for i, ch in enumerate(row):
                if ch == '.':
                    continue
                yy, xx = y + j - hh + 1, x + i - ww // 2
                if 0 <= yy < H and 0 <= xx < W and mask[yy, xx]:
                    base = idx[yy, xx] if ch != '1' else 3
                    idx[yy, xx] = {'1': max(base - 1, 1), '2': 2, '3': 4, '4': 5}[ch]
                    h[yy, xx] += 0.5 + 0.3 * (hh - j)
    fl = np.zeros((H, W), int)
    if flowers:
        for p in rng.integers(0, len(ys), int(len(ys) * flowers)) if len(ys) else []:
            y, x = ys[p], xs[p]
            if edge_boost is not None and rng.random() > edge_boost[y, x]:
                continue
            c = rng.integers(1, 4)
            for dy, dx in ((0, 0), (0, 1), (-1, 0), (1, 0), (0, -1))[: rng.integers(1, 6)]:
                if 0 <= y + dy < H and 0 <= x + dx < W:
                    fl[y + dy, x + dx] = c
    return idx * mask, h * mask, fl


def ragged(mask, rng, amt=2, n=2):
    """clumpy border: grow / shrink by random 1-2 px clumps"""
    for _ in range(n):
        grow = ndi.binary_dilation(mask) & ~mask
        shrink = mask & ~ndi.binary_erosion(mask)
        r = rng.random(mask.shape)
        r = ndi.uniform_filter(r, 3)
        mask = (mask | (grow & (r > 0.52))) & ~(shrink & (r < 0.46))
    return mask


def paint(spec, look='east'):
    H, W = spec['size'][1], spec['size'][0]
    rng = np.random.default_rng(spec.get('seed', 1))
    mats = spec['mats']            # name -> base hex (ramp made per look)
    names = list(mats)
    ramps = {k: hb_ramp(v if isinstance(v, str) else v['base'], look, 6, 1.0 if isinstance(v, str) else v.get('spread', 1.0))
             for k, v in mats.items()}
    lab = np.zeros((H, W), int)    # material index
    for L in spec['layers']:
        m = shape_mask(H, W, L['shape'], rng, L.get('warp', 0))
        if L.get('ragged', True):
            m = ragged(m, rng)
        lab[m] = names.index(L['mat'])
    # edge emphasis: 0 in the calm middle, 1 at the screen edges
    yy, xx = np.mgrid[0:H, 0:W]
    cx, cy = spec.get('calm', (W / 2, H / 2))
    rx, ry = spec.get('calm_r', (W * 0.28, H * 0.3))
    edge = np.clip((np.hypot((xx - cx) / rx, (yy - cy) / ry) - 1.0) / 1.2, 0, 1)
    edge = 0.25 + 0.75 * edge
    idx = np.zeros((H, W), int); hgt = np.zeros((H, W)); flw = np.zeros((H, W), int)
    for k, mname in enumerate(names):
        m = lab == k
        if not m.any():
            continue
        kind = spec['kinds'][mname]
        if kind == 'cobble':
            r = _cobble(H, W, m, ramps[mname], rng, spec.get('cobble_size', 7.0))
            if r:
                idx[m], hgt[m] = r[0][m], r[1][m]
        elif kind == 'grass':
            i, h, f = _grass(H, W, m, rng, spec.get('tufts', 0.012), spec.get('flowers', 0.0), edge)
            idx[m], hgt[m] = i[m], h[m]; flw[m] = f[m]
        elif kind == 'soil':
            i, h = _soil(H, W, m, rng, spec.get('pebbles', 0.004))
            idx[m], hgt[m] = i[m], h[m]
        elif kind == 'water':
            v = vnoise(H, W, 40, rng, 2)
            i = quant(v, 3, [0.45, 0.8]) + 1
            # horizontal glints
            gl = (rng.random((H, W)) < 0.004)
            gl = ndi.binary_dilation(gl, np.ones((1, 4), bool))
            i[gl] = 4
            idx[m] = i[m]; hgt[m] = -1.0
    # border shading: the lower material gets a dark pixel row under a higher one (grass lip over dirt etc.)
    order = spec.get('height_order', {})
    lv = np.vectorize(lambda k: order.get(names[k], 0))(lab)
    up = np.roll(lv, 1, 0)
    lip = (up > lv)
    idx[lip] = np.maximum(idx[lip] - 2, 0)
    hgt += lv * 1.5
    rgb = np.zeros((H, W, 3), np.uint8)
    for k, mname in enumerate(names):
        m = lab == k
        rgb[m] = np.array(ramps[mname])[np.clip(idx[m], 0, 5)]
    fc = spec.get('flower_cols', ['#e8d8a8', '#c86a8a', '#8ab0e0'])
    from shade import hexc
    for c in (1, 2, 3):
        rgb[flw == c] = hexc(fc[c - 1])
    for dec in spec.get('decals', []):
        dec(rgb, hgt, lab, names, ramps, rng)
    return dict(albedo=rgb, height=hgt, lab=lab, names=names, idx=idx, ramps=ramps)


def normal_from_height(h, strength=1.2):
    gy, gx = np.gradient(ndi.gaussian_filter(h, 0.6))
    n = np.dstack([-gx * strength, gy * strength, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)
