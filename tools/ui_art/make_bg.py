"""0.35 (jan: "maybe an actual custom background"): hand-built pixel-art menu scene, 640x360, one palette per look.

A valley at the edge of the red canyon: sky with sun / moon, two ranges of far mountains, a mesa with the core
crystal on top, the winding lane leading up to it with lamp posts, and a foreground ledge on each side where the
runners stand on the title. Layers (art/ui/<skin>/):
  bg_sky.png    sky, sun / moon, stars, far ranges (opaque)
  bg_clouds.png a tileable strip of clouds (scrolled slowly in game)
  bg_land.png   mesa, valley, lane, lamps, foreground ledges (transparent above the land)
Towers and runners are drawn in game from the real sprites. Run: python3 tools/ui_art/make_bg.py [OUT]
"""
import os
import sys
import math
import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "..", "art", "ui")
W, H = 640, 360
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def hx(s):
    s = s.lstrip("#")
    return np.array([int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)], dtype=float)


def lerp(a, b, t):
    return a + (b - a) * t


PAL = {
    # warm sunset: plum sky, gold sun, rose mountains
    "gilded": {
        "sky": ["2a1a3a", "4a2448", "7a3452", "b44c50", "e0784a", "f4a858"],
        "sun": "ffe39a", "sun_halo": "f8c070", "moon": False, "stars": 0.15,
        "far": "a8566a", "mid": "6e3450", "haze": "e0886a",
        "mesa_top": "c8704a", "mesa_lit": "a04a38", "mesa_dark": "5a2830", "strata": "8a3c34",
        "ground": "6a3a34", "ground2": "7a4638", "ground3": "56302e", "road": "c89a6a", "road2": "a87a56", "road_edge": "4a2a28",
        "grass": "8a6a3a", "fg": "2a1620", "fg2": "3c2028", "fg_lit": "6a3a34", "lamp": "ffd070", "cloud": "f0a070", "cloud2": "c86a5a",
        "glow": "6fe3ff",
    },
    # golden-hour day: blue-teal sky, warm canyon, cream clouds
    "trail": {
        "sky": ["3a78b8", "5a94c8", "7eb0d4", "a8c8d8", "e8d8b0", "f8d890"],
        "sun": "fff4d0", "sun_halo": "fbe4a8", "moon": False, "stars": 0.0,
        "far": "8aa0b8", "mid": "6a7a98", "haze": "c8d0d0",
        "mesa_top": "e89860", "mesa_lit": "d07048", "mesa_dark": "8a4436", "strata": "b85a40",
        "ground": "a87048", "ground2": "b88050", "ground3": "946040", "road": "ecd0a0", "road2": "d4b080", "road_edge": "7a4a34",
        "grass": "8a9a48", "fg": "4a2c20", "fg2": "6a3e2a", "fg_lit": "a87048", "lamp": "fff0c0", "cloud": "fff8ec", "cloud2": "d8dce8",
        "glow": "6fe3ff",
    },
    # night: deep blue sky, moon, stars, the core glows cyan
    "crystal": {
        "sky": ["0a0c1c", "10142a", "161c3a", "1e2648", "2a3458", "3a4668"],
        "sun": "e8f0ff", "sun_halo": "8a9ac8", "moon": True, "stars": 1.0,
        "far": "2a3252", "mid": "1e2440", "haze": "3a4a70",
        "mesa_top": "4a4a6a", "mesa_lit": "3a3a58", "mesa_dark": "1c1c30", "strata": "2c2c48",
        "ground": "22263a", "ground2": "2a2e44", "ground3": "1a1e30", "road": "5a6080", "road2": "4a5070", "road_edge": "141828",
        "grass": "2a3a48", "fg": "0c0e18", "fg2": "141828", "fg_lit": "2a3048", "lamp": "8fe8ff", "cloud": "3a4468", "cloud2": "2a3252",
        "glow": "6fe3ff",
    },
}

HORIZON = 196          # far mountains sit on it
VALLEY_TOP = 214       # valley floor starts
CORE = (486, 186)      # core crystal on the mesa (foot)


def ridge(seed, base, amp, n=640, rough=0.55, octaves=6):
    """1D midpoint-ish noise from summed sines, deterministic."""
    rng = np.random.default_rng(seed)
    x = np.arange(n, dtype=float)
    h = np.zeros(n)
    a = amp
    f = 1.0 / 160.0
    for _ in range(octaves):
        ph = rng.random() * 6.28
        h += a * np.sin(x * f * 6.28 + ph)
        a *= rough
        f *= 2.1
    return base - h


def dith(t, x, y):
    return t > BAYER[y % 4, x % 4]


def sky_layer(P):
    img = np.zeros((H, W, 3))
    bands = [hx(c) for c in P["sky"]]
    top, bot = 0, HORIZON + 10
    for y in range(H):
        t = np.clip((y - top) / (bot - top), 0, 0.999) * (len(bands) - 1)
        i = int(t)
        f = t - i
        for x in range(W):
            # bands with a 3-row dithered seam
            img[y, x] = bands[i + 1] if (f > 0.66 or (f > 0.33 and dith((f - 0.33) * 3, x, y))) else bands[i]
    # stars
    rng = np.random.default_rng(5)
    if P["stars"] > 0:
        for _ in range(int(220 * P["stars"])):
            x, y = int(rng.integers(0, W)), int(rng.integers(0, 150))
            b = rng.random()
            img[y, x] = lerp(img[y, x], np.array([255, 255, 255.0]), 0.5 + 0.5 * b)
            if b > 0.93:
                for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
                    img[y + dy, x + dx] = lerp(img[y + dy, x + dx], np.array([200, 220, 255.0]), 0.5)
    # sun / moon with dithered halo rings
    sx, sy, r = 120, 92, 22
    halo = hx(P["sun_halo"])
    for y in range(H):
        for x in range(W):
            d = math.hypot(x - sx, y - sy)
            if d < r:
                img[y, x] = hx(P["sun"])
                if P["moon"] and math.hypot(x - sx - 9, y - sy + 5) < r - 2:
                    img[y, x] = lerp(img[y, x], hx(P["sky"][1]), 0.0)
            elif d < r + 30:
                t = 1.0 - (d - r) / 30.0
                if dith(t * t * 0.9, x, y):
                    img[y, x] = lerp(img[y, x], halo, 0.45)
    if P["moon"]:
        # craters + terminator shading
        for (cx, cy, cr) in [(sx - 6, sy - 5, 4), (sx + 5, sy + 6, 3), (sx - 3, sy + 9, 2), (sx + 9, sy - 8, 2)]:
            for y in range(cy - cr, cy + cr + 1):
                for x in range(cx - cr, cx + cr + 1):
                    if math.hypot(x - cx, y - cy) <= cr:
                        img[y, x] = hx("b8c4e4")
        for y in range(sy - r, sy + r):
            for x in range(sx - r, sx + r):
                if math.hypot(x - sx, y - sy) < r and math.hypot(x - sx + 12, y - sy + 4) > r + 2:
                    img[y, x] = lerp(img[y, x], hx("8a9ac8"), 0.6)
    else:
        # sun: a lighter core and a darker rim row
        for y in range(sy - r, sy + r):
            for x in range(sx - r, sx + r):
                d = math.hypot(x - sx, y - sy)
                if d < r and d > r - 2:
                    img[y, x] = lerp(hx(P["sun"]), halo, 0.5)
    # far range
    far = hx(P["far"]); haze = hx(P["haze"])
    h1 = ridge(11, HORIZON - 16, 15, rough=0.42, octaves=5)
    h2 = ridge(23, HORIZON + 3, 10, rough=0.45, octaves=5)
    for x in range(W):
        top1 = int(h1[x])
        for y in range(top1, H):
            # atmospheric: lighter near the base
            t = np.clip((y - top1) / 40.0, 0, 1)
            c = far if not dith(t * 0.6, x, y) else lerp(far, haze, 0.35)
            if y == top1:
                c = lerp(far, hx(P["sun_halo"]), 0.35) if h1[min(W - 1, x + 1)] >= h1[max(0, x - 1)] else far
            img[y, x] = c
        top2 = int(h2[x])
        mid = hx(P["mid"])
        for y in range(top2, H):
            c = mid
            if y == top2 and h2[min(W - 1, x + 1)] >= h2[max(0, x - 1)]:
                c = lerp(mid, hx(P["sun_halo"]), 0.25)
            elif dith(np.clip((y - top2) / 30.0, 0, 1) * 0.5, x, y):
                c = lerp(mid, haze, 0.2)
            img[y, x] = c
    return img.clip(0, 255).astype(np.uint8)


def clouds_layer(P):
    """Horizontally tileable 640x80 strip."""
    CH = 80
    img = np.zeros((CH, W, 4), dtype=np.uint8)
    c1, c2 = hx(P["cloud"]), hx(P["cloud2"])
    rng = np.random.default_rng(9)
    blobs = []
    for k in range(5):
        cx = int(rng.integers(0, W))
        cy = int(rng.integers(30, 64))
        n = int(rng.integers(4, 8))
        for j in range(n):
            blobs.append((cx + j * 11 + int(rng.integers(-4, 5)), cy - int(abs(j - n / 2) * -2) - int(rng.integers(0, 8)), int(rng.integers(7, 14))))
    for y in range(CH):
        for x in range(W):
            inside = False
            shade = False
            for (bx, by, br) in blobs:
                for off in (-W, 0, W):
                    dx, dy = x - bx - off, (y - by) * 1.6
                    if dx * dx + dy * dy <= br * br:
                        inside = True
                        if dy > br * 0.25:
                            shade = True
            # flat cloud bottoms
            if inside and y < 66:
                img[y, x, :3] = c2 if shade else c1
                img[y, x, 3] = 255 if P["moon"] is False else 200
    return img


def road_path():
    """Lane from the bottom-left foreground up to the mesa foot under the core; returns [(x, y, half_width)]."""
    pts = []
    ctrl = [(150, 372), (250, 318), (130, 268), (300, 246), (420, 232), (470, 222)]
    # Catmull-Rom through the controls
    def cr(p0, p1, p2, p3, t):
        return tuple(0.5 * ((2 * p1[i]) + (-p0[i] + p2[i]) * t + (2 * p0[i] - 5 * p1[i] + 4 * p2[i] - p3[i]) * t * t + (-p0[i] + 3 * p1[i] - 3 * p2[i] + p3[i]) * t ** 3) for i in range(2))
    c = [ctrl[0]] + ctrl + [ctrl[-1]]
    for i in range(1, len(c) - 2):
        for k in range(60):
            t = k / 60.0
            x, y = cr(c[i - 1], c[i], c[i + 1], c[i + 2], t)
            pts.append((x, y))
    out = []
    for (x, y) in pts:
        persp = np.clip((y - VALLEY_TOP) / (H - VALLEY_TOP), 0, 1)
        out.append((x, y, 2.0 + persp * 15.0))
    return out


def land_layer(P):
    img = np.zeros((H, W, 4), dtype=np.uint8)

    def px(x, y, col, a=255):
        if 0 <= x < W and 0 <= y < H:
            img[y, x, :3] = np.clip(col, 0, 255)
            img[y, x, 3] = a

    g1, g2, g3 = hx(P["ground"]), hx(P["ground2"]), hx(P["ground3"])
    # valley floor: lighter far away (haze), with a dither seam per depth band
    edge = ridge(31, VALLEY_TOP, 3, rough=0.5)
    rng = np.random.default_rng(3)
    for x in range(W):
        for y in range(int(edge[x]), H):
            t = np.clip((y - VALLEY_TOP) / (H - VALLEY_TOP), 0, 1)
            c = g2 if t < 0.3 else g1
            if 0.25 < t < 0.35 and dith((t - 0.25) * 10, x, y):
                c = g1
            if t < 0.12:
                c = lerp(g2, hx(P["haze"]), 0.3 if dith(1 - t * 8, x, y) else 0.15)
            if rng.random() < 0.03:
                c = g3 if rng.random() < 0.5 else lerp(g2, hx(P["grass"]), 0.6)
            px(x, y, c)
    # mesa with the core: eroded silhouette, two terraces, wavy strata, lit west face, boulders at its foot
    mesa_x0, mesa_x1, mtop, mbase = 396, 590, 184, 236
    rough = ridge(41, 0, 2.0, rough=0.5)
    for x in range(mesa_x0, mesa_x1):
        u = (x - mesa_x0) / (mesa_x1 - mesa_x0)          # 0..1 across
        # profile: steep shoulders with a terrace step on each side
        if u < 0.12:
            ytop = mbase - (u / 0.12) * 30
        elif u < 0.2:
            ytop = mbase - 30 + rough[x] * 0.5
        elif u < 0.27:
            ytop = mbase - 30 - ((u - 0.2) / 0.07) * (mbase - 30 - mtop)
        elif u < 0.78:
            ytop = mtop + rough[x]
        elif u < 0.84:
            ytop = mtop + ((u - 0.78) / 0.06) * 22
        elif u < 0.9:
            ytop = mtop + 22 + rough[x] * 0.5
        else:
            ytop = mtop + 22 + ((u - 0.9) / 0.1) * (mbase - mtop - 22)
        ytop = int(ytop)
        lit_w = 0.40 + 0.015 * math.sin(x * 0.9)
        for y in range(ytop, mbase + 3):
            d = y - ytop
            if d < 2:
                c = hx(P["mesa_top"])
            else:
                lit = u < lit_w - 0.01 or (u < lit_w + 0.01 and dith((lit_w + 0.01 - u) / 0.02, x, y))
                c = hx(P["mesa_lit"]) if lit else hx(P["mesa_dark"])
                band = (y - mtop + 3.0 * math.sin(x * 0.05) + 1.5 * math.sin(x * 0.17)) % 10
                if band < 1.5:
                    c = lerp(c, hx(P["strata"]), 0.8)
                elif band < 2.5 and dith(0.5, x, y):
                    c = lerp(c, hx(P["strata"]), 0.5)
                if y > mbase - 6 and dith((y - mbase + 6) / 8.0, x, y):
                    c = lerp(c, hx(P["mesa_dark"]), 0.5)
            px(x, y, c)
    # erosion gullies: short dark wavy runs down the faces
    for gx in (420, 447, 538, 562, 578):
        x = gx
        for y in range(mtop + 8, mbase - 2):
            if 0 <= x < W and img[y, x, 3]:
                px(x, y, lerp(hx(P["mesa_dark"]), np.zeros(3), 0.35))
            if y % 5 == 0:
                x += 1 if (gx + y) % 3 else -1
    for (bx, by, br) in [(404, 236, 4), (412, 239, 3), (584, 237, 5), (575, 240, 3), (452, 239, 2)]:
        for y in range(by - br, by + 1):
            for x in range(bx - br - 1, bx + br + 2):
                if ((x - bx) / (br + 1)) ** 2 + ((y - by) / br) ** 2 <= 1:
                    px(x, y, hx(P["mesa_lit"]) if x < bx else hx(P["mesa_dark"]))
    # plinth under the core
    cx, cy = CORE
    for y in range(cy - 2, cy + 5):
        for x in range(cx - 10 + (y - cy + 2) // 2 * 0, cx + 11):
            if abs(x - cx) <= 10 - max(0, cy + 2 - y):
                c = hx(P["road"]) if y == cy - 2 else (hx(P["road2"]) if x < cx + 4 else hx(P["road_edge"]))
                px(x, y, c)
    # small buttes on the left horizon
    for (bx0, bx1, bt) in [(30, 92, 200), (98, 128, 206)]:
        for x in range(bx0, bx1):
            u = (x - bx0) / (bx1 - bx0)
            yt = int(bt + (max(0, 0.15 - u) / 0.15) * 14 + (max(0, u - 0.85) / 0.15) * 14)
            for y in range(yt, VALLEY_TOP + 4):
                c = hx(P["mesa_lit"]) if u < 0.4 else hx(P["mesa_dark"])
                c = lerp(c, hx(P["haze"]), 0.35)
                if y - yt < 1:
                    c = lerp(hx(P["mesa_top"]), hx(P["haze"]), 0.3)
                elif (y - bt) % 6 == 0:
                    c = lerp(c, hx(P["strata"]), 0.4)
                px(x, y, c)
    # shrubs, cacti and stones on the valley floor, bigger towards the front
    rng2 = np.random.default_rng(17)
    gr = hx(P["grass"])
    for _ in range(170):
        x = int(rng2.integers(0, W))
        y = int(rng2.integers(VALLEY_TOP + 4, 300))
        t = (y - VALLEY_TOP) / (H - VALLEY_TOP)
        kind = rng2.random()
        if kind < 0.55:   # shrub clump
            r = 1 + int(t * 3)
            for dy in range(-r, 1):
                for dx in range(-r - 1, r + 2):
                    if dx * dx * 0.6 + dy * dy <= r * r:
                        px(x + dx, y + dy, lerp(gr, np.zeros(3), 0.25) if dy == 0 or dx > 0 else gr)
            px(x - 1, y - r, lerp(gr, np.array([255.0, 255, 220]), 0.25))
            px(x + r + 1, y, g3)
        elif kind < 0.75:  # cactus
            hgt = 2 + int(t * 9)
            cc = lerp(gr, np.array([40.0, 90, 60]), 0.45)
            for k in range(hgt):
                px(x, y - k, cc)
            if hgt > 4:
                px(x - 1, y - hgt // 2, cc); px(x - 1, y - hgt // 2 - 1, cc)
                px(x + 1, y - hgt // 2 + 1, cc); px(x + 1, y - hgt // 2, cc); px(x + 1, y - hgt // 2 - 1, cc)
            px(x + 1, y, g3)
        else:              # stone
            r = 1 + int(t * 2)
            for dx in range(-r, r + 1):
                px(x + dx, y, lerp(g1, np.zeros(3), 0.3))
                if abs(dx) < r:
                    px(x + dx, y - 1, lerp(g2, np.array([255.0, 255, 255]), 0.15))
    # lane
    road = road_path()
    rc, rc2, re = hx(P["road"]), hx(P["road2"]), hx(P["road_edge"])
    for (x, y, hw) in road:
        for dx in range(int(-hw - 2), int(hw + 3)):
            for dy in range(-1, 2):
                X, Y = int(round(x + dx)), int(round(y + dy * 0.5))
                d = abs(dx)
                if d > hw + 1:
                    if img[Y if Y < H else H - 1, X if 0 <= X < W else 0, 3] and not np.allclose(img[min(Y, H - 1), max(0, min(W - 1, X)), :3], rc):
                        px(X, Y, re)
                elif d > hw - 1:
                    px(X, Y, rc2)
    for (x, y, hw) in road:
        for dx in range(int(-hw), int(hw + 1)):
            X, Y = int(round(x + dx)), int(round(y))
            c = rc
            if abs(dx) > hw - 1.5:
                c = rc2
            elif ((X * 7 + Y * 13) % 29) == 0:
                c = rc2
            px(X, Y, c)
            px(X, Y + 1, c if abs(dx) < hw - 1.5 else rc2)
    # wheel ruts / centre dashes like the lane arrows
    for i, (x, y, hw) in enumerate(road):
        if i % 14 < 5 and hw > 5:
            px(int(round(x - hw * 0.35)), int(round(y)), rc2)
            px(int(round(x + hw * 0.35)), int(round(y)), rc2)
    # lamp posts along the lane
    lamps = []
    for i in range(20, len(road), 34):
        x, y, hw = road[i]
        side = 1 if (i // 34) % 2 == 0 else -1
        lx, ly = int(round(x + side * (hw + 4))), int(round(y))
        hgt = int(4 + hw * 0.8)
        for k in range(hgt):
            px(lx, ly - k, hx(P["fg2"]))
        px(lx, ly - hgt, hx(P["lamp"]))
        px(lx + 1, ly - hgt, lerp(hx(P["lamp"]), hx(P["fg2"]), 0.4))
        lamps.append((lx, ly - hgt))
    # foreground ledges, bottom left + right, the runners stand on top of them (y ~ 300)
    fg, fg2, fl = hx(P["fg"]), hx(P["fg2"]), hx(P["fg_lit"])
    left = ridge(51, 0, 2.5, rough=0.55)
    right = ridge(53, 0, 2.5, rough=0.55)
    rng3 = np.random.default_rng(29)
    for x in range(W):
        if x < 250:
            top = 297 + left[x] + (max(0, x - 196) ** 1.7) * 0.09
        elif x > 392:
            top = 297 + right[x] + (max(0, 446 - x) ** 1.7) * 0.09
        else:
            continue
        top = int(top)
        if top >= H:
            continue
        for y in range(top, H):
            d = y - top
            if d == 0:
                c = lerp(fl, hx(P["sun_halo"]), 0.25)
            elif d < 3:
                c = fl
            elif d < 10:
                c = fg2 if not dith((d - 3) / 7.0, x, y) else fg
            else:
                c = fg
                if (y + int(3 * math.sin(x * 0.07))) % 13 == 0 and dith(0.6, x, y):
                    c = fg2
            if d >= 3 and rng3.random() < 0.02:
                c = lerp(c, fl, 0.5)
            px(x, y, c)
        if rng3.random() < 0.35:
            gc = hx(P["grass"])
            hh = 1 + int(rng3.integers(0, 3))
            for k in range(1, hh + 1):
                px(x, top - k, gc if k < hh else lerp(gc, np.array([255.0, 255, 200]), 0.3))
    # rocks on the ledges
    for (rx, ry, rr) in [(22, 304, 6), (205, 312, 5), (612, 306, 7), (430, 314, 4)]:
        for y in range(ry - rr, ry + 1):
            for x in range(rx - rr - 2, rx + rr + 3):
                if ((x - rx) / (rr + 2)) ** 2 + ((y - ry) / rr) ** 2 <= 1:
                    c = fl if (y - ry + rr) < 2 or x < rx - rr // 2 else fg2
                    px(x, y, c)
    return img, lamps


def main():
    for skin, P in PAL.items():
        d = os.path.join(OUT, skin)
        os.makedirs(d, exist_ok=True)
        sky = sky_layer(P)
        Image.fromarray(sky, "RGB").save(os.path.join(d, "bg_sky.png"))
        Image.fromarray(clouds_layer(P), "RGBA").save(os.path.join(d, "bg_clouds.png"))
        land, lamps = land_layer(P)
        Image.fromarray(land, "RGBA").save(os.path.join(d, "bg_land.png"))
        # preview composite
        comp = Image.fromarray(sky, "RGB").convert("RGBA")
        cl = Image.fromarray(clouds_layer(P), "RGBA")
        comp.alpha_composite(cl, (0, 60))
        comp.alpha_composite(Image.fromarray(land, "RGBA"))
        comp.save(os.path.join("/tmp", "bgprev_%s.png" % skin))
    # spots for the game: lamp heads (night glow) and tower spots beside the lane (x, y, scale)
    road = road_path()
    towers = []
    for i, side in [(70, 1), (128, -1), (176, 1), (222, -1), (262, 1)]:
        x, y, hw = road[i]
        k = 0.45 + 0.5 * np.clip((y - VALLEY_TOP) / (H - VALLEY_TOP), 0, 1)
        towers.append([round(x + side * (hw + 12 * k)), round(y), round(float(k), 2)])
    import json
    # paste these into scripts/ui_kit.gd (BG_* constants) when the scene changes
    print("BG_CORE", list(CORE))
    print("BG_LAMPS", [list(map(int, l)) for l in lamps])
    print("BG_TOWERS", towers)
    print("ok")


if __name__ == "__main__":
    main()
