"""chud-run map maker (0.26). A dev tool: a map is a Python spec (tools/mapmaker/maps/<name>.py) that lists
the lane, the core, terrain layers (material shapes), height (ledges, hedges, ramps), water and props.
`python3 mapmaker.py build <spec> OUT` paints the floor (albedo, normal map, cliff shadow), renders the props,
writes OUT/<name>/scene.json for the Godot renderer (tools/mapmaker/mapview), the build mask and a check image.
`python3 mapmaker.py all <spec> OUT` also renders the lit day / night floor with Godot (xvfb on Linux) and
makes the game layers (<floor>_base.png, <floor>_lamps.png, <floor>_build.png) + arena.json.
`python3 mapmaker.py install OUT/<name> REPO` copies them into the game and updates the arena table.

World = 640 x 360 units, 1 texel = 0.375 units (1707 x 960). Height: one level = CLIFF world units of face;
painted cells are where a surface's top is drawn, a raised area hangs its face below its south edge."""
import sys, os, json, math, importlib.util, subprocess, shutil
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'art_b'))
sys.path.insert(0, HERE)
import materials as MAT
from sdf import render, deg
from shade import shade, normal_map, ramp, hexc

T = 0.375
W, H = 1707, 960
ARENA = (640.0, 360.0)
if os.environ.get('MM_ARENA'):   # 0.44: a bigger canvas (the zoomed-out Last Stand floors), e.g. MM_ARENA=801,450
    ARENA = tuple(float(v) for v in os.environ['MM_ARENA'].split(','))
    W, H = int(round(ARENA[0] / T)), int(round(ARENA[1] / T))
MW_, MH_ = int(round(ARENA[0] / 2)), int(round(ARENA[1] / 2))   # game masks: 2 world units per cell
CLIFF = 24.0
ys, xs = np.mgrid[0:H, 0:W]
WX = (xs + 0.5) * T
WY = (ys + 0.5) * T

# material table: face = texture of the cliff face hanging below it; water / block / kerb flags
MATS = {
    'grass': dict(face='face_rock'), 'meadow': dict(face='face_rock'), 'lawn': dict(face='face_earth'),
    'dirt': dict(face='face_earth'), 'gravel': dict(face='face_wall', kerb=0.10), 'sand': dict(face='face_earth'),
    'cobble': dict(face='face_wall', kerb=0.16), 'flag': dict(face='face_wall', kerb=0.08), 'tiles': dict(face='face_wall', kerb=0.1),
    'planks': dict(face='planks'), 'planks_v': dict(face='planks'), 'rock': dict(face='face_rock'), 'redrock': dict(face='face_red'),
    'redsand': dict(face='face_red'), 'mud': dict(face='face_earth'), 'snow': dict(face='face_rock'),
    'hedge': dict(face='face_hedge', block=True, edge=True), 'flowerbed': dict(face='face_earth', block=True), 'roses': dict(face='face_earth', block=True), 'tulips': dict(face='face_earth', block=True), 'crops': dict(face='face_wall', block=True), 'mossrock': dict(face='face_rock'), 'wheat': dict(face='face_earth', block=True),
    'water': dict(water=True, off=-0.3, block=True), 'wall': dict(face='face_wall', block=True, tex='flag'),
}


# ------------------------------------------------------------------ noise (full size, not tiled)
def vnoise(cell, seed):
    rng = np.random.default_rng(seed)
    gh, gw = int(H / cell) + 3, int(W / cell) + 3
    g = rng.random((gh, gw))
    fy = ys / cell; fx = xs / cell
    x0 = fx.astype(int); y0 = fy.astype(int); tx = fx - x0; ty = fy - y0
    tx = tx * tx * (3 - 2 * tx); ty = ty * ty * (3 - 2 * ty)
    a = g[y0, x0]; b = g[y0, x0 + 1]; c = g[y0 + 1, x0]; d = g[y0 + 1, x0 + 1]
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def fbm(cell, seed, oct=3):
    out = np.zeros((H, W)); amp = 1.0; tot = 0.0
    for i in range(oct):
        out += vnoise(max(1.0, cell / 2 ** i), seed + i * 7) * amp; tot += amp; amp *= 0.5
    return out / tot


# ------------------------------------------------------------------ geometry
def fillet(pts, r, step=6.0):
    """round every corner of a polyline with an arc of radius r (world units); returns the new point list"""
    P = [np.array(p, float) for p in pts]
    out = [P[0]]
    for i in range(1, len(P) - 1):
        a, b, c = P[i - 1], P[i], P[i + 1]
        u = (a - b); lu = np.linalg.norm(u); u /= lu
        v = (c - b); lv = np.linalg.norm(v); v /= lv
        ang = math.acos(np.clip(u @ v, -1, 1))
        if ang > math.pi - 0.01:
            out.append(b); continue
        rr = min(r, 0.45 * min(lu, lv) * math.tan(ang / 2))
        d = rr / math.tan(ang / 2)
        p0 = b + u * d; p1 = b + v * d
        bis = u + v; bis /= np.linalg.norm(bis)
        cen = b + bis * (rr / math.sin(ang / 2))
        a0 = math.atan2(*(p0 - cen)[::-1]); a1 = math.atan2(*(p1 - cen)[::-1])
        da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        n = max(2, int(abs(da) * rr / step))
        for k in range(n + 1):
            t = a0 + da * k / n
            out.append(cen + rr * np.array([math.cos(t), math.sin(t)]))
    out.append(P[-1])
    return [(round(float(p[0]), 1), round(float(p[1]), 1)) for p in out]


def lane_len(pts):
    return sum(math.dist(a, b) for a, b in zip(pts[:-1], pts[1:]))


def poly_dist(pts):
    """per texel: distance (world) to the polyline, distance along it"""
    best = np.full((H, W), 1e9); along = np.zeros((H, W))
    acc = 0.0
    for a, b in zip(pts[:-1], pts[1:]):
        a = np.array(a, float); b = np.array(b, float)
        d = b - a; L = np.linalg.norm(d)
        if L < 1e-6:
            continue
        u = d / L
        t = np.clip((WX - a[0]) * u[0] + (WY - a[1]) * u[1], 0, L)
        dist = np.hypot(WX - (a[0] + u[0] * t), WY - (a[1] + u[1] * t))
        m = dist < best
        best = np.where(m, dist, best); along = np.where(m, acc + t, along)
        acc += L
    return best, along


def raster(shape):
    """a shape spec -> bool mask at texel resolution.
    ('poly', [pts]) ('circle', (x, y), r) ('ellipse', (x, y), (rx, ry)) ('rect', x0, y0, x1, y1)
    ('path', [pts], width) ('lane', width) ('all',) ('not', shape) ('union', [shapes])"""
    kind = shape[0]
    if kind == 'all':
        return np.ones((H, W), bool)
    if kind == 'not':
        return ~raster(shape[1])
    if kind == 'union':
        m = np.zeros((H, W), bool)
        for s in shape[1]:
            m |= raster(s)
        return m
    if kind == 'minus':
        return raster(shape[1]) & ~raster(shape[2])
    im = Image.new('L', (W, H), 0); dr = ImageDraw.Draw(im)
    k = 1 / T
    if kind == 'poly':
        dr.polygon([(x * k, y * k) for x, y in shape[1]], fill=255)
    elif kind == 'circle':
        (x, y), r = shape[1], shape[2]
        dr.ellipse([(x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k], fill=255)
    elif kind == 'ellipse':
        (x, y), (rx, ry) = shape[1], shape[2]
        dr.ellipse([(x - rx) * k, (y - ry) * k, (x + rx) * k, (y + ry) * k], fill=255)
    elif kind == 'rect':
        x0, y0, x1, y1 = shape[1:5]
        dr.rectangle([x0 * k, y0 * k, x1 * k, y1 * k], fill=255)
    elif kind == 'path':
        pts, w = shape[1], shape[2]
        if len(shape) > 3 and shape[3]:
            pts = fillet(pts, shape[3])
        dr.line([(x * k, y * k) for x, y in pts], fill=255, width=max(1, int(w * k)), joint='curve')
        r = w * k / 2
        for x, y in (pts[0], pts[-1]):
            dr.ellipse([x * k - r, y * k - r, x * k + r, y * k + r], fill=255)
    else:
        raise ValueError(kind)
    return np.array(im) > 127


def sdf_of(mask):
    """signed distance in world units (negative inside)"""
    return (ndi.distance_transform_edt(~mask) - ndi.distance_transform_edt(mask)) * T


# ------------------------------------------------------------------ the map
class Map:
    def __init__(self, spec):
        self.S = spec
        self.name = spec['name']
        self.lane = fillet(spec['lane'], spec.get('lane_round', 0)) if spec.get('lane_round') else [tuple(p) for p in spec['lane']]
        self.core = tuple(spec['core'])
        self.lane_dist, self.lane_along = poly_dist(self.lane)
        self.warp = fbm(30 / T, 901) - 0.5           # border wobble field
        self.warp2 = fbm(9 / T, 902) - 0.5

    def mask(self, shape, warp=0.0):
        if shape[0] == 'lane':
            d = self.lane_dist - shape[1] / 2
        else:
            m = raster(shape)
            if warp <= 0:
                return m
            d = sdf_of(m)
        if warp > 0:
            d = d + (self.warp * 1.6 + self.warp2 * 0.6) * warp * 2
        return d < 0

    # ---------------------------------------------------------- terrain
    def paint_terrain(self):
        S = self.S
        names = sorted(set([S['ground']] + [l['mat'] for l in S.get('layers', [])]))
        self.mats = names
        lab = np.full((H, W), names.index(S['ground']), int)
        level = np.full((H, W), float(S.get('base_level', 0.0)))
        for l in S.get('layers', []):
            m = self.mask(l['shape'], l.get('warp', 1.0))
            if 'keep' in l:   # only paint over these materials
                m &= np.isin(lab, [names.index(k) for k in l['keep'] if k in names])
            lab[m] = names.index(l['mat'])
            if 'level' in l:
                level[m] = l['level']
        for l in S.get('levels', []):
            m = self.mask(l['shape'], l.get('warp', 1.0))
            level[m] = l['level'] if not l.get('add') else level[m] + l['level']
        self.ramp = np.zeros((H, W), bool)
        for r in S.get('ramps', []):
            # ('rect', x0, y0, x1, y1): the level goes from l0 at y0 to l1 at y1 (smooth), e.g. a road down a ledge
            x0, y0, x1, y1 = r['rect']
            m = (WX >= x0) & (WX <= x1) & (WY >= y0) & (WY <= y1)
            t = np.clip((WY - y0) / (y1 - y0), 0, 1)
            t = t * t * (3 - 2 * t)
            level[m] = (r['l0'] + (r['l1'] - r['l0']) * t)[m]
            self.ramp |= m
        # water sits a little lower than the ground around it (its banks show)
        off = np.zeros((H, W))
        for i, nm in enumerate(names):
            off[lab == i] = MATS.get(nm, {}).get('off', 0.0)
        self.lab = lab
        self.level = level + off

    def faces(self):
        """cliff faces: march north; the first column above the ray is in front.
        Returns face mask, lip (world units below the top edge), fall (face height), source label, foot distance"""
        Lv = self.level
        face = np.zeros((H, W), bool); lip = np.zeros((H, W)); fall = np.zeros((H, W))
        src = np.zeros((H, W), int); foot = np.full((H, W), 99.0)
        maxt = int(4.0 * CLIFF / T)
        for k in range(1, maxt):
            t = k * T
            up = np.empty_like(Lv); up[k:] = Lv[:-k]; up[:k] = Lv[:1]
            sl = np.empty_like(self.lab); sl[k:] = self.lab[:-k]; sl[:k] = self.lab[:1]
            hi = up > Lv + 0.01
            top = (up - Lv) * CLIFF
            hit = hi & (t <= top) & ~face
            face |= hit
            lip[hit] = (top - t)[hit]; fall[hit] = top[hit]; src[hit] = sl[hit]
            nf = hi & (t > top)
            foot = np.where(nf & ~face, np.minimum(foot, t - top), foot)
        self.face, self.lip, self.fall, self.fsrc, self.foot = face, lip, fall, src, foot

    def textures(self):
        need = set(self.mats) | {MATS.get(m, {}).get('face', 'face_earth') for m in self.mats} | {'water'}
        tex = {}
        for nm in need:
            key = MATS.get(nm, {}).get('tex', nm)
            (rgb, n), h = MAT.ALL[key]()
            hh = (h - h.min()) / max(1e-6, h.max() - h.min())
            tex[nm] = (rgb.astype(float), n, hh)
        self.tex = tex

    def compose(self):
        lab = self.lab; tx = xs % 256; ty = ys % 256
        rgb = np.zeros((H, W, 3)); nrm = np.zeros((H, W, 3)); nrm[..., 2] = 1
        hgt = np.zeros((H, W))
        for i, nm in enumerate(self.mats):
            m = lab == i
            if not m.any():
                continue
            a, n, h = self.tex[nm]
            rgb[m] = a[ty[m], tx[m]]; nrm[m] = n[ty[m], tx[m]]; hgt[m] = h[ty[m], tx[m]]
        # borders: distance to a different material (world units)
        diff = np.zeros((H, W), bool)
        diff[:, 1:] |= lab[:, 1:] != lab[:, :-1]; diff[:, :-1] |= lab[:, 1:] != lab[:, :-1]
        diff[1:] |= lab[1:] != lab[:-1]; diff[:-1] |= lab[1:] != lab[:-1]
        bd = ndi.distance_transform_edt(~diff) * T
        shade_k = np.ones((H, W))
        for i, nm in enumerate(self.mats):
            m = lab == i
            kerb = MATS.get(nm, {}).get('kerb', 0.0)
            if kerb:
                rim = m & (bd < 1.6)
                rgb[rim] = rgb[rim] * (1 + kerb * 1.4) + 8
            elif MATS.get(nm, {}).get('edge'):
                soft = m & (bd < 1.2)
                shade_k[soft] *= 0.93
        # water: depth tint, shallow rim, foam at the shore, a few sparkles
        if 'water' in self.mats:
            wm = lab == self.mats.index('water')
            depth = ndi.distance_transform_edt(wm) * T
            deep = np.array(hexc(self.S.get('water_deep', '#2c5a6e')), float)
            shallow = np.array(hexc(self.S.get('water_shallow', '#5e9ea4')), float)
            k = np.clip((depth - 1.5) / 18.0, 0, 1)[..., None] ** 0.7
            base = rgb * 0.35 + shallow * 0.65
            wc = base * (1 - k) + deep * k
            band = np.floor(k * 5) / 5      # painted bands of depth
            wc = (base * (1 - band) + deep * band) * 0.5 + wc * 0.5
            foam = wm & (depth < 1.7) & (self.warp2 > -0.2)
            wc[foam] = [222, 236, 232]
            sp = wm & (fbm(1.2 / T, 911, 1) > 0.86) & (depth > 6) & (self.warp2 > 0.1)
            wc[sp] = wc[sp] * 0.7 + 255 * 0.3
            rgb[wm] = wc[wm]
            nrm[wm] = [0, 0, 1]
        # cliff faces
        f = self.face
        if f.any():
            fr = np.zeros((H, W, 3)); fn = np.zeros((H, W, 3))
            fy = (self.lip / T).astype(int) % 256
            for i, nm in enumerate(self.mats):
                m = f & (self.fsrc == i)
                if not m.any():
                    continue
                if MATS.get(nm, {}).get('water'):
                    # waterfall: streaks running down, foam at the foot
                    streak = (np.sin(xs * 1.7 + np.floor(xs / 3) * 2.1) * 0.5 + 0.5)
                    c = np.array(hexc('#7ab8c4'), float)[None, None] * (0.85 + 0.3 * streak[..., None])
                    fr[m] = c[m]
                    low = m & (self.lip > self.fall - 3)
                    fr[low] = [226, 240, 236]
                    fn[m] = [0, 0.3, 0.95]
                    continue
                fk = MATS.get(nm, {}).get('face', 'face_earth')
                a, n, _ = self.tex[fk]
                fr[m] = a[fy[m], tx[m]]; fn[m] = n[fy[m], tx[m]]
                # the top material spills over the lip (grass tufts hang over, stone gets a capping)
                lipm = m & (self.lip < 1.0 + 1.4 * (self.warp2 + 0.5) * (nm in ('grass', 'meadow', 'lawn', 'hedge')))
                at, nt, _ = self.tex[nm]
                fr[lipm] = at[ty[lipm], tx[lipm]] * 0.9
                # vines on lush faces
                vine_k = self.S.get('vines', 0.0)
                if vine_k and nm in ('grass', 'meadow', 'lawn', 'rock'):
                    vl = (fbm(4 / T, 921, 2) > 0.5) & (self.lip < (vbase := (np.sin(xs * 0.21) * 0.5 + 0.5) * self.fall * vine_k))
                    vm = m & vl
                    g = MAT.ALL['hedge']()[0][0].astype(float)
                    fr[vm] = g[fy[vm], tx[vm]] * 0.95
            down = np.clip(self.lip / np.maximum(self.fall, 0.01), 0, 1)
            fr *= (1.0 - 0.35 * down ** 1.5)[..., None]
            rgb[f] = fr[f]
            above = np.zeros_like(f); above[:-2] = f[2:] & ~f[:-2]
            above &= ~np.isin(lab, [i for i, nm in enumerate(self.mats) if MATS.get(nm, {}).get('water')])
            rgb[above] = rgb[above] * 1.18 + 10
            fn = fn / np.maximum(np.linalg.norm(fn, axis=-1, keepdims=True), 1e-6)
            # face normal: towards the viewer (south)
            fnn = np.dstack([fn[..., 0] * 0.5, np.full((H, W), 0.75), np.full((H, W), 0.6)])
            fnn /= np.linalg.norm(fnn, axis=-1, keepdims=True)
            nrm[f] = fnn[f]
        # contact shade at the foot of faces, and the soft border shade
        shade_k *= np.where(self.ramp, 1.0, 0.70 + 0.30 * np.clip(self.foot / 5.0, 0, 1))
        rgb *= shade_k[..., None]
        # big soft value variation keeps large areas from looking flat (painted)
        rgb *= (1 + (fbm(160 / T, 931, 2) - 0.5) * self.S.get('variation', 0.10))[..., None]
        sat = self.S.get('saturation', 0.8)
        lum = (rgb * np.array([0.3, 0.59, 0.11])).sum(-1, keepdims=True)
        rgb = lum + (rgb - lum) * sat
        self.rgb = np.clip(rgb, 0, 255).astype(np.uint8)
        self.nrm = nrm

    def sun_shadow(self):
        """cliff / hedge shadows for the day render (multiplied in): faces throw their height to the lower right"""
        sun = np.array(self.S.get('sun', (-0.55, -0.75)), float)
        d = -sun / np.linalg.norm(sun)            # shadow direction (down right)
        sh = np.zeros((H, W), bool)
        L = self.level
        Lp = np.where(self.face, L + self.fall / CLIFF, L)     # faces belong to the column above them
        maxs = int(2.5 * CLIFF / T)
        # top surfaces higher than the texel along the sun ray throw shadow (scaled 0.55: low 3/4 view)
        for s in range(2, maxs, 1):
            dx = int(round(-d[0] * s)); dy = int(round(-d[1] * s))
            src = np.full_like(Lp, -9.0)                 # level at p - d*s (towards the sun), no wrap-around
            src[max(0, -dy):H - max(0, dy), max(0, -dx):W - max(0, dx)] = Lp[max(0, dy):H - max(0, -dy), max(0, dx):W - max(0, -dx)]
            sh |= (src - L) * CLIFF * 0.8 / T > s
        sh &= ~self.face
        a = np.where(sh, 0.62, 1.0)
        a = ndi.gaussian_filter(a, 1.2)
        self.shadow = a

    # ---------------------------------------------------------- build mask
    def build_mask(self, props):
        """True where a tower may stand (the game also checks lane, core, edges and tower spacing)"""
        ok = ~self.face
        for i, nm in enumerate(self.mats):
            if MATS.get(nm, {}).get('block'):
                ok &= self.lab != i
        for p in props:
            r = p.get('block', 0)
            if r > 0:
                ok &= np.hypot(WX - p['x'], WY - p['y']) > r
        for shp in self.S.get('no_build', []):
            ok &= ~self.mask(shp, 0)
        return ok


# ------------------------------------------------------------------ props
_lib = None
def lib():
    global _lib
    if _lib is None:
        import props_lush, props_dark
        _lib = props_lush.build_lib()
        props_dark.add(_lib)   # 0.39 Last Stand (Hollow Hill): keys deadtree*, grave*, brazier, stakes*, banner, dpillar*, dboulder*, dbush*
    return _lib


def render_prop(out, key, cache):
    if key in cache:
        return cache[key]
    e = lib()[key]
    W_, H_ = e['size']
    b = render(e['fn'](), W_, H_, yaw=deg(e['yaw']), anchor=(0.5, e['anchor']), scale=e['sc'])
    os.makedirs(f'{out}/props', exist_ok=True)
    shade(b, e['mats'], 'painted', flat=True).save(f'{out}/props/{key}.png')
    normal_map(b).save(f'{out}/props/{key}_n.png')
    full = np.array(shade(b, e['mats'], 'painted'))
    full_img = Image.fromarray(full); full_img.save(f'{out}/props/{key}_painted.png')
    emit = np.isin(b['mat'], [k for k, v in e['mats'].items() if v.get('emit')])
    if emit.any():
        g = full.copy(); g[~emit] = 0
        Image.fromarray(g).save(f'{out}/props/{key}_glow.png')
    cache[key] = dict(tex=key, w=W_, h=H_, anchor=e['anchor'], glow=bool(emit.any()))
    return cache[key]


def scatter(mp, rule, taken, rng):
    """rule: dict(keys=[...], area=shape, n=count, gap=min distance, lane_gap=..., core_gap=..., seed)"""
    area = mp.mask(rule['area'], 0) if 'area' in rule else np.ones((H, W), bool)
    cand_y, cand_x = np.nonzero(area[::4, ::4])
    out = []
    tries = 0
    keys = rule['keys']
    while len(out) < rule['n'] and tries < rule['n'] * 200 and len(cand_x):
        tries += 1
        i = rng.integers(0, len(cand_x))
        x = min(ARENA[0] - 1, max(1, (cand_x[i] * 4 + 2) * T + rng.uniform(-1, 1)))
        y = min(ARENA[1] - 1, max(1, (cand_y[i] * 4 + 2) * T + rng.uniform(-1, 1)))
        if mp.lane_dist[int(y / T), int(x / T)] < rule.get('lane_gap', 26):
            continue
        if math.dist((x, y), mp.core) < rule.get('core_gap', 40):
            continue
        g = rule.get('gap', 16)
        if any(math.dist((x, y), (p['x'], p['y'])) < max(g, p.get('gap', 0)) for p in taken + out):
            continue
        iy, ix = int(y / T), int(x / T)
        if mp.face[iy, ix] and not rule.get('on_faces'):
            continue
        if MATS.get(mp.mats[mp.lab[iy, ix]], {}).get('block') or mp.mats[mp.lab[iy, ix]] in rule.get('avoid', ('planks', 'gravel', 'flag', 'cobble', 'dirt')):
            continue
        out.append(dict(k=keys[rng.integers(0, len(keys))], x=round(x, 1), y=round(y, 1), gap=g))
    return out


# ------------------------------------------------------------------ build
def load_spec(path):
    sp = importlib.util.spec_from_file_location('mapspec', path)
    mod = importlib.util.module_from_spec(sp); sp.loader.exec_module(mod)
    return mod.SPEC


def preview_units(mp):
    """the same line-up for every variant so they compare fairly"""
    lane = mp.lane; L = lane_len(lane)

    def at(f, off=0.0):
        d = f * L
        for a, b in zip(lane[:-1], lane[1:]):
            l = math.dist(a, b)
            if d <= l and l > 0:
                ux, uy = (b[0] - a[0]) / l, (b[1] - a[1]) / l
                return a[0] + ux * d - uy * off, a[1] + uy * d + ux * off
            d -= l
        return lane[-1]
    items = [dict(k='core_s', x=mp.core[0], y=mp.core[1] + 6)]
    for k, f in (('grunt_e', 0.12), ('heavy_e', 0.2), ('mender_e', 0.3), ('sapper_e', 0.42), ('grunt_e', 0.55), ('broodsack_e', 0.66), ('breaker_se', 0.8)):
        x, y = at(f); items.append(dict(k=k, x=x, y=y))
    for k, f in (('harrier_se', 0.36), ('glimmer_s', 0.74)):
        x, y = at(f); items.append(dict(k=k, x=x, y=y, hover=24))
    for u in mp.S.get('preview', []):
        items.append(dict(u))
    return items


def build(spec_path, OUT):
    S = load_spec(spec_path)
    mp = Map(S)
    out = f'{OUT}/{S["name"]}'; os.makedirs(out, exist_ok=True)
    print('lane length', round(lane_len(mp.lane)), 'points', len(mp.lane), flush=True)
    mp.paint_terrain(); mp.faces(); mp.textures(); mp.compose(); mp.sun_shadow()
    Image.fromarray(mp.rgb).save(f'{out}/floor.png')
    enc = np.dstack([mp.nrm[..., 0] * 0.5 + 0.5, -mp.nrm[..., 1] * 0.5 + 0.5, mp.nrm[..., 2] * 0.5 + 0.5])
    Image.fromarray((np.clip(enc, 0, 1) * 255).astype(np.uint8)).save(f'{out}/floor_n.png')
    Image.fromarray((mp.shadow * 255).astype(np.uint8)).save(f'{out}/shadow.png')
    # props: placed + scattered
    rng = np.random.default_rng(S.get('seed', 1))
    placed = [dict(k=p[0], x=p[1], y=p[2]) for p in S.get('props', [])]
    for rule in S.get('scatter', []):
        placed += scatter(mp, rule, placed, rng)
    cache = {}; props = []; lights = []
    for p in placed:
        e = lib()[p['k']]
        meta = render_prop(out, p['k'], cache)
        props.append(dict(meta, x=p['x'], y=p['y'], k=p['k'], block=e['block'], flip=bool(p.get('flip', False))))
        if e['light']:
            l = e['light']
            lights.append(dict(x=p['x'] + l.get('dx', 0), y=p['y'] + l.get('dy', -12), color=l['color'], energy=l['energy'],
                               radius=l['radius'], height=l['height']))
    for l in S.get('lights', []):
        lights.append(dict(l))
    lights.append(dict(x=mp.core[0], y=mp.core[1] - 8, color='#a8d8ff', energy=1.0, radius=110, height=40))
    scene = dict(name=S['title'], props=props, lights=lights, units=preview_units(mp), T=T, sun=list(S.get('sun', (-0.55, -0.75))),
                 night_tint=list(S.get('night_tint', (0.30, 0.32, 0.52))), shadow='shadow.png')
    json.dump(scene, open(f'{out}/scene.json', 'w'), indent=1)
    ok = mp.build_mask(props)
    # game build mask at 2 world units per cell (320 x 180), white = towers allowed
    small = Image.fromarray((ok * 255).astype(np.uint8)).resize((MW_, MH_), Image.BILINEAR)
    small = Image.fromarray(((np.array(small) > 200) * 255).astype(np.uint8))
    small.save(f'{out}/build.png')
    cliff_mask(mp, f'{out}/cliff.png')
    spots = pick_spots(mp, ok)
    lamps = [(p['x'], p['y']) for p in props if lib()[p['k']]['light']]
    blockers = [(p['x'], p['y']) for p in props if p['block'] > 0]
    arena = dict(lane=mp.lane, core=mp.core, lamps=lamps, props=blockers, lane_length=round(lane_len(mp.lane)),
                 entrance=mp.lane[0], spawns=S.get('spawns', {}),
                 build_spots=spots, title=S['title'])
    json.dump(arena, open(f'{out}/arena.json', 'w'), indent=1)
    check_image(mp, ok, props, f'{out}/check.png')
    print('built', S['name'], flush=True)
    return out


MIN_CLIFF = 12.0   # faces lower than this (water banks, the core plinth) are not climbed


def cliff_mask(mp, path):
    """0.27 cliff moves: the game's climb map at 2 world units per cell (320 x 180), sampled at cell centres.
    R = 255 on a cliff face the runner climbs / hops (face height >= MIN_CLIFF), G = height above the foot of the face
    (0 = foot, 255 = top edge), B = face height in world units x 4. Water falls count as faces too (the runner wades)."""
    cy = ((np.arange(MH_) + 0.5) * 2.0 / T).astype(int).clip(0, H - 1)
    cx = ((np.arange(MW_) + 0.5) * 2.0 / T).astype(int).clip(0, W - 1)
    face = mp.face[np.ix_(cy, cx)]; lip = mp.lip[np.ix_(cy, cx)]; fall = mp.fall[np.ix_(cy, cx)]
    on = face & (fall >= MIN_CLIFF)
    lab, n = ndi.label(on)
    if n:
        size = ndi.sum(on, lab, np.arange(1, n + 1))
        on &= np.isin(lab, 1 + np.nonzero(size >= 24)[0])     # no slivers on the rounded sides of mesas
    g = np.where(on, np.clip(lip / np.maximum(fall, 1e-3), 0, 1) * 255, 0)
    b = np.where(on, np.clip(fall * 4, 0, 255), 0)
    Image.fromarray(np.dstack([on * 255, g, b]).astype(np.uint8), 'RGB').save(path)


def pick_spots(mp, ok, n=14, reach=70.0):
    """14 suggested tower places for the bots and old saves: valid ground 24..48 from the lane centre, clear of the
    core, edges and the build bar, at least 40 apart; best lane coverage first (index 0 = most lane in reach)"""
    L = lane_len(mp.lane); samples = []
    d = 0.0
    while d < L:
        acc = d
        for a, b in zip(mp.lane[:-1], mp.lane[1:]):
            l = math.dist(a, b)
            if acc <= l and l > 0:
                samples.append((a[0] + (b[0] - a[0]) * acc / l, a[1] + (b[1] - a[1]) * acc / l)); break
            acc -= l
        d += 6.0
    S = np.array(samples)
    cand = []
    for y in range(40, 320, 4):
        for x in range(16, 626, 4):
            iy, ix = int(y / T), int(x / T)
            if not ok[iy, ix]:
                continue
            ld = mp.lane_dist[iy, ix]
            if ld < 26 or ld > 48 or math.dist((x, y), mp.core) < 48:
                continue
            # the whole tower footprint must be build ground
            r = int(8 / T)
            if not ok[max(0, iy - r):iy + r, max(0, ix - r):ix + r].all():
                continue
            cov = int((np.hypot(S[:, 0] - x, S[:, 1] - y) < reach).sum())
            cand.append((cov, x, y))
    cand.sort(reverse=True)
    out = []
    for cov, x, y in cand:
        if all(math.dist((x, y), q) >= 40 for q in out):
            out.append((x, y))
        if len(out) == n:
            break
    return out


def check_image(mp, ok, props, path):
    """floor + red = no build, lane centre in yellow, game lane clearance in orange, core ring"""
    im = mp.rgb.astype(float).copy()
    nb = ~ok
    im[nb] = im[nb] * 0.55 + np.array([200, 40, 40]) * 0.45
    lc = mp.lane_dist < 22
    im[lc & ok] = im[lc & ok] * 0.6 + np.array([230, 150, 40]) * 0.4
    im[mp.lane_dist < 1.2] = [255, 230, 80]
    cr = np.abs(np.hypot(WX - mp.core[0], WY - mp.core[1]) - 32) < 0.8
    im[cr] = [120, 200, 255]
    for (x, y) in pick_spots(mp, ok):
        im[np.hypot(WX - x, WY - y) < 3] = [60, 160, 255]
    Image.fromarray(im.astype(np.uint8)).save(path)


MAPVIEW = os.path.join(HERE, 'mapview')


def godot_render(scene_dir, units_dir, out_png, night=False, nounits=False, shadowless=False):
    cmd = ['godot', '--path', MAPVIEW, '--rendering-driver', 'opengl3', '--resolution', f'{W}x{H}', '--', f'--scene={scene_dir}', f'--units={units_dir}', f'--out={out_png}']
    if night:
        cmd.append('--night')
    if nounits:
        cmd.append('--nounits')
    if os.name != 'nt' and not os.environ.get('DISPLAY'):
        cmd = ['xvfb-run', '-a', '-s', '-screen 0 %dx%dx24' % (max(1920, W + 64), max(1080, H + 64))] + cmd
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
    if not os.path.exists(out_png):
        print(r.stdout[-2000:], r.stderr[-2000:])
        raise RuntimeError('render failed')


def game_layers(out, night_tint_game=(0.31, 0.32, 0.52)):
    """<floor>_base = lit day floor without units; <floor>_lamps = what the lamps add at night (additive RGBA)"""
    day = np.array(Image.open(f'{out}/day_nounits.png').convert('RGB'), float)
    night = np.array(Image.open(f'{out}/night_nounits.png').convert('RGB'), float)
    diff = np.clip(night - day * np.array(night_tint_game)[None, None], 0, 255)
    a = diff.max(-1)
    rgb = np.where(a[..., None] > 0, diff / np.maximum(a[..., None], 1) * 255, 0)
    Image.fromarray(day.astype(np.uint8)).save(f'{out}/base.png')
    Image.fromarray(np.dstack([rgb, a]).astype(np.uint8), 'RGBA').save(f'{out}/lamps.png')


def render_all(out, units_dir):
    for night in (False, True):
        nm = 'night' if night else 'day'
        godot_render(out, units_dir, f'{out}/{nm}.png', night=night)
        godot_render(out, units_dir, f'{out}/{nm}_nounits.png', night=night, nounits=True)
    game_layers(out)


def _gd(v):
    if isinstance(v, (list, tuple)) and len(v) == 2 and all(isinstance(x, (int, float)) for x in v):
        return 'Vector2(%s, %s)' % (_num(v[0]), _num(v[1]))
    if isinstance(v, (list, tuple)):
        return '[' + ', '.join(_gd(x) for x in v) + ']'
    if isinstance(v, bool):
        return 'true' if v else 'false'
    if isinstance(v, str):
        return '"%s"' % v
    return _num(v)


def _num(x):
    return str(int(x)) if float(x).is_integer() else repr(round(float(x), 2))


def _set_key(text, key, value, indent='', starts=''):
    """replace a one-line '"key": value,' entry of a .tres data dict (or add it before the closing brace)"""
    import re
    line = '%s"%s": %s' % (indent, key, value)
    pat = re.compile(r'^%s"%s": %s.*?(,?)$' % (re.escape(indent), re.escape(key), re.escape(starts)), re.M)
    if pat.search(text):
        return pat.sub(lambda m: line + m.group(1), text, count=1)
    i = text.rstrip().rfind('}')
    return text[:i].rstrip() + ',\n' + line + '\n' + text[i:]


def install(out, repo, table, floor):
    """copy the floor layers into REPO/art/floors/<floor>_{base,lamps,build}.png and point TABLE at them"""
    a = json.load(open(f'{out}/arena.json'))
    dst = f'{repo}/art/floors'
    for src, nm in (('base.png', 'base'), ('lamps.png', 'lamps'), ('build.png', 'build'), ('cliff.png', 'cliff')):
        p = f'{dst}/{floor}_{nm}.png'
        Image.open(f'{out}/{src}').save(p, optimize=True)
        if not os.path.exists(p + '.import'):
            open(p + '.import', 'w').write('[remap]\n\nimporter="image"\ntype="Image"\n')
    path = f'{repo}/{table}'
    t = open(path).read()
    t = _set_key(t, 'lanes', _gd([a['lane']]))
    t = _set_key(t, 'core_pos', _gd(a['core']))
    t = _set_key(t, 'build_spots', _gd(a['build_spots']))
    t = _set_key(t, 'floor', _gd(floor))
    t = _set_key(t, 'build_mask', 'true')
    t = _set_key(t, 'cliff_mask', 'true')
    t = _set_key(t, 'lamps', _gd(a['lamps']), starts='[')
    t = _set_key(t, 'props', _gd(a['props']))
    t = _set_key(t, 'lamp_clear', '0.0')
    open(path, 'w').write(t)
    print('installed', out, '->', table, 'floor', floor)


if __name__ == '__main__':
    cmd = sys.argv[1]
    if cmd == 'build':
        build(sys.argv[2], sys.argv[3])
    elif cmd == 'all':
        o = build(sys.argv[2], sys.argv[3])
        render_all(o, sys.argv[4] if len(sys.argv) > 4 else '/tmp/B/lit')
    elif cmd == 'install':
        install(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5])
    elif cmd == 'cliff':   # 0.27: only the climb map (no render): cliff <spec> OUT_PNG
        mp = Map(load_spec(sys.argv[2])); mp.paint_terrain(); mp.faces(); cliff_mask(mp, sys.argv[3])
    elif cmd == 'render':
        render_all(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else '/tmp/B/lit')
