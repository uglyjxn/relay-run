"""0.35 (jan): pixel-art UI kit + hand-made pixel title logo for the menus (title, map select, runner select).

Every piece is drawn pixel by pixel here (1 art px = 1 base px of the 640x360 game screen) and written to
art/ui/<skin>/. Three looks were drawn for jan's pick; he chose "trail" (2026-12-06), the only one written by default (--all writes all):
  gilded  - dark plum wood, bevelled gold trim, teal gems (grown out of the 0.14 Gilded UI)
  trail   - warm planks, nails, cream signboard plates, an orange runner's logo with speed lines
  crystal - night slate blocks, silver trim, glowing core-cyan runes and a crystal in the logo
Run:  python3 tools/ui_art/make_ui.py [OUT_DIR]   (default art/ui)
Never hand-edit the PNGs: change this script and run it again.
"""
import os
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trail2  # noqa: E402

ALL = "--all" in sys.argv   # also write the two looks jan did not pick (gilded, crystal) for comparison
sys.argv = [a for a in sys.argv if a != "--all"]
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "..", "art", "ui")


def hx(s, a=255):
    s = s.lstrip("#")
    return np.array([int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a], dtype=np.uint8)


def canvas(w, h):
    return np.zeros((h, w, 4), dtype=np.uint8)


def put(img, x, y, col):
    h, w = img.shape[:2]
    if 0 <= x < w and 0 <= y < h:
        img[y, x] = col


def rect(img, x, y, w, h, col):
    H, W = img.shape[:2]
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x1 > x0 and y1 > y0:
        img[y0:y1, x0:x1] = col


def hline(img, x, y, w, col):
    rect(img, x, y, w, 1, col)


def vline(img, x, y, h, col):
    rect(img, x, y, 1, h, col)


def save(img, skin, name):
    d = os.path.join(OUT, skin)
    os.makedirs(d, exist_ok=True)
    Image.fromarray(img, "RGBA").save(os.path.join(d, name + ".png"))


BAYER4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def dither_mix(a, b, t, x, y):
    """Ordered-dither between two colours: t=0 -> a, t=1 -> b."""
    return b if t > BAYER4[y % 4, x % 4] else a


# ------------------------------------------------------------------ skins
SKINS = {
    "gilded": {
        "dark": "120c10", "fill": "2a1d1c", "fill2": "34241f", "fill3": "221714",
        "m": "d69a48", "m_hi": "ffe39a", "m_lo": "6b4418", "m_mid": "a8702c",
        "sel": "3ec1d3", "sel_hi": "b8f4ff", "gem": "e0503a", "gem2": "3ec1d3",
        "plate": "3a2a22", "plate_hi": "4c372b",
        "bg": "1a1214", "bg2": "21171a",
    },
    "trail": {
        "dark": "1c120c", "fill": "3b2a20", "fill2": "443024", "fill3": "33241b",
        "m": "8a6242", "m_hi": "c4946a", "m_lo": "4a3020", "m_mid": "6b4a32",
        "sel": "ff8a3c", "sel_hi": "ffd6a0", "gem": "ff8a3c", "gem2": "f4efe4",
        "plate": "e4cfa2", "plate_hi": "f4e6c4", "plate_lo": "b8966a",
        "nail": "c8c0b0", "bg": "1e1612", "bg2": "261c16",
    },
    "crystal": {
        "dark": "0c0d16", "fill": "1d2030", "fill2": "262a3e", "fill3": "171927",
        "m": "9aa6c8", "m_hi": "e4ecff", "m_lo": "4a5272", "m_mid": "727ea2",
        "sel": "6fe3ff", "sel_hi": "e0fbff", "gem": "6fe3ff", "gem2": "b48cff",
        "plate": "2c3148", "plate_hi": "3a405c",
        "bg": "11121c", "bg2": "171926",
    },
}


def C(skin, k, a=255):
    return hx(SKINS[skin][k], a)


# ------------------------------------------------------------------ fills (tileable, period 24)
def fill_pattern(skin, w, h, ox=0, oy=0, kind="panel"):
    img = canvas(w, h)
    f, f2, f3 = C(skin, "fill"), C(skin, "fill2"), C(skin, "fill3")
    rng = np.random.default_rng(7)
    noise = rng.random((24, 24))
    for y in range(h):
        for x in range(w):
            X, Y = (x + ox) % 24, (y + oy) % 24
            if skin == "gilded":
                # plum wood: vertical planks 12 wide, soft grain streaks
                col = f
                if X % 12 == 0:
                    col = f3
                elif X % 12 == 1:
                    col = f2 if Y % 6 != 0 else f
                elif noise[Y, X] > 0.93 or ((Y * 7 + X * 3) % 23 == 0):
                    col = f2
                img[y, x] = col
            elif skin == "trail":
                # warm horizontal planks 8 high, staggered seams, grain
                col = f
                row = Y // 8
                seam = (X + (row * 9)) % 24 == 0
                if Y % 8 == 0:
                    col = f3
                elif Y % 8 == 1:
                    col = f2
                elif seam:
                    col = f3
                elif noise[Y, X] > 0.88:
                    col = f2
                elif noise[Y, X] < 0.05:
                    col = f3
                img[y, x] = col
            else:
                # slate blocks 12 x 8, running bond, chipped highlights
                col = f
                row = Y // 8
                bx = (X + (6 if row % 2 else 0)) % 12
                if Y % 8 == 7 or bx == 11:
                    col = f3
                elif Y % 8 == 0 or bx == 0:
                    col = f2
                elif noise[Y, X] > 0.94:
                    col = f2
                img[y, x] = col
    return img


# ------------------------------------------------------------------ 9-slice frames
def trim(img, skin, x, y, w, h, t=3, sel=False):
    """Bevelled metal band of thickness t around a rect (outer outline included)."""
    dark = C(skin, "dark")
    m, hi, lo, mid = C(skin, "m"), C(skin, "m_hi"), C(skin, "m_lo"), C(skin, "m_mid")
    if sel:
        m, hi, lo, mid = C(skin, "sel"), C(skin, "sel_hi"), hx(SKINS[skin]["sel"]) // 2 + np.array([0, 0, 0, 128], np.uint8), C(skin, "sel")
        lo = np.array([lo[0], lo[1], lo[2], 255], np.uint8)
    # outer outline
    rect(img, x, y, w, 1, dark); rect(img, x, y + h - 1, w, 1, dark)
    rect(img, x, y, 1, h, dark); rect(img, x + w - 1, y, 1, h, dark)
    for k in range(1, t + 1):
        col_top = hi if k == 1 else (m if k < t else lo)
        col_bot = lo if k < t else dark
        col_l = hi if k == 1 else (m if k < t else lo)
        col_r = mid if k == 1 else (lo if k < t else dark)
        hline(img, x + k, y + k, w - 2 * k, col_top)
        hline(img, x + k, y + h - 1 - k, w - 2 * k, col_bot if k > 1 else lo)
        vline(img, x + k, y + k, h - 2 * k, col_l)
        vline(img, x + w - 1 - k, y + k, h - 2 * k, col_r)
    # inner dark line
    k = t + 1
    hline(img, x + k, y + k, w - 2 * k, dark)
    vline(img, x + k, y + k, h - 2 * k, dark)
    hline(img, x + k, y + h - 1 - k, w - 2 * k, C(skin, "fill3"))
    vline(img, x + w - 1 - k, y + k, h - 2 * k, C(skin, "fill3"))


def stud(img, skin, cx, cy, sel=False):
    hi, m, lo, dark = C(skin, "m_hi"), C(skin, "m"), C(skin, "m_lo"), C(skin, "dark")
    if sel:
        hi, m = C(skin, "sel_hi"), C(skin, "sel")
    for dx, dy in [(-1, -2), (0, -2), (-2, -1), (-2, 0), (1, -1), (1, 0), (-1, 1), (0, 1)]:
        put(img, cx + dx, cy + dy, dark)
    for dx, dy in [(-1, -1), (0, -1), (-1, 0), (0, 0)]:
        put(img, cx + dx, cy + dy, m)
    put(img, cx - 1, cy - 1, hi)
    put(img, cx, cy, lo)


def gem(img, skin, cx, cy, col_key="gem", r=2):
    g = C(skin, col_key)
    dark = C(skin, "dark")
    hi = np.minimum(g.astype(int) + 90, 255).astype(np.uint8); hi[3] = 255
    lo = (g.astype(int) * 0.55).astype(np.uint8); lo[3] = 255
    for dy in range(-r - 1, r + 2):
        for dx in range(-r - 1, r + 2):
            d = abs(dx) + abs(dy)
            if d == r + 1:
                put(img, cx + dx, cy + dy, dark)
            elif d <= r:
                put(img, cx + dx, cy + dy, hi if (dy < 0 and dx <= 0) else (lo if dy > 0 or dx > 0 and dy == 0 and d == r else g))
    put(img, cx - 1, cy - 1, hx("ffffff"))


def nail(img, skin, cx, cy):
    n, dark = C(skin, "nail"), C(skin, "dark")
    put(img, cx, cy, n); put(img, cx + 1, cy, dark); put(img, cx, cy + 1, dark); put(img, cx + 1, cy + 1, dark)
    put(img, cx - 1, cy, n * 0 + hx("8a8478")); put(img, cx, cy - 1, hx("f4f0e8"))


def corner_ornament(img, skin, x, y, sx, sy, big, sel=False):
    """Decoration on a frame corner. (x, y) = the outer corner pixel, sx/sy point inwards."""
    if skin == "gilded":
        m, hi, lo, dark = C(skin, "m"), C(skin, "m_hi"), C(skin, "m_lo"), C(skin, "dark")
        if sel:
            m, hi = C(skin, "sel"), C(skin, "sel_hi")
        L = 9 if big else 6
        # L-bracket sitting on top of the trim
        for i in range(L):
            put(img, x + sx * i, y, dark); put(img, x, y + sy * i, dark)
            put(img, x + sx * i, y + sy * 1, hi if i < L - 1 else lo)
            put(img, x + sx * 1, y + sy * i, hi if i < L - 1 else lo)
            put(img, x + sx * i, y + sy * 2, m); put(img, x + sx * 2, y + sy * i, m)
        if big:
            stud(img, skin, x + sx * 5, y + sy * 5, sel)
            for i in range(3):
                put(img, x + sx * (7 + i), y + sy * (3 - i // 2), lo if i else m)
                put(img, x + sx * (3 - i // 2), y + sy * (7 + i), lo if i else m)
    elif skin == "trail":
        nail(img, skin, x + sx * (5 if big else 4), y + sy * (5 if big else 4))
    else:
        g, hi, dark = C(skin, "gem"), C(skin, "sel_hi"), C(skin, "dark")
        if big:
            # rune corner: a chamfer cut filled with a glowing triangle
            for i in range(6):
                for j in range(6 - i):
                    put(img, x + sx * i, y + sy * j, hx("000000", 0))
            for i in range(7):
                put(img, x + sx * i, y + sy * (6 - i), dark)
                put(img, x + sx * (i + 1) if i < 6 else x + sx * 7, y + sy * (6 - i), C(skin, "m_hi") if i % 2 == 0 else C(skin, "m"))
            for i in range(1, 4):
                put(img, x + sx * (4 + i), y + sy * (4 + i), g if i < 3 else hi)
            gem(img, skin, x + sx * 6, y + sy * 6, "gem", 1)
        else:
            for i in range(3):
                for j in range(3 - i):
                    put(img, x + sx * i, y + sy * j, hx("000000", 0))
            for i in range(4):
                put(img, x + sx * i, y + sy * (3 - i), dark)


def frame_piece(skin, size, margin, t, big, sel=False, fill=True, kind="panel"):
    W = H = size
    img = canvas(W, H)
    if fill:
        f = fill_pattern(skin, W, H, kind=kind)
        img[:, :] = f
    trim(img, skin, 0, 0, W, H, t, sel)
    if skin == "trail":
        # rope-ish lashing on the trim: lighter dashes every 4 px
        for i in range(4, W - 4, 4):
            put(img, i, 1, C(skin, "m_hi")); put(img, i, H - 2, C(skin, "m_mid"))
        for i in range(4, H - 4, 4):
            put(img, 1, i, C(skin, "m_hi")); put(img, W - 2, i, C(skin, "m_mid"))
    for sx, sy, x, y in [(1, 1, 0, 0), (-1, 1, W - 1, 0), (1, -1, 0, H - 1), (-1, -1, W - 1, H - 1)]:
        corner_ornament(img, skin, x, y, sx, sy, big, sel)
    if sel:
        # glow halo inside the trim
        g = C(skin, "sel", 70)
        k = t + 2
        for i in range(k, W - k):
            for yy in (k, H - 1 - k):
                if img[yy, i, 3] == 255:
                    img[yy, i] = blend(img[yy, i], g)
        for i in range(k, H - k):
            for xx in (k, W - 1 - k):
                img[i, xx] = blend(img[i, xx], g)
    if not fill:
        m = margin
        img[t + 2:H - t - 2, t + 2:W - t - 2] = 0
    return img


def blend(base, over):
    a = over[3] / 255.0
    out = base.astype(float).copy()
    out[:3] = base[:3] * (1 - a) + over[:3] * a
    out[3] = max(base[3], over[3])
    return out.astype(np.uint8)


def button_piece(skin, sel):
    """Menu button: 40x22, 9-slice margins 8."""
    W, H = 40, 22
    img = canvas(W, H)
    dark = C(skin, "dark")
    if skin == "trail":
        # cream signboard plank
        p, phi, plo = C(skin, "plate"), C(skin, "plate_hi"), C(skin, "plate_lo")
        if sel:
            p, phi, plo = hx("ffb26a"), hx("ffe0b0"), hx("d8743c")
        rect(img, 1, 1, W - 2, H - 2, p)
        hline(img, 2, 2, W - 4, phi); vline(img, 2, 2, H - 5, phi)
        hline(img, 2, H - 3, W - 4, plo); vline(img, W - 3, 2, H - 4, plo)
        rng = np.random.default_rng(3)
        for _ in range(26):
            x, y = int(rng.integers(4, W - 4)), int(rng.integers(4, H - 4))
            put(img, x, y, plo if rng.random() < 0.7 else phi)
        hline(img, 4, 11, W - 8, plo)
        for x in (4, W - 5):
            nail(img, skin, x, 5); nail(img, skin, x, H - 6)
    else:
        f = fill_pattern(skin, W, H)
        if sel:
            s = C(skin, "sel")
            f = (f.astype(float) * 0.6 + np.array(list(s[:3] * 0.4) + [0])).astype(np.uint8)
            f[:, :, 3] = 255
        img[:, :] = f
        trim(img, skin, 0, 0, W, H, 2, sel)
        if skin == "gilded":
            for x in (0, W - 1):
                pass
        else:
            for sx, sy, x, y in [(1, 1, 0, 0), (-1, 1, W - 1, 0), (1, -1, 0, H - 1), (-1, -1, W - 1, H - 1)]:
                corner_ornament(img, skin, x, y, sx, sy, False, sel)
    # outer outline always
    rect(img, 0, 0, W, 1, dark); rect(img, 0, H - 1, W, 1, dark); rect(img, 0, 0, 1, H, dark); rect(img, W - 1, 0, 1, H, dark)
    for x, y in [(0, 0), (W - 1, 0), (0, H - 1), (W - 1, H - 1)]:
        img[y, x] = 0
    return img


def banner_piece(skin):
    """Header ribbon: 72x26, stretches horizontally (margins 22 left / right)."""
    W, H = 72, 26
    img = canvas(W, H)
    dark = C(skin, "dark")
    if skin == "gilded":
        body, body_hi, body_lo = hx("1f5560"), hx("2c7380"), hx("143840")
    elif skin == "trail":
        body, body_hi, body_lo = hx("b8462c"), hx("d8643c"), hx("7a2a1c")
    else:
        body, body_hi, body_lo = hx("2a2f4a"), hx("3c4466"), hx("1a1d30")
    m, hi, lo = C(skin, "m"), C(skin, "m_hi"), C(skin, "m_lo")
    # tails (folded ends) behind the main band
    for x in range(0, 16):
        top = 7
        bot = H - 2
        notch = abs((bot + top) // 2 - 0)
        for y in range(top, bot):
            mid = (top + bot) // 2
            if x < 6 and abs(y - mid) < (6 - x):
                continue
            col = body_lo if y < top + 2 or y > bot - 3 else hx("173f48") if skin == "gilded" else (hx("5e2014") if skin == "trail" else hx("141626"))
            img[y, x] = col
            img[y, W - 1 - x] = col
        put(img, x, top - 1 if x >= 0 else 0, dark); put(img, W - 1 - x, top - 1, dark)
        put(img, x, bot, dark); put(img, W - 1 - x, bot, dark)
    # fold shadow
    for y in range(7, H - 2):
        put(img, 15, y, dark); put(img, W - 16, y, dark)
    # main band
    rect(img, 10, 1, W - 20, H - 6, body)
    hline(img, 10, 3, W - 20, body_hi); hline(img, 10, 4, W - 20, body_hi)
    hline(img, 10, H - 8, W - 20, body_lo)
    # metal trims top and bottom
    hline(img, 10, 0, W - 20, dark); hline(img, 10, 1, W - 20, hi); hline(img, 10, 2, W - 20, lo)
    hline(img, 10, H - 7, W - 20, hi); hline(img, 10, H - 6, W - 20, m); hline(img, 10, H - 5, W - 20, dark)
    vline(img, 9, 0, H - 4, dark); vline(img, W - 10, 0, H - 4, dark)
    vline(img, 10, 1, H - 7, m); vline(img, W - 11, 1, H - 7, lo)
    if skin == "trail":
        for x in range(12, W - 12, 6):
            put(img, x, 9, hx("e07a4c")); put(img, x + 1, 9, hx("e07a4c"))
    return img


def inset_piece(skin):
    """Picture frame for thumbnails / portraits: 16x16, margins 4, empty centre."""
    W = H = 16
    img = canvas(W, H)
    dark, m, hi, lo = C(skin, "dark"), C(skin, "m"), C(skin, "m_hi"), C(skin, "m_lo")
    if skin == "trail":
        m, hi, lo = C(skin, "m"), C(skin, "m_hi"), C(skin, "m_lo")
    rect(img, 0, 0, W, 1, dark); rect(img, 0, H - 1, W, 1, dark); rect(img, 0, 0, 1, H, dark); rect(img, W - 1, 0, 1, H, dark)
    hline(img, 1, 1, W - 2, lo); vline(img, 1, 1, H - 2, lo)      # sunken: dark top-left
    hline(img, 1, H - 2, W - 2, hi); vline(img, W - 2, 1, H - 2, hi)
    hline(img, 2, 2, W - 4, dark); vline(img, 2, 2, H - 4, dark)
    hline(img, 2, H - 3, W - 4, m); vline(img, W - 3, 2, H - 4, m)
    hline(img, 3, 3, W - 6, hx("000000", 120)); vline(img, 3, 3, H - 6, hx("000000", 120))
    return img


def plate_piece(skin, sel=False):
    """Small tab / nameplate: 16x12, margins 4."""
    W, H = 16, 12
    img = canvas(W, H)
    dark = C(skin, "dark")
    if skin == "trail":
        p, phi, plo = C(skin, "plate"), C(skin, "plate_hi"), C(skin, "plate_lo")
    else:
        p, phi, plo = C(skin, "plate"), C(skin, "plate_hi"), C(skin, "fill3")
    rect(img, 1, 1, W - 2, H - 2, p)
    hline(img, 1, 1, W - 2, phi); hline(img, 1, H - 2, W - 2, plo)
    rect(img, 1, 0, W - 2, 1, dark); rect(img, 1, H - 1, W - 2, 1, dark); rect(img, 0, 1, 1, H - 2, dark); rect(img, W - 1, 1, 1, H - 2, dark)
    if skin == "gilded":
        hline(img, 1, 1, W - 2, C(skin, "m")); hline(img, 1, H - 2, W - 2, C(skin, "m_lo"))
    if skin == "crystal":
        hline(img, 1, 1, W - 2, C(skin, "m_lo"))
    return img


def keycap_piece(skin):
    W, H = 12, 12
    img = canvas(W, H)
    dark = C(skin, "dark")
    top, side, hi = (hx("e8dcc8"), hx("a89880"), hx("fff8ec")) if skin != "crystal" else (hx("c8d2ec"), hx("7c88aa"), hx("f2f6ff"))
    rect(img, 1, 0, W - 2, H, dark); rect(img, 0, 1, W, H - 2, dark)
    rect(img, 1, 1, W - 2, H - 2, side)
    rect(img, 1, 1, W - 2, H - 4, top)
    hline(img, 2, 1, W - 4, hi)
    return img


def gem_icon(skin, on, col):
    img = canvas(7, 7)
    if on:
        tmp = SKINS[skin].get("gem")
        SKINS[skin]["_g"] = col
        gem(img, skin, 3, 3, "_g", 2)
    else:
        dark = C(skin, "dark")
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                d = abs(dx) + abs(dy)
                if d == 3:
                    put(img, 3 + dx, 3 + dy, dark)
                elif d <= 2:
                    put(img, 3 + dx, 3 + dy, C(skin, "fill3"))
        put(img, 3, 1, C(skin, "m_lo"))
    return img


def backdrop(skin):
    """Tileable 64x64 menu backdrop (quiet, low contrast)."""
    W = H = 64
    img = canvas(W, H)
    b, b2 = C(skin, "bg"), C(skin, "bg2")
    img[:, :] = b
    for y in range(H):
        for x in range(W):
            if skin == "gilded":
                # damask diamonds
                u, v = (x + y) % 32, (x - y) % 32
                if u in (0, 16) or v in (0, 16):
                    if (x + y) % 2 == 0:
                        img[y, x] = b2
                if (x % 32, y % 32) in [(16, 16), (0, 0)]:
                    img[y, x] = C(skin, "fill2")
            elif skin == "trail":
                # tiny scattered pebbles + faint chevrons (the lane arrows)
                if (x % 16 == 8) and (y % 16) in (4, 5, 6) and ((y % 16) - 4) == abs((x % 16) - 8):
                    img[y, x] = b2
                cx, cy = x % 32, y % 32
                if (cy == 8 and 6 <= cx <= 8) or (cy == 9 and 7 <= cx <= 9) or (cy == 10 and 6 <= cx <= 8):
                    img[y, x] = b2
                if (cx, cy) in [(22, 24), (23, 24), (5, 27)]:
                    img[y, x] = b2
            else:
                # star field + faint rune grid
                if x % 32 == 0 and y % 2 == 0 or y % 32 == 0 and x % 2 == 0:
                    img[y, x] = b2
                if (x * 13 + y * 7) % 97 == 0:
                    img[y, x] = C(skin, "fill2")
                if (x, y) in [(17, 9), (45, 41)]:
                    img[y, x] = C(skin, "m_lo")
    return img


def vignette(skin):
    W, H = 640, 360
    img = canvas(W, H)
    dark = C(skin, "dark")
    yy, xx = np.mgrid[0:H, 0:W]
    d = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2)
    t = np.clip((d - 0.55) / 0.6, 0, 1)
    thr = BAYER4[yy % 4, xx % 4]
    a = np.where(t > thr, 1.0, 0.0) * np.clip(t * 1.3, 0, 1) * 0.85
    a = np.maximum(a, t * 0.35)
    if skin == "trail":
        a = a * 0.7   # 0.35b: also drawn over the title scene, so a softer edge
    img[:, :, :3] = dark[:3]
    img[:, :, 3] = (a * 255).astype(np.uint8)
    return img


def portrait_bg(skin):
    """Runner portrait backdrop: greyscale (tinted with the runner colour in game), 54x60."""
    W, H = 54, 60
    img = canvas(W, H)
    for y in range(H):
        for x in range(W):
            t = y / H
            v0, v1 = 0.85, 0.35
            img[y, x] = [255, 255, 255, 255]
            g = dither_mix(v0, v1, t * 1.15, x, y)
            if y > H - 18:
                g = 0.32 if (x + y) % 2 else 0.28
            img[y, x, :3] = int(g * 255)
    # floor disc
    cx, cy = W // 2, H - 10
    for y in range(H):
        for x in range(W):
            e = ((x - cx) / 20.0) ** 2 + ((y - cy) / 5.0) ** 2
            if e <= 1.0:
                img[y, x, :3] = 140 if e > 0.7 else (190 if y < cy else 165)
            elif e <= 1.25:
                img[y, x, :3] = 70
    # stars / sparkles in the sky
    for (x, y) in [(8, 7), (44, 12), (14, 22), (40, 28), (27, 5)]:
        img[y, x, :3] = 255
    return img


# ------------------------------------------------------------------ the logo
G = {
    "C": [".XXXXXX.", "XXXXXXXX", "XXX..XXX", "XXX.....", "XXX.....", "XXX.....", "XXX.....", "XXX..XXX", "XXXXXXXX", ".XXXXXX."],
    "H": ["XXX..XXX", "XXX..XXX", "XXX..XXX", "XXX..XXX", "XXXXXXXX", "XXXXXXXX", "XXX..XXX", "XXX..XXX", "XXX..XXX", "XXX..XXX"],
    "U": ["XXX..XXX"] * 8 + ["XXXXXXXX", ".XXXXXX."],
    "D": ["XXXXXXX.", "XXXXXXXX", "XXX..XXX", "XXX..XXX", "XXX..XXX", "XXX..XXX", "XXX..XXX", "XXX..XXX", "XXXXXXXX", "XXXXXXX."],
    "R": ["XXXXXXX.", "XXXXXXXX", "XXX..XXX", "XXX..XXX", "XXXXXXXX", "XXXXXXX.", "XXX.XXX.", "XXX..XXX", "XXX..XXX", "XXX..XXX"],
    "N": ["XXX..XXX", "XXXX.XXX", "XXXX.XXX", "XXXXXXXX", "XXXXXXXX", "XXX.XXXX", "XXX.XXXX", "XXX..XXX", "XXX..XXX", "XXX..XXX"],
    "-": ["....", "....", "....", "....", "XXXX", "XXXX", "....", "....", "....", "...."],
}


def glyph_mask(word, k=3, gap=1, slant=0.0):
    cols = []
    for ch in word:
        g = G[ch]
        w = len(g[0])
        cols.append((g, w))
    total = sum(w for _, w in cols) + gap * (len(cols) - 1)
    H = 10 * k
    extra = int(abs(slant) * H) + 1
    W = total * k + extra
    mask = np.zeros((H, W), dtype=np.int16)   # glyph index + 1
    x0 = 0
    for gi, (g, w) in enumerate(cols):
        for r in range(10):
            for c in range(w):
                if g[r][c] == "X":
                    for yy in range(k):
                        y = r * k + yy
                        sh = int(round((H - 1 - y) * slant))
                        for xx in range(k):
                            mask[y, x0 + c * k + xx + sh] = gi + 1
        x0 += (w + gap) * k
    return mask


K = 4   # logo glyph cell size: 8x10 cells -> 32x40 px letters


def logo(skin):
    word = "CHUD-RUN"
    slant = 0.2 if skin == "trail" else 0.0
    m = glyph_mask(word, K, 1, slant)
    gh, gw = m.shape
    pad_l = pad_r = 46 if skin == "trail" else 34
    pad_t, pad_b = 18, 22
    W, H = gw + pad_l + pad_r, gh + pad_t + pad_b
    img = canvas(W, H)
    M = np.zeros((H, W), dtype=np.int16)
    M[pad_t:pad_t + gh, pad_l:pad_l + gw] = m
    solid = M > 0
    ext = 5 if skin != "trail" else 4

    def shifted(a, dx, dy):
        out = np.zeros_like(a)
        h, w = a.shape
        ys0, ys1 = max(0, -dy), min(h, h - dy)
        xs0, xs1 = max(0, -dx), min(w, w - dx)
        out[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx] = a[ys0:ys1, xs0:xs1]
        return out

    def dilate(a, r=1, diag=True):
        out = a.copy()
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if not diag and abs(dx) + abs(dy) > r:
                    continue
                out |= shifted(a, dx, dy)
        return out

    # extrusion (3D depth, straight down)
    extr = np.zeros_like(solid)
    for d in range(1, ext + 1):
        extr |= shifted(solid, 0, d)
    extr &= ~solid
    body = solid | extr
    if skin == "trail":
        rim = dilate(body, 2, diag=False) & ~body        # thick cream rim
        outer = dilate(body | rim, 1) & ~(body | rim)
    else:
        rim = dilate(body, 1, diag=False) & ~body
        outer = dilate(body | rim, 1, diag=False) & ~(body | rim)

    P = SKINS[skin]
    if skin == "gilded":
        face = [hx("fff3c8"), hx("ffe39a"), hx("f2c766"), hx("e0a040"), hx("c07e2c")]
        ext_c = [hx("8a5420"), hx("6b4418"), hx("4e300e")]
        rim_c, out_c = hx("2a1408"), hx("120c10", 0)
        hi_c = hx("ffffff")
    elif skin == "trail":
        face = [hx("ffd08a"), hx("ffa85a"), hx("ff7a3c"), hx("ef5a30"), hx("d0402a")]
        ext_c = [hx("9a2a20"), hx("7a2018"), hx("5a1610")]
        rim_c, out_c = hx("f8ead0"), hx("1c120c")
        hi_c = hx("fff4e0")
    else:
        face = [hx("eef4ff"), hx("c8d4ee"), hx("a4b2d4"), hx("8090b8"), hx("66729a")]
        ext_c = [hx("3a4260"), hx("2c3250"), hx("1e2238")]
        rim_c, out_c = hx("0c0d16"), hx("6fe3ff", 0)
        hi_c = hx("ffffff")

    yy, xx = np.mgrid[0:H, 0:W]
    # face: banded vertical gradient inside each glyph row, dithered between bands
    fy = (yy - pad_t) / float(gh)
    for y in range(H):
        for x in range(W):
            if solid[y, x]:
                t = np.clip(fy[y, x], 0, 0.999) * (len(face) - 1)
                i = int(t)
                f = t - i
                # clean bands; only a one-row checker where two bands meet
                if 0.42 < f < 0.58:
                    img[y, x] = face[i + 1] if (x + y) % 2 else face[i]
                else:
                    img[y, x] = face[i + 1] if f >= 0.58 else face[i]
            elif extr[y, x]:
                # depth gets darker downwards, lighter on the first row
                d = 0
                while d < ext and solid[y - d - 1, x] == False:
                    d += 1
                img[y, x] = ext_c[min(2, d * 3 // ext)]
            elif rim[y, x]:
                img[y, x] = rim_c
            elif outer[y, x]:
                img[y, x] = out_c
    # bevel: top edge highlight, left edge light, right/bottom edge darker
    top_edge = solid & ~shifted(solid, 0, 1)
    left_edge = solid & ~shifted(solid, 1, 0)
    right_edge = solid & ~shifted(solid, -1, 0)
    for y, x in zip(*np.nonzero(top_edge)):
        img[y, x] = hi_c
    for y, x in zip(*np.nonzero(left_edge & ~top_edge)):
        img[y, x] = face[0]
    for y, x in zip(*np.nonzero(right_edge & ~top_edge)):
        img[y, x] = face[-1]
    # specular glints: a 2-px diagonal on the top-left of each glyph
    for gi in range(1, 9):
        ys, xs = np.nonzero(M == gi)
        if len(ys) == 0:
            continue
        y0 = ys.min()
        xs_top = xs[ys == y0]
        x0 = xs_top.min()
        for k in range(3):
            if solid[y0 + 1 + k, x0 + 1 + k] if y0 + 1 + k < H and x0 + 1 + k < W else False:
                img[y0 + 1 + k, x0 + 1 + k] = hi_c if k < 2 else face[0]

    # ---- per-skin decoration
    if skin == "gilded":
        # a gold rule with gems under the word + two crossed bolts on each side
        cy = pad_t + gh + ext + 6
        x0, x1 = pad_l - 4, W - pad_l + 4
        for x in range(x0, x1):
            img[cy - 1, x] = hx("120c10"); img[cy, x] = hx("ffe39a") if x % 2 == 0 else hx("d69a48"); img[cy + 1, x] = hx("6b4418"); img[cy + 2, x] = hx("120c10")
        SKINS["gilded"]["_g"] = "3ec1d3"
        gem(img, "gilded", W // 2, cy + 0, "_g", 3)
        gem(img, "gilded", x0 - 3, cy, "gem", 2)
        gem(img, "gilded", x1 + 2, cy, "gem", 2)
        for side in (-1, 1):
            cx = W // 2 + side * (gw // 2 + 18)
            cyb = pad_t + gh // 2 + 2
            draw_bolt(img, cx, cyb, side)
    elif skin == "trail":
        # speed lines on the left, a dashed chalk trail underneath, dust puffs at the end
        base_y = pad_t + gh + ext + 5
        for i, (ly, ln) in enumerate([(pad_t + gh * 1 // 8, 24), (pad_t + gh * 3 // 8, 34), (pad_t + gh * 5 // 8, 20), (pad_t + gh * 7 // 8, 30)]):
            x_end = pad_l - 4 + int((gh - (ly - pad_t)) * slant) - 2
            for x in range(x_end - ln, x_end):
                img[ly, x] = hx("f8ead0") if x > x_end - ln * 0.4 else hx("ff8a3c")
                img[ly + 1, x] = hx("1c120c")
        for x in range(pad_l - 6, W - pad_l + 2):
            seg = (x - pad_l) % 9
            if seg < 6:
                img[base_y, x] = hx("f4efe4")
                img[base_y + 1, x] = hx("b8ab98")
        for (px, py, r) in [(W - pad_l + 8, base_y - 2, 3), (W - pad_l + 15, base_y - 5, 2), (W - pad_l + 20, base_y - 1, 2)]:
            for dy in range(-r, r + 1):
                for dx in range(-r, r + 1):
                    if dx * dx + dy * dy <= r * r:
                        img[py + dy, px + dx] = hx("d8c8ac") if dy < 0 else hx("a89880")
    else:
        # replace the hyphen with the glowing core crystal; dithered cyan glow round the word; rune sparks
        hy = np.nonzero(M == 5)
        cx = int(hy[1].mean()); cy = int(hy[0].mean())
        for y, x in zip(*np.nonzero(dilate(M == 5, 2) | extr & dilate(M == 5, 3))):
            img[y, x] = 0
        glow = dilate(body | rim, 3) & ~dilate(body | rim, 0) & ~(body | rim | outer)
        for y, x in zip(*np.nonzero(glow)):
            if (x + y) % 2 == 0:
                img[y, x] = hx("6fe3ff", 90)
        for y, x in zip(*np.nonzero(outer)):
            img[y, x] = hx("2a8aa8")
        draw_crystal(img, cx, cy + 1)
        # cracks glowing cyan on the stone face
        rng = np.random.default_rng(11)
        for gi in [1, 2, 3, 4, 6, 7, 8]:
            ys, xs = np.nonzero(M == gi)
            i = int(rng.integers(0, len(ys)))
            y, x = ys[i], xs[i]
            for step in range(6):
                if 0 <= y < H and 0 <= x < W and solid[y, x]:
                    img[y, x] = hx("6fe3ff") if step < 5 else hx("e0fbff")
                y += 1
                x += int(rng.integers(-1, 2))
        for (sx, sy) in [(10, 14), (W - 12, 10), (18, H - 10), (W - 20, H - 14), (W // 2 - 60, 6), (W // 2 + 70, 4)]:
            spark(img, sx, sy)
    return img


def draw_bolt(img, cx, cy, side):
    """Small ballista bolt pointing outwards, for the gilded logo."""
    shaft, hi, dark, tip, fl = hx("a8702c"), hx("ffe39a"), hx("120c10"), hx("e4ecff"), hx("e0503a")
    L = 18
    for i in range(L):
        x = cx + side * (i - L // 2)
        y = cy
        img[y - 1, x] = dark; img[y + 1, x] = dark
        img[y, x] = hi if i % 3 == 0 else shaft
    # head
    hx0 = cx + side * (L // 2)
    for k in range(4):
        for dy in range(-3 + k, 4 - k):
            img[cy + dy, hx0 + side * k] = tip if dy <= 0 else hx("9aa6c8")
        img[cy - 4 + k, hx0 + side * k] = dark; img[cy + 4 - k, hx0 + side * k] = dark
    # fletching
    tx = cx - side * (L // 2)
    for k in range(4):
        img[cy - 1 - k, tx - side * k] = fl; img[cy + 1 + k, tx - side * k] = fl
        img[cy - 2 - k, tx - side * k] = dark; img[cy + 2 + k, tx - side * k] = dark


def draw_crystal(img, cx, cy):
    rows = [(0, 1), (1, 2), (2, 3), (3, 4), (4, 4), (5, 4), (6, 3), (7, 3), (8, 2), (9, 1)]
    top = cy - 6
    for r, half in rows:
        y = top + r
        for dx in range(-half - 1, half + 2):
            x = cx + dx
            if abs(dx) == half + 1:
                img[y, x] = hx("0c0d16")
            elif dx < 0:
                img[y, x] = hx("e0fbff") if dx == -half or r < 3 else hx("6fe3ff")
            else:
                img[y, x] = hx("3ab8d8") if dx < half else hx("1f7894")
    img[top - 1, cx] = hx("0c0d16"); img[top + 10, cx] = hx("0c0d16")
    img[top + 2, cx - 1] = hx("ffffff")
    for d in range(1, 4):
        for (x, y) in [(cx - 7 - d, cy - 1), (cx + 7 + d, cy - 1), (cx, top - 2 - d)]:
            if (d % 2) == 1:
                img[y, x] = hx("6fe3ff", 200)


def spark(img, x, y):
    for (dx, dy, c) in [(0, 0, "e0fbff"), (1, 0, "6fe3ff"), (-1, 0, "6fe3ff"), (0, 1, "6fe3ff"), (0, -1, "6fe3ff")]:
        img[y + dy, x + dx] = hx(c)


# ------------------------------------------------------------------ main
def main():
    tiers = {"Beginner": "8cf06b", "Intermediate": "ffd24a", "Advanced": "ff9a3c", "Expert": "ff5a5a"}
    for skin in (SKINS if ALL else ["trail"]):   # jan picked B Trail sign (2026-12-06)
        save(logo(skin), skin, "logo")
        if skin == "trail":
            # 0.35b (jan: "too bright, not detailed enough"): darker, richer pieces from trail2.py
            save(trail2.panel(), skin, "panel")
            save(trail2.card(), skin, "card")
            save(trail2.card(sel=True), skin, "card_sel")
            save(trail2.button(False), skin, "button")
            save(trail2.button(True), skin, "button_sel")
            save(trail2.banner(), skin, "banner")
            save(trail2.inset(), skin, "inset")
            save(trail2.plate(), skin, "plate")
            save(trail2.keycap(), skin, "keycap")
        else:
            save(frame_piece(skin, 48, 12, 3, True), skin, "panel")
            save(frame_piece(skin, 32, 8, 2, False), skin, "card")
            save(frame_piece(skin, 32, 8, 2, False, sel=True), skin, "card_sel")
            save(button_piece(skin, False), skin, "button")
            save(button_piece(skin, True), skin, "button_sel")
            save(banner_piece(skin), skin, "banner")
            save(inset_piece(skin), skin, "inset")
            save(plate_piece(skin), skin, "plate")
            save(keycap_piece(skin), skin, "keycap")
        save(gem_icon(skin, False, "000000"), skin, "pip_off")
        for t, c in tiers.items():
            save(gem_icon(skin, True, c), skin, "pip_" + t.lower())
        save(backdrop(skin), skin, "backdrop")
        save(vignette(skin), skin, "vignette")
        save(portrait_bg(skin), skin, "portrait")
    print("wrote", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
