"""Map floors in style B (painted): ground + lane + props, 3 layers like the game (base, lamps, lanterns).
World is 640x360 units, one texel = 0.375 units -> 1707x960 texels (1 screen px at the 1708x960 window)."""
import numpy as np
from PIL import Image, ImageFilter
from shade import ramp, hexc, mix

T = 0.375                      # world units per texel
W, H = 1707, 960

# ---------------------------------------------------------------- noise
def vnoise(shape, cell, seed):
    rng = np.random.default_rng(seed)
    gh, gw = shape[0] // cell + 3, shape[1] // cell + 3
    g = rng.random((gh, gw))
    ys, xs = np.mgrid[0:shape[0], 0:shape[1]] / cell
    x0 = xs.astype(int); y0 = ys.astype(int); fx = xs - x0; fy = ys - y0
    fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
    a = g[y0, x0]; b = g[y0, x0 + 1]; c = g[y0 + 1, x0]; d = g[y0 + 1, x0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def fbm(shape, cell, seed, oct=4):
    out = np.zeros(shape); amp = 1.0; tot = 0
    for i in range(oct):
        out += vnoise(shape, max(1, int(cell / 2 ** i)), seed + i) * amp; tot += amp; amp *= 0.5
    return out / tot

# ---------------------------------------------------------------- lane coordinates
def lane_coords(lanes):
    """per texel: distance to the lane centre line (world units), distance along the lane, segment dir"""
    ys, xs = np.mgrid[0:H, 0:W]
    px = (xs + 0.5) * T; py = (ys + 0.5) * T
    best = np.full((H, W), 1e9); along = np.zeros((H, W)); side = np.zeros((H, W)); horiz = np.zeros((H, W), bool)
    for lane in lanes:
        acc = 0.0
        for a, b in zip(lane[:-1], lane[1:]):
            a = np.array(a, float); b = np.array(b, float)
            d = b - a; L = np.linalg.norm(d); u = d / L
            t = np.clip(((px - a[0]) * u[0] + (py - a[1]) * u[1]), 0, L)
            cx = a[0] + u[0] * t; cy = a[1] + u[1] * t
            dist = np.hypot(px - cx, py - cy)
            m = dist < best
            best = np.where(m, dist, best); along = np.where(m, acc + t, along)
            side = np.where(m, (px - cx) * -u[1] + (py - cy) * u[0], side)
            horiz = np.where(m, abs(u[0]) > 0.5, horiz)
            acc += L
    return best, along, side, horiz

def blur(a, r):
    k = np.exp(-np.arange(-2 * r, 2 * r + 1) ** 2 / (2 * r * r)); k /= k.sum()
    p = np.pad(a, 2 * r, mode='edge')
    p = sum(k[i] * p[:, i:i + a.shape[1]] for i in range(len(k)))[2 * r:-2 * r]
    p = np.pad(p, ((2 * r, 2 * r), (0, 0)), mode='edge')
    return sum(k[i] * p[i:i + a.shape[0]] for i in range(len(k)))

# ---------------------------------------------------------------- shading
KEY = np.array([-0.5, -0.65, 0.58]); KEY /= np.linalg.norm(KEY)   # light from top-left (screen y down)

def normals(h, strength):
    gy, gx = np.gradient(h * strength)
    n = np.dstack([-gx, -gy, np.ones_like(h)])
    return n / np.linalg.norm(n, axis=-1, keepdims=True)

def paint(labels, h, mats, strength=1.0, tones=8, var=None, ao=0.9, light=0.62, base_v=0.30, var_k=0.12, spread=0.30, flat=False):
    """labels: int array -> mats[i] = base colour. h = height. var = per-texel albedo shift (-1..1).
    flat=True: albedo for dynamic lights (no directional key, only AO and variation)"""
    n = normals(h, strength)
    lam = np.clip(n @ KEY, 0, 1)
    cav = blur(h, 3) - h
    if flat:
        v = 0.55 - np.clip(cav, 0, None) * ao * 0.7
    else:
        v = base_v + light * lam - np.clip(cav, 0, None) * ao
    if var is not None:
        v = v + var * var_k
    v = np.clip(v, 0, 0.999)
    out = np.zeros((H, W, 3), np.uint8)
    for i, base in enumerate(mats):
        m = labels == i
        if not m.any():
            continue
        r = np.array(ramp(base, n=tones, spread=spread, hue_amt=0.45))
        out[m] = r[np.clip((v[m] * tones).astype(int), 0, tones - 1)]
    return out, n

def voronoi(pts, aspect=1.0, region=None):
    """nearest + second nearest distance (texels) to jittered points, chunked for memory"""
    ys, xs = np.mgrid[0:H, 0:W]
    d1 = np.full((H, W), 1e9); d2 = np.full((H, W), 1e9); idx = np.zeros((H, W), int)
    for i, (x, y) in enumerate(pts):
        x0, x1 = int(max(0, x - 40)), int(min(W, x + 40)); y0, y1 = int(max(0, y - 40)), int(min(H, y + 40))
        if x0 >= x1 or y0 >= y1:
            continue
        dd = np.hypot(xs[y0:y1, x0:x1] - x, (ys[y0:y1, x0:x1] - y) * aspect)
        a1 = d1[y0:y1, x0:x1]; a2 = d2[y0:y1, x0:x1]; ai = idx[y0:y1, x0:x1]
        closer = dd < a1
        a2[:] = np.where(closer, a1, np.minimum(a2, dd)); ai[:] = np.where(closer, i, ai); a1[:] = np.where(closer, dd, a1)
    return d1, d2, idx

# ---------------------------------------------------------------- props (SDF sprites dropped onto the floor)
def place(base, sprite, wx, wy, anchor=0.92):
    """paste an RGBA sprite with its feet at world (wx, wy)"""
    im = Image.fromarray(base) if isinstance(base, np.ndarray) else base
    x = int(wx / T - sprite.width / 2); y = int(wy / T - sprite.height * anchor)
    im.alpha_composite(sprite, (x, y))
    return im

def glow_layer(points, color, radius, strength=1.0, core=False):
    """soft additive light pools (night layers): RGBA with alpha = light amount"""
    ys, xs = np.mgrid[0:H, 0:W]
    acc = np.zeros((H, W))
    for (wx, wy) in points:
        d = np.hypot(xs - wx / T, (ys - wy / T) * 1.25) / (radius / T)
        acc += np.clip(1 - d, 0, 1) ** 1.6
    acc = np.clip(acc * strength, 0, 1)
    # band it a little (painted look) but keep it soft
    acc = np.round(acc * 10) / 10
    c = np.array(hexc(color))
    rgb = np.broadcast_to(c, (H, W, 3)).copy()
    if core:  # bright bulb in the middle of each pool
        for (wx, wy) in points:
            m = np.hypot(xs - wx / T, ys - wy / T) < 2.2
            rgb[m] = (255, 248, 225); acc[m] = 1.0
    return Image.fromarray(np.dstack([rgb, (acc * 255)]).astype(np.uint8), 'RGBA')
