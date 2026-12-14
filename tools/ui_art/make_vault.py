"""Last Stand 0.40 (jan 2026-12-13): pixel-art kit for the "Iron Vault" shop (look C, jan's pick).

Black riveted iron, chains, dried-blood red and faint red runes, to match the 0.39 iron HUD. Every piece is drawn
pixel by pixel here (1 art px = 1 base px of the 640x360 screen) into art/ui/vault/:
  bg_plate        wall tile (riveted iron plate) the shop tiles over the whole screen
  panel / card / card_hot / slot / button / button_red / button_hot   9-slices (margins in StandShop.VAULT_MARGINS)
  plaque          the header plaque (stretches sideways, 18 px end caps)
  chain_v         vertical chain tile;  brazier_0..3  a burning brazier (4 frames);  rune_0..5  red runes
  dice, lock, lock_open, sword, ring, hourglass, crit, hammer, fight, coin, xp, skull      16 px icons (coin / xp smaller)
  set_lens, set_wake, set_rampart, set_hoard, set_greentext                             augment set icons
  gem_standard, gem_rare, gem_mythic                                                    rarity gems
Run:  python3 tools/ui_art/make_vault.py [OUT_DIR]   (default art/ui).  Never hand-edit the PNGs.
"""
import os
import sys
import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "ui")


def hx(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


PAL = {
    ".": (0, 0, 0, 0),
    "k": hx("0c080a"), "1": hx("221d21"), "2": hx("3a3439"), "3": hx("5e565c"), "4": hx("8e868c"), "5": hx("c4bcc0"),
    "d": hx("3a0c0a"), "r": hx("8a1c14"), "R": hx("c8301f"), "o": hx("ff7a3a"), "O": hx("ffc060"),
    "G": hx("6a4208"), "g": hx("c88a1e"), "y": hx("ffd66a"), "Y": hx("fff2b8"),
    "b": hx("d8cdb8"), "B": hx("8e826e"), "w": hx("f4ece4"),
    "c": hx("8fe4ff"), "C": hx("2e7ea8"), "p": hx("b49aff"), "P": hx("5a3aa8"), "e": hx("8cf06b"), "E": hx("2e7a22"),
    "m": hx("5a3a24"), "n": hx("2e1c12"),
}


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


def grid(rows):
    h = len(rows)
    w = max(len(r) for r in rows)
    img = canvas(w, h)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                img[y, x] = PAL[ch]
    return img


def save(img, name):
    d = os.path.join(OUT, "vault")
    os.makedirs(d, exist_ok=True)
    Image.fromarray(img, "RGBA").save(os.path.join(d, name + ".png"))


def rivet(img, x, y):
    # 3x3 domed rivet: dark rim, lit top-left
    for dx, dy, c in [(0, 0, "4"), (1, 0, "3"), (2, 0, "2"), (0, 1, "3"), (1, 1, "5"), (2, 1, "2"), (0, 2, "2"), (1, 2, "2"), (2, 2, "k")]:
        put(img, x + dx, y + dy, PAL[c])


rng = np.random.default_rng(7)


# ------------------------------------------------------------------ the wall tile
def bg_plate():
    w, h = 48, 40
    img = canvas(w, h)
    base = np.array(hx("19151a"))
    for y in range(h):
        for x in range(w):
            n = rng.integers(-3, 4)
            img[y, x] = np.clip(base + np.array([n, n, n, 0]), 0, 255)
    rect(img, 0, 0, w, 1, PAL["k"])
    rect(img, 0, 0, 1, h, PAL["k"])
    rect(img, 1, 1, w - 1, 1, hx("2c262b"))
    rect(img, 1, 1, 1, h - 1, hx("26212a"))
    rect(img, 1, h - 1, w - 1, 1, hx("100c0f"))
    rect(img, w - 1, 1, 1, h - 1, hx("110d10"))
    for (x, y) in [(3, 3), (w - 6, 3), (3, h - 6), (w - 6, h - 6)]:
        rivet(img, x, y)
    # scratches and a rust bloom
    for _ in range(5):
        x, y = rng.integers(6, w - 10), rng.integers(6, h - 6)
        for i in range(rng.integers(3, 7)):
            put(img, x + i, y + (i // 3), hx("2a2428"))
    for _ in range(14):
        x, y = rng.integers(8, 20), rng.integers(22, 34)
        put(img, x, y, hx("2a1512"))
    save(img, "bg_plate")


# ------------------------------------------------------------------ 9-slices
def frame(size, fill, edge_hi, edge, edge_lo, inner, corner_rivets=True, red_line=None):
    img = canvas(size, size)
    rect(img, 0, 0, size, size, PAL["k"])
    rect(img, 1, 1, size - 2, size - 2, edge)
    rect(img, 1, 1, size - 2, 1, edge_hi)
    rect(img, 1, 1, 1, size - 2, edge_hi)
    rect(img, 1, size - 2, size - 2, 1, edge_lo)
    rect(img, size - 2, 1, 1, size - 2, edge_lo)
    rect(img, 3, 3, size - 6, size - 6, PAL["k"])
    rect(img, 4, 4, size - 8, size - 8, fill)
    if red_line:
        rect(img, 4, 4, size - 8, 1, red_line)
        rect(img, 4, size - 5, size - 8, 1, red_line)
        rect(img, 4, 4, 1, size - 8, red_line)
        rect(img, size - 5, 4, 1, size - 8, red_line)
        rect(img, 5, 5, size - 10, size - 10, fill)
    if inner:
        rect(img, 5, 5, size - 10, 1, inner)
    if corner_rivets:
        # corner brackets: L plates with a rivet
        for cx, cy, sx, sy in [(0, 0, 1, 1), (size - 1, 0, -1, 1), (0, size - 1, 1, -1), (size - 1, size - 1, -1, -1)]:
            for i in range(7):
                put(img, cx + sx * i, cy, PAL["k"])
                put(img, cx, cy + sy * i, PAL["k"])
            for i in range(1, 6):
                for j in range(1, 3):
                    put(img, cx + sx * i, cy + sy * j, edge_hi if j == 1 else edge)
                    put(img, cx + sx * j, cy + sy * i, edge_hi if j == 1 else edge)
            rx = cx + sx * 2 - (2 if sx < 0 else 0)
            ry = cy + sy * 2 - (2 if sy < 0 else 0)
            rivet(img, rx, ry)
    return img


def slices():
    save(frame(24, hx("161215"), PAL["4"], PAL["3"], PAL["2"], hx("221c20"), True, PAL["d"]), "panel")
    save(frame(24, hx("1e191c"), PAL["4"], PAL["3"], PAL["2"], hx("2a2327"), True, None), "card")
    save(frame(24, hx("2a1c1a"), PAL["O"], PAL["g"], PAL["G"], hx("3a2622"), True, PAL["r"]), "card_hot")
    # recessed bench slot
    s = canvas(12, 12)
    rect(s, 0, 0, 12, 12, PAL["2"])
    rect(s, 0, 0, 12, 1, PAL["k"])
    rect(s, 0, 0, 1, 12, PAL["k"])
    rect(s, 1, 1, 10, 10, hx("0e0b0d"))
    rect(s, 1, 1, 10, 2, hx("080608"))
    rect(s, 0, 11, 12, 1, PAL["3"])
    rect(s, 11, 0, 1, 12, PAL["3"])
    save(s, "slot")
    # buttons: raised iron, red, hot
    for name, top, mid, low in [("button", "4", "2", "1"), ("button_red", "R", "r", "d"), ("button_hot", "5", "3", "2")]:
        b = canvas(12, 12)
        rect(b, 0, 0, 12, 12, PAL["k"])
        rect(b, 1, 1, 10, 10, PAL[mid])
        rect(b, 1, 1, 10, 1, PAL[top])
        rect(b, 1, 1, 1, 9, PAL[top])
        rect(b, 1, 10, 10, 1, PAL[low])
        rect(b, 10, 2, 1, 9, PAL[low])
        put(b, 2, 2, PAL["5"] if name != "button_red" else PAL["o"])
        save(b, name)


def plaque():
    w, h = 64, 24
    img = canvas(w, h)
    # cloth body: dark red with vertical folds
    rect(img, 10, 3, w - 20, h - 6, PAL["k"])
    for x in range(11, w - 11):
        c = "r" if (x // 4) % 2 == 0 else "d"
        rect(img, x, 4, 1, h - 8, PAL[c])
    rect(img, 11, 4, w - 22, 1, PAL["R"])
    rect(img, 11, h - 5, w - 22, 1, PAL["d"])
    # iron end caps with rivets + chain hooks
    for x0 in (0, w - 14):
        rect(img, x0, 1, 14, h - 2, PAL["k"])
        rect(img, x0 + 1, 2, 12, h - 4, PAL["2"])
        rect(img, x0 + 1, 2, 12, 1, PAL["4"])
        rect(img, x0 + 1, 2, 1, h - 4, PAL["3"])
        rect(img, x0 + 1, h - 3, 12, 1, PAL["1"])
        rivet(img, x0 + 3, 5)
        rivet(img, x0 + 3, h - 9)
        rivet(img, x0 + 8, 5)
        rivet(img, x0 + 8, h - 9)
        put(img, x0 + 6, 0, PAL["3"])
        put(img, x0 + 7, 0, PAL["3"])
    save(img, "plaque")


def chain():
    img = grid([
        ".kkk.",
        "k343k",
        "k3.3k",
        "k3.3k",
        "k232k",
        ".k2k.",
        "..4..",
        "..3..",
    ])
    save(img, "chain_v")


def braziers():
    bowl = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "kkkkkkkkkkkkkkkk",
        "k45444444444432k",
        ".k3333333333332k",
        "..k22222222222k.",
        "...kk2222222kk..",
        ".....k2kk2k.....",
        "......k22k......",
        "......k32k......",
        "......k32k......",
        "......k32k......",
        ".....k3332k.....",
        "....k433322k....",
        "...kkkkkkkkkk...",
        "................",
    ]
    flames = [
        ["......o.........", ".....oO...o.....", "....oOOo.oO.....", "...oOYOOoOOo....", "..oOOYYOOYOOo...", "..oRoOYYOOOoR...", ".dRRoOOOOOoRRd..", ".dRRRooooooRRRd."],
        [".........o......", "....o...oO......", "....Oo.oOOo.....", "...oOOoOYOOo....", "..oOOYOOYYOOo...", "..RoOOYYOOoRo...", ".dRRoOOOOOoRRd..", ".dRRRooooooRRRd."],
        [".......o........", "......oOo..o....", ".....oOOo.oO....", "...ooOYOOoOOo...", "..oOOYYOOOYOo...", "..RoOOYYYOOoR...", ".dRRoOOOOOoRRd..", ".dRRRooooooRRRd."],
        ["....o...........", "....Oo....o.....", "...oOOo..oOo....", "...oOYOOoOOo....", "..oOOYOOYYOOo...", "..oRoOYYOOOoR...", ".dRRoOOOOOoRRd..", ".dRRRooooooRRRd."],
    ]
    for i, fl in enumerate(flames):
        rows = list(bowl)
        for j, r in enumerate(fl):
            rows[2 + j] = r
        save(grid(rows), "brazier_%d" % i)


def runes():
    shapes = [
        ["R...R", ".R.R.", "..R..", "..R..", "..R..", "..R..", "..R.."],
        ["RRRR.", "R..R.", "RRRR.", "R.R..", "R..R.", "R...R", "R...R"],
        ["..R..", ".RRR.", "R.R.R", "..R..", "..R..", ".R.R.", "R...R"],
        ["R....", "RR...", "R.R..", "R..R.", "R.R..", "RR...", "R...."],
        ["RRRRR", "..R..", ".R.R.", "R...R", ".R.R.", "..R..", "RRRRR"],
        ["R.R.R", "R.R.R", ".RRR.", "..R..", ".RRR.", "R.R.R", "R.R.R"],
    ]
    for i, s in enumerate(shapes):
        save(grid(s), "rune_%d" % i)


# ------------------------------------------------------------------ icons (16 px)
ICONS = {
    "lock": [
        "................",
        "......kkkk......",
        ".....k4444k.....",
        "....k4kkkk3k....",
        "....k3k..k2k....",
        "....k3k..k2k....",
        "....k3k..k2k....",
        "...kkkkkkkkkk...",
        "...k55444443k...",
        "...k43333332k...",
        "...k433kk332k...",
        "...k433kk332k...",
        "...k4333k332k...",
        "...k32222221k...",
        "...kkkkkkkkkk...",
        "................",
    ],
    "lock_open": [
        "......kkkk......",
        ".....k4444k.....",
        "....k4kkkk3k....",
        "....k3k..k2k....",
        "....k3k..kk.....",
        "....k3k.........",
        "....k3k.........",
        "...kkkkkkkkkk...",
        "...k55444443k...",
        "...k43333332k...",
        "...k433kk332k...",
        "...k433kk332k...",
        "...k4333k332k...",
        "...k32222221k...",
        "...kkkkkkkkkk...",
        "................",
    ],
    "sword": [
        "............kkk.",
        "...........k55k.",
        "..........k54k..",
        ".........k54k...",
        "........k54k....",
        ".......k54k.....",
        "..kk..k54k......",
        "..kgkk54k.......",
        "...kgk4k........",
        "....kgk.........",
        "...kGkgk........",
        "..kmk.kgk.......",
        ".kmk...kk.......",
        "kmk.............",
        "kk..............",
        "................",
    ],
    "hourglass": [
        "................",
        "...kkkkkkkkkk...",
        "...kmmmmmmmmk...",
        "....k4yyyy4k....",
        "....k4yyyy4k....",
        ".....k4yy4k.....",
        "......k4yk......",
        "......k4yk......",
        ".....k4.y.k.....",
        "....k4...y4k....",
        "....k4.yyy4k....",
        "....k4yyyy4k....",
        "...kmmmmmmmmk...",
        "...kkkkkkkkkk...",
        "................",
        "................",
    ],
    "hammer": [
        "................",
        "..kkkkkkk.......",
        ".k5444443k......",
        ".k4333332k......",
        ".k3222221kk.....",
        "..kkkkkkk.k.....",
        ".....kmk........",
        ".....kmk........",
        ".....kmk...k....",
        ".....kmk..kek...",
        ".....kmk.keeek..",
        ".....kmk..kek...",
        ".....kmk...k....",
        ".....knk........",
        ".....kkk........",
        "................",
    ],
    "skull": [
        "................",
        ".....kkkkkk.....",
        "....kbwwwwbk....",
        "...kbwwwwwwbk...",
        "...kwwwwwwwBk...",
        "...kwkkwwkkBk...",
        "...kwkkwwkkBk...",
        "...kbwwkkwwBk...",
        "....kBbwwbBk....",
        ".....kbkbkk.....",
        ".....kBkBk......",
        "......kkkk......",
        "................",
        "................",
        "................",
        "................",
    ],
    "set_lens": [
        "................",
        ".....kkkkkk.....",
        "...kkRRRRRRkk...",
        "..kRRkkkkkkRRk..",
        ".kRkk.oooo.kkRk.",
        ".kRk.oOYYOo.kRk.",
        "kRk.oOYkkYOo.kRk",
        "kRk.oYkkkkYo.kRk",
        "kRk.oYkkkkYo.kRk",
        "kRk.oOYkkYOo.kRk",
        ".kRk.oOYYOo.kRk.",
        ".kRkk.oooo.kkRk.",
        "..kRRkkkkkkRRk..",
        "...kkRRRRRRkk...",
        ".....kkkkkk.....",
        "................",
    ],
    "set_wake": [
        "................",
        "................",
        "....kkkkk.......",
        "...kccccck......",
        "..kckkkkkck.....",
        ".kck.....kck....",
        ".kck..kk..kck...",
        ".kck.kcck..kck..",
        "..kckkcCck..kck.",
        "...kcccCck..kck.",
        "....kkkkk..kck..",
        "..........kck...",
        ".kkkkkkkkkck....",
        ".kccccccccck....",
        ".kkkkkkkkkk.....",
        "................",
    ],
    "set_rampart": [
        "................",
        "..kkk.kkkk.kkk..",
        "..k5k.k54k.k4k..",
        "..k4kkk43kkk3k..",
        "..k4444433333k..",
        "..k4kkkkkkkk3k..",
        "..k4kRRRRRRk3k..",
        "..k4kRrrrrRk2k..",
        "..k3kRrrrrRk2k..",
        "..k3kRrrrrRk2k..",
        "...k3kRrrRk2k...",
        "....k3kRRk2k....",
        ".....k3kk2k.....",
        "......k22k......",
        ".......kk.......",
        "................",
    ],
    "set_hoard": [
        "................",
        "................",
        "......kkkk......",
        ".....kyyyyk.....",
        "....kyYyyyGk....",
        "....kgggggGk....",
        "..kkkkkkkkGkk...",
        ".kyyyyk.kyyyyk..",
        "kyYyyyGkyYyyyGk.",
        "kgggggGkgggggGk.",
        "kkkkkkkkkkkkkkk.",
        "kyyyyyykyyyyyyk.",
        "kyYyyyGkyYyyyGk.",
        "kgggggGkgggggGk.",
        ".kkkkkk.kkkkkk..",
        "................",
    ],
    "set_greentext": [
        "................",
        "................",
        "...kk...........",
        "...kekk.........",
        "....keekk.......",
        ".....keeekk.....",
        "......keeeekk...",
        ".......keeeeek..",
        "......keeeekk...",
        ".....keeekk.....",
        "....keekk.......",
        "...kekk.........",
        "...kk...........",
        "................",
        "................",
        "................",
    ],
}

SMALL = {
    "coin": [
        "..kkk..",
        ".kyYyk.",
        "kyYyygk",
        "kyyyygk",
        "kgyyggk",
        ".kgGGk.",
        "..kkk..",
    ],
    "xp": [
        "...k...",
        "..kpk..",
        ".kpwpk.",
        "kpppPPk",
        ".kpPPk.",
        "..kPk..",
        "...k...",
    ],
    "pip_on": [
        "..k..",
        ".kyk.",
        "kyYyk",
        ".kgk.",
        "..k..",
    ],
    "pip_off": [
        "..k..",
        ".k2k.",
        "k2.2k",
        ".k2k.",
        "..k..",
    ],
}


def die():
    img = canvas(16, 16)
    rect(img, 2, 2, 12, 12, PAL["k"])
    rect(img, 3, 1, 10, 14, PAL["k"])
    rect(img, 1, 3, 14, 10, PAL["k"])
    rect(img, 3, 2, 10, 12, PAL["b"])
    rect(img, 2, 3, 12, 10, PAL["b"])
    rect(img, 3, 12, 10, 1, PAL["B"])
    rect(img, 12, 3, 1, 10, PAL["B"])
    rect(img, 3, 2, 9, 1, PAL["w"])
    rect(img, 2, 3, 1, 9, PAL["w"])
    for (x, y) in [(4, 4), (10, 4), (7, 7), (4, 10), (10, 10)]:
        rect(img, x, y, 2, 2, PAL["r"])
        put(img, x, y, PAL["R"])
    save(img, "dice")


def ring():
    img = canvas(16, 16)
    for y in range(16):
        for x in range(16):
            d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
            if 5.6 <= d < 7.4:
                img[y, x] = PAL["k"] if (d >= 6.8 or d < 6.0) else PAL["o"]
    for i in range(16):
        if i in (7, 8):
            continue
        if 3 <= i <= 12:
            put(img, i, 7, PAL["R"] if i in (3, 12) else PAL["k"] if i in (5, 10) else (0, 0, 0, 0))
    rect(img, 7, 7, 2, 2, PAL["Y"])
    for (x, y) in [(7, 1), (8, 1), (7, 14), (8, 14), (1, 7), (1, 8), (14, 7), (14, 8)]:
        put(img, x, y, PAL["Y"])
    save(img, "ring")


def crit():
    img = canvas(16, 16)
    pts = [(7, 0), (8, 0), (7, 15), (8, 15), (0, 7), (0, 8), (15, 7), (15, 8)]
    for y in range(16):
        for x in range(16):
            dx, dy = abs(x - 7.5), abs(y - 7.5)
            v = min(dx, dy) * 2.4 + max(dx, dy) * 0.35
            d2 = abs(dx - dy) * 1.6 + (dx + dy) * 0.45
            if v < 3.2 or d2 < 2.4 and dx + dy < 9:
                img[y, x] = PAL["O"] if (v < 1.6 or d2 < 1.0) else PAL["o"]
    # outline
    a = img[:, :, 3] > 0
    out = canvas(16, 16)
    for y in range(16):
        for x in range(16):
            if not a[y, x] and any(0 <= y + j < 16 and 0 <= x + i < 16 and a[y + j, x + i] for i, j in [(1, 0), (-1, 0), (0, 1), (0, -1)]):
                out[y, x] = PAL["k"]
    img = np.where(a[:, :, None], img, out)
    rect(img, 7, 7, 2, 2, PAL["Y"])
    del pts
    save(img, "crit")


def fight():
    s = grid(ICONS["sword"])
    f = s[:, ::-1]
    img = canvas(16, 16)
    a = s[:, :, 3] > 0
    b = f[:, :, 3] > 0
    img[b] = f[b]
    img[a] = s[a]
    save(img, "fight")


def gems():
    for name, hi, mid, lo in [("standard", "c8f6ff", "8fe4ff", "2e7ea8"), ("rare", "e6dcff", "b49aff", "5a3aa8"), ("mythic", "fff2b8", "ffb050", "a8501a")]:
        img = canvas(9, 9)
        for y in range(9):
            for x in range(9):
                d = abs(x - 4) + abs(y - 4)
                if d == 4:
                    img[y, x] = PAL["k"]
                elif d < 4:
                    img[y, x] = hx(hi) if (x < 4 and y < 4) else hx(lo) if (x > 4 and y > 4) else hx(mid)
        put(img, 3, 3, PAL["w"])
        save(img, "gem_" + name)


def main():
    bg_plate()
    slices()
    plaque()
    chain()
    braziers()
    runes()
    for k, rows in ICONS.items():
        save(grid(rows), k)
    for k, rows in SMALL.items():
        save(grid(rows), k)
    die()
    ring()
    crit()
    fight()
    gems()
    print("vault kit ->", os.path.join(OUT, "vault"))


if __name__ == "__main__":
    main()
