"""Round 3 props, hand-pixel style (pix.Canvas). Each function returns (Canvas, foot (x, y)).
Sizes are final art px (1 art px = 2 screen px in the game view)."""
import numpy as np
from scipy import ndimage as ndi
import pix as X
from pix import ellipse_cap, Canvas, ramp, sphere, cyl_v, noise, lam_tone

GREENS = ['#3f7a30', '#2f6a3e', '#5a7c26', '#2c4a34']
BARK = '#6a4a3a'
WOOD = '#8a5a3a'
WOOD_D = '#6a4430'
IRON = '#5a5868'
STONE = '#8a8478'
PLASTER = '#c8b494'
ROOFT = ['#a24a36', '#7a5a8a', '#5a6a7a']
GLASS_N = '#ffd27a'


def tree(seed=1, size=1.0, green=0, fruit=False):
    rng = np.random.default_rng(seed)
    R = int(46 * size)
    W, H = 2 * R + 24, int(R * 2.0 + 60 * size)
    c = Canvas(W, H)
    fx, fy = W // 2, H - 6
    # trunk + roots
    tw = 7 * size
    top = fy - 62 * size
    bend = rng.uniform(-4, 4) * size
    pts = [(fx - tw - 2, fy), (fx - tw * 0.8 + bend * 0.3, fy - 18 * size), (fx - tw * 0.7 + bend, top),
           (fx + tw * 0.7 + bend, top), (fx + tw * 0.8 + bend * 0.3, fy - 18 * size), (fx + tw + 2, fy)]
    trunk = c.m('poly', pts)
    roots = c.m('poly', [(fx - tw - 9 * size, fy + 1), (fx - tw + 1, fy - 9 * size), (fx - 2, fy)]) | \
        c.m('poly', [(fx + tw + 8 * size, fy + 1), (fx + tw - 1, fy - 8 * size), (fx + 2, fy)]) | \
        c.m('poly', [(fx - 3, fy + 2), (fx, fy - 6), (fx + 4, fy + 2)])
    n, lam = cyl_v(W, H, fx + bend * 0.5, tw + 3)
    bark = ramp(BARK, 7)
    tn = noise(H, W, 2.2, seed + 3, 1)
    streak = noise(H, W * 1, 1.0, seed + 4, 1)
    tone = lam_tone(lam, 0.6, 4.6) + (tn - 0.5) * 0.9
    m = c.part(trunk | roots, bark, tone, n)
    # bark grooves: thin vertical dark runs
    yy, xx = np.mgrid[0:H, 0:W]
    groove = (np.sin((xx - fx) * 1.7 + noise(H, W, 6, seed + 5, 1) * 5) > 0.82) & m & (rng.random((H, W)) < 0.85)
    c.darken(ndi.binary_dilation(groove, [[1], [1], [1]]) & m, 0.62)
    c.px([(fx - 2 + int(bend * 0.6), int(top + 22 * size)), (fx - 1 + int(bend * 0.6), int(top + 22 * size))], bark[1])  # knot
    c.px([(fx - 2 + int(bend * 0.6), int(top + 21 * size))], bark[5])
    # canopy: clusters back to front
    cx, cy = fx + bend, top - R * 0.42
    gr = ramp(GREENS[green], 7, 1.25)
    puffs = []
    for k in range(int(13 * size ** 1.2)):
        a = rng.uniform(0, 2 * np.pi); r = np.sqrt(rng.uniform(0, 1))
        px, py = cx + np.cos(a) * r * R * 0.92, cy + np.sin(a) * r * R * 0.72
        pr = rng.uniform(12, 17) * size * (1.15 - 0.3 * r)
        puffs.append((py, px, pr))
    # a ring of edge clusters makes the bumpy silhouette
    for k in range(10):
        a = k / 10 * 2 * np.pi + rng.uniform(-0.1, 0.1)
        puffs.append((cy + np.sin(a) * R * 0.74, cx + np.cos(a) * R * 0.9, rng.uniform(12, 15) * size))
    puffs.sort()
    gn, glam = sphere(W, H, cx - R * 0.15, cy - R * 0.2, R * 1.25, R * 1.05)
    leafn = noise(H, W, 2.6, seed + 9, 1)
    # base mass: the hull of every cluster, in shade (no gaps between clusters)
    hull = np.zeros((H, W), bool)
    for py, px, pr in puffs:
        hull |= c.m('ellipse', px, py, pr, pr * 0.86)
    hull = ndi.binary_closing(hull, np.ones((9, 9), bool), border_value=0) | hull
    hull = ndi.binary_fill_holes(hull)
    c.part(hull, gr, lam_tone(gn @ X.L3, 0.4, 2.6) + (leafn - 0.5) * 0.8, gn)
    # shade of the canopy on the trunk top
    c.darken(trunk & (yy < top + 14 * size) & ~hull, 0.55)
    for py, px, pr in puffs:
        pm = c.m('ellipse', px, py, pr, pr * 0.86)
        ln, llam = sphere(W, H, px, py, pr, pr * 0.86)
        nn = gn * 0.55 + ln * 0.45; nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
        lamb = nn @ X.L3
        under = np.clip((py - cy) / (R * 0.8), -1, 1)
        t = lam_tone(nn @ X.L3, 0.6, 4.2) - 0.9 * max(under, 0) + (leafn - 0.5) * 0.9
        # each cluster: a lit cap on its upper left, a dark rim low right (hand-drawn cluster look)
        cap = ellipse_cap(W, H, px, py, pr)
        t = t + cap * 1.3
        t = np.where(cap > 0, t + (leafn > 0.62) * 0.8, t)
        c.part(pm, gr, t, nn, sep=True)
    # leafy edge: little notches and leaf tips on the silhouette instead of perfect circles
    edge = c.a & ~ndi.binary_erosion(c.a) & (yy < top + 2)
    notch = edge & (rng.random((H, W)) < 0.22)
    c.a[notch] = False
    out = ndi.binary_dilation(c.a, [[0, 1, 0], [1, 1, 1], [0, 1, 0]]) & ~c.a & (yy < top + 2) & (yy < cy + R * 0.5)
    tip = out & (rng.random((H, W)) < 0.12)
    src = np.roll(c.rgb, 1, 0)
    c.rgb[tip] = src[tip]; c.n[tip] = np.roll(c.n, 1, 0)[tip]; c.a |= tip
    # leaf flecks: little 2 px light leaves on the lit side, dark holes in the shade
    lit = c.a & (np.einsum('hwc,c->hw', c.n, X.L3) > 0.55)
    fl = lit & (rng.random((H, W)) < 0.025)
    c.px(fl & ~np.roll(fl, 1, 1), gr[6])
    holes = c.a & (np.einsum('hwc,c->hw', c.n, X.L3) < 0.05) & (rng.random((H, W)) < 0.03) & (yy < cy + R * 0.5)
    c.px(holes, gr[0])
    if fruit:
        for _ in range(9):
            a = rng.uniform(0, 2 * np.pi); r = rng.uniform(0.2, 0.8)
            x, y = int(cx + np.cos(a) * r * R * 0.8), int(cy + np.sin(a) * r * R * 0.6)
            c.px([(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)], '#b83a3a'); c.px([(x, y)], '#f08a6a')
    return c, (fx, fy)


def bush(seed=1, size=1.0, flowers=None, green=1):
    rng = np.random.default_rng(seed)
    R = int(15 * size)
    W, H = 2 * R + 14, int(R * 1.7 + 10)
    c = Canvas(W, H)
    fx, fy = W // 2, H - 3
    cx, cy = fx, fy - R * 0.62
    gr = ramp(GREENS[green], 7)
    gn, _ = sphere(W, H, cx - R * 0.2, cy - R * 0.3, R * 1.3, R * 1.0)
    leafn = noise(H, W, 1.5, seed + 2, 1)
    puffs = sorted((cy + np.sin(a) * R * 0.38 * rng.uniform(0.3, 1), cx + np.cos(a) * R * 0.66 * rng.uniform(0.3, 1),
                    rng.uniform(6, 8.5) * size) for a in rng.uniform(0, 2 * np.pi, int(11 * size)))
    for py, px, pr in puffs:
        pm = c.m('ellipse', px, py, pr, pr * 0.85)
        ln, _ = sphere(W, H, px, py, pr, pr * 0.85)
        nn = gn * 0.5 + ln * 0.5; nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
        t = lam_tone(nn @ X.L3, 0.6, 5.4) + (leafn - 0.5) * 1.0
        c.part(pm, gr, t, nn, sep=True)
    if flowers:
        for _ in range(int(8 * size)):
            ys, xs = np.nonzero(c.a & (np.einsum('hwc,c->hw', c.n, X.L3) > 0.2))
            if not len(ys):
                break
            i = rng.integers(len(ys)); x, y = xs[i], ys[i]
            c.px([(x, y), (x + 1, y), (x, y - 1)], flowers); c.px([(x, y)], '#fff2c8')
    return c, (fx, fy)


def barrel(seed=1, w=14, h=17):
    c = Canvas(w + 6, h + 10)
    fx, fy = (w + 6) // 2, h + 6
    x0, x1 = fx - w / 2, fx + w / 2
    top_ry = 3
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    # body: slightly bulged sides
    bulge = 1.2 * np.sin(np.clip((yy - (fy - h)) / h, 0, 1) * np.pi)
    body = (xx + 0.5 >= x0 - bulge) & (xx + 0.5 <= x1 + bulge) & (yy >= fy - h) & (yy < fy)
    body |= c.m('ellipse', fx, fy - 0.5, w / 2, top_ry)
    n, lam = cyl_v(c.W, c.H, fx, w / 2 + 1)
    wd = ramp(WOOD, 7)
    stave = (np.floor((xx - x0) / 3.0) % 2 == 0)
    t = lam_tone(lam, 0.8, 4.8) + stave * 0.35
    c.part(body, wd, t, n)
    # stave gaps
    gaps = body & ((xx - int(x0)) % 3 == 0) & (np.abs(xx + 0.5 - fx) < w / 2 - 1)
    c.darken(gaps & (yy > fy - h + 1), 0.78)
    # iron hoops
    ir = ramp(IRON, 7)
    for hy in (fy - h + 3, fy - 4):
        hoop = body & (yy >= hy) & (yy < hy + 2)
        c.part(hoop, ir, lam_tone(lam, 1.0, 5.0) + (yy == hy) * 0.8, n)
        c.px([(int(x0) + 2, hy)], ir[6])
    # top lid
    lid = c.m('ellipse', fx, fy - h, w / 2 + 0.3, top_ry)
    c.part(lid, wd, 4.4 - (yy - (fy - h)) * 0.3, X.UP[0])
    rim = lid & ~ndi.binary_erosion(lid)
    c.part(rim, wd, 2.3 + (yy < fy - h) * 2.0, X.UP[0])
    c.px([(fx - 2, fy - h), (fx - 1, fy - h), (fx + 1, fy - h)], wd[2])
    return c, (fx, fy)


def crate(seed=1, w=16, h=13, d=7):
    c = Canvas(w + 6, h + d + 6)
    fx, fy = (w + 6) // 2, h + d + 2
    x0 = fx - w // 2
    wd = ramp('#9a6a42', 7)
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    front = c.m('rect', x0, fy - h, x0 + w, fy)
    top = c.m('rect', x0, fy - h - d, x0 + w, fy - h)
    tn = noise(c.H, c.W, 2, seed, 1)
    c.part(top, wd, 4.6 + (tn - 0.5) * 0.8 + ((yy - (fy - h - d)) % 4 == 3) * -1.6, X.UP[0])
    c.part(front, wd, 3.0 + (tn - 0.5) * 0.8 + ((yy - (fy - h)) % 4 == 3) * -1.5, X.SOUTH[0])
    # frame: border boards + diagonal brace
    fr = front & ((xx < x0 + 2) | (xx >= x0 + w - 2) | (yy < fy - h + 2) | (yy >= fy - 2))
    c.part(fr, wd, 3.8 + (yy < fy - h + 1) * 0.8, X.SOUTH[0])
    br = c.m('line', [(x0 + 2, fy - 3), (x0 + w - 3, fy - h + 2)], 2) & front & ~fr
    c.part(br, wd, 3.9, X.SOUTH[0])
    c.darken(ndi.binary_dilation(br, [[0, 0, 0], [0, 0, 0], [0, 1, 0]]) & ~br & front & ~fr, 0.7)
    c.darken(c.m('rect', x0, fy - h, x0 + w, fy - h + 1), 0.6)           # edge under the lid
    for x, y in ((x0 + 1, fy - h + 1), (x0 + w - 2, fy - h + 1), (x0 + 1, fy - 2), (x0 + w - 2, fy - 2)):
        c.px([(x, y)], '#d8c8a0')
    return c, (fx, fy)


def sacks(seed=1):
    rng = np.random.default_rng(seed)
    c = Canvas(30, 22)
    fx, fy = 15, 19
    cl = ramp('#b8a07a', 7)
    for (dx, dy, r) in ((-6, -1, 6), (6, -1, 6), (0, -6, 6)):
        cx, cy = fx + dx, fy + dy - r * 0.8
        m = c.m('ellipse', cx, cy, r, r * 0.9) | c.m('poly', [(cx - 2, cy - r * 0.8), (cx, cy - r * 1.35), (cx + 2, cy - r * 0.8)])
        n, lam = sphere(c.W, c.H, cx - 1, cy - 1, r + 1, r)
        c.part(m, cl, lam_tone(lam, 0.8, 5.2), n, sep=True)
        c.px([(int(cx) - 1, int(cy - r * 0.8)), (int(cx), int(cy - r * 0.8)), (int(cx) + 1, int(cy - r * 0.8))], '#6a5040')
    return c, (fx, fy)


# ---------------------------------------------------------------- texture helpers (tone fields for Canvas.part)
def stone_courses(c, mask, rmp, normal, seed=1, row=5, wmin=6, wmax=12, base=3.2, mortar=1.0, moss=None):
    """irregular stone courses: each stone lit on its top / left edge, dark on bottom / right, dark mortar gaps"""
    rng = np.random.default_rng(seed)
    H, W = c.H, c.W
    ys, xs = np.nonzero(mask)
    if not len(ys):
        return
    tone = np.full((H, W), base)
    gap = np.zeros((H, W), bool)
    y0 = ys.min()
    for r, y in enumerate(range(ys.max(), y0 - row, -row)):
        x = xs.min() - rng.integers(0, wmax)
        while x < xs.max() + 1:
            sw = int(rng.integers(wmin, wmax + 1))
            yt, yb = y - row + 1, y
            xl, xr = x, x + sw - 1
            jit = rng.uniform(-0.5, 0.5)
            sl = (slice(max(yt, 0), max(yb + 1, 0)), slice(max(xl, 0), max(xr + 1, 0)))
            tone[sl] = base + jit
            if 0 <= yt < H:
                tone[yt, max(xl, 0):max(xr, 0)] = base + 1.2 + jit       # lit top edge
            if 0 <= yb < H:
                gap[yb, max(xl, 0):max(xr + 1, 0)] = True                 # mortar under
            if 0 <= xr < W:
                gap[max(yt, 0):max(yb + 1, 0), xr] = True                 # mortar right
            if 0 <= yb - 1 < H and xr - 1 >= 0:
                tone[yb - 1, max(xl + 1, 0):max(xr, 0)] = base - 0.8 + jit  # shaded underside
            if rng.random() < 0.18 and 0 <= yt + 1 < H and xl + 2 < W:   # chip
                tone[yt + 1, max(xl + 2, 0)] = base - 1.5
            x += sw
    tone[gap] = mortar
    c.part(mask, rmp, tone, normal, clean=False)
    if moss is not None:
        mm = mask & gap & (noise(H, W, 5, seed + 7, 2) > 0.62)
        c.part(mm | (mask & ndi.binary_dilation(mm) & (noise(H, W, 3, seed + 8, 1) > 0.7)), moss, 3 + (np.random.default_rng(seed).random((H, W)) > 0.6), normal, clean=False)


def planks(c, mask, rmp, normal, seed=1, vertical=False, pw=4, base=3.0, nails=True):
    rng = np.random.default_rng(seed)
    H, W = c.H, c.W
    yy, xx = np.mgrid[0:H, 0:W]
    coord = xx if vertical else yy
    along = yy if vertical else xx
    k = (coord // pw)
    var = rng.uniform(-0.6, 0.6, int(max(H, W) / pw) + 2)[k]
    tone = base + var
    tone = np.where(coord % pw == 0, base + 1.0 + var, tone)                 # lit edge of each board
    tone = np.where(coord % pw == pw - 1, 0.9, tone)                           # gap
    grain = noise(H, W, 1.5, seed + 3, 1) if True else 0
    tone = tone + (grain - 0.5) * 0.5 * (coord % pw != pw - 1)
    # board ends (joints) at random places
    ends = (rng.random((H, W)) < 0.012) & (coord % pw != pw - 1)
    endm = ndi.binary_dilation(ends, np.ones((pw, 1) if not vertical else (1, pw), bool)) & (coord % pw != pw - 1)
    tone = np.where(endm, 1.0, tone)
    c.part(mask, rmp, tone, normal, clean=False)
    if nails:
        nl = mask & (coord % pw == pw // 2) & ((along % 13) == 3)
        c.px(nl, rmp[1])


def shingles(c, mask, rmp, normal, seed=1, tw=5, th=4, base=3.2, moss=None, rows_light=True):
    """overlapping roof tiles seen from above: staggered rows, rounded tile bottoms, a shadow row under each course"""
    rng = np.random.default_rng(seed)
    H, W = c.H, c.W
    yy, xx = np.mgrid[0:H, 0:W]
    ys = np.nonzero(mask)[0]
    top = ys.min()
    r = (yy - top) // th
    ry = (yy - top) % th
    off = (r % 2) * (tw // 2)
    col = (xx + off) // tw
    cx = (xx + off) % tw
    tid = r * 997 + col
    var = rng.uniform(-0.6, 0.6, int(tid.max()) + 2)[np.clip(tid, 0, None)]
    nrow = int(r.max()) + 1
    slope = (r / max(nrow - 1, 1)) * -0.7                           # upper courses catch more light
    tone = base + var + slope
    tone = np.where(ry == 0, base - 1.4 + slope, tone)               # shadow under the course above
    tone = np.where(ry == th - 1, base + 1.0 + var * 0.5 + slope, tone)   # lit lip of the tile
    split = (cx == tw - 1) & (ry < th - 1)
    tone = np.where(split, base - 1.6 + slope, tone)
    rnd = (ry == th - 1) & ((cx == tw - 1) | (cx == 0))
    tone = np.where(rnd, base - 0.6 + slope, tone)                   # rounded tile ends
    bottom = ry == 0
    c.part(mask, rmp, tone, normal, clean=False)
    if moss is not None:
        mn = noise(H, W, 6, seed + 11, 2)
        mm = mask & (mn > 0.74) & (noise(H, W, 1.3, seed + 13, 1) > 0.35)
        c.part(mm, moss, 2.6 + (ry == 0) * 1.4 + (noise(H, W, 1.5, seed + 12, 1) > 0.6) * 0.8, normal, clean=False)


def window(c, x, y, w=12, h=14, lit=True, shutters='#4a6a7a', box=True, seed=1, wood=WOOD_D):
    """framed 4-pane window with sill, shutters and a flower box; x, y = top-left of the frame"""
    rng = np.random.default_rng(seed)
    wd = ramp(wood, 7)
    fr = c.m('rect', x, y, x + w, y + h)
    c.part(fr, wd, 2.6, X.SOUTH[0])
    gl = c.m('rect', x + 2, y + 2, x + w - 2, y + h - 2)
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    if lit:
        gr = ramp('#e8a048', 7)
        t = 4.2 + (yy < y + h * 0.55) * 1.0 - ((xx - x) > w * 0.6) * 0.6
        c.part(gl, gr, t, X.SOUTH[0], emit=1.0)
        # curtain shapes in silhouette
        cur = gl & (((xx - x - 2) < 2) | ((x + w - 3 - xx) < 2)) & (yy < y + h - 4)
        c.part(cur, ramp('#a04a4a', 7), 3.6, X.SOUTH[0], emit=0.6)
    else:
        gr = ramp('#3a4a6a', 7)
        t = 2.4 + (((xx - x) - (yy - y)) % 7 == 0) * 2.6
        c.part(gl, gr, t, X.SOUTH[0])
    # cross bars
    cb = (gl & (xx == x + w // 2)) | (gl & (yy == y + h // 2))
    c.part(cb, wd, 2.0, X.SOUTH[0], clean=False)
    c.px([(x + 1, y + 1), (x + 2, y + 1), (x + 1, y + 2)], wd[5])
    # lintel + sill
    c.part(c.m('rect', x - 1, y - 2, x + w + 1, y), wd, 3.6, X.SOUTH[0])
    c.part(c.m('rect', x - 2, y + h, x + w + 2, y + h + 2), ramp(STONE, 7), 4.0 + (yy == y + h) * 1.0, X.SOUTH[0])
    if shutters:
        sr = ramp(shutters, 7)
        for sx in (x - 5, x + w + 1):
            sm = c.m('rect', sx, y, sx + 4, y + h)
            planks(c, sm, sr, X.SOUTH[0], seed=seed + sx, vertical=True, pw=2, base=3.2, nails=False)
            c.part(c.m('rect', sx, y + 3, sx + 4, y + 4) | c.m('rect', sx, y + h - 4, sx + 4, y + h - 3), sr, 1.5, X.SOUTH[0])
    if box:
        bx = c.m('rect', x - 1, y + h + 2, x + w + 1, y + h + 6)
        planks(c, bx, wd, X.SOUTH[0], seed=seed + 5, pw=2, base=3.0, nails=False)
        fl_cols = ['#d8506a', '#f0c048', '#e8e0f0', '#c86ad8']
        leaves = ramp('#3f7a30', 7)
        for i in range(x - 1, x + w + 1):
            hgt = rng.integers(2, 5)
            for j in range(hgt):
                c.px([(i, y + h + 2 - j)], leaves[rng.integers(2, 6)])
        for _ in range(w // 2):
            fx = int(rng.integers(x, x + w)); fy = int(y + h + 2 - rng.integers(2, 5))
            col = fl_cols[rng.integers(len(fl_cols))]
            c.px([(fx, fy), (fx + 1, fy), (fx, fy - 1)], col); c.px([(fx, fy - 1)], '#fff4d8')


def cottage(seed=1, w=72, wall_h=40, roof_h=30, lit=True, roof=0, wall='timber', door_x=None, chimney=True,
            sign=False, ivy=False, dormer=False, clutter=True):
    rng = np.random.default_rng(seed)
    ov = 5
    W, H = w + 2 * ov + 30, wall_h + roof_h + 40
    c = Canvas(W, H)
    fx, fy = W // 2, H - 4
    x0, x1 = fx - w // 2, fx + w // 2
    yy, xx = np.mgrid[0:H, 0:W]
    eave = fy - wall_h
    ridge = eave - roof_h
    # ---- walls
    st = ramp('#8a8070', 7)
    base_h = 7
    stone_courses(c, c.m('rect', x0, fy - base_h, x1, fy), st, X.SOUTH[0], seed=seed, row=4, wmin=5, wmax=10, base=3.0,
                  moss=ramp('#4a7a34', 7))
    wm = c.m('rect', x0, eave, x1, fy - base_h)
    if wall == 'timber':
        pl = ramp(PLASTER, 7)
        pn = noise(H, W, 4, seed + 1, 2)
        c.part(wm, pl, 3.4 + (pn - 0.5) * 1.1 + (pn > 0.78) * -0.9, X.SOUTH[0])
        # patches where plaster fell off: bricks show
        for _ in range(2):
            px_, py_ = int(rng.integers(x0 + 4, x1 - 12)), int(rng.integers(eave + 6, fy - base_h - 8))
            pm = c.m('ellipse', px_ + 4, py_ + 3, 5, 3) & wm
            stone_courses(c, pm, ramp('#a05a40', 7), X.SOUTH[0], seed=seed + px_, row=2, wmin=3, wmax=4, base=2.8, mortar=1.6)
        tb = ramp('#5a3a2c', 7)
        beams = c.m('rect', x0, eave, x1, eave + 3) | c.m('rect', x0, fy - base_h - 3, x1, fy - base_h) | \
            c.m('rect', x0, eave + (wall_h - base_h) // 2 - 1, x1, eave + (wall_h - base_h) // 2 + 2)
        posts = np.zeros((H, W), bool)
        for px_ in np.linspace(x0, x1 - 3, max(3, w // 18 + 1)).astype(int):
            posts |= c.m('rect', px_, eave, px_ + 3, fy - base_h)
        braces = np.zeros((H, W), bool)
        ps = np.linspace(x0, x1 - 3, max(3, w // 18 + 1)).astype(int)
        mid = eave + (wall_h - base_h) // 2
        for i in range(len(ps) - 1):
            if rng.random() < 0.6:
                a, b = ps[i] + 3, ps[i + 1]
                if rng.random() < 0.5:
                    braces |= c.m('line', [(a, mid), (b, eave + 3)], 2)
                else:
                    braces |= c.m('line', [(a, eave + 3), (b, mid)], 2)
        tim = (beams | posts | braces) & wm
        c.part(tim, tb, 2.6 + (noise(H, W, 1.5, seed + 2, 1) - 0.5) * 0.8 + (yy == eave + 3) * 0 , X.SOUTH[0], clean=False)
        c.darken(ndi.binary_dilation(tim, [[0, 0, 0], [0, 0, 0], [0, 1, 0]]) & ~tim & wm, 0.82)    # shade under beams
        c.px(tim & ((xx + yy * 3) % 11 == 0) & (rng.random((H, W)) < 0.5), tb[4])
    elif wall == 'planks':
        planks(c, wm, ramp('#7a5a40', 7), X.SOUTH[0], seed=seed, pw=4, base=3.0)
    else:
        stone_courses(c, wm, ramp('#9a9284', 7), X.SOUTH[0], seed=seed + 3, row=5, wmin=6, wmax=12, base=3.3,
                      moss=ramp('#4a7a34', 7))
    # shadow of the eave on the wall top
    c.darken(c.m('rect', x0, eave, x1, eave + 4) & wm, 0.6)
    c.darken(c.m('rect', x0, eave + 4, x1, eave + 6) & wm & ((xx + yy) % 2 == 0), 0.8)
    # ---- door
    dx = door_x if door_x is not None else int(rng.choice([x0 + 10, x1 - 26, fx - 7]))
    dw, dh = 14, 22
    dtop = fy - base_h - dh + 4
    door = c.m('rect', dx, dtop + 3, dx + dw, fy) | c.m('ellipse', dx + dw / 2, dtop + 3, dw / 2, 3.5)
    frame = ndi.binary_dilation(door, np.ones((5, 5), bool)) & ~door & (yy < fy)
    stone_courses(c, frame, ramp('#9a9284', 7), X.SOUTH[0], seed=seed + 9, row=3, wmin=2, wmax=4, base=3.6)
    dc = ['#5a3a2c', '#3a4a6a', '#6a2e2a'][seed % 3]
    planks(c, door, ramp(dc, 7), X.SOUTH[0], seed=seed + 4, vertical=True, pw=3, base=2.8, nails=False)
    ir = ramp(IRON, 7)
    for hy in (dtop + 6, fy - 6):
        c.part(c.m('rect', dx, hy, dx + 7, hy + 2), ir, 2.5 + (yy == hy) * 1.5, X.SOUTH[0])
    c.px([(dx + dw - 4, dtop + 13), (dx + dw - 4, dtop + 14)], '#d8b060')
    c.part(c.m('rect', dx - 3, fy - 1, dx + dw + 3, fy + 2), ramp(STONE, 7), 4.4 + (yy == fy - 1) * 1.0, X.UP[0])    # step
    # door lantern
    lx = dx + dw + 4
    c.part(c.m('rect', lx, dtop + 1, lx + 1, dtop + 4), ir, 2.0, X.SOUTH[0])
    lan = c.m('rect', lx - 1, dtop + 4, lx + 4, dtop + 10)
    c.part(lan, ir, 2.0, X.SOUTH[0])
    c.part(c.m('rect', lx, dtop + 5, lx + 3, dtop + 9), ramp('#f0b050', 7), 5.0 + (yy == dtop + 5) * 1, X.SOUTH[0],
           emit=1.0 if lit else 0.0)
    # ---- windows
    spots = [p for p in np.linspace(x0 + 8, x1 - 22, 4).astype(int) if abs(p + 6 - (dx + dw / 2)) > 20]
    for i, wx in enumerate(spots[:3]):
        window(c, int(wx), eave + 9, 12, 13, lit=lit and rng.random() < 0.85, shutters=['#4a6a7a', '#6a7a4a', '#7a4a4a'][seed % 3],
               box=rng.random() < 0.75, seed=seed * 10 + i)
    # ---- ivy up a corner
    if ivy:
        side = x0 + 1 if rng.random() < 0.5 else x1 - 10
        iv = ramp('#3f7a30', 7)
        vm = np.zeros((H, W), bool)
        for _ in range(60):
            vx = side + rng.normal(4, 3); vy = fy - rng.uniform(0, wall_h * 1.05) ** 1.0
            vm |= c.m('ellipse', vx, vy, rng.uniform(1.5, 3), rng.uniform(1.2, 2.2))
        vm &= (yy > eave - 2) & (xx >= x0) & (xx < x1)
        n_, lam_ = sphere(W, H, side + 4, fy - wall_h / 2, 8, wall_h)
        c.part(vm, iv, 2.2 + (noise(H, W, 1.4, seed + 21, 1) > 0.5) * 1.6, X.SOUTH[0])
    # ---- roof
    rm = c.m('rect', x0 - ov, ridge + 3, x1 + ov, eave + 2)
    rr = ramp(ROOFT[roof], 7)
    if roof == 0:
        barrel_tiles(c, rm, rr, X.ROOF[0], seed=seed, tw=5, th=6, base=3.4, moss=ramp('#5a7a34', 7))
    else:
        scale_tiles(c, rm, rr, X.ROOF[0], seed=seed, tw=7, th=5, base=3.4, moss=ramp('#5a7a34', 7))
    # light falloff across the roof: upper rows brighter, eave rows darker
    c.darken(rm & (yy > eave - 6), 0.86)
    # verge boards at both ends + fascia
    wd = ramp(WOOD_D, 7)
    for vx in (x0 - ov, x1 + ov - 3):
        c.part(c.m('rect', vx, ridge + 2, vx + 3, eave + 3), wd, 3.0 + (xx == vx) * 1.0, X.SOUTH[0])
    c.part(c.m('rect', x0 - ov, eave + 1, x1 + ov, eave + 3), wd, 2.4 + (yy == eave + 1) * 1.4, X.SOUTH[0])
    # ridge cap: rounded ridge tiles
    cap = c.m('rect', x0 - ov - 1, ridge, x1 + ov + 1, ridge + 4)
    t = 4.4 + (yy == ridge) * 1.2 - (yy == ridge + 3) * 2.6 - ((xx - x0) % 7 == 0) * 1.6
    c.part(cap, rr, t, X.UP[0], clean=False)
    if dormer:
        dxm = int(rng.integers(x0 + 12, x1 - 24))
        dm = c.m('rect', dxm, ridge + 12, dxm + 16, eave - 4)
        planks(c, dm, ramp('#7a5a40', 7), X.SOUTH[0], seed=seed + 31, pw=3, base=3.0, nails=False)
        window(c, dxm + 3, ridge + 15, 10, 9, lit=lit, shutters=None, box=False, seed=seed + 32)
        drm = c.m('poly', [(dxm - 3, ridge + 13), (dxm + 8, ridge + 5), (dxm + 19, ridge + 13)])
        scale_tiles(c, drm, rr, X.ROOF[0], seed=seed + 33, tw=5, th=4, base=3.8)
    if chimney:
        cxm = int(x1 - 16 - rng.integers(0, 20))
        ch = c.m('rect', cxm, ridge - 10, cxm + 9, ridge + 12)
        stone_courses(c, ch, ramp('#a05a40', 7), X.SOUTH[0], seed=seed + 40, row=3, wmin=3, wmax=5, base=3.2, mortar=1.4)
        c.part(c.m('rect', cxm - 1, ridge - 12, cxm + 10, ridge - 9), ramp('#8a8070', 7), 4.0 + (yy == ridge - 12) * 1.2, X.UP[0])
        c.part(c.m('rect', cxm + 2, ridge - 12, cxm + 7, ridge - 11), ramp('#3a2a2a', 7), 0.5, X.UP[0])
        c.darken(c.m('rect', cxm + 9, ridge - 9, cxm + 12, ridge + 12) & rm, 0.7)       # chimney shadow on the roof
    if sign:
        sxp = x1 + 1
        c.part(c.m('rect', sxp, eave + 6, sxp + 12, eave + 8), ir, 2.4, X.SOUTH[0])
        board = c.m('rect', sxp + 2, eave + 10, sxp + 13, eave + 19)
        planks(c, board, ramp('#9a6a42', 7), X.SOUTH[0], seed=seed + 50, pw=3, base=3.4, nails=False)
        c.px([(sxp + 4, eave + 8), (sxp + 4, eave + 9), (sxp + 11, eave + 8), (sxp + 11, eave + 9)], '#4a3a30')
        # a painted mug on the sign
        c.px([(sxp + 6, eave + 13), (sxp + 7, eave + 13), (sxp + 8, eave + 13), (sxp + 6, eave + 14), (sxp + 7, eave + 14),
              (sxp + 8, eave + 14), (sxp + 6, eave + 15), (sxp + 7, eave + 15), (sxp + 8, eave + 15), (sxp + 9, eave + 14)], '#e8c060')
    if clutter:
        # firewood stack against the wall + a barrel
        sx = x0 + 2 if dx > fx else x1 - 18
        for r_ in range(3):
            for k in range(5 - r_):
                lx_ = sx + k * 3 + r_ * 1.5; ly_ = fy - 2 - r_ * 3
                lg = c.m('ellipse', lx_ + 1.5, ly_, 1.7, 1.6)
                c.part(lg, ramp('#b08058', 7), 4.0, X.SOUTH[0])
                c.px([(int(lx_ + 1), int(ly_))], '#e0c090')
                c.px([(int(lx_ + 2), int(ly_ + 1))], '#5a3a2c')
    return c, (fx, fy)


def barrel_tiles(c, mask, rmp, normal, seed=1, tw=5, th=6, base=3.2, moss=None):
    """clay barrel tiles: vertical rounded channels (lit left, shaded right), course breaks with a lit lip"""
    rng = np.random.default_rng(seed)
    H, W = c.H, c.W
    yy, xx = np.mgrid[0:H, 0:W]
    ys = np.nonzero(mask)[0]
    top, bot = ys.min(), ys.max()
    colm = xx // tw
    cx = xx % tw
    r = (bot - yy) // th
    ry = (bot - yy) % th
    jitter = (colm % 2) * (th // 2)
    ry = (bot - yy + jitter) % th
    across = np.array([1.0, 0.9, 0.4, -0.3, -1.2] + [-1.2] * 8)[cx] if tw <= 5 else np.interp(cx, [0, tw - 1], [1.0, -1.2])
    slope = (yy - top) / max(bot - top, 1) * -0.6
    var = rng.uniform(-0.4, 0.4, (H // th + 3) * (W // tw + 3)).reshape(H // th + 3, W // tw + 3)
    tone = base + across + slope + var[np.clip((bot - yy + jitter) // th, 0, H // th + 2), colm]
    tone = np.where(ry == th - 1, base + 1.6 + slope, tone)      # lit lip at the top of each tile end
    tone = np.where(ry == 0, base - 1.8 + slope, tone)          # dark under the lip
    tone = np.where(cx == tw - 1, np.minimum(tone, base - 1.7), tone)   # channel between rows
    c.part(mask, rmp, tone, normal, clean=False)
    if moss is not None:
        mm = mask & (noise(H, W, 6, seed + 11, 2) > 0.76) & (noise(H, W, 1.3, seed + 13, 1) > 0.35) & (cx >= tw - 2)
        c.part(mm, moss, 3.0 + (rng.random((H, W)) > 0.6), normal, clean=False)


def scale_tiles(c, mask, rmp, normal, seed=1, tw=7, th=5, base=3.2, moss=None):
    """fish-scale slates: staggered rows of round-bottomed slates"""
    rng = np.random.default_rng(seed)
    H, W = c.H, c.W
    yy, xx = np.mgrid[0:H, 0:W]
    top = np.nonzero(mask)[0].min()
    r = (yy - top) // th
    off = (r % 2) * (tw // 2)
    u = ((xx + off) % tw) - (tw - 1) / 2
    v = (yy - top) % th
    # inside a slate when within the rounded bottom: |u| small near the bottom
    edge_r = np.sqrt(np.clip(((tw / 2) ** 2) - u ** 2, 0, None)) * (th - 1) / (tw / 2)
    out = v > edge_r + 0.2
    slope = (yy - top) / max(np.nonzero(mask)[0].max() - top, 1) * -0.6
    tid = r * 1000 + (xx + off) // tw
    tid = np.clip(tid, 0, None)
    var = rng.uniform(-0.5, 0.5, int(tid.max()) + 2)[tid]
    tone = base + var + slope - u * 0.18
    tone = np.where(v == 0, base - 1.5 + slope, tone)
    tone = np.where(out, base - 1.7 + slope, tone)               # gap between round bottoms = shade of course below
    bott = (~out) & (np.roll(out, -1, 0) | (v == th - 1))
    tone = np.where(bott, base + 1.1 + slope, tone)              # lit round rim
    c.part(mask, rmp, tone, normal, clean=False)
    if moss is not None:
        mm = mask & (noise(H, W, 6, seed + 11, 2) > 0.76) & (noise(H, W, 1.3, seed + 13, 1) > 0.4)
        c.part(mm, moss, 3.0 + (rng.random((H, W)) > 0.6), normal, clean=False)


def lamppost(seed=1, lit=True, h=34):
    c = Canvas(20, h + 14)
    fx, fy = 10, h + 10
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    ir = ramp('#3e3c4a', 7)
    st = ramp(STONE, 7)
    # stone foot
    c.part(c.m('rect', fx - 4, fy - 4, fx + 4, fy), st, 3.2 + (xx < fx - 1) * 1.0 + (yy == fy - 4) * 1.0, X.SOUTH[0])
    n, lam = cyl_v(c.W, c.H, fx, 2)
    c.part(c.m('rect', fx - 1, fy - h, fx + 2, fy - 4), ir, lam_tone(lam, 1.5, 4.5), n)
    c.part(c.m('rect', fx - 2, fy - 10, fx + 3, fy - 8), ir, 3.5 + (yy == fy - 10), X.SOUTH[0])
    # lantern cage
    top = fy - h - 10
    c.part(c.m('poly', [(fx - 5, top + 3), (fx, top - 1), (fx + 5, top + 3)]), ir, 3.0 + (xx < fx) * 1.2, X.UP[0])
    cage = c.m('rect', fx - 4, top + 3, fx + 5, top + 11)
    c.part(cage, ir, 2.2, X.SOUTH[0])
    gl = c.m('rect', fx - 3, top + 4, fx + 4, top + 10) & ~(xx == fx)
    c.part(gl, ramp('#f0b050', 7), 5.0 + (yy < top + 6) * 1.0 - (xx > fx + 1) * 0.6, X.SOUTH[0], emit=1.0 if lit else 0)
    c.part(c.m('rect', fx - 4, top + 10, fx + 5, top + 12), ir, 3.0, X.SOUTH[0])
    c.px([(fx - 1, top + 12), (fx, top + 12), (fx + 1, top + 12)], ir[1])
    return c, (fx, fy)


def well(seed=1):
    c = Canvas(44, 52)
    fx, fy = 22, 48
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    st = ramp('#8e8676', 7)
    # round stone ring: front band
    ring = c.m('rect', fx - 16, fy - 12, fx + 16, fy - 1) | c.m('ellipse', fx, fy - 2, 16, 4)
    n, lam = cyl_v(c.W, c.H, fx, 17)
    stone_courses(c, ring, st, n, seed=seed, row=4, wmin=4, wmax=7, base=3.1, moss=ramp('#4a7a34', 7))
    c.darken(ring & (xx > fx + 8), 0.8)
    top = c.m('ellipse', fx, fy - 12, 16, 5)
    c.part(top, st, 4.4 + ((xx + yy) % 5 == 0) * -1.2, X.UP[0])
    water = c.m('ellipse', fx, fy - 12, 12, 3.2)
    c.part(water, ramp('#2a3a5a', 7), 1.2 + (yy > fy - 12) * 1.0 + ((xx - fx) % 6 == 0) * (yy == fy - 12) * 3, X.UP[0])
    # posts + roof
    wd = ramp(WOOD_D, 7)
    for px_ in (fx - 14, fx + 12):
        c.part(c.m('rect', px_, fy - 36, px_ + 3, fy - 10), wd, 3.0 + (xx == px_) * 1.2, X.SOUTH[0])
    c.part(c.m('rect', fx - 13, fy - 30, fx + 13, fy - 28), wd, 3.4, X.SOUTH[0])                         # crank axle
    c.part(c.m('rect', fx - 1, fy - 29, fx + 2, fy - 18), ramp('#b09068', 7), 3.6, X.SOUTH[0])          # rope
    bk = c.m('rect', fx - 3, fy - 19, fx + 4, fy - 13)
    c.part(bk, ramp(WOOD, 7), 3.2 + (xx < fx) * 0.8, X.SOUTH[0])
    c.part(c.m('rect', fx - 3, fy - 17, fx + 4, fy - 16), ramp(IRON, 7), 3.0, X.SOUTH[0])
    roof = c.m('poly', [(fx - 20, fy - 34), (fx, fy - 46), (fx + 20, fy - 34), (fx + 20, fy - 32), (fx - 20, fy - 32)])
    scale_tiles(c, roof, ramp(ROOFT[0], 7), X.ROOF[0], seed=seed + 2, tw=5, th=4, base=3.6)
    c.part(c.m('rect', fx - 21, fy - 33, fx + 21, fy - 31), wd, 2.6 + (yy == fy - 33), X.SOUTH[0])
    return c, (fx, fy)


def fence(seed=1, n=5, vertical=False):
    rng = np.random.default_rng(seed)
    if vertical:
        c = Canvas(14, n * 12 + 24)
        fx, fy = 7, n * 12 + 20
        wd = ramp('#8a6444', 7)
        xx = np.mgrid[0:c.H, 0:c.W][1]
        rail = c.m('rect', fx - 1, fy - n * 12 - 9, fx + 2, fy - 4)
        c.part(rail, wd, 3.0 + (xx == fx - 1) * 1.0, X.SOUTH[0])
        for i in range(n, -1, -1):
            y = fy - i * 12
            c.part(c.m('rect', fx - 2, y - 10, fx + 3, y), wd, 3.0 + (xx == fx - 2) * 1.2 - (xx == fx + 2) * 1.0, X.SOUTH[0], sep=True)
            c.part(c.m('rect', fx - 2, y - 11, fx + 3, y - 10), wd, 4.8, X.UP[0])
        return c, (fx, fy)
    c = Canvas(n * 10 + 8, 22)
    fx, fy = c.W // 2, 18
    wd = ramp('#8a6444', 7)
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    for i in range(n + 1):
        x = 3 + i * 10
        hh = 12 + int(rng.integers(-1, 2))
        c.part(c.m('rect', x, fy - hh, x + 3, fy), wd, 3.0 + (xx == x) * 1.2 - (xx == x + 2) * 0.8, X.SOUTH[0])
        c.part(c.m('poly', [(x, fy - hh), (x + 1.5, fy - hh - 2), (x + 3, fy - hh)]), wd, 4.6, X.UP[0])
    for ry_ in (fy - 9, fy - 4):
        rail = c.m('rect', 3, ry_, 3 + n * 10 + 3, ry_ + 2)
        c.part(rail, wd, 3.4 + (yy == ry_) * 1.2, X.SOUTH[0], sep=True)
    return c, (fx, fy)


def signpost(seed=1):
    c = Canvas(30, 34)
    fx, fy = 15, 31
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    wd = ramp('#7a5a40', 7)
    c.part(c.m('rect', fx - 1, fy - 26, fx + 2, fy), wd, 3.0 + (xx == fx - 1) * 1.2, X.SOUTH[0])
    for (y, d) in ((fy - 24, 1), (fy - 17, -1)):
        x0 = fx - 10 if d > 0 else fx - 12
        pts = [(x0, y), (x0 + 20, y), (x0 + 23, y + 2.5), (x0 + 20, y + 5), (x0, y + 5)] if d > 0 else \
            [(x0 + 3, y), (x0 + 23, y), (x0 + 23, y + 5), (x0 + 3, y + 5), (x0, y + 2.5)]
        b = c.m('poly', pts)
        planks(c, b, ramp('#a07a50', 7), X.SOUTH[0], seed=seed + y, pw=3, base=3.4, nails=False)
        for k in range(4):
            c.px([(x0 + 6 + k * 3, y + 2)], '#3a2a22')
    c.part(c.m('ellipse', fx, fy - 1, 4, 1.5), ramp('#4a7a34', 7), 3.0, X.UP[0])
    return c, (fx, fy)


def stall(seed=1, cloth='#b0483a'):
    rng = np.random.default_rng(seed)
    c = Canvas(56, 50)
    fx, fy = 28, 46
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    wd = ramp(WOOD, 7)
    for px_ in (fx - 22, fx + 19):
        c.part(c.m('rect', px_, fy - 34, px_ + 3, fy), ramp(WOOD_D, 7), 3.0 + (xx == px_) * 1.2, X.SOUTH[0])
    counter = c.m('rect', fx - 23, fy - 14, fx + 23, fy)
    planks(c, counter, wd, X.SOUTH[0], seed=seed, vertical=True, pw=4, base=3.0)
    c.part(c.m('rect', fx - 24, fy - 18, fx + 24, fy - 14), wd, 4.4 + (yy == fy - 18), X.UP[0])
    # goods on the counter: apples, bread, jars
    for i in range(9):
        gx = fx - 20 + i * 5
        kind = i % 3
        if kind == 0:
            for (ax, ay) in ((0, 0), (2, 0), (1, -2)):
                c.part(c.m('ellipse', gx + ax + 1, fy - 19 + ay, 1.6, 1.5), ramp('#c03a30', 7), 3.6, X.SOUTH[0])
                c.px([(gx + ax, fy - 20 + ay)], '#f8a080')
        elif kind == 1:
            c.part(c.m('ellipse', gx + 2, fy - 20, 3, 2), ramp('#c08a48', 7), 3.6 + (yy < fy - 20) * 1, X.UP[0])
            c.px([(gx + 1, fy - 21), (gx + 3, fy - 21)], '#7a4a28')
        else:
            c.part(c.m('rect', gx, fy - 24, gx + 4, fy - 18), ramp('#6a8ab0', 7), 3.0 + (xx == gx) * 2, X.SOUTH[0])
            c.part(c.m('rect', gx, fy - 25, gx + 4, fy - 24), ramp('#9a6a42', 7), 3.8, X.SOUTH[0])
    # striped awning, scalloped front edge
    aw = c.m('poly', [(fx - 27, fy - 30), (fx - 22, fy - 42), (fx + 22, fy - 42), (fx + 27, fy - 30)])
    stripe = ((xx - fx + 30) // 5) % 2 == 0
    cr = ramp(cloth, 7); wr = ramp('#e0d4b8', 7)
    c.part(aw & stripe, cr, 3.4 + (yy < fy - 38) * 0.8, X.ROOF[0])
    c.part(aw & ~stripe, wr, 3.4 + (yy < fy - 38) * 0.8, X.ROOF[0])
    for k in range(11):
        x = fx - 27 + k * 5
        sc = c.m('ellipse', x + 2.5, fy - 30, 2.6, 2.4) & (yy >= fy - 30)
        col = cr if ((x - fx + 30) // 5) % 2 == 0 else wr
        c.part(sc, col, 2.6 + (yy == fy - 30) * 0.8, X.SOUTH[0])
    return c, (fx, fy)


def cart(seed=1):
    c = Canvas(52, 36)
    fx, fy = 26, 33
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    wd = ramp('#8a6040', 7)
    bed = c.m('rect', fx - 20, fy - 22, fx + 16, fy - 9)
    planks(c, bed, wd, X.SOUTH[0], seed=seed, pw=4, base=3.0)
    c.part(c.m('rect', fx - 21, fy - 25, fx + 17, fy - 22), wd, 4.2, X.UP[0])
    # cargo: pumpkins + a sack
    for (px_, py_, r) in ((fx - 12, fy - 26, 4), (fx - 4, fy - 27, 5), (fx + 6, fy - 26, 4)):
        n, lam = sphere(c.W, c.H, px_ - 1, py_ - 1, r + 1, r)
        c.part(c.m('ellipse', px_, py_, r, r * 0.85), ramp('#d07a30', 7), lam_tone(lam, 1.2, 5.4) + ((xx - px_) % 3 == 0) * -0.8, n, sep=True)
        c.px([(px_, py_ - r), (px_, py_ - r - 1)], '#4a6a2a')
    c.part(c.m('line', [(fx + 16, fy - 12), (fx + 25, fy - 6)], 2), wd, 3.0, X.SOUTH[0])       # handle
    # wheel
    wx, wy, r = fx - 6, fy - 6, 7
    wh = c.m('ellipse', wx, wy, r, r) & ~c.m('ellipse', wx, wy, r - 2, r - 2)
    c.part(wh, ramp('#5a3a2c', 7), 3.0 + ((yy < wy) & (xx < wx)) * 1.2, X.SOUTH[0])
    for a in np.linspace(0, np.pi, 4, endpoint=False):
        sp = c.m('line', [(wx - np.cos(a) * (r - 2), wy - np.sin(a) * (r - 2)), (wx + np.cos(a) * (r - 2), wy + np.sin(a) * (r - 2))], 1)
        c.part(sp, ramp('#5a3a2c', 7), 3.2, X.SOUTH[0], clean=False)
    c.part(c.m('ellipse', wx, wy, 1.5, 1.5), ramp(IRON, 7), 4.0, X.SOUTH[0])
    return c, (fx, fy)


def haystack(seed=1):
    rng = np.random.default_rng(seed)
    c = Canvas(30, 26)
    fx, fy = 15, 23
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    m = c.m('ellipse', fx, fy - 8, 12, 9) | c.m('rect', fx - 12, fy - 8, fx + 12, fy)
    n, lam = sphere(c.W, c.H, fx - 3, fy - 12, 14, 12)
    straw = (np.sin(xx * 2.1 + yy * 0.6 + noise(c.H, c.W, 3, seed, 1) * 6) > 0.5)
    c.part(m, ramp('#c8a24a', 7), lam_tone(lam, 1.0, 5.0) + straw * 0.7, n)
    tuft = (rng.random((c.H, c.W)) < 0.08) & ndi.binary_dilation(m) & ~m & (yy < fy - 6)
    c.px(tuft, ramp('#c8a24a', 7)[4])
    c.part(c.m('rect', fx - 12, fy - 9, fx + 12, fy - 7), ramp('#8a6a3a', 7), 2.4, X.SOUTH[0])
    return c, (fx, fy)


def flowerbed(seed=1, w=30):
    rng = np.random.default_rng(seed)
    c = Canvas(w + 6, 18)
    fx, fy = c.W // 2, 15
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    box = c.m('rect', 3, fy - 6, w + 3, fy)
    stone_courses(c, box, ramp('#8e8676', 7), X.SOUTH[0], seed=seed, row=3, wmin=4, wmax=6, base=3.4)
    c.part(c.m('rect', 4, fy - 8, w + 2, fy - 6), ramp('#5a4030', 7), 2.0, X.UP[0])
    lv = ramp('#3f7a30', 7)
    fl = ['#d8506a', '#f0c048', '#e8e0f0', '#9a6ad8']
    for x in range(4, w + 2):
        for j in range(int(rng.integers(2, 6))):
            c.px([(x, fy - 7 - j)], lv[int(rng.integers(2, 6))])
    for _ in range(w // 2):
        x = int(rng.integers(5, w + 1)); y = int(fy - 9 - rng.integers(0, 4))
        col = fl[int(rng.integers(len(fl)))]
        c.px([(x, y), (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)], col); c.px([(x, y)], '#fff0c0')
    return c, (fx, fy)


def banner(seed=1, cloth='#8a2a2a'):
    c = Canvas(20, 50)
    fx, fy = 6, 47
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    wd = ramp(WOOD_D, 7)
    c.part(c.m('rect', fx - 1, fy - 44, fx + 2, fy), wd, 3.0 + (xx == fx - 1), X.SOUTH[0])
    c.part(c.m('ellipse', fx + 0.5, fy - 45, 2, 2), ramp('#c8a040', 7), 4.0 + (xx < fx), X.SOUTH[0])
    c.part(c.m('rect', fx, fy - 42, fx + 13, fy - 40), wd, 3.4, X.SOUTH[0])
    cl = c.m('poly', [(fx + 2, fy - 40), (fx + 13, fy - 40), (fx + 13, fy - 16), (fx + 7.5, fy - 20), (fx + 2, fy - 16)])
    fold = np.sin((xx - fx) * 1.1) * 0.9
    c.part(cl, ramp(cloth, 7), 3.2 + fold, X.SOUTH[0])
    # emblem: a gold keep
    for (x, y) in [(fx + 6, fy - 33), (fx + 9, fy - 33), (fx + 6, fy - 32), (fx + 7, fy - 32), (fx + 8, fy - 32), (fx + 9, fy - 32),
                   (fx + 6, fy - 31), (fx + 7, fy - 31), (fx + 8, fy - 31), (fx + 9, fy - 31), (fx + 6, fy - 30), (fx + 9, fy - 30),
                   (fx + 6, fy - 29), (fx + 7, fy - 29), (fx + 8, fy - 29), (fx + 9, fy - 29)]:
        c.px([(x, y)], '#e0b850')
    c.part(c.m('rect', fx + 2, fy - 40, fx + 13, fy - 38), ramp('#c8a040', 7), 3.6, X.SOUTH[0])
    return c, (fx, fy)


def keep(seed=1, lit=True, banner_col='#8a2a2a'):
    """the core keep: round stone tower on a wide plinth; the runner stands on the top deck.
    returns (canvas, foot); KEEP_DECK = px from foot up to the runner's feet"""
    rng = np.random.default_rng(seed)
    W, H = 136, 128
    c = Canvas(W, H)
    fx, fy = W // 2, H - 4
    yy, xx = np.mgrid[0:H, 0:W]
    st = ramp('#8e877a', 7); st2 = ramp('#7a7466', 7)
    moss = ramp('#4a7a34', 7)
    # ---- plinth: front band + top ring of setts
    prx, pry, ph = 60, 22, 7
    pcy = fy - ph - pry + 1
    band = (c.m('ellipse', fx, pcy + ph, prx, pry) & (yy >= pcy)) | c.m('rect', fx - prx, pcy, fx + prx, pcy + ph)
    n, lam = cyl_v(W, H, fx, prx + 2)
    stone_courses(c, band, st2, n, seed=seed, row=4, wmin=6, wmax=11, base=2.8, moss=moss)
    c.darken(band & (xx > fx + prx * 0.5), 0.85)
    top = c.m('ellipse', fx, pcy, prx, pry)
    # setts in rings on the top
    dx = xx + 0.5 - fx; dy = (yy + 0.5 - pcy) * (prx / pry)
    r = np.hypot(dx, dy); a = np.arctan2(dy, dx)
    ring = np.floor(r / 7).astype(int); seg = np.floor((a + np.pi) / (2 * np.pi) * np.maximum(np.round(2 * np.pi * (ring + 0.5) * 7 / 11), 6) + ring * 0.37).astype(int)
    import ground2 as G2
    ti, _, _ = G2.tiles_from_ids(ring * 4096 + seg, top, seed + 1, base=3.6)
    c.part(top, st, ti, X.UP[0], clean=False)
    rim = top & ~ndi.binary_erosion(top, np.ones((3, 3), bool))
    c.part(rim & (yy > pcy), st, 4.6, X.UP[0])
    # four bollards with iron rings on the plinth edge
    for ang in (0.35, 0.8, 2.34, 2.79):
        bx, by = fx + np.cos(ang) * (prx - 6), pcy + np.sin(ang) * (pry - 3)
        c.part(c.m('rect', bx - 2, by - 6, bx + 2, by), st, 3.2 + (xx < bx) * 1.2, X.SOUTH[0])
        c.part(c.m('ellipse', bx, by - 6, 2, 1), st, 5.0, X.UP[0])
    # ---- tower body
    trx, tbh = 31, 46
    tby = pcy + 4                       # base ellipse centre of the tower (sits a little forward on the plinth)
    tty = tby - tbh                     # top ellipse centre
    body = c.m('rect', fx - trx, tty, fx + trx, tby) | c.m('ellipse', fx, tby, trx, 11)
    # shadow the tower throws on the plinth top (to the right)
    c.darken(c.m('ellipse', fx + 18, tby + 2, trx + 4, 11) & top & ~body, 0.72)
    n, lam = cyl_v(W, H, fx - 4, trx + 2)
    # curved stone courses: rows follow the cylinder (offset by the ellipse)
    curve = (np.sqrt(np.clip(1 - ((xx + 0.5 - fx) / trx) ** 2, 0, 1)) * 11)
    yc = (yy - curve).astype(int)
    rowh = 5
    rowi = yc // rowh
    u = (np.arcsin(np.clip((xx + 0.5 - fx) / trx, -1, 1)) * trx * 1.25)
    sw = 9
    segi = np.floor((u + (rowi % 2) * sw / 2) / sw).astype(int)
    ids = rowi * 512 + segi
    ti, _, _ = G2.tiles_from_ids(ids, body, seed + 2, base=3.2, var=0.45)
    shade = lam_tone(lam, -2.2, 0.9)
    c.part(body, st, ti + shade, n, clean=False)
    c.darken(body & (xx > fx + trx * 0.55), 0.8)
    mm = body & (noise(H, W, 5, seed + 3, 2) > 0.7) & (yy > tby - 14)
    c.part(mm & (rng.random((H, W)) < 0.7), moss, 2.6 + (rng.random((H, W)) < 0.3) * 1.4, n, clean=False)
    # door: arch with warm light inside and an iron gate
    dw, dh = 16, 22
    dtop = tby + 9 - dh
    door = c.m('rect', fx - dw // 2, dtop + 5, fx + dw // 2, tby + 9) | c.m('ellipse', fx, dtop + 5, dw / 2, 6)
    frame = ndi.binary_dilation(door, np.ones((5, 5), bool)) & ~door & body
    ti2, _, _ = G2.tiles_from_ids((np.arctan2(yy - dtop - 5, xx - fx) * 4).astype(int) + (yy > dtop + 5) * ((yy // 4) * 16 + (xx > fx)), frame, seed + 4, base=4.0)
    c.part(frame, st, ti2, X.SOUTH[0], clean=False)
    glow = ramp('#e89040', 7)
    c.part(door, glow, 3.6 + (yy > dtop + 12) * 1.2, X.SOUTH[0], emit=1.0 if lit else 0.2)
    gate = door & (((xx - fx) % 4 == 0) | ((yy - dtop) % 6 == 0))
    c.part(gate, ramp('#3a3844', 7), 1.6, X.SOUTH[0], clean=False)
    # torches either side of the door
    for tx in (fx - dw // 2 - 8, fx + dw // 2 + 6):
        c.part(c.m('rect', tx, dtop + 8, tx + 2, dtop + 14), ramp(WOOD_D, 7), 3.0, X.SOUTH[0])
        c.part(c.m('rect', tx - 1, dtop + 7, tx + 3, dtop + 9), ramp(IRON, 7), 3.0, X.SOUTH[0])
        fl = c.m('poly', [(tx - 1, dtop + 7), (tx + 1, dtop), (tx + 3, dtop + 7)]) | c.m('ellipse', tx + 1, dtop + 5, 2, 2.5)
        c.part(fl, ramp('#ff9a3a', 7), 4.4 + (yy > dtop + 4) * 1.5, X.SOUTH[0], emit=1.0)
        c.px([(tx + 1, dtop + 4), (tx + 1, dtop + 5)], '#fff0b0', emit=1.0)
    # arrow slits
    for sx in (fx - 18, fx + 15):
        c.part(c.m('rect', sx, tty + 12, sx + 2, tty + 21), ramp('#1e1a24', 7), 1.0, X.SOUTH[0])
        c.px([(sx - 1, tty + 11), (sx + 2, tty + 11)], st[5])
    # banners hanging from the parapet
    for bx in (fx - 24, fx + 16):
        bm = c.m('poly', [(bx, tty + 6), (bx + 8, tty + 6), (bx + 8, tty + 26), (bx + 4, tty + 22), (bx, tty + 26)])
        c.part(bm, ramp(banner_col, 7), 3.2 + np.sin((xx - bx) * 1.3) * 0.8 - (bx > fx) * 0.8, X.SOUTH[0])
        c.part(c.m('rect', bx - 1, tty + 5, bx + 9, tty + 7), ramp('#c8a040', 7), 3.6, X.SOUTH[0])
        for (ex, ey) in ((3, 12), (4, 12), (2, 13), (3, 13), (4, 13), (5, 13), (3, 14), (4, 14), (3, 15), (4, 15)):
            c.px([(bx + ex, tty + ey)], '#e0b850')
    # ---- parapet: ring wall with merlons, deck inside
    prw = trx + 2
    deck = c.m('ellipse', fx, tty, trx - 3, 10)
    wall_top = c.m('ellipse', fx, tty, prw, 13) & ~deck
    ti3, _, _ = G2.tiles_from_ids((np.arctan2((yy - tty) * 2.4, xx - fx) * 9).astype(int), wall_top, seed + 5, base=4.2)
    c.part(wall_top, st, ti3, X.UP[0], clean=False)
    planks(c, deck, ramp('#7a5a40', 7), X.UP[0], seed=seed + 6, vertical=True, pw=4, base=3.0, nails=False)
    c.darken(deck & (yy < tty - 4), 0.7)                            # inner shade under the back wall
    c.part(c.m('ellipse', fx, tty + 1, 6, 2.5) & deck, ramp('#b08848', 7), 3.6, X.UP[0])   # little rope ring / hatch
    band = c.m('rect', fx - prw, tty, fx + prw, tty + 4) & ~c.m('ellipse', fx, tty, prw, 13) & body | \
        (c.m('ellipse', fx, tty + 3, prw, 13) & ~c.m('ellipse', fx, tty, prw, 13) & (yy > tty))
    n2, lam2 = cyl_v(W, H, fx - 4, prw + 2)
    c.part(band, st, 3.4 + lam_tone(lam2, -1.4, 0.8) + (yy == tty + 12) * 0.5, n2)
    # merlons along the front and back of the ring (front ones drawn last, over the deck)
    for k in range(12):
        ang = k / 12 * 2 * np.pi + 0.13
        mx, my = fx + np.cos(ang) * (prw - 2), tty + np.sin(ang) * 11.5
        mh = 6
        mw = 5 if abs(np.cos(ang)) < 0.8 else 3
        mer = c.m('rect', mx - mw / 2, my - mh, mx + mw / 2, my + 1)
        side = 3.4 + (-np.cos(ang)) * 0.8
        c.part(mer, st, side, X.SOUTH[0], sep=np.sin(ang) > 0)
        c.part(c.m('rect', mx - mw / 2, my - mh - 1, mx + mw / 2, my - mh + 1), st, 5.0, X.UP[0])
    return c, (fx, fy)


KEEP_DECK = 4 + 7 + 22 - 1 - 4 + 46 - 2     # foot -> top deck centre (see keep)


# ---------------------------------------------------------------- round 4: cozy dark fantasy
def shear(c, lean, fy):
    """lean a finished canvas: rows shift sideways by (fy - y) * lean (crooked old houses)"""
    H, W = c.H, c.W
    for y in range(H):
        d = int(round((fy - y) * lean))
        if d == 0:
            continue
        for arr in (c.rgb, c.n):
            arr[y] = np.roll(arr[y], d, axis=0)
        for arr in (c.a, c.e, c.pid, c.ink):
            arr[y] = np.roll(arr[y], d)
        if hasattr(c, 'sep_mask'):
            c.sep_mask[y] = np.roll(c.sep_mask[y], d)
    return c


def old_house(seed=1, lit=True, tall=False, lean=0.0, roof=3, wall='timber', w=None, ivy=False):
    """crooked old house: darker plaster, slate or plum roof, sagging, a little lean"""
    global PLASTER, ROOFT
    keep_p, keep_r = PLASTER, ROOFT
    PLASTER = '#a8957a'
    ROOFT = ['#8a3a30', '#5a3e5a', '#454a5e', '#4e4038']
    try:
        if tall:
            c, f = cottage(seed, w=w or 54, wall_h=52, roof_h=30, lit=lit, roof=roof, wall=wall, chimney=True, dormer=True,
                           clutter=False, ivy=ivy)
        else:
            c, f = cottage(seed, w=w or 66, wall_h=38, roof_h=30, lit=lit, roof=roof, wall=wall, ivy=ivy)
    finally:
        PLASTER, ROOFT = keep_p, keep_r
    if lean:
        pad = int(abs(lean) * c.H) + 2
        c2 = Canvas(c.W + 2 * pad, c.H)
        for nm in ('rgb', 'n'):
            getattr(c2, nm)[:, pad:pad + c.W] = getattr(c, nm)
        for nm in ('a', 'e', 'pid', 'ink'):
            getattr(c2, nm)[:, pad:pad + c.W] = getattr(c, nm)
        c2.sep_mask = np.zeros((c2.H, c2.W), bool)
        if hasattr(c, 'sep_mask'):
            c2.sep_mask[:, pad:pad + c.W] = c.sep_mask
        c2._pid = c._pid
        c = shear(c2, lean, f[1])
        f = (f[0] + pad, f[1])
    return c, f


def _branch(c, mask_acc, x, y, ang, length, width, depth, rng):
    if depth == 0 or length < 3:
        return
    x2, y2 = x + np.cos(ang) * length, y - np.sin(ang) * length
    seg = c.m('line', [(x, y), (x2, y2)], max(int(round(width)), 1))
    mask_acc |= seg
    n = 2 if depth > 1 else rng.integers(1, 3)
    for k in range(n):
        da = rng.uniform(0.35, 0.75) * (1 if k == 0 else -1)
        _branch(c, mask_acc, x2, y2, ang + da + rng.uniform(-0.15, 0.15), length * rng.uniform(0.6, 0.78), width * 0.62, depth - 1, rng)


def dead_tree(seed=1, size=1.0, lantern=True):
    rng = np.random.default_rng(seed)
    W, H = int(90 * size), int(100 * size)
    c = Canvas(W, H)
    fx, fy = W // 2, H - 4
    yy, xx = np.mgrid[0:H, 0:W]
    acc = np.zeros((H, W), bool)
    trunk_top = fy - 34 * size
    acc |= c.m('poly', [(fx - 6 * size, fy), (fx - 3 * size, trunk_top), (fx + 3 * size, trunk_top), (fx + 7 * size, fy)])
    acc |= c.m('poly', [(fx - 12 * size, fy + 1), (fx - 4, fy - 6 * size), (fx, fy)]) | c.m('poly', [(fx + 13 * size, fy + 1), (fx + 4, fy - 7 * size), (fx, fy)])
    for a0 in (1.2, 1.9, 1.55):
        _branch(c, acc, fx + rng.uniform(-2, 2), trunk_top + 2, a0 + rng.uniform(-0.1, 0.1), 16 * size, 4 * size, 4, rng)
    n, lam = cyl_v(W, H, fx, 8 * size)
    bk = ramp('#5a4a4a', 7)
    t = lam_tone(lam, 1.0, 4.4) + (noise(H, W, 2, seed, 1) - 0.5) * 0.8
    c.part(acc, bk, t, n)
    groove = acc & (np.sin(xx * 1.9 + noise(H, W, 5, seed + 1, 1) * 5) > 0.85) & (yy > trunk_top)
    c.darken(groove, 0.65)
    if lantern:
        ys, xs = np.nonzero(acc & (yy < trunk_top - 8) & ((xx - fx) > 10))
        if len(ys):
            i = np.argmax(xs - ys * 0.2); lx, ly = xs[i] - 2, ys[i] + 1
            c.part(c.m('rect', lx, ly, lx + 1, ly + 5), ramp('#3e3c4a', 7), 2.0, X.SOUTH[0])
            c.part(c.m('rect', lx - 2, ly + 5, lx + 3, ly + 11), ramp('#3e3c4a', 7), 2.0, X.SOUTH[0])
            c.part(c.m('rect', lx - 1, ly + 6, lx + 2, ly + 10), ramp('#f0a040', 7), 5.0, X.SOUTH[0], emit=1.0)
    return c, (fx, fy)


def graves(seed=1, n=3):
    rng = np.random.default_rng(seed)
    c = Canvas(18 * n + 14, 34)
    fy = 30
    st = ramp('#7a7884', 7)
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    order = list(range(n))
    for i in order:
        x = 8 + i * 18 + int(rng.integers(-3, 4)); y = fy - int(rng.integers(0, 8))
        kind = rng.integers(0, 3)
        tilt = rng.uniform(-0.12, 0.12)
        if kind == 0:
            m = c.m('rect', x - 5, y - 14, x + 5, y) | c.m('ellipse', x, y - 14, 5, 4)
        elif kind == 1:
            m = c.m('rect', x - 1, y - 18, x + 2, y) | c.m('rect', x - 5, y - 14, x + 6, y - 11)
        else:
            m = c.m('rect', x - 6, y - 10, x + 6, y) | c.m('poly', [(x - 6, y - 10), (x, y - 15), (x + 6, y - 10)])
        c.part(m, st, 3.2 + (xx < x - 2) * 1.0 - (xx > x + 3) * 0.9 + (noise(c.H, c.W, 2, seed + i, 1) - 0.5) * 0.6, X.SOUTH[0], sep=True)
        mo = m & (yy > y - 4) & (rng.random((c.H, c.W)) < 0.6)
        c.part(mo, ramp('#4a6a3a', 7), 3.0, X.SOUTH[0])
        c.px([(x - 2, y - 9), (x - 1, y - 9), (x, y - 9), (x + 1, y - 9), (x - 1, y - 7), (x, y - 7)], st[1])
        c.part(c.m('ellipse', x, y + 1, 7, 2) & ~m, ramp('#4a3a30', 7), 2.0, X.UP[0])
        if rng.random() < 0.6:
            cx_ = x + 5
            c.part(c.m('rect', cx_, y - 3, cx_ + 2, y + 1), ramp('#e0d4b8', 7), 4.0, X.SOUTH[0])
            c.px([(cx_, y - 4)], '#ffd070', emit=1.0); c.px([(cx_, y - 5)], '#fff0b0', emit=1.0)
    return c, (c.W // 2, fy)


def brazier(seed=1, lit=True):
    c = Canvas(22, 34)
    fx, fy = 11, 31
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    ir = ramp('#3e3a46', 7)
    for (a, b) in (((fx - 6, fy), (fx - 2, fy - 13)), ((fx + 6, fy), (fx + 2, fy - 13)), ((fx, fy + 1), (fx, fy - 13))):
        c.part(c.m('line', [a, b], 2), ir, 2.6 + (xx < fx) * 1.0, X.SOUTH[0])
    bowl = c.m('ellipse', fx, fy - 15, 8, 4) | c.m('rect', fx - 8, fy - 17, fx + 9, fy - 14)
    c.part(bowl, ir, 2.4 + (xx < fx - 2) * 1.2 + (yy == fy - 17) * 1.4, X.SOUTH[0])
    c.part(c.m('ellipse', fx, fy - 17, 7, 2), ramp('#5a2a1a', 7), 2.0, X.UP[0], emit=0.6 if lit else 0)
    if lit:
        fl = c.m('poly', [(fx - 6, fy - 17), (fx - 3, fy - 25), (fx - 1, fy - 21), (fx + 1, fy - 30), (fx + 3, fy - 22), (fx + 5, fy - 26), (fx + 7, fy - 17)])
        fr = ramp('#ff8a2a', 7)
        c.part(fl, fr, 3.6 + (np.abs(xx - fx) < 3) * 1.4 + (yy > fy - 21) * 1.0, X.SOUTH[0], emit=1.0)
        c.px([(fx, fy - 19), (fx + 1, fy - 20), (fx - 1, fy - 19)], '#fff4c0', emit=1.0)
    return c, (fx, fy)


def lantern_post(seed=1, lit=True):
    """crooked wooden post with a hanging lantern on an arm"""
    c = Canvas(26, 50)
    fx, fy = 8, 47
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    wd = ramp('#5a4434', 7)
    c.part(c.m('poly', [(fx - 2, fy), (fx - 1, fy - 40), (fx + 2, fy - 40), (fx + 2, fy)]), wd, 3.0 + (xx < fx) * 1.0, X.SOUTH[0])
    c.part(c.m('line', [(fx, fy - 38), (fx + 13, fy - 41)], 2), wd, 3.4, X.SOUTH[0])
    c.part(c.m('line', [(fx + 1, fy - 31), (fx + 7, fy - 39)], 1), wd, 2.6, X.SOUTH[0])
    lx = fx + 12
    ir = ramp('#3e3c4a', 7)
    c.part(c.m('rect', lx, fy - 40, lx + 1, fy - 36), ir, 2.0, X.SOUTH[0])
    c.part(c.m('poly', [(lx - 3, fy - 33), (lx + 0.5, fy - 37), (lx + 4, fy - 33)]), ir, 3.0, X.UP[0])
    c.part(c.m('rect', lx - 3, fy - 33, lx + 4, fy - 25), ir, 2.0, X.SOUTH[0])
    c.part(c.m('rect', lx - 2, fy - 32, lx + 3, fy - 26), ramp('#f0a040', 7), 4.8 + (yy < fy - 30) * 1.0, X.SOUTH[0], emit=1.0 if lit else 0)
    c.part(c.m('rect', lx - 3, fy - 25, lx + 4, fy - 24), ir, 3.0, X.SOUTH[0])
    c.part(c.m('ellipse', fx, fy, 4, 1.5), ramp('#4a3a30', 7), 2.0, X.UP[0])
    return c, (fx, fy)


def pumpkins(seed=1):
    rng = np.random.default_rng(seed)
    c = Canvas(30, 18)
    fy = 15
    for (x, r, lit) in ((8, 5, False), (18, 6, True), (25, 3.5, False)):
        n, lam = sphere(c.W, c.H, x - 1, fy - r - 1, r + 1, r * 0.85)
        m = c.m('ellipse', x, fy - r * 0.8, r, r * 0.8)
        c.part(m, ramp('#c86a2a', 7), lam_tone(lam, 1.2, 5.0) + ((np.mgrid[0:c.H, 0:c.W][1] - x) % 3 == 0) * -0.9, n, sep=True)
        c.px([(x, int(fy - r * 1.6)), (x, int(fy - r * 1.6) - 1)], '#4a5a2a')
        if lit:
            for (dx, dy) in ((-2, -1), (2, -1), (-1, 2), (0, 2), (1, 2)):
                c.px([(x + dx, int(fy - r * 0.8 + dy))], '#ffd060', emit=1.0)
    return c, (15, fy)


def keep_tall(seed=1, lit=True):
    """round 4 keep (jan: 'more like the Booster Pack Heroes tower', our own design): a tall slim dark-stone tower,
    corbelled crenellated parapet, arched door with warm light, slit windows glowing, a little lean-to and firewood at
    its foot. The runner stands on the top deck (KEEP_TALL_DECK px above the foot)."""
    rng = np.random.default_rng(seed)
    W, H = 96, 150
    c = Canvas(W, H)
    fx, fy = W // 2 - 4, H - 4
    yy, xx = np.mgrid[0:H, 0:W]
    import ground2 as G2
    st = ramp('#5e5c6a', 7)
    # footing
    foot = c.m('ellipse', fx, fy - 3, 26, 7) | c.m('rect', fx - 26, fy - 6, fx + 26, fy - 3)
    n0, l0 = cyl_v(W, H, fx - 3, 27)
    stone_courses(c, foot & (yy > fy - 9), st, n0, seed=seed, row=3, wmin=5, wmax=9, base=2.6, moss=ramp('#3e5a34', 7))
    # tower body: slight taper
    r0, r1 = 21, 18
    top = fy - 80
    tb = fy - 6
    rr = r0 + (r1 - r0) * np.clip((tb - yy) / (tb - top), 0, 1)
    body = (np.abs(xx + 0.5 - fx) <= rr) & (yy >= top) & (yy <= tb) | c.m('ellipse', fx, tb, r0, 6)
    n, lam = cyl_v(W, H, fx - 5, r0 + 2)
    curve = np.sqrt(np.clip(1 - ((xx + 0.5 - fx) / rr) ** 2, 0, 1)) * 6
    rowi = ((yy - curve) // 5).astype(int)
    u = np.arcsin(np.clip((xx + 0.5 - fx) / rr, -1, 1)) * r0 * 1.3
    segi = np.floor((u + (rowi % 2) * 4) / 8).astype(int)
    ti, _, _ = G2.tiles_from_ids(rowi * 512 + segi, body, seed + 2, base=3.0, var=0.5)
    c.part(body, st, ti + lam_tone(lam, -2.4, 0.8), n, clean=False)
    c.darken(body & (xx > fx + rr * 0.5), 0.78)
    mm = body & (noise(H, W, 5, seed + 3, 2) > 0.68) & (yy > tb - 20)
    c.part(mm & (rng.random((H, W)) < 0.6), ramp('#3e5a34', 7), 2.6, n, clean=False)
    # door
    dw = 12; dtop = tb - 22
    door = c.m('rect', fx - dw // 2, dtop + 4, fx + dw // 2, tb + 4) | c.m('ellipse', fx, dtop + 4, dw / 2, 5)
    frame = ndi.binary_dilation(door, np.ones((5, 5), bool)) & ~door & body
    c.part(frame, st, 4.0 + (xx < fx) * 0.8, X.SOUTH[0])
    c.part(door, ramp('#e89040', 7), 3.6 + (yy > dtop + 10) * 1.2, X.SOUTH[0], emit=1.0 if lit else 0.2)
    planks(c, door & (yy > dtop + 2) & (xx > fx), ramp('#4a3226', 7), X.SOUTH[0], seed=seed + 4, vertical=True, pw=3, base=2.6, nails=False)
    c.part(c.m('rect', fx - 9, tb + 3, fx + 9, tb + 6), st, 4.2 + (yy == tb + 3), X.UP[0])        # step
    # windows: slits with warm light, one round window up high
    for (wx, wy, wh) in ((fx - 10, top + 34, 9), (fx + 7, top + 44, 7), (fx - 1, top + 16, 8)):
        wm = c.m('rect', wx, wy, wx + 3, wy + wh) | c.m('ellipse', wx + 1.5, wy, 1.5, 1.5)
        c.part(ndi.binary_dilation(wm, np.ones((3, 3), bool)) & ~wm, st, 4.4, X.SOUTH[0])
        c.part(wm, ramp('#f0a040', 7), 4.6, X.SOUTH[0], emit=1.0 if lit else 0.2)
    # corbels + parapet
    pr = r1 + 4
    py = top - 2
    for k in range(-4, 5):
        cxk = fx + k * 4.6
        if abs(cxk - fx) < pr - 1:
            c.part(c.m('poly', [(cxk - 1.5, py + 2), (cxk + 1.5, py + 2), (cxk + 0.5, py + 7), (cxk - 0.5, py + 7)]), st, 3.0, X.SOUTH[0])
    ring = (c.m('rect', fx - pr, py - 10, fx + pr, py + 2) | c.m('ellipse', fx, py + 2, pr, 5)) & ~c.m('ellipse', fx, py - 10, pr - 3, 5)
    n2, l2 = cyl_v(W, H, fx - 4, pr + 2)
    rowi2 = ((yy - py) // 4).astype(int)
    segi2 = np.floor((np.arcsin(np.clip((xx + 0.5 - fx) / pr, -1, 1)) * pr * 1.3 + (rowi2 % 2) * 3) / 6).astype(int)
    ti2, _, _ = G2.tiles_from_ids(rowi2 * 512 + segi2, ring, seed + 5, base=3.4, var=0.4)
    c.part(ring, st, ti2 + lam_tone(l2, -2.0, 0.6), n2, clean=False)
    deck = c.m('ellipse', fx, py - 10, pr - 3, 5)
    planks(c, deck, ramp('#5a4434', 7), X.UP[0], seed=seed + 6, vertical=True, pw=3, base=2.6, nails=False)
    c.darken(deck & (yy < py - 11), 0.7)
    wall_top = c.m('ellipse', fx, py - 10, pr, 6) & ~deck
    c.part(wall_top, st, 4.6, X.UP[0])
    # merlons on the front half (back ones behind the deck)
    for k in range(10):
        ang = k / 10 * 2 * np.pi + 0.3
        mx, my = fx + np.cos(ang) * (pr - 1.5), py - 10 + np.sin(ang) * 5
        mer = c.m('rect', mx - 2, my - 6, mx + 2, my + 1)
        c.part(mer, st, 3.6 - np.cos(ang) * 0.9, X.SOUTH[0], sep=np.sin(ang) > 0)
        c.part(c.m('rect', mx - 2, my - 7, mx + 2, my - 5), st, 5.0, X.UP[0])
    # banner hanging from the parapet
    bx = fx + 7
    bm = c.m('poly', [(bx, py + 2), (bx + 8, py + 2), (bx + 8, py + 24), (bx + 4, py + 20), (bx, py + 24)])
    c.part(bm, ramp('#6a2030', 7), 3.0 + np.sin((xx - bx) * 1.3) * 0.8, X.SOUTH[0])
    for (ex, ey) in ((3, 9), (4, 9), (2, 10), (3, 10), (4, 10), (5, 10), (3, 11), (4, 11), (3, 12), (4, 12)):
        c.px([(bx + ex, py + ey)], '#d8a848')
    # lean-to with firewood on the right foot
    lx = fx + 18
    lean = c.m('poly', [(lx, tb - 16), (lx + 20, tb - 6), (lx + 20, tb - 3), (lx, tb - 12)])
    scale_tiles(c, lean, ramp('#4e4038', 7), X.ROOF[0], seed=seed + 7, tw=4, th=3, base=3.2)
    c.part(c.m('rect', lx + 17, tb - 5, lx + 19, fy - 2), ramp('#4a3226', 7), 2.8, X.SOUTH[0])
    for r_ in range(3):
        for k in range(4 - r_):
            wx_, wy_ = lx + 3 + k * 3 + r_ * 1.5, fy - 4 - r_ * 3
            c.part(c.m('ellipse', wx_ + 1.5, wy_, 1.7, 1.6), ramp('#a07a52', 7), 3.8, X.SOUTH[0])
            c.px([(int(wx_ + 1), int(wy_))], '#d8b88a')
    return c, (fx, fy)


KEEP_TALL_DECK = 4 + 80 + 2 + 10 - 2     # foot -> top deck centre (see keep_tall)


# ---------------------------------------------------------------- Ashen Court (round 5)
def ruin_wall(seed=1, w=70, h=34, arch=True):
    """broken stone wall seen from the front: ragged broken top, an arched window, rubble at the foot, moss"""
    rng = np.random.default_rng(seed)
    W, H = w + 16, h + 20
    c = Canvas(W, H)
    fx, fy = W // 2, H - 4
    x0 = fx - w // 2
    yy, xx = np.mgrid[0:H, 0:W]
    prof = h * (0.55 + 0.45 * noise(1, W, 9, seed, 2)[0])          # broken top line
    prof[: x0 + 6] = np.maximum(prof[: x0 + 6], h * 0.9)
    top_y = fy - prof[None, :]
    wall = (yy >= top_y) & (xx >= x0) & (xx < x0 + w) & (yy < fy)
    st = ramp('#6e6a70', 7)
    stone_courses(c, wall, st, X.SOUTH[0], seed=seed, row=5, wmin=6, wmax=12, base=3.0, moss=ramp('#3e5634', 7))
    topline = wall & ~np.roll(wall, 1, 0)
    c.part(ndi.binary_dilation(topline, [[0], [1], [1]]) & wall, st, 4.4, X.UP[0])        # lit broken top
    if arch:
        ax = x0 + int(w * 0.6)
        am = (c.m('rect', ax - 6, fy - 24, ax + 6, fy - 10) | c.m('ellipse', ax, fy - 24, 6, 6)) & wall
        c.part(ndi.binary_dilation(am, np.ones((5, 5), bool)) & ~am & wall, st, 4.0, X.SOUTH[0])
        c.a[am] = False
    for _ in range(9):
        rx_, ry_ = x0 + rng.uniform(-6, w + 6), fy - rng.uniform(-1, 3)
        r_ = rng.uniform(1.5, 3.5)
        n, lam = sphere(W, H, rx_ - 1, ry_ - 1, r_ + 1, r_)
        c.part(c.m('ellipse', rx_, ry_, r_, r_ * 0.8), st, lam_tone(lam, 1.2, 5.0), n, sep=True)
    return c, (fx, fy)


def pillar(seed=1, h=40, broken=True):
    rng = np.random.default_rng(seed)
    c = Canvas(26, h + 16)
    fx, fy = 13, h + 12
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    st = ramp('#7a7680', 7)
    c.part(c.m('rect', fx - 8, fy - 5, fx + 8, fy), st, 3.2 + (yy == fy - 5) * 1.2 + (xx < fx - 4) * 0.6, X.SOUTH[0])
    top = fy - h + (int(rng.integers(4, 12)) if broken else 0)
    n, lam = cyl_v(c.W, c.H, fx - 1, 6)
    shaft = c.m('rect', fx - 5, top, fx + 6, fy - 5)
    flute = ((xx - fx) % 3 == 0)
    c.part(shaft, st, lam_tone(lam, 1.0, 5.0) - flute * 0.8, n)
    if broken:
        jag = c.m('poly', [(fx - 5, top), (fx - 2, top - 4), (fx + 1, top - 1), (fx + 4, top - 5), (fx + 6, top)])
        c.part(jag, st, 4.6, X.UP[0])
        for k in range(3):
            c.part(c.m('ellipse', fx + 9 + k * 2, fy - 1, 2.5, 1.8), st, 3.6, X.SOUTH[0], sep=True)
    else:
        c.part(c.m('rect', fx - 8, top - 4, fx + 8, top), st, 4.2 + (yy == top - 4), X.SOUTH[0])
    c.part(shaft & (noise(c.H, c.W, 4, seed, 2) > 0.7), ramp('#3e5634', 7), 3.0, n)
    return c, (fx, fy)


def statue(seed=1):
    """hooded stone figure with folded wings on a plinth, a candle shrine at its feet"""
    c = Canvas(40, 70)
    fx, fy = 20, 66
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    st = ramp('#86828a', 7)
    c.part(c.m('rect', fx - 11, fy - 10, fx + 11, fy), st, 3.0 + (yy == fy - 10) * 1.4 + (xx < fx - 6) * 0.6, X.SOUTH[0])
    for s in (-1, 1):
        wing = c.m('poly', [(fx + 3 * s, fy - 44), (fx + 15 * s, fy - 52), (fx + 13 * s, fy - 30), (fx + 5 * s, fy - 18)])
        c.part(wing, st, 2.6 + (s < 0) * 1.2 + ((yy - fy) % 4 == 0) * -0.8, X.SOUTH[0])
    n, lam = cyl_v(c.W, c.H, fx - 1, 7)
    robe = c.m('poly', [(fx - 8, fy - 10), (fx - 5, fy - 40), (fx + 5, fy - 40), (fx + 8, fy - 10)])
    c.part(robe, st, lam_tone(lam, 1.0, 4.8) + (np.sin((xx - fx) * 1.4) > 0.6) * -0.8, n)
    hn, hl = sphere(c.W, c.H, fx - 1, fy - 45, 6, 6)
    hood = c.m('ellipse', fx, fy - 44, 6, 7) | c.m('poly', [(fx - 3, fy - 50), (fx, fy - 56), (fx + 3, fy - 50)])
    c.part(hood, st, lam_tone(hl, 1.0, 5.0), hn)
    c.part(c.m('ellipse', fx, fy - 43, 3.5, 4), ramp('#2a2430', 7), 1.0, X.SOUTH[0])
    c.part(c.m('ellipse', fx, fy - 26, 4, 3), st, 4.4, X.SOUTH[0])                  # folded hands
    c.part(c.m('rect', fx - 9, fy - 9, fx + 9, fy) & (noise(c.H, c.W, 3, seed, 1) > 0.65), ramp('#3e5634', 7), 3.0, X.SOUTH[0])
    for (cx_, h_) in ((fx - 8, 4), (fx - 5, 6), (fx + 6, 5)):
        c.part(c.m('rect', cx_, fy + 2 - h_, cx_ + 2, fy + 2), ramp('#e0d4b8', 7), 4.0, X.SOUTH[0])
        c.px([(cx_, fy + 1 - h_)], '#ffd070', emit=1.0); c.px([(cx_, fy - h_)], '#fff0b0', emit=1.0)
    return c, (fx, fy)


def tent(seed=1, cloth='#7a5a48', lit=True):
    c = Canvas(54, 40)
    fx, fy = 27, 36
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    cr = ramp(cloth, 7)
    body = c.m('poly', [(fx - 24, fy), (fx, fy - 30), (fx + 24, fy)])
    c.part(body, cr, 3.0 + (xx < fx) * 1.0 + ((xx - fx + 30) % 6 == 0) * -0.7, X.SOUTH[0])
    door = c.m('poly', [(fx - 7, fy), (fx, fy - 17), (fx + 7, fy)])
    c.part(door, ramp('#e89040', 7), 3.6 + (yy > fy - 6) * 1.2, X.SOUTH[0], emit=1.0 if lit else 0.2)
    for s in (-1, 1):
        flap = c.m('poly', [(fx, fy - 17), (fx + 9 * s, fy), (fx + 5 * s, fy)]) & ~door
        c.part(flap, cr, 4.4, X.SOUTH[0], sep=True)
    c.part(c.m('line', [(fx, fy - 30), (fx, fy - 35)], 1), ramp('#5a4434', 7), 3.0, X.SOUTH[0])
    c.part(c.m('rect', fx, fy - 35, fx + 6, fy - 32), ramp('#6a2030', 7), 3.4, X.SOUTH[0])
    for s in (-1, 1):
        c.part(c.m('line', [(fx + 24 * s, fy), (fx + 28 * s, fy - 2)], 1), ramp('#b09060', 7), 3.0, X.SOUTH[0])
    return c, (fx, fy)


def campfire(seed=1):
    c = Canvas(28, 26)
    fx, fy = 14, 22
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    st = ramp('#6e6a70', 7)
    for a in np.linspace(0, 2 * np.pi, 9, endpoint=False):
        sx, sy = fx + np.cos(a) * 10, fy + np.sin(a) * 4
        n, lam = sphere(c.W, c.H, sx - 1, sy - 1, 3, 2.4)
        c.part(c.m('ellipse', sx, sy, 2.6, 2), st, lam_tone(lam, 1.0, 4.8), n, sep=np.sin(a) > 0)
    wd = ramp('#6a4a34', 7)
    c.part(c.m('line', [(fx - 7, fy + 1), (fx + 6, fy - 3)], 2) | c.m('line', [(fx - 6, fy - 3), (fx + 7, fy + 1)], 2), wd, 3.0, X.SOUTH[0])
    fl = c.m('poly', [(fx - 5, fy), (fx - 3, fy - 8), (fx - 1, fy - 5), (fx, fy - 13), (fx + 2, fy - 6), (fx + 4, fy - 9), (fx + 5, fy)])
    c.part(fl, ramp('#ff8a2a', 7), 3.6 + (np.abs(xx - fx) < 2) * 1.4 + (yy > fy - 4) * 1.0, X.SOUTH[0], emit=1.0)
    c.px([(fx, fy - 3), (fx - 1, fy - 2), (fx + 1, fy - 2)], '#fff4c0', emit=1.0)
    return c, (fx, fy)


# ---------------------------------------------------------------- round 5b (jan: Ashen Court "more ruins and detail")
def rubble(seed=1, n=9, w=30):
    """loose pile of broken stone blocks and chips"""
    rng = np.random.default_rng(seed)
    c = Canvas(w + 12, 26)
    fx, fy = c.W // 2, 22
    st = ramp('#6e6a70', 7)
    pts = sorted([(fx + rng.uniform(-w / 2, w / 2), fy - rng.uniform(0, 6)) for _ in range(n)], key=lambda p: p[1])
    for (x, y) in pts:
        bw, bh = rng.uniform(2.5, 5.0), rng.uniform(2.0, 3.4)
        if rng.random() < 0.5:        # cut block: lit top, front face
            c.part(c.m('rect', x - bw, y - bh, x + bw, y), st, 3.0 + rng.uniform(-0.4, 0.4), X.SOUTH[0], sep=True)
            c.part(c.m('rect', x - bw, y - bh - 2, x + bw, y - bh), st, 4.6, X.UP[0])
        else:
            nn, lam = sphere(c.W, c.H, x - 1, y - 1, bw + 1, bh + 0.5)
            c.part(c.m('ellipse', x, y - 1, bw, bh), st, lam_tone(lam, 1.2, 5.0), nn, sep=True)
    for _ in range(6):
        x, y = fx + rng.uniform(-w / 2 - 4, w / 2 + 4), fy + rng.uniform(-1, 2)
        c.px([(int(x), int(y))], '#8a8690')
    return c, (fx, fy)


def fallen_pillar(seed=1, n=3, flip=False):
    """a toppled column lying in drums on the ground, end faces showing the flutes"""
    rng = np.random.default_rng(seed)
    c = Canvas(28 + n * 16, 26)
    fx, fy = c.W // 2, 21
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    st = ramp('#7a7680', 7)
    x = 6.0
    for i in range(n):
        L = rng.uniform(11, 15)
        y0 = fy - 5 - (i % 2) * 0.6
        body = c.m('rect', x, y0 - 5, x + L, y0 + 5)
        fl = ((yy - int(y0)) % 3 == 0)
        c.part(body, st, 3.0 + (yy < y0 - 1) * 1.0 + (yy < y0 - 3) * 0.6 - fl * 0.7, X.SOUTH[0], sep=True)
        nn, lam = sphere(c.W, c.H, x + L - 1, y0 - 1, 4, 6)
        c.part(c.m('ellipse', x + L, y0, 2.6, 5.4), st, lam_tone(lam, 1.4, 5.2), X.EAST[0] if not flip else X.WEST[0], sep=True)
        c.part(body & (noise(c.H, c.W, 3, seed + i, 2) > 0.72), ramp('#3e5634', 7), 3.0, X.UP[0])
        x += L + rng.uniform(1.5, 4.0)
    c.part(c.m('ellipse', x + 5, fy - 2, 3, 2), st, 3.8, X.SOUTH[0], sep=True)
    return c, (fx, fy)


def ruined_arch(seed=1, w=52, h=58):
    """a lone gateway: two stone piers, one side of the arch still standing, the keystone gone, ivy and a hanging chain"""
    rng = np.random.default_rng(seed)
    c = Canvas(w + 20, h + 14)
    fx, fy = c.W // 2, c.H - 4
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    st = ramp('#6e6a70', 7)
    pw = 11
    lx, rx = fx - w // 2, fx + w // 2 - pw
    piers = c.m('rect', lx, fy - h + 14, lx + pw, fy) | c.m('rect', rx, fy - h + 26, rx + pw, fy)
    # arch ring (left half + a stub on the right)
    ring_o = c.m('ellipse', fx, fy - h + 26, w / 2, 22)
    ring_i = c.m('ellipse', fx, fy - h + 26, w / 2 - pw, 22 - 8)
    ring = ring_o & ~ring_i & (yy < fy - h + 26) & ((xx < fx - 2) | ((xx > rx - 2) & (yy > fy - h + 12)))
    mask = piers | ring
    stone_courses(c, mask, st, X.SOUTH[0], seed=seed, row=6, wmin=5, wmax=9, base=3.0, moss=ramp('#3e5634', 7))
    c.part(ndi.binary_dilation(mask & ~np.roll(mask, 1, 0), [[0], [1], [1]]) & mask, st, 4.5, X.UP[0])
    c.part(c.m('rect', lx - 2, fy - 5, lx + pw + 2, fy) | c.m('rect', rx - 2, fy - 5, rx + pw + 2, fy), st,
           3.4 + (yy == fy - 5) * 1.0, X.SOUTH[0])
    # ivy down the left pier
    iv = (xx >= lx - 1) & (xx < lx + 6) & (yy > fy - h + 6) & (yy < fy - 10) & (noise(c.H, c.W, 3, seed + 3, 2) > 0.5)
    c.part(iv, ramp('#3e5634', 7), 3.0 + (noise(c.H, c.W, 1, seed + 4, 1) > 0.6) * 1.2, X.SOUTH[0])
    # hanging chain + lantern from the arch stub
    cx_ = fx - 8
    top = int(np.nonzero(ring[:, cx_])[0].max()) + 1 if ring[:, cx_].any() else fy - h + 20
    for y in range(top, top + 10, 2):
        c.px([(cx_, y)], '#6a6e7a')
    c.part(c.m('rect', cx_ - 2, top + 10, cx_ + 2, top + 15), ramp('#ffb050', 7), 4.0, X.SOUTH[0], emit=1.0)
    c.px([(cx_ - 2, top + 9), (cx_ + 2, top + 9), (cx_ - 2, top + 15), (cx_ + 2, top + 15)], '#2a2632')
    for _ in range(5):
        x_, y_ = fx + rng.uniform(-6, 12), fy - rng.uniform(0, 3)
        c.part(c.m('ellipse', x_, y_, 2.6, 1.8), st, 3.8, X.SOUTH[0], sep=True)
    return c, (fx, fy)


def chapel_ruin(seed=1, lit=True):
    """roofless chapel front: a broken gable with a round window (empty tracery), a doorway glowing with candles
    inside, side walls stepping down, rubble"""
    rng = np.random.default_rng(seed)
    c = Canvas(96, 92)
    fx, fy = 48, 88
    yy, xx = np.mgrid[0:c.H, 0:c.W]
    st = ramp('#706a72', 7)
    # side walls stepping down behind the front
    for s in (-1, 1):
        sw = c.m('poly', [(fx + 26 * s, fy - 6), (fx + 26 * s, fy - 40), (fx + 44 * s, fy - 22), (fx + 44 * s, fy - 6)])
        stone_courses(c, sw, st, (X.EAST if s > 0 else X.WEST)[0], seed=seed + 5 + s, row=5, wmin=5, wmax=10,
                      base=2.4 if s > 0 else 3.2, moss=ramp('#3e5634', 7))
    gable = c.m('poly', [(fx - 28, fy), (fx - 28, fy - 46), (fx - 6, fy - 74), (fx + 2, fy - 66), (fx + 10, fy - 70),
                         (fx + 28, fy - 46), (fx + 28, fy)])
    stone_courses(c, gable, st, X.SOUTH[0], seed=seed, row=6, wmin=6, wmax=11, base=3.1, moss=ramp('#3e5634', 7))
    c.part(ndi.binary_dilation(gable & ~np.roll(gable, 1, 0), [[0], [1], [1]]) & gable, st, 4.6, X.UP[0])
    # round window: dark hole, stone ring, cross tracery half broken
    wy = fy - 50
    hole = c.m('ellipse', fx, wy, 9, 9)
    c.part(ndi.binary_dilation(hole, np.ones((5, 5), bool)) & ~hole, st, 4.2, X.SOUTH[0])
    c.part(hole, ramp('#2a2236', 7), 1.0, X.SOUTH[0])
    c.part(hole & ((np.abs(xx - fx) < 1) | ((np.abs(yy - wy) < 1) & (xx < fx))), st, 3.6, X.SOUTH[0])
    # doorway with candle glow
    door = c.m('rect', fx - 8, fy - 26, fx + 8, fy) | c.m('ellipse', fx, fy - 26, 8, 8)
    c.part(ndi.binary_dilation(door, np.ones((5, 5), bool)) & ~door & gable, st, 4.0, X.SOUTH[0])
    c.part(door, ramp('#e08a3a', 7), 2.0 + (yy > fy - 12) * 1.6 + (np.abs(xx - fx) < 4) * 0.8, X.SOUTH[0],
           emit=0.9 if lit else 0.0)
    for (x_, h_) in ((fx - 5, 5), (fx - 1, 8), (fx + 3, 6), (fx + 6, 4)):
        c.part(c.m('rect', x_, fy - 1 - h_, x_ + 1, fy - 1), ramp('#e0d4b8', 7), 4.0, X.SOUTH[0])
        c.px([(x_, fy - 2 - h_)], '#fff0b0', emit=1.0)
    # steps + rubble
    c.part(c.m('rect', fx - 12, fy - 3, fx + 12, fy + 1), st, 3.6 + (yy == fy - 3) * 1.0, X.SOUTH[0])
    for _ in range(10):
        x_, y_ = fx + rng.choice([-1, 1]) * rng.uniform(14, 42), fy - rng.uniform(-1, 4)
        r_ = rng.uniform(1.6, 3.4)
        n, lam = sphere(c.W, c.H, x_ - 1, y_ - 1, r_ + 1, r_)
        c.part(c.m('ellipse', x_, y_, r_, r_ * 0.8), st, lam_tone(lam, 1.2, 5.0), n, sep=True)
    return c, (fx, fy)


def bones(seed=1):
    """a skull and a few scattered bones in the grass"""
    rng = np.random.default_rng(seed)
    c = Canvas(26, 14)
    fx, fy = 13, 10
    bn = ramp('#d8ccb0', 7)
    n, lam = sphere(c.W, c.H, fx - 5, fy - 4, 3.5, 3)
    c.part(c.m('ellipse', fx - 4, fy - 3, 3.2, 2.8), bn, lam_tone(lam, 1.4, 5.2), n)
    c.px([(fx - 5, fy - 3), (fx - 3, fy - 3)], '#2a2430')
    for _ in range(3):
        x0, y0 = fx + rng.uniform(-2, 8), fy - rng.uniform(-1, 3)
        x1, y1 = x0 + rng.uniform(3, 6), y0 + rng.uniform(-2, 2)
        c.part(c.m('line', [(x0, y0), (x1, y1)], 1), bn, 3.8, X.UP[0], sep=True)
        c.px([(int(x0), int(y0)), (int(x1), int(y1))], '#f0e8d0')
    return c, (fx, fy)


def iron_fence(seed=1, n=6):
    """a run of rusted iron railings with spear tips, one bent and one missing"""
    rng = np.random.default_rng(seed)
    c = Canvas(n * 6 + 10, 32)
    fx, fy = c.W // 2, 28
    ir = ramp('#4a4856', 7)
    x0 = 5
    c.part(c.m('rect', x0, fy - 20, x0 + n * 6, fy - 19) | c.m('rect', x0, fy - 6, x0 + n * 6, fy - 5), ir, 3.4, X.SOUTH[0])
    gone = int(rng.integers(1, n - 1))
    for i in range(n + 1):
        if i == gone:
            continue
        x = x0 + i * 6
        lean = 2 if i == gone + 1 else 0
        c.part(c.m('line', [(x, fy), (x + lean, fy - 22)], 1), ir, 3.6, X.SOUTH[0])
        c.part(c.m('poly', [(x - 1 + lean, fy - 22), (x + lean, fy - 25), (x + 1 + lean, fy - 22)]), ir, 4.6, X.UP[0])
    c.part(c.m('rect', x0, fy - 6, x0 + n * 6, fy) & (noise(c.H, c.W, 2, seed, 1) > 0.6), ramp('#7a3a2a', 7), 3.0, X.SOUTH[0])
    return c, (fx, fy)
