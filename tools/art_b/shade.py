"""Turn render buffers into pixel art in several styles + normal map."""
import numpy as np
from PIL import Image

# ---------------------------------------------------------------- colour (OKLab)
def _lin(c):
    c = np.asarray(c, float) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

def _srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055) * 255

def to_oklch(rgb):
    r, g, b = _lin(rgb)
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l, m, s = np.cbrt([l, m, s])
    L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    bb = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return L, np.hypot(a, bb), np.degrees(np.arctan2(bb, a)) % 360

def from_oklch(L, C, h):
    a = C * np.cos(np.radians(h)); b = C * np.sin(np.radians(h))
    l = L + 0.3963377774 * a + 0.2158037573 * b
    m = L - 0.1055613458 * a - 0.0638541728 * b
    s = L - 0.0894841775 * a - 1.2914855480 * b
    l, m, s = l ** 3, m ** 3, s ** 3
    r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
    g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
    bb = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    return tuple(int(round(x)) for x in _srgb(np.array([r, g, bb])))

def hexc(h):
    h = h.lstrip('#'); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

def _hue_toward(h, target, amt):
    d = ((target - h + 180) % 360) - 180
    return (h + d * amt) % 360

def ramp(base, n=6, spread=0.34, shadow_hue=285, light_hue=85, hue_amt=0.35, chroma_lift=0.25):
    """hue-shifted ramp dark->light around base colour. base sits at index ~n*0.55"""
    L0, C0, h0 = to_oklch(hexc(base) if isinstance(base, str) else base)
    out = []
    mid = (n - 1) * 0.58
    for i in range(n):
        t = (i - mid) / max(mid, n - 1 - mid)  # -1..1
        L = np.clip(L0 + t * spread * (1.0 if t < 0 else 0.75), 0.08, 0.97)
        if t < 0:
            h = _hue_toward(h0, shadow_hue, -t * hue_amt)
            C = C0 * (1 + (-t) * chroma_lift) if C0 > 0.02 else C0
        else:
            h = _hue_toward(h0, light_hue, t * hue_amt * 0.45)
            C = C0 * (1 - t * 0.25)
        out.append(from_oklch(L, C, h))
    return out

def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))

# ---------------------------------------------------------------- styles
STYLES = {
    # Lush: Sea-of-Stars-like. many tones, soft wrap light, coloured sel-out outline, cool rim light, AO
    'lush':   dict(tones=6, wrap=0.45, key=0.72, amb=0.30, ao=1.0, outline='selout', inner=True, rim=0.55,
                   spread=0.36, hue_amt=0.42, bands_soft=True, spec=True),
    # Bold cel: 3 tones, hard terminator, thick near-black outline, flat and very readable
    'cel':    dict(tones=3, wrap=0.05, key=0.85, amb=0.22, ao=0.35, outline='dark', inner=True, rim=0.0,
                   spread=0.30, hue_amt=0.30, bands_soft=False, spec=False),
    # Soft painted: no outline at all, 8 tones, gentle light, strong AO; silhouettes held by value contrast
    'painted': dict(tones=8, wrap=0.70, key=0.60, amb=0.38, ao=1.3, outline='none', inner=False, rim=0.35,
                   spread=0.40, hue_amt=0.50, bands_soft=True, spec=True),
    # Dramatic: strong low key light, deep violet shadows, hot rim from behind, dark coloured outline
    'dramatic': dict(tones=5, wrap=0.15, key=1.0, amb=0.12, ao=1.0, outline='colour', inner=True, rim=0.9,
                   spread=0.50, hue_amt=0.70, bands_soft=False, spec=True, rimcol='#ffcf7a',
                   light=(-0.85, 0.45, -0.15), rimw=2),
    # Classic 16-bit: smaller sprite, 4 tones, black-ish outline, flat
    'retro':  dict(tones=4, wrap=0.2, key=0.8, amb=0.25, ao=0.6, outline='dark', inner=False, rim=0.0,
                   spread=0.34, hue_amt=0.30, bands_soft=False, spec=False, scale=0.8),
}

KEY = np.array([-0.55, 0.75, 0.45])     # camera space-ish: from upper left, toward viewer
KEY = KEY / np.linalg.norm(KEY)


def shade(buf, mats: dict, style='lush', light=None, flat=False):
    """mats: name -> dict(base=hex, n=?, spec=bool, emit=bool, ramp=list?)"""
    S = STYLES[style]
    H, W = buf['hit'].shape
    hit = buf['hit']; nc = buf['ncam']; ao = buf['ao']; mat = buf['mat']
    img = np.zeros((H, W, 4), np.uint8)
    tones = S['tones']
    ramps = {}
    for name, md in mats.items():
        if 'ramp' in md:
            ramps[name] = [hexc(c) for c in md['ramp']]
        else:
            ramps[name] = ramp(md['base'], n=tones + 1, spread=S['spread'] * md.get('spread', 1.0),
                               hue_amt=S['hue_amt'])
    if light is None:
        light = S.get('light', KEY)
    L = np.asarray(light, float); L = L / np.linalg.norm(L)
    ndl = (nc @ L)
    lam = np.clip((ndl + S['wrap']) / (1 + S['wrap']), 0, 1)
    sky = np.clip(nc[..., 1] * 0.5 + 0.5, 0, 1)
    v = S['amb'] * (0.6 + 0.4 * sky) + S['key'] * lam
    aot = 1 - (1 - ao) * S['ao']
    v = v * np.clip(aot, 0, 1)
    if flat:  # albedo for dynamic lighting: mostly AO, gentle form
        v = 0.55 + 0.25 * sky - 0.1 + 0.25 * (aot - 1) + 0.12 * lam
    v = np.clip(v, 0, 1)
    v = _blur_same(v, mat, hit)
    idx = np.zeros((H, W), int)
    # band quantize; idx 0 reserved for outline darkest
    q = v * tones
    if S['bands_soft']:
        q = q + 0.0
    idx = np.clip(np.floor(q).astype(int), 0, tones - 1) + 1
    # cleanup isolated pixels (per material)
    idx = _clean(idx, mat, hit)
    # specular
    if S['spec']:
        Hh = L + np.array([0, 0, 1.0]); Hh /= np.linalg.norm(Hh)
        sp = (nc @ Hh)
        for name, md in mats.items():
            if md.get('spec'):
                m = (mat == name) & hit & (sp > md.get('spec_t', 0.93))
                idx[m] = tones  # top
    out_rgb = np.zeros((H, W, 3), np.uint8)
    for name, r in ramps.items():
        m = (mat == name) & hit
        if not m.any():
            continue
        md = mats[name]
        if md.get('emit'):
            ii = np.clip(idx + 1, 1, tones)
        else:
            ii = idx
        rr = np.array(r)
        out_rgb[m] = rr[np.clip(ii[m], 0, len(r) - 1)]
    # unknown materials -> magenta to catch bugs
    known = np.isin(mat, list(mats.keys()))
    out_rgb[hit & ~known] = (255, 0, 255)
    alpha = hit.copy()
    # inner contact lines: farther pixel next to a much closer pixel gets darkened
    if S['inner']:
        dep = np.where(hit, buf['depth'], np.inf)
        dark = np.zeros_like(hit)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            nb = _shift(dep, dy, dx)
            dark |= hit & np.isfinite(nb) & (dep - nb > 2.2)
        for name, r in ramps.items():
            m = dark & (mat == name)
            ii = np.clip(idx - 2, 0, len(r) - 1)
            out_rgb[m] = np.array(r)[ii[m]]
    # rim light: silhouette pixels facing away from key
    if S['rim'] > 0:
        edge = hit & ~_erode(hit)
        if S.get('rimw', 1) == 2:
            edge = hit & ~_erode(_erode(hit))
            away = (nc[..., 0] * L[0] + nc[..., 1] * L[1]) > 0.25
        else:
            away = (nc[..., 0] * L[0] + nc[..., 1] * L[1]) < -0.15
        rc = hexc(S.get('rimcol', '#bfe6ff'))
        m = edge & away & (nc[..., 2] < 0.75)
        out_rgb[m] = (out_rgb[m] * (1 - S['rim']) + np.array(rc) * S['rim']).astype(np.uint8)
    # outlines
    if S['outline'] != 'none':
        ring = _dilate(hit) & ~hit
        # pick neighbour material/idx for colour
        nmat = np.full((H, W), '', object); nidx = np.zeros((H, W), int)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            sm = _shift(mat, dy, dx); si = _shift(idx, dy, dx)
            sh = _shift(hit, dy, dx)
            take = ring & sh & (nmat == '')
            nmat[take] = sm[take]; nidx[take] = si[take]
        for y, x in zip(*np.nonzero(ring)):
            name = nmat[y, x]
            r = ramps.get(name, [(40, 20, 50)] * (tones + 1))
            if S['outline'] == 'dark':
                c = (28, 20, 34)
            elif S['outline'] == 'colour':
                c = mix(r[0], (20, 8, 40), 0.45)
            else:  # selout: lit side lighter outline
                c = mix(r[0], (24, 12, 38), 0.35)
                if nidx[y, x] >= tones - 1:
                    c = mix(r[1], r[0], 0.3)
            out_rgb[y, x] = c
        alpha = alpha | ring
        if S['outline'] == 'dark':  # thick outline: inner dark on separations too
            pass
    img[..., :3] = out_rgb
    img[..., 3] = alpha * 255
    return Image.fromarray(img, 'RGBA')


def normal_map(buf):
    hit = buf['hit']; nc = buf['ncam'].copy()
    ring = _dilate(hit) & ~hit
    # outline pixels borrow outward normal from neighbour
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        sn = _shift(nc, dy, dx); sh = _shift(hit, dy, dx)
        take = ring & sh & (np.abs(nc).sum(-1) == 0)
        nc[take] = sn[take]
    m = hit | ring
    rgb = np.where(m[..., None], (nc * 0.5 + 0.5) * 255, np.array([128, 128, 255]))
    a = m * 255
    return Image.fromarray(np.dstack([rgb, a]).astype(np.uint8), 'RGBA')


def _erode(m):
    r = m.copy()
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        r &= _shift(m, dy, dx)
    return r

def _dilate(m):
    r = m.copy()
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        r |= _shift(m, dy, dx)
    return r

def _clean(idx, mat, hit):
    out = idx.copy()
    H, W = idx.shape
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if not hit[y, x]:
                continue
            same = 0; vals = []
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                yy, xx = y + dy, x + dx
                if hit[yy, xx] and mat[yy, xx] == mat[y, x]:
                    vals.append(idx[yy, xx])
                    if idx[yy, xx] == idx[y, x]:
                        same += 1
            if same == 0 and len(vals) >= 3:
                out[y, x] = max(set(vals), key=vals.count)
    return out


def _blur_same(v, mat, hit):
    acc = v * 2.0; w = np.full(v.shape, 2.0)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        sv = _shift(v, dy, dx); sm = _shift(mat, dy, dx)
        ok = (sm == mat) & hit
        acc += np.where(ok, sv, 0); w += ok
    return acc / w


def _shift(a, dy, dx):
    out = np.zeros_like(a)
    if a.dtype == object:
        out[...] = ''
    elif a.dtype.kind == 'f':
        out[...] = np.inf if a.ndim == 2 and a is not None and np.isinf(a).any() else 0
    H, W = a.shape[:2]
    ys = slice(max(dy, 0), H + min(dy, 0)); yd = slice(max(-dy, 0), H + min(-dy, 0))
    xs = slice(max(dx, 0), W + min(dx, 0)); xd = slice(max(-dx, 0), W + min(-dx, 0))
    out[ys, xs] = a[yd, xd]
    return out
