"""Round 3 ground painter, hand-pixel style: calm grass with blade tufts, clover and flower clusters; soft dirt
paths with pebbles and a raised grass lip; a flagstone plaza laid in courses (no crazy paving).
paint(spec) -> dict(albedo, height) like ground.paint; spec keys: size, seed, layers [(kind, mask fn / shape)], ..."""
import numpy as np
from scipy import ndimage as ndi
import pix as X
from pix import ramp, noise
from ground import shape_mask, ragged

TUFTS = [  # '1' dark blade base, '2' mid, '3' light tip
    ['3.3', '1.1'],
    ['.3.', '3.3', '1.1'],
    ['3..3', '.13.', '.11.'],
    ['.3', '31', '1.'],
    ['3.', '13', '.1'],
    ['.3.3.', '31.13', '.1.1.'],
]


def _bands(H, W, seed, scale, cuts, fine=0.3):
    v = noise(H, W, scale, seed, 3) * (1 - fine) + noise(H, W, 3, seed + 1, 1) * fine
    idx = np.digitize(v, cuts)
    return X._clean(idx, np.ones((H, W), bool), 3)


def grass(H, W, mask, seed, edge, base_tone=3, tuft_density=0.035, flowers=0.004):
    rng = np.random.default_rng(seed)
    idx = _bands(H, W, seed, 52, [0.22, 0.74]) + base_tone - 1       # 3 soft tone fields (dark one rare)
    hgt = np.zeros((H, W))
    # blade tufts, more at the edges of the view than in the calm middle
    ys, xs = np.nonzero(mask)
    n = int(len(ys) * tuft_density)
    pick = rng.integers(0, len(ys), n) if len(ys) else []
    for p in pick:
        y, x = ys[p], xs[p]
        if rng.random() > 0.35 + 0.65 * edge[y, x]:
            continue
        st = TUFTS[rng.integers(len(TUFTS))]
        hh = len(st)
        for j, row in enumerate(st):
            for i, ch in enumerate(row):
                if ch == '.':
                    continue
                yy, xx = y + j - hh + 1, x + i - len(row) // 2
                if 0 <= yy < H and 0 <= xx < W and mask[yy, xx]:
                    b = idx[yy, xx]
                    idx[yy, xx] = {'1': b - 1, '2': b, '3': b + 1}[ch]
                    hgt[yy, xx] += 0.4 if ch == '3' else 0.1
    # clover patches: little round leaf groups a tone lighter with a dark dot under
    for _ in range(int(len(ys) * 0.0012)):
        p = rng.integers(len(ys)); y, x = ys[p], xs[p]
        if rng.random() > edge[y, x]:
            continue
        for _k in range(rng.integers(3, 7)):
            yy, xx = y + rng.integers(-3, 4), x + rng.integers(-4, 5)
            for dy, dx, d in ((0, 0, 1), (0, 1, 1), (1, 0, -1), (1, 1, -1)):
                if 0 <= yy + dy < H and 0 <= xx + dx < W and mask[yy + dy, xx + dx]:
                    idx[yy + dy, xx + dx] = idx[yy + dy, xx + dx] + d
    fl = np.zeros((H, W), int)
    for _ in range(int(len(ys) * flowers * 0.25)):
        p = rng.integers(len(ys)); y, x = ys[p], xs[p]
        if rng.random() > edge[y, x] ** 1.5:
            continue
        c = rng.integers(1, 4)
        for _k in range(rng.integers(4, 10)):
            yy, xx = y + rng.integers(-2, 3), x + rng.integers(-3, 4)
            if 0 < yy < H - 1 and 0 < xx < W - 1 and mask[yy, xx]:
                fl[yy, xx] = c
                fl[yy + 1, xx] = -1    # dark stem / shadow pixel under the bloom
    return idx, hgt, fl


def dirt(H, W, mask, seed, worn=None):
    rng = np.random.default_rng(seed)
    idx = _bands(H, W, seed + 5, 30, [0.3, 0.72], 0.35) + 2
    if worn is not None:
        idx = idx + (worn > 0.6)
    hgt = np.zeros((H, W))
    ys, xs = np.nonzero(mask)
    for _ in range(int(len(ys) * 0.006)):
        p = rng.integers(len(ys)); y, x = ys[p], xs[p]
        w = rng.integers(1, 4)
        for i in range(w):
            if 0 <= y < H - 1 and 0 <= x + i < W:
                idx[y, x + i] = 5; idx[y + 1, x + i] = 1; hgt[y, x + i] += 0.6
    return idx, hgt


def flags(H, W, mask, seed, row=11, wmin=12, wmax=22, centre=None):
    """flagstones in courses seen from above; returns tone idx (7-ramp), height, gap mask"""
    rng = np.random.default_rng(seed)
    idx = np.full((H, W), 3.0); hgt = np.zeros((H, W)); gap = np.zeros((H, W), bool)
    ys = np.nonzero(mask)[0]
    for y in range(ys.min() - 1, ys.max() + row, row):
        x = -rng.integers(0, wmax)
        while x < W:
            sw = int(rng.integers(wmin, wmax + 1))
            v = rng.uniform(-0.35, 0.35)
            sl = (slice(y, y + row), slice(max(x, 0), max(x + sw, 0)))
            idx[sl] = 3 + v
            hgt[sl] = 1.0
            yt = y
            if 0 <= yt < H:
                idx[yt, max(x, 0):max(x + sw - 1, 0)] = 4 + v           # lit top edge
            if 0 <= y + row - 2 < H:
                idx[y + row - 2, max(x + 1, 0):max(x + sw - 1, 0)] = 2.4 + v   # shade low edge
            if 0 <= x + sw - 2 < W:
                idx[y:y + row - 1, x + sw - 2] = np.minimum(idx[y:y + row - 1, x + sw - 2], 2.6 + v)
            if 0 <= y + row - 1 < H:
                gap[y + row - 1, max(x, 0):max(x + sw, 0)] = True
            if 0 <= x + sw - 1 < W:
                gap[y:y + row, x + sw - 1] = True
            # a crack or a chip now and then
            if rng.random() < 0.16:
                cx_, cy_ = x + rng.integers(2, max(sw - 2, 3)), y + rng.integers(2, row - 2)
                for k in range(rng.integers(2, 5)):
                    if 0 <= cy_ + k // 2 < H and 0 <= cx_ + k < W:
                        idx[cy_ + k // 2, cx_ + k] = 1.6
            x += sw
    idx[gap] = 1.4
    hgt[gap] = 0
    return curb(idx, hgt, gap, mask, rng)


def curb(idx, hgt, gap, mask, rng):
    """a ring of darker set stones round a paved edge"""
    H, W = mask.shape
    inner = ndi.binary_erosion(mask, np.ones((7, 7), bool))
    curb = mask & ~inner
    k = (np.arange(W)[None, :] + 3 * (np.arange(H)[:, None] // 4)) // 5
    cv = rng.uniform(-0.3, 0.3, k.max() + 2)[k]
    idx[curb] = (2.6 + cv)[curb]
    ring_in = curb & ndi.binary_dilation(inner)
    idx[ring_in] = 1.2
    split = curb & ((np.arange(W)[None, :] + 3 * (np.arange(H)[:, None] // 4)) % 5 == 0)
    idx[split] = 1.4
    top = curb & ~np.roll(curb, 1, 0)
    idx[top & ~split] = 3.8
    gap |= ring_in
    return idx, hgt, gap


def paint(spec):
    W, H = spec['size']
    seed = spec.get('seed', 1)
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:H, 0:W]
    cx, cy = spec.get('calm', (W / 2, H / 2)); rx, ry = spec.get('calm_r', (W * 0.3, H * 0.3))
    edge = np.clip((np.hypot((xx - cx) / rx, (yy - cy) / ry) - 0.8) / 1.0, 0, 1)
    mats = {k: ramp(v, 7) for k, v in spec['mats'].items()}
    lab = np.zeros((H, W), int)
    names = list(spec['mats'])
    for L in spec['layers']:
        m = shape_mask(H, W, L['shape'], rng, L.get('warp', 0))
        if L.get('ragged', True):
            m = ragged(m, rng)
        lab[m] = names.index(L['mat'])
    rgb = np.zeros((H, W, 3)); hgt = np.zeros((H, W))
    kinds = spec['kinds']
    out_idx = np.zeros((H, W))
    gaps = np.zeros((H, W), bool)
    for k, nm in enumerate(names):
        m = lab == k
        if not m.any():
            continue
        kind = kinds[nm]
        if kind == 'grass':
            i, h, fl = grass(H, W, m, seed + k, edge, spec.get('grass_tone', 3), spec.get('tufts', 0.035), spec.get('flowers', 0.004))
        elif kind == 'dirt':
            worn = noise(H, W, 14, seed + 40, 2)
            i, h = dirt(H, W, m, seed + k, worn)
            fl = None
        elif kind == 'flags':
            i, h, g = flags(H, W, m, seed + k, spec.get('flag_row', 11))
            gaps |= g & m
            fl = None
        elif kind == 'rings':
            pc = spec.get('plaza', (cx, cy, 1.7))
            i, h, g = ring_plaza(H, W, m, seed + k, pc[0], pc[1], pc[2])
            i, h, g = curb(i, h, g, m, np.random.default_rng(seed + 99))
            gaps |= g & m
            fl = None
        R = np.array(mats[nm])
        ii = np.clip(np.floor(i + 0.5), 0, 6).astype(int)
        rgb[m] = R[ii[m]]; hgt[m] = h[m] + spec.get('height', {}).get(nm, 0)
        out_idx[m] = ii[m]
        if fl is not None:
            fc = [None, '#f2ecd8', '#f0c448', '#e07a9a']
            for c_ in (1, 2, 3):
                mm = m & (fl == c_)
                rgb[mm] = X.hexc(fc[c_])
            mm = m & (fl == -1)
            rgb[mm] = R[1]
    # raised grass over paths / plaza: a dark lip row under the grass edge + blades hanging over it
    order = spec.get('height', {})
    lv = np.vectorize(lambda k: order.get(names[k], 0))(lab)
    lip = (np.roll(lv, 1, 0) > lv)
    lip2 = (np.roll(lv, 2, 0) > lv) & ~lip
    rgb[lip] = rgb[lip] * 0.55
    rgb[lip2] = rgb[lip2] * 0.82
    # grass blades spilling over the edge: 1-2 px tips pointing down
    over = lip & (rng.random((H, W)) < 0.35)
    src = np.roll(rgb, 1, 0)
    rgb[over] = src[over] * 1.05
    # weeds in flagstone gaps
    if gaps.any() and 'grass' in mats:
        G = np.array(mats[[n for n in names if kinds[n] == 'grass'][0]])
        wd = gaps & (noise(H, W, 7, seed + 77, 2) > 0.6) & (rng.random((H, W)) < 0.6) & (edge > 0.05)
        rgb[wd] = G[3]
        wd2 = np.roll(wd, -1, 0) & (rng.random((H, W)) < 0.4)
        rgb[wd2] = G[4]
    for dec in spec.get('decals', []):
        dec(rgb, hgt, lab, names, mats, rng)
    return dict(albedo=np.clip(rgb, 0, 255).astype(np.uint8), height=hgt, lab=lab, names=names)


def tiles_from_ids(ids, mask, seed, var=0.35, base=3.0):
    """shade any stone-id field: lit top edge, shaded low edge, dark joints, per-stone tone"""
    rng = np.random.default_rng(seed)
    H, W = ids.shape
    u = np.unique(ids)
    lut = dict(zip(u.tolist(), rng.uniform(-var, var, len(u))))
    v = np.vectorize(lut.get)(ids)
    idx = base + v
    dn = np.roll(ids, -1, 0) != ids
    rt = np.roll(ids, -1, 1) != ids
    up = np.roll(ids, 1, 0) != ids
    lf = np.roll(ids, 1, 1) != ids
    idx = np.where(up | lf, base + 1.0 + v, idx)
    near_dn = np.roll(dn, 1, 0) & ~dn
    idx = np.where(near_dn & ~up, base - 0.6 + v, idx)
    gap = (dn | rt) & mask
    idx = np.where(gap, 1.3, idx)
    hgt = np.where(gap, 0, 1.0)
    return idx, hgt, gap


def ring_plaza(H, W, mask, seed, cx, cy, ry_scale, ringw=8.0, seglen=13.0):
    yy, xx = np.mgrid[0:H, 0:W]
    dx = xx + 0.5 - cx; dy = (yy + 0.5 - cy) * ry_scale
    r = np.hypot(dx, dy); a = np.arctan2(dy, dx)
    ring = np.floor(r / ringw).astype(int)
    rng = np.random.default_rng(seed)
    off = rng.uniform(0, 1, ring.max() + 2)[ring]
    circ = 2 * np.pi * (ring + 0.5) * ringw
    nseg = np.maximum(np.round(circ / seglen), 6)
    seg = np.floor(((a + np.pi) / (2 * np.pi) * nseg + off) % nseg).astype(int)
    ids = ring * 4096 + seg
    idx, hgt, gap = tiles_from_ids(ids, mask, seed)
    # a few cracked / chipped setts
    cr = mask & (rng.random((H, W)) < 0.004)
    idx[cr] = 1.8
    return idx, hgt, gap
