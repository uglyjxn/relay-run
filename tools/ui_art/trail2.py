"""0.35b (jan: "too bright and not detailed enough, make it look pretty"): the Trail-sign pieces redrawn darker and
richer. Dark stained planks with grain and knots, bevelled timber frames, carved grooves, iron corner brackets with
brass rivets, ember-lit selection, a stitched red ribbon. Used by make_ui.py for the "trail" look.
All edge / centre patterns repeat every TILE px so the 9-slices tile cleanly."""
import numpy as np

TILE = 16


def hx(s, a=255):
    s = s.lstrip("#")
    return np.array([int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a], dtype=np.uint8)


P = {
    "ink": hx("120a06"),
    # dark stained boards (fill)
    "b0": hx("1e140e"), "b1": hx("271a12"), "b2": hx("2f2016"), "b3": hx("38271b"),
    # timber frame
    "t0": hx("2a1a10"), "t1": hx("4a3020"), "t2": hx("63412a"), "t3": hx("7e5636"), "t4": hx("a07048"),
    # iron + brass
    "i0": hx("16161a"), "i1": hx("2c2b31"), "i2": hx("46444c"), "i3": hx("6e6b74"), "i4": hx("9a96a0"),
    "r0": hx("5a3e1c"), "r1": hx("9a7436"), "r2": hx("e0c078"),
    # ember (selection)
    "e0": hx("6a2a10"), "e1": hx("c2561e"), "e2": hx("f08a34"), "e3": hx("ffc26a"),
    # warm-lit boards (selected button)
    "w0": hx("4a2a16"), "w1": hx("5e361c"), "w2": hx("744424"), "w3": hx("8a542c"),
}


def put(img, x, y, c):
    h, w = img.shape[:2]
    if 0 <= x < w and 0 <= y < h:
        img[y, x] = c


def boards(w, h, lit=False, horizontal=True, seed=1):
    """Stained boards, 8 px wide, grain streaks + knots; periodic every TILE px."""
    k = ("w0", "w1", "w2", "w3") if lit else ("b0", "b1", "b2", "b3")
    img = np.zeros((h, w, 4), np.uint8)
    rng = np.random.default_rng(seed)
    grain = rng.random((TILE, TILE))
    for y in range(h):
        for x in range(w):
            u, v = (x % TILE, y % TILE) if horizontal else (y % TILE, x % TILE)
            # u runs along the board, v across it; boards are 8 px across
            a = v % 8
            c = P[k[1]]
            if a == 0:
                c = P[k[0]]                      # gap between boards
            elif a == 1:
                c = P[k[2]]                      # lit board edge
            elif a == 7:
                c = P[k[0]] if (u + v) % 3 else P[k[1]]
            else:
                g = grain[(v // 8) * 3 % TILE, u]
                # long grain streaks: same row, runs of pixels
                if (u * 3 + a * 5 + (v // 8) * 7) % 11 == 0:
                    c = P[k[2]]
                elif (u + a * 7 + (v // 8) * 5) % 13 == 0:
                    c = P[k[0]]
                elif g > 0.9 and a in (3, 4):
                    c = P[k[3]]
            # a knot on one board per tile
            if (v // 8) % 2 == 1 and u in (5, 6, 7) and a in (3, 4, 5):
                du, dv = u - 6, a - 4
                if du * du + dv * dv <= 1:
                    c = P[k[0]]
                elif abs(du) + abs(dv) == 2:
                    c = P[k[2]]
            img[y, x] = c
    return img


def timber_frame(img, t, lit=False):
    """Bevelled timber around the piece, t px thick, grain along each beam; outer ink line."""
    h, w = img.shape[:2]
    ink = P["ink"]
    for y in range(h):
        for x in range(w):
            d = min(x, y, w - 1 - x, h - 1 - y)
            if d == 0:
                img[y, x] = ink
                continue
            if d > t:
                continue
            top = y <= x and y <= w - 1 - x and y <= h - 1 - y
            bottom = (h - 1 - y) <= x and (h - 1 - y) <= w - 1 - x and (h - 1 - y) < y
            left = x < y and x <= h - 1 - y and x <= w - 1 - x
            along = x if (top or bottom) else y
            # bevel: light top/left, dark bottom/right
            if top or left:
                base = ["t4", "t3", "t3", "t2", "t2", "t2"][min(5, d - 1)]
            else:
                base = ["t1", "t1", "t2", "t2", "t2", "t2"][min(5, d - 1)]
            if d == t:
                base = "t0"                            # inner edge in shadow
            c = P[base]
            if 1 < d < t and (along * 5 + d * 3) % 9 == 0:
                c = P["t1"] if base in ("t3", "t4") else P["t0"]   # grain
            if 1 < d < t and (along % TILE) == 11 and d == 2:
                c = P["t1"]
            img[y, x] = c
    # carved groove just inside the timber: dark line + faint light line under it
    g = t + 1
    for x in range(g, w - g):
        put(img, x, g, P["ink"]); put(img, x, h - 1 - g, P["b3"])
    for y in range(g, h - g):
        put(img, g, y, P["ink"]); put(img, w - 1 - g, y, P["b3"])
    if lit:
        for x in range(g + 1, w - g - 1):
            put(img, x, g + 1, P["e1"]); put(img, x, h - 2 - g, P["e0"])
        for y in range(g + 1, h - g - 1):
            put(img, g + 1, y, P["e1"]); put(img, w - 2 - g, y, P["e0"])


def inner_shadow(img, start, depth):
    """Darken the fill near the frame (top / left stronger), inside the 9-slice margins only."""
    h, w = img.shape[:2]
    for y in range(h):
        for x in range(w):
            d = min(x - start, y - start, w - 1 - start - x, h - 1 - start - y)
            if 0 <= d < depth:
                k = 0.55 * (1 - d / depth) * (1.0 if (y - start) <= (x - start) or (y - start) < depth else 0.7)
                img[y, x, :3] = (img[y, x, :3] * (1 - k)).astype(np.uint8)


def rivet(img, cx, cy, brass=True):
    a, b, c = (P["r0"], P["r1"], P["r2"]) if brass else (P["i1"], P["i3"], P["i4"])
    put(img, cx, cy, b); put(img, cx + 1, cy, a); put(img, cx, cy + 1, a); put(img, cx + 1, cy + 1, P["ink"])
    put(img, cx - 1, cy, P["ink"]); put(img, cx, cy - 1, P["ink"])
    put(img, cx, cy, c)


def iron_corner(img, x0, y0, sx, sy, L, lit=False):
    """L-shaped iron bracket on a corner, arm length L, 3 px wide, bevelled, 2 rivets."""
    hi = P["e3"] if lit else P["i4"]
    for i in range(L):
        for j in range(4):
            for (px, py) in ((x0 + sx * i, y0 + sy * j), (x0 + sx * j, y0 + sy * i)):
                if j == 0 or i == 0 or j == 3 or i == L - 1:
                    put(img, px, py, P["i0"])
                elif j == 1:
                    put(img, px, py, hi if i < L - 2 else P["i3"])
                else:
                    put(img, px, py, P["i2"])
    # pointed tips
    put(img, x0 + sx * L, y0 + sy * 1, P["i0"]); put(img, x0 + sx * L, y0 + sy * 2, P["i0"])
    put(img, x0 + sx * 1, y0 + sy * L, P["i0"]); put(img, x0 + sx * 2, y0 + sy * L, P["i0"])
    rivet(img, x0 + sx * 2 - (1 if sx < 0 else 0), y0 + sy * 2 - (1 if sy < 0 else 0))
    if L >= 8:
        rivet(img, x0 + sx * (L - 3) - (1 if sx < 0 else 0), y0 + sy * 2 - (1 if sy < 0 else 0))
        rivet(img, x0 + sx * 2 - (1 if sx < 0 else 0), y0 + sy * (L - 3) - (1 if sy < 0 else 0))


def corners(img, L, lit=False):
    h, w = img.shape[:2]
    iron_corner(img, 0, 0, 1, 1, L, lit)
    iron_corner(img, w - 1, 0, -1, 1, L, lit)
    iron_corner(img, 0, h - 1, 1, -1, L, lit)
    iron_corner(img, w - 1, h - 1, -1, -1, L, lit)


def panel(size=48, t=5, lit=False):
    img = boards(size, size, horizontal=True, seed=3)
    inner_shadow(img, t + 2, 6)
    timber_frame(img, t, lit)
    corners(img, 11, lit)
    return img


def card(size=32, sel=False):
    img = boards(size, size, lit=False, horizontal=True, seed=5)
    if sel:
        # warm lantern light on the boards
        img[:, :, :3] = np.minimum(255, img[:, :, :3].astype(int) * 13 // 10 + np.array([18, 8, 0])).astype(np.uint8)
    inner_shadow(img, 5, 4)
    timber_frame(img, 3, sel)
    corners(img, 7, sel)
    return img


def button(sel=False, W=48, H=24):
    img = boards(W, H, lit=sel, horizontal=True, seed=9)
    inner_shadow(img, 3, 3)
    timber_frame(img, 2, sel)
    # iron end bands with rivets (left / right), inside the 9-slice margins
    for x0, x1 in ((3, 6), (W - 7, W - 4)):
        for x in range(x0, x1 + 1):
            for y in range(3, H - 3):
                c = P["i2"]
                if x == x0:
                    c = P["i0"] if x0 < W // 2 else P["i3"]
                elif x == x1:
                    c = P["i3"] if x0 < W // 2 else P["i0"]
                put(img, x, y, c)
        rivet(img, x0 + 2, 6, brass=True); rivet(img, x0 + 2, H - 8, brass=True)
    # round the outer corners
    for (x, y) in ((0, 0), (W - 1, 0), (0, H - 1), (W - 1, H - 1)):
        img[y, x] = 0
    return img


def banner():
    """Stitched red ribbon with folded tails and brass edges: 80x28, stretch margins 24."""
    W, H = 80, 28
    img = np.zeros((H, W, 4), np.uint8)
    red = [hx("4e140c"), hx("6e1e12"), hx("8e2c1a"), hx("a83c24"), hx("c45a34")]
    ink = P["ink"]
    top, bot = 8, H - 2
    for x in range(0, 18):
        for y in range(top, bot):
            mid = (top + bot) // 2
            if x < 7 and abs(y - mid) < (7 - x):
                continue
            c = red[0] if y in (top, bot - 1) else (red[1] if y < mid else red[0])
            if (x + y) % 5 == 0:
                c = red[1]
            img[y, x] = c; img[y, W - 1 - x] = c
        for yy in (top - 1, bot):
            img[yy, x] = ink; img[yy, W - 1 - x] = ink
    for y in range(top, bot):
        img[y, 17] = ink; img[y, W - 18] = ink
        img[y, 16] = red[0]; img[y, W - 17] = red[0]
    # main band
    x0, x1 = 11, W - 11
    for y in range(0, H - 5):
        for x in range(x0, x1):
            t = y / (H - 6)
            c = red[3] if t < 0.2 else (red[2] if t < 0.75 else red[1])
            if y in (2, 3):
                c = red[4]
            if (x % TILE) in (3, 11) and y == H - 12:
                c = red[1]                                 # a faint weave line
            img[y, x] = c
    for x in range(x0, x1):
        img[0, x] = ink; img[1, x] = P["r2"]; img[2, x] = P["r1"]
        img[H - 8, x] = P["r1"]; img[H - 7, x] = P["r0"]; img[H - 6, x] = ink
        # stitching
        if x % 4 < 2:
            img[4, x] = hx("e8b080"); img[H - 10, x] = hx("e8b080")
    for y in range(0, H - 5):
        img[y, x0 - 1] = ink; img[y, x1] = ink
        img[y, x0] = P["r1"] if 1 < y < H - 7 else img[y, x0]
        img[y, x1 - 1] = P["r0"] if 1 < y < H - 7 else img[y, x1 - 1]
    return img


def inset():
    """Carved picture frame: 16x16, margins 5, empty centre."""
    W = H = 16
    img = np.zeros((H, W, 4), np.uint8)
    for y in range(H):
        for x in range(W):
            d = min(x, y, W - 1 - x, H - 1 - y)
            tl = x <= y and x <= W - 1 - x or y < x and y <= H - 1 - y
            if d == 0:
                c = P["ink"]
            elif d == 1:
                c = P["t3"] if tl else P["t1"]
            elif d == 2:
                c = P["t2"]
            elif d == 3:
                c = P["t1"] if tl else P["t3"]      # sunken: shadow top-left
            elif d == 4:
                c = P["ink"]
            else:
                continue
            img[y, x] = c
    for (x, y) in ((0, 0), (W - 1, 0), (0, H - 1), (W - 1, H - 1)):
        img[y, x] = 0
    return img


def plate():
    """Small brass-edged dark plate: 16x12, margins 4."""
    W, H = 16, 12
    img = np.zeros((H, W, 4), np.uint8)
    img[1:H - 1, 1:W - 1] = P["b1"]
    img[0, 1:W - 1] = P["ink"]; img[H - 1, 1:W - 1] = P["ink"]; img[1:H - 1, 0] = P["ink"]; img[1:H - 1, W - 1] = P["ink"]
    img[1, 1:W - 1] = P["r1"]; img[H - 2, 1:W - 1] = P["r0"]
    img[1:H - 1, 1] = P["r1"]; img[1:H - 1, W - 2] = P["r0"]
    img[2, 2:W - 2] = P["b0"]
    return img


def keycap():
    W, H = 12, 12
    img = np.zeros((H, W, 4), np.uint8)
    img[0, 1:W - 1] = P["ink"]; img[H - 1, 1:W - 1] = P["ink"]; img[1:H - 1, 0] = P["ink"]; img[1:H - 1, W - 1] = P["ink"]
    img[1:H - 1, 1:W - 1] = hx("8a7a66")
    img[1:H - 3, 1:W - 1] = hx("cdbb9c")
    img[1, 2:W - 2] = hx("ebdcc0")
    return img
