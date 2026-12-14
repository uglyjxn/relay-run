"""Hand-pixel painter (round 3). Props are drawn as 2D pixel art in screen space (front walls face the viewer, roofs
and tops seen from above), the way a pixel artist builds them: flat faces with hand-picked tones, clusters, 1 px
highlight and seam lines, a dark coloured outline. No 3D render, so nothing reads as a 3D model.
Every part also writes a normal (green = screen up) and an emission value, so Godot can still light the sprite.

Canvas.part(mask, ramp, tone=..., normal=...) is the one drawing call; tone is a float array or number on the ramp
(0 = darkest). Helpers make masks (ellipse, poly, rect) and tone fields (sphere / cylinder shading, noise)."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from hibit import hb_ramp
from shade import hexc

LOOK = 'hades'
L3 = np.array([-0.5, 0.55, 0.67]); L3 = L3 / np.linalg.norm(L3)     # baked key light: upper left, toward viewer
INK = np.array([22, 12, 24], float)


def ramp(base, n=7, spread=1.0):
    """n tones dark -> light, base at index 3. Hand-picked style hue shift: shadows turn a little toward
    violet / crimson (never through green), lights toward warm yellow; shadows keep their saturation."""
    from shade import to_oklch, from_oklch
    L0, C0, h0 = to_oklch(hexc(base) if isinstance(base, str) else base)
    out = []
    mid = 3.0
    for i in range(n):
        t = (i - mid) / (mid if i < mid else max(n - 1 - mid, 1))
        L = np.clip(L0 + t * spread * (0.30 if t < 0 else 0.22) - 0.03, 0.06, 0.97)
        if t < 0:
            # warm hues (reds .. yellows, h < 110) rotate DOWN toward crimson; cool ones rotate up toward violet
            dh = -38 if (h0 < 110 or h0 > 330) else 30
            h = h0 + dh * -t * 0.8
            C = C0 * (1 + 0.10 * -t) if C0 > 0.02 else 0.02 + 0.01 * -t
            if C0 <= 0.02:
                h = 285
        else:
            target = 95
            d = ((target - h0 + 180) % 360) - 180
            h = h0 + d * t * 0.22
            C = C0 * (1 - 0.18 * t) if C0 > 0.02 else 0.015 + 0.01 * t
            if C0 <= 0.02:
                h = 80
        out.append(np.array(from_oklch(L, C, h % 360), float))
    return out


# ---------------------------------------------------------------- masks
def ellipse(W, H, cx, cy, rx, ry):
    yy, xx = np.mgrid[0:H, 0:W]
    return ((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2 <= 1.0


def poly(W, H, pts):
    im = Image.new('L', (W, H), 0)
    ImageDraw.Draw(im).polygon([(float(x), float(y)) for x, y in pts], fill=255)
    return np.array(im) > 0


def rect(W, H, x0, y0, x1, y1):
    m = np.zeros((H, W), bool)
    m[max(0, int(y0)):max(0, int(y1)), max(0, int(x0)):max(0, int(x1))] = True
    return m


def line(W, H, pts, width=1):
    im = Image.new('L', (W, H), 0)
    ImageDraw.Draw(im).line([(float(x), float(y)) for x, y in pts], fill=255, width=width)
    return np.array(im) > 0


def noise(H, W, scale, seed, octaves=2):
    rng = np.random.default_rng(seed)
    out = np.zeros((H, W)); amp = 1.0; tot = 0
    for o in range(octaves):
        s = max(scale / (2 ** o), 1)
        gh, gw = int(H / s) + 3, int(W / s) + 3
        g = rng.random((gh, gw))
        z = ndi.zoom(g, s, order=3)[:H, :W]
        if z.shape != (H, W):
            z = np.pad(z, ((0, H - z.shape[0]), (0, W - z.shape[1])), mode='edge')
        out += z * amp; tot += amp; amp *= 0.5
    out /= tot
    return (out - out.min()) / max(out.max() - out.min(), 1e-6)


# ---------------------------------------------------------------- shading fields
def sphere(W, H, cx, cy, rx, ry):
    """normal field of an ellipsoid bulge; returns (normal HxWx3, lambert HxW)"""
    yy, xx = np.mgrid[0:H, 0:W]
    nx = (xx + 0.5 - cx) / rx; ny = -(yy + 0.5 - cy) / ry
    r2 = np.clip(nx ** 2 + ny ** 2, 0, 1)
    nz = np.sqrt(1 - r2)
    n = np.dstack([nx, ny, nz]); n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6)
    return n, n @ L3


def cyl_v(W, H, cx, rx, face_y=-0.45):
    """upright cylinder seen from the front (barrels, towers): normal turns with x"""
    yy, xx = np.mgrid[0:H, 0:W]
    nx = np.clip((xx + 0.5 - cx) / rx, -1, 1)
    nz = np.sqrt(1 - nx ** 2)
    n = np.dstack([nx, np.full_like(nx, face_y), nz]); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n, n @ L3


def ellipse_cap(W, H, cx, cy, r, off=0.38):
    """1 on the upper-left cap of a round cluster (the part a pixel artist lights), 0 elsewhere"""
    yy, xx = np.mgrid[0:H, 0:W]
    inner = ((xx + 0.5 - cx + r * off * 0.6) / (r * 0.78)) ** 2 + ((yy + 0.5 - cy + r * off) / (r * 0.62)) ** 2 <= 1
    return inner.astype(float)


def flat(nx, ny, nz):
    v = np.array([nx, ny, nz], float); v /= np.linalg.norm(v)
    return v, float(v @ L3)


UP = flat(0, 0.35, 1)          # tops, ground-like faces (lit)
SOUTH = flat(0, -0.75, 0.66)   # front walls
EAST = flat(0.8, -0.3, 0.5)    # right-hand walls (shade side)
WEST = flat(-0.8, -0.3, 0.5)   # left-hand walls (lit side)
ROOF = flat(0, 0.15, 1)        # roof slope facing the viewer


class Canvas:
    def __init__(s, W, H):
        s.W, s.H = W, H
        s.rgb = np.zeros((H, W, 3), float)
        s.a = np.zeros((H, W), bool)
        s.n = np.zeros((H, W, 3), float); s.n[..., 2] = 1
        s.e = np.zeros((H, W), float)
        s.pid = np.zeros((H, W), int)       # part id (inner outlines between parts that ask for one)
        s.ink = np.zeros((H, W), bool)      # pixels that are drawn lines (kept by cleanup)
        s._pid = 0

    def m(s, kind, *a):
        return {'ellipse': ellipse, 'poly': poly, 'rect': rect, 'line': line}[kind](s.W, s.H, *a)

    def part(s, mask, rmp, tone, normal=None, emit=0.0, sep=False, clean=True, dither=None):
        """paint mask with ramp tones. tone: number or HxW float (0..len-1). normal: 3-vector or HxWx3.
        sep: dark 1 px line where this part sits over another part (separation line, drawn later)."""
        mask = mask & np.ones((s.H, s.W), bool)
        if not mask.any():
            return mask
        t = np.broadcast_to(np.asarray(tone, float), (s.H, s.W)).copy()
        if dither is not None:    # ordered 2x2 dither between bands on a few pixels only (soft cloth / fur)
            bay = np.array([[0.0, 0.5], [0.75, 0.25]])
            b = np.tile(bay, (s.H // 2 + 1, s.W // 2 + 1))[:s.H, :s.W]
            t = t + (b - 0.4) * dither
        idx = np.clip(np.floor(t + 0.5), 0, len(rmp) - 1).astype(int)
        if clean:
            idx = _clean(idx, mask)
        R = np.array(rmp)
        s._pid += 1
        if not hasattr(s, 'sep_mask'):
            s.sep_mask = np.zeros((s.H, s.W), bool)
        s.sep_mask &= ~mask
        if sep:
            # older parts right next to this one (above / beside it) get a dark separation line
            ring = ndi.binary_dilation(mask, np.ones((3, 3), bool)) & ~mask & s.a & (s.pid != 0)
            ys = np.nonzero(mask)[0]
            cy = ys.mean() + (ys.max() - ys.mean()) * 0.2
            ring &= np.arange(s.H)[:, None] < cy
            s.sep_mask |= ring
        s.rgb[mask] = R[idx[mask]]
        s.a |= mask
        if normal is not None:
            nv = np.asarray(normal, float)
            s.n[mask] = nv[mask] if nv.ndim == 3 else nv
        s.e[mask] = np.broadcast_to(np.asarray(emit, float), (s.H, s.W))[mask]
        s.pid[mask] = s._pid
        s.ink[mask] = False
        return mask

    def px(s, pts, col, emit=0.0, normal=None):
        """single pixels (hand-placed highlights, rivets, eyes); pts = list of (x, y) or a bool mask"""
        if isinstance(pts, np.ndarray):
            m = pts
        else:
            m = np.zeros((s.H, s.W), bool)
            for x, y in pts:
                if 0 <= int(y) < s.H and 0 <= int(x) < s.W:
                    m[int(y), int(x)] = True
        c = hexc(col) if isinstance(col, str) else np.asarray(col, float)
        s.rgb[m] = c; s.a |= m; s.e[m] = emit; s.ink[m] = True
        if normal is not None:
            s.n[m] = normal
        return m

    def darken(s, mask, f=0.7, toward=INK):
        m = mask & s.a
        s.rgb[m] = s.rgb[m] * f + toward * (1 - f) * 0.5
        s.ink[m] = True

    def lighten(s, mask, col, amt=0.5):
        m = mask & s.a
        s.rgb[m] = s.rgb[m] * (1 - amt) + np.asarray(hexc(col) if isinstance(col, str) else col, float) * amt

    def finish(s, outline=True, ink_mix=0.82, lit_soft=0.45):
        """separation lines, coloured outline (sel-out: lighter on the lit upper-left side), returns RGBA, normal, emit"""
        if hasattr(s, 'sep_mask'):
            m = s.sep_mask & s.a
            s.rgb[m] = s.rgb[m] * 0.62
        rgb, a = s.rgb.copy(), s.a.copy()
        n = s.n.copy()
        if outline:
            ring = ndi.binary_dilation(a, np.ones((3, 3), bool)) & ~a
            ring &= ~(ndi.binary_dilation(a, [[0, 1, 0], [1, 1, 1], [0, 1, 0]]) == 0)
            # colour: darkest neighbour colour mixed with ink
            acc = np.zeros_like(rgb); cnt = np.zeros(a.shape)
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                sa = np.roll(np.roll(a, dy, 0), dx, 1); sc = np.roll(np.roll(rgb, dy, 0), dx, 1)
                sn = np.roll(np.roll(n, dy, 0), dx, 1)
                take = ring & sa
                acc[take] += sc[take]; cnt[take] += 1
                n[take & ~a] = sn[take & ~a]
            oc = acc / np.maximum(cnt, 1)[..., None]
            yy, xx = np.mgrid[0:s.H, 0:s.W]
            below = np.roll(a, -1, 0) | np.roll(a, -1, 1)        # ring pixel above / left of the sprite = lit side
            mix = np.where(below & ~np.roll(a, 1, 0), ink_mix * (1 - lit_soft), ink_mix)
            col = oc * (1 - mix[..., None]) + INK * mix[..., None]
            rgb[ring] = col[ring]; a |= ring
        img = np.dstack([np.clip(rgb, 0, 255), a * 255.0]).astype(np.uint8)
        nimg = np.dstack([np.where(a[..., None], (n * 0.5 + 0.5) * 255, [128, 128, 255]), a * 255.0]).astype(np.uint8)
        em = (np.clip(s.e, 0, 1) * 255 * a).astype(np.uint8)
        return Image.fromarray(img, 'RGBA'), Image.fromarray(nimg, 'RGBA'), Image.fromarray(em, 'L')


def _clean(idx, mask, passes=2):
    """orphan pixels (no 4-neighbour with the same tone) take the most common neighbour tone"""
    H, W = idx.shape
    for _ in range(passes):
        nb = [np.roll(np.roll(idx, dy, 0), dx, 1) for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0))]
        nm = [np.roll(np.roll(mask, dy, 0), dx, 1) for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0))]
        same = np.zeros((H, W), bool)
        for a_, m_ in zip(nb, nm):
            same |= (a_ == idx) & m_
        orphan = mask & ~same
        if not orphan.any():
            break
        st = np.stack([np.where(m_, a_, -1) for a_, m_ in zip(nb, nm)], -1)
        best = np.full((H, W), -1)
        bc = np.zeros((H, W), int)
        for k in range(4):
            c = (st == st[..., k:k + 1]).sum(-1) * (st[..., k] >= 0)
            take = c > bc
            best[take] = st[..., k][take]; bc[take] = c[take]
        fix = orphan & (best >= 0)
        idx = idx.copy(); idx[fix] = best[fix]
    return idx


def lam_tone(lam, lo, hi, ao=None, bands=None):
    """map lambert (-1..1) to tone range lo..hi (hand-picked band count)"""
    t = np.clip((lam + 0.15) / 1.0, 0, 1)
    if bands:
        t = np.floor(t * bands) / max(bands - 1, 1)
        t = np.clip(t, 0, 1)
    v = lo + (hi - lo) * t
    if ao is not None:
        v = v - ao
    return v


def save(out_dir, key, canvas, foot, **kw):
    a, n, e = canvas.finish(**kw)
    arr = np.array(a)[..., 3] > 0
    ys, xs = np.nonzero(arr)
    x0, y0, x1, y1 = max(xs.min() - 1, 0), max(ys.min() - 1, 0), xs.max() + 2, ys.max() + 2
    a, n, e = [im.crop((x0, y0, x1, y1)) for im in (a, n, e)]
    a.save(f'{out_dir}/spr/{key}.png'); n.save(f'{out_dir}/spr/{key}_n.png')
    g = np.array(a).copy(); g[..., 3] = np.where(np.array(e) > 0, 255, 0)
    Image.fromarray(g, 'RGBA').save(f'{out_dir}/spr/{key}_g.png')
    lab, k = ndi.label(np.array(e) > 0)
    pts = [[float(c[1]), float(c[0])] for c in ndi.center_of_mass(lab > 0, lab, range(1, k + 1))] if k else []
    return dict(w=int(a.width), h=int(a.height), fx=float(foot[0] - x0), fy=float(foot[1] - y0), emit=bool(k), glow=pts)
