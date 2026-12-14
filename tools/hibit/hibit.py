"""Hi-bit pixel shading (2026-12-14 mock-ups, jan: "better pixel art, like Eastward / Owlboy").

Same SDF models as the style-B art (tools/art_b), but rendered at a chunky pixel size (1 art px = P screen px)
and shaded the way hand-made hi-bit pixel art is: few hard tone bands per material with a strong hue shift
(shadows to violet / teal, lights to warm yellow), a coloured 1 px outline that is darkest at the bottom and
lighter on the lit top-left side (sel-out), dark interior lines where parts overlap, a 1 px top rim and specular
pixels on metal, and orphan-pixel cleanup so every tone sits in clusters. Also writes a normal map and an
emission mask so Godot can light the sprites (CanvasTexture + Light2D).

Looks:
  'east'  warm, earthy, lower saturation, darker outline, soft wrap light (Eastward-like)
  'owl'   saturated, bright hue-shifted ramps, lighter coloured outline, rounder light (Owlboy-like)
"""
import numpy as np
from PIL import Image
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'art_b'))
from shade import to_oklch, from_oklch, hexc, mix, _shift, _dilate, _erode  # noqa: E402

LOOKS = {
    'east': dict(bands=3, wrap=0.30, key=0.95, amb=0.34, ao=1.3, hue_sh=0.40, hue_li=0.25, spread=0.50,
                 chroma=0.90, tones=[1, 2, 4], ink='#160e14', ink_mix=0.78, selout=0.35, rim=0.45, shadow_hue=265, light_hue=65),
    # Eastward drawing with a Hades tone: ink outline, deep cool shadows, warm gold lights, hot rim light, high contrast
    'hades': dict(bands=4, wrap=0.15, key=1.05, amb=0.16, ao=1.5, hue_sh=0.55, hue_li=0.30, spread=0.62,
                  chroma=1.0, tones=[1, 2, 3, 4], ink='#0a0610', ink_mix=0.88, selout=0.2, rim=0.0, shadow_hue=262, light_hue=58,
                  hot_rim='#ff8a4a', hot_rim_amt=0.55, dark_shift=0.05),
    'owl':  dict(bands=4, wrap=0.55, key=0.92, amb=0.38, ao=1.0, hue_sh=0.60, hue_li=0.35, spread=0.56,
                 chroma=1.10, ink='#2a1840', ink_mix=0.25, selout=0.90, rim=0.75, shadow_hue=290, light_hue=85),
}
KEY = np.array([-0.55, 0.72, 0.42]); KEY = KEY / np.linalg.norm(KEY)


def _toward(h, target, amt):
    d = ((target - h + 180) % 360) - 180
    return (h + d * amt) % 360


def hb_ramp(base, look, n=6, spread=1.0):
    """n tones dark->light, base at index 3 of 6. Strong hue shift like hand-picked pixel ramps."""
    S = LOOKS[look]
    L0, C0, h0 = to_oklch(hexc(base) if isinstance(base, str) else base)
    out = []
    mid = 3.0
    for i in range(n):
        t = (i - mid) / (mid if i < mid else max(n - 1 - mid, 1))   # -1 .. 1
        sp = S['spread'] * spread
        L = np.clip(L0 - S.get('dark_shift', 0) + t * sp * (0.62 if t < 0 else 0.42), 0.05, 0.97)
        if C0 > 0.025:
            if t < 0:
                h = _toward(h0, S['shadow_hue'], -t * S['hue_sh'])
                C = C0 * S['chroma'] * (1 + 0.15 * -t)
            else:
                h = _toward(h0, S['light_hue'], t * S['hue_li'])
                C = C0 * S['chroma'] * (1 - 0.30 * t)
        else:   # greys still get a little temperature
            h = S['shadow_hue'] if t < 0 else S['light_hue']
            C = 0.018 + 0.012 * abs(t)
        out.append(from_oklch(L, C, h))
    return out


def _clean(idx, mat, hit):
    """orphan cleanup, vectorised: a pixel whose tone none of its 4 same-material neighbours shares takes the
    most common neighbour tone (2 passes)"""
    for _ in range(2):
        H, W = idx.shape
        nb = []
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            si = _shift(idx, dy, dx); sm = _shift(mat, dy, dx); sh = _shift(hit, dy, dx)
            ok = sh & (sm == mat) & hit
            nb.append(np.where(ok, si, -1))
        nb = np.stack(nb, 0)
        valid = (nb >= 0).sum(0)
        same = (nb == idx[None]).sum(0)
        orphan = hit & (same == 0) & (valid >= 3)
        if not orphan.any():
            break
        # most common neighbour value
        best = np.full(idx.shape, -1); bestc = np.zeros(idx.shape, int)
        for k in range(4):
            c = (nb == nb[k][None]).sum(0) * (nb[k] >= 0)
            take = c > bestc
            best = np.where(take, nb[k], best); bestc = np.where(take, c, bestc)
        idx = np.where(orphan & (best >= 0), best, idx)
    return idx


CATS = {
    'wood': ('wood', 'plank', 'beam', 'door', 'staff', 'club', 'bark', 'haft', 'handle', 'pole', 'stick', 'keg', 'trimwood', 'table',
             'frame', 'box', 'crate', 'lid', 'sign'),
    'stone': ('stone', 'rock', 'brick', 'plinth', 'slab'),
    'metal': ('iron', 'steel', 'helm', 'hoop', 'plate', 'brass', 'bronze', 'copper', 'metal', 'cab', 'lock', 'bell', 'blade', 'hammer', 'rivet', 'spike'),
    'cloth': ('coat', 'robe', 'cloth', 'hat', 'scarf', 'banner', 'sack', 'pants', 'hood', 'cape', 'tabard', 'sash', 'shirt', 'vest', 'wrap',
              'flag', 'kite', 'tights', 'bag', 'pack', 'roof'),
    'hide': ('skin', 'hide', 'fur', 'belly', 'shell', 'body', 'sack', 'feather', 'wing'),
    'leather': ('leather', 'boot', 'belt', 'strap', 'glove'),
    'leaf': ('leaf', 'moss', 'ivy', 'bush'),
}


def _cat(name, md):
    if md.get('emit') or name in ('void', 'eye', 'eyehi', 'mouth', 'pupil'):
        return None
    for c, keys in CATS.items():
        if any(name.startswith(k) or name == k for k in keys):
            return c
    return None


def _hash(a, b, c):
    return np.modf(np.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453)[0] % 1.0


def detail(idx, buf, mat, hit, mats):
    """hand-pixel surface detail in art-pixel units (stable on the model): wood grain and knots, stone courses with
    chipped lit corners, rivets on metal, cloth fold lines and hem stitches, hide spots, leaf flecks. Lines darken one
    tone, flecks lighten one; nothing is drawn on 1-2 tone shadow pixels so silhouettes stay clean."""
    u = buf['pos'] * buf.get('scale', 1.0)
    x, y, z = u[..., 0], u[..., 1], u[..., 2]
    out = idx.copy()
    inner = hit & _erode(hit)
    for name, md in mats.items():
        c = _cat(name, md)
        if c is None:
            continue
        m = (mat == name) & inner
        if m.sum() < 12:
            continue
        dark = np.zeros_like(m); lite = np.zeros_like(m)
        if c == 'wood':
            g = (y * 0.9 + 0.8 * np.sin(x * 0.45 + z * 0.4) + 0.5 * np.sin((x - z) * 0.21)) / 2.6
            dark = (g % 1.0) < 0.22
            k = _hash(np.floor(x / 6), np.floor(y / 6), np.floor(z / 6)) < 0.08
            dark |= k & ((np.abs((x % 6) - 3) < 1) & (np.abs((y % 6) - 3) < 1))
        elif c == 'stone':
            row = np.floor(y / 4.0)
            col = (x + z + (row % 2) * 3.5) / 7.0
            dark = ((y % 4.0) < 0.9) | ((col % 1.0) < 0.12)
            lite = ((y % 4.0) >= 0.9) & ((y % 4.0) < 1.9) & ((col % 1.0) > 0.12) & ((col % 1.0) < 0.35) & \
                   (_hash(row, np.floor(col), 1.0) < 0.5)
        elif c == 'metal':
            cx = np.floor((x + z) / 5.0); cy = np.floor(y / 5.0)
            on = _hash(cx, cy, 2.0) < 0.35
            fx = ((x + z) % 5.0); fy = (y % 5.0)
            lite = on & (np.abs(fx - 2.5) < 0.7) & (np.abs(fy - 2.5) < 0.7)
            dark = on & (np.abs(fx - 2.5) < 0.7) & (np.abs(fy - 1.5) < 0.5)
        elif c == 'cloth':
            fold = ((x + z) * 0.28 + 0.6 * np.sin(y * 0.35 + x * 0.1)) % 1.0
            dark = fold < 0.12
            st = ((x + z) % 3.0 < 1.2) & (np.abs((y % 9.0) - 0.5) < 0.5)
            lite = st & ~dark
        elif c == 'hide':
            sp = _hash(np.floor(x / 4), np.floor(y / 4), np.floor(z / 4)) < 0.18
            dark = sp & ((x % 4.0) < 1.6) & ((y % 4.0) < 1.3)
        elif c == 'leather':
            dark = ((y % 5.0) < 0.7) & ((x + z) % 2.0 < 1.0)
        elif c == 'leaf':
            lite = (_hash(np.floor(x / 2), np.floor(y / 2), np.floor(z / 2)) < 0.14)
        d = m & dark & (idx >= 2) & (idx <= 4)
        l = m & lite & ~dark & (idx >= 2) & (idx <= 3)
        out[d] = idx[d] - 1
        out[l] = idx[l] + 1
    return out


def shade_hb(buf, mats: dict, look='east', light=None, flat_for_lights=False):
    """returns (albedo RGBA Image, normal RGBA Image, emit L Image)"""
    S = LOOKS[look]
    H, W = buf['hit'].shape
    hit = buf['hit']; nc = buf['ncam']; ao = buf['ao']; mat = buf['mat']
    ramps = {}
    for name, md in mats.items():
        if 'ramp' in md:
            r = [hexc(c) if isinstance(c, str) else tuple(c) for c in md['ramp']]
            while len(r) < 6:
                r = [r[0]] + r if len(r) % 2 else r + [r[-1]]
            ramps[name] = r[:6] if len(r) > 6 else r
        else:
            ramps[name] = hb_ramp(md['base'], look, 6, md.get('spread', 1.0))
    L = KEY if light is None else np.asarray(light, float) / np.linalg.norm(light)
    ndl = nc @ L
    lam = np.clip((ndl + S['wrap']) / (1 + S['wrap']), 0, 1)
    sky = np.clip(nc[..., 1] * 0.5 + 0.5, 0, 1)
    shw = buf.get('shadow', np.zeros((H, W)))
    lam = lam * (1 - 0.8 * np.clip(shw, 0, 1))
    v = S['amb'] * (0.5 + 0.5 * sky) + S['key'] * lam
    if flat_for_lights:   # sprite meant to be lit mostly by Godot lights: keep the form gentler
        v = 0.42 + 0.32 * lam + 0.12 * sky
    aot = np.clip(1 - (1 - ao) * S['ao'], 0, 1)
    v = np.clip(v * (0.35 + 0.65 * aot), 0, 1)
    bands = S['bands']
    tones = np.array(S.get('tones', list(range(1, bands + 1))))
    idx = tones[np.clip(np.floor(v * bands + 0.35).astype(int), 0, bands - 1)]   # band -> ramp index
    idx = _clean(idx, mat, hit)
    if 'pos' in buf and S.get('detail', True):
        idx = detail(idx, buf, mat, hit, mats)
    # specular pixels (index 5) on shiny materials, plus a 1 px rim along top edges facing the key light
    Hh = L + np.array([0, 0, 1.0]); Hh /= np.linalg.norm(Hh)
    sp = nc @ Hh
    for name, md in mats.items():
        if md.get('spec'):
            m = (mat == name) & hit & (sp > md.get('spec_t', 0.90))
            idx[m] = 5
    top_edge = hit & ~_shift(hit, 1, 0)     # nothing above
    lit_edge = top_edge & ((nc[..., 0] * L[0] + nc[..., 1] * L[1]) > 0.1)
    idx = np.where(lit_edge & (idx >= 3), np.minimum(idx + 1, 5), idx)
    # interior lines: pixel that sits behind a much closer neighbour, or the lower part where two materials meet
    dep = np.where(hit, buf['depth'], np.inf)
    behind = np.zeros_like(hit)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        nb = _shift(dep, dy, dx)
        behind |= hit & np.isfinite(nb) & (np.nan_to_num(dep - nb, nan=0.0, posinf=0.0, neginf=0.0) > 3.0)
    up_mat = _shift(mat, 1, 0); up_hit = _shift(hit, 1, 0)
    seam = hit & up_hit & (up_mat != mat) & (_shift(dep, 1, 0) < dep + 0.4)
    emit = np.zeros((H, W), bool)
    for name, md in mats.items():
        if md.get('emit'):
            emit |= (mat == name) & hit
    line = (behind | seam) & ~emit
    idx = np.where(behind & ~emit, np.maximum(idx - 2, 0), np.where(seam & ~emit, np.maximum(idx - 1, 1), idx))
    rgb = np.zeros((H, W, 3), np.uint8)
    for name, r in ramps.items():
        m = (mat == name) & hit
        if not m.any():
            continue
        ii = idx if not mats[name].get('emit') else np.clip(idx + 1, 2, 5)
        rgb[m] = np.array(r)[np.clip(ii[m], 0, len(r) - 1)]
    known = np.isin(mat, list(mats.keys()))
    rgb[hit & ~known] = (255, 0, 255)
    # rim light: 1 px on the silhouette away from the key (cool moon rim), helps foes read at night
    edge = hit & ~_erode(hit)
    away = (nc[..., 0] * L[0] + nc[..., 1] * L[1]) < -0.25
    rimc = np.array(hexc('#9fc4ff'))
    m = edge & away & ~emit & (nc[..., 2] < 0.8)
    rgb[m] = (rgb[m] * (1 - S['rim'] * 0.45) + rimc * S['rim'] * 0.45).astype(np.uint8)
    if S.get('hot_rim'):
        e2 = hit & ~_erode(hit)
        away2 = ((nc[..., 0] * L[0] + nc[..., 1] * L[1]) < -0.2) & (nc[..., 1] < 0.4)
        hr = np.array(hexc(S['hot_rim'])); a_ = S['hot_rim_amt']
        m2 = e2 & away2 & ~emit
        rgb[m2] = np.clip(rgb[m2] * (1 - a_) + hr * a_ * (0.6 + 0.4 * (rgb[m2].mean(-1, keepdims=True) / 255)), 0, 255).astype(np.uint8)
    # coloured outline (sel-out): darkest below / right, lighter on the lit top-left
    ring = _dilate(hit) & ~hit
    ink = np.array(hexc(S['ink']), float)
    oc = np.zeros((H, W, 3), float); got = np.zeros((H, W), bool)
    litside = np.zeros((H, W), bool)
    for dy, dx, lit in ((1, 0, False), (0, 1, False), (0, -1, True), (-1, 0, True)):
        # neighbour at (y-dy, x-dx) is inside -> the ring pixel is on that side of it
        sm = _shift(mat, dy, dx); sh = _shift(hit, dy, dx); se = _shift(emit, dy, dx)
        take = ring & sh & ~got
        for name, r in ramps.items():
            mm = take & (sm == name)
            if mm.any():
                oc[mm] = np.array(r[0], float)
        litside |= take & (dx == -1) | take & (dy == -1)
        got |= take
    # dy=-1 means the hit pixel is BELOW the ring pixel -> ring is on the top side (lit)
    col = oc * (1 - S['ink_mix']) + ink * S['ink_mix']
    col_lit = oc * (1 - S['ink_mix'] * (1 - S['selout'])) + ink * S['ink_mix'] * (1 - S['selout'])
    col = np.where(litside[..., None], col * 0.5 + col_lit * 0.5, col)
    rgb[ring] = np.clip(col[ring], 0, 255).astype(np.uint8)
    alpha = hit | ring
    img = np.dstack([rgb, alpha.astype(np.uint8) * 255])
    # normal map (outline takes the neighbour normal)
    ncc = nc.copy()
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        sn = _shift(ncc, dy, dx); sh = _shift(hit, dy, dx)
        take = ring & sh & (np.abs(ncc).sum(-1) == 0)
        ncc[take] = sn[take]
    nrgb = np.where(alpha[..., None], (ncc * 0.5 + 0.5) * 255, np.array([128, 128, 255]))
    nimg = np.dstack([nrgb, alpha * 255]).astype(np.uint8)
    em = (emit * 255).astype(np.uint8)
    return Image.fromarray(img, 'RGBA'), Image.fromarray(nimg, 'RGBA'), Image.fromarray(em, 'L')


def crop(*ims, pad=1):
    a = np.array(ims[0])[..., 3] > 0
    ys, xs = np.nonzero(a)
    box = (max(0, xs.min() - pad), max(0, ys.min() - pad), min(a.shape[1], xs.max() + 1 + pad), min(a.shape[0], ys.max() + 1 + pad))
    return [im.crop(box) for im in ims], box


def render_ss(model, W, H, yaw=0.0, anchor=(0.5, 0.88), scale=1.0, ss=3, elev=None, priority=None):
    """render at ss x the resolution and reduce each ss x ss block to one clean pixel: covered when at least half
    the block hits, the block's most common material, mean normal / AO, nearest depth. Gives steadier silhouettes and
    fewer stray pixels than point sampling at the low resolution."""
    from sdf import render, ELEV
    el = ELEV if elev is None else elev
    b = render(model, W * ss, H * ss, yaw=yaw, anchor=anchor, scale=scale * ss, elev=el)
    # self shadow: march from every hit point toward the key light (parts shade each other, e.g. a hat brim on the face)
    f = np.array([0, -np.sin(el), -np.cos(el)]); up = np.array([0, np.cos(el), -np.sin(el)]); right = np.array([1.0, 0, 0])
    Lw = KEY[0] * right + KEY[1] * up + KEY[2] * (-f); Lw /= np.linalg.norm(Lw)
    c_, s_ = np.cos(yaw), np.sin(yaw)
    Ry = np.array([[c_, 0, s_], [0, 1, 0], [-s_, 0, c_]])
    Lm = Lw @ Ry
    hh = b['hit'].reshape(-1)
    shadow = np.zeros(hh.shape)
    idx_h = np.nonzero(hh)[0]
    if len(idx_h):
        Pm = b['pos'].reshape(-1, 3)[idx_h] @ Ry
        nm = b['n'].reshape(-1, 3)[idx_h] @ Ry
        P0 = Pm + nm * 0.35
        t = np.full(len(P0), 0.4); occ = np.zeros(len(P0), bool); alive = np.ones(len(P0), bool)
        for _ in range(28):
            ii = np.nonzero(alive)[0]
            if len(ii) == 0:
                break
            d = model.sdf(P0[ii] + Lm * t[ii, None])
            hit_ = d < 0.08
            occ[ii[hit_]] = True; alive[ii[hit_]] = False
            t[ii] += np.maximum(d, 0.15)
            alive[ii[t[ii] > 60]] = False
        shadow[idx_h] = occ
    b['shadow'] = shadow.reshape(b['hit'].shape)
    def blk(a):
        return a.reshape(H, ss, W, ss, *a.shape[2:]).swapaxes(1, 2).reshape(H, W, ss * ss, *a.shape[2:])
    hit = blk(b['hit']); cov = hit.mean(-1)
    out_hit = cov >= 0.5
    mats = blk(b['mat'])
    mat = np.full((H, W), '', object)
    names = sorted(set(b['mat'][b['hit']].tolist()))
    best = np.zeros((H, W))
    for nm in names:
        c = (mats == nm).sum(-1)
        take = c > best
        mat[take] = nm; best = np.where(take, c, best)
    hf = hit[..., None].astype(float)
    def mean(key):
        a = blk(b[key]); w = hit.astype(float)
        if a.ndim == 4:
            s = (a * w[..., None]).sum(2) / np.maximum(w.sum(-1), 1)[..., None]
            return s / np.maximum(np.linalg.norm(s, axis=-1, keepdims=True), 1e-6)
        return (a * w).sum(-1) / np.maximum(w.sum(-1), 1)
    dep = blk(b['depth']); dep = dep.min(-1)
    shw = (blk(b['shadow']) * hit).sum(-1) / np.maximum(hit.sum(-1), 1)
    ps = blk(b['pos']); pos = (ps * hit[..., None]).sum(2) / np.maximum(hit.sum(-1), 1)[..., None]
    # small glowing features (eyes, gems) must survive the reduction: 2 of the ss*ss samples are enough
    for nm in names:
        if 'eye' in nm or nm in (priority or ()):
            c = (mats == nm).sum(-1)
            take = c >= 2
            mat[take] = nm
            out_hit |= take
    mat[~out_hit] = ''
    return dict(W=W, H=H, hit=out_hit, ncam=mean('ncam'), n=mean('n'), ao=mean('ao'), mat=mat,
                depth=np.where(out_hit, dep, np.inf), yaw=yaw, shadow=shw, pos=pos, scale=scale)
