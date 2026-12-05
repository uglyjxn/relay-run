"""Tower upgrade-stage looks (alpha 0.5).
Each tower gets 5 looks: base, and per upgrade path a stage I look (tiers 1-2)
and a stage II look (tier 3). Looks are drawn as Warm & Soft parts layered over the
flat 0.3 base sprite on a 28x28 canvas (base bottom-aligned at offset 2,4), so later
stages can grow taller and wider. The result is then relit by shade.py (raised base).
Usage: python3 tools/tower_stages.py <flat_out_dir>
Writes <tower>_<path>_<stage>.png, e.g. ballista_0_1.png, ballista_1_2.png."""
import sys, os
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
HERE = os.path.dirname(os.path.abspath(__file__))
W = H = 28
OX, OY = 2, 4
OUT = "1f1820"


def hexc(h): return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (255,)


RAMPS = {
    "steel": ["f0ecf2", "d4cad6", "ada2b0", "857a88", "5c5060"],
    "dark": ["857a88", "5c5060", "4a3e52", "3a3040", "281f2c"],
    "wood": ["ffe2b0", "d8a05a", "b8783c", "94582c", "6e4020"],
    "gold": ["fff0a0", "f4c840", "c8962a", "9a6a1a", "543508"],
    "copper": ["ffd8a0", "f2b862", "d68a3a", "a05a28", "5a2c10"],
    "orange": ["ffe0b8", "ffb060", "f08a3c", "b8581e", "6e3010"],
    "blue": ["eef8ff", "a8e0ff", "6ab8f0", "3a78b8", "1e3e70"],
    "pink": ["ffe4f6", "ff9ae0", "e060b8", "a03880", "5a1c48"],
    "green": ["e8ffe0", "a8f0a0", "64c86a", "3a8a48", "1e4c2a"],
    "yellow": ["fff8c8", "ffe066", "e0b030", "a07818", "5a400c"],
    "cyan": ["f0ffff", "a8f0f8", "5cc8e0", "2f8fb0", "1e5c7a"],
    "lav": ["f4f4ff", "c8ccff", "9aa0e8", "6a6eb8", "3e3e78"],
    "storm": ["c8ccd8", "9aa0b4", "707890", "4c5068", "2e3046"],
    "cloth": ["fff4e8", "e8d8c8", "c0aa98", "8a7464", "5a4838"],
}


class Layer:
    """Shaded parts with a coloured outline, like sprites.py's Canvas."""
    def __init__(s):
        s.part = [[None]*W for _ in range(H)]
        s.over = {}
        s.noline = set()

    def fill(s, name, test):
        for y in range(H):
            for x in range(W):
                if test(x + 0.5, y + 0.5): s.part[y][x] = name

    def ellipse(s, name, cx, cy, rx, ry):
        s.fill(name, lambda x, y: ((x-cx)/rx)**2 + ((y-cy)/ry)**2 <= 1.0)

    def poly(s, name, pts):
        def inside(x, y):
            c = False; n = len(pts)
            for i in range(n):
                x1, y1 = pts[i]; x2, y2 = pts[(i+1) % n]
                if (y1 > y) != (y2 > y) and x < (x2-x1)*(y-y1)/(y2-y1) + x1: c = not c
            return c
        s.fill(name, inside)

    def rect(s, name, x0, y0, x1, y1):
        s.fill(name, lambda x, y: x0 <= x < x1 and y0 <= y < y1)

    def clear(s, x0, y0, x1, y1):
        s.fill(None, lambda x, y: x0 <= x < x1 and y0 <= y < y1)

    def px(s, x, y, col): s.over[(x, y)] = hexc(col)

    def line(s, pts, col):
        for p in pts: s.px(p[0], p[1], col)

    def get(s, x, y):
        if 0 <= x < W and 0 <= y < H: return s.part[y][x]
        return None

    def render(s):
        img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        oc = hexc(OUT)
        for y in range(H):
            for x in range(W):
                p = s.part[y][x]
                if p is None:
                    if any(s.get(x+dx, y+dy) for dx, dy in ((1,0),(-1,0),(0,1),(0,-1))):
                        img.putpixel((x, y), oc)
                    continue
                r = [hexc(c) for c in RAMPS[p]]
                same = lambda dx, dy: s.get(x+dx, y+dy) == p
                t = 2
                if not same(-1, -1) or not same(0, -1) and not same(-1, 0): t = 0
                elif not same(-2, -2) or not same(0, -2): t = 1
                if not same(1, 1) or not same(0, 1):
                    t = 4 if (not same(0, 1)) else 3
                elif not same(2, 2) and t == 2: t = 3
                img.putpixel((x, y), r[t])
        for (x, y), c in s.over.items():
            if 0 <= x < W and 0 <= y < H: img.putpixel((x, y), c)
        return img


def base(name):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    src = Image.open(os.path.join(HERE, "sprites-0.3-flat", name + ".png")).convert("RGBA")
    img.paste(src, (OX, OY), src)
    return img


def stack(name, *layers, erase=None):
    img = base(name)
    if erase:
        px = img.load()
        for (x0, y0, x1, y1) in erase:
            for y in range(y0, y1):
                for x in range(x0, x1): px[x, y] = (0, 0, 0, 0)
    for l in layers:
        o = l.render() if isinstance(l, Layer) else l
        img.alpha_composite(o)
    return img


# --------------------------------------------------------------- Ballista
# base (28 canvas): bolt column x 12-14 from y 4, bow arms y 10-17 x 2-25,
# pedestal y 17-21, stone base y 22-27.

def ballista_siege_1():
    # Twin Rack: a second bow under the first and two bolts with orange iron heads
    l = Layer()
    l.poly("wood", [(3, 17.6), (12, 15.6), (16, 15.6), (25, 17.6), (25, 19.4), (16, 17.4), (12, 17.4), (3, 19.4)])
    l.rect("wood", 11, 5, 12, 16)
    l.rect("wood", 16, 5, 17, 16)
    l.poly("orange", [(9.5, 5.5), (11.5, 1), (13.5, 5.5)])
    l.poly("orange", [(14.5, 5.5), (16.5, 1), (18.5, 5.5)])
    l.rect("dark", 10, 14, 18, 16)
    l.line([(3, 19), (25, 19)], "e2d4b6")
    l.px(11, 3, "ffe0b8"); l.px(16, 3, "ffe0b8")
    return stack("ballista", l)

def ballista_siege_2():
    # Storm Volley: a three-bow battery, three iron-headed bolts, orange armour plates
    # and a bolt magazine on the pedestal
    l = Layer()
    l.poly("wood", [(1, 10.6), (12, 8.6), (16, 8.6), (27, 10.6), (27, 12.6), (16, 10.6), (12, 10.6), (1, 12.6)])
    l.poly("wood", [(2, 17.6), (12, 15.6), (16, 15.6), (26, 17.6), (26, 19.4), (16, 17.4), (12, 17.4), (2, 19.4)])
    for x0 in (8, 13, 18):
        l.rect("wood", x0 + 1, 4, x0 + 2, 18)
        l.poly("orange", [(x0 - 0.5, 4.5), (x0 + 1.5, 0), (x0 + 3.5, 4.5)])
        l.px(x0 + 1, 2, "ffe0b8")
    l.rect("orange", 0, 10, 3, 14)
    l.rect("orange", 25, 10, 28, 14)
    l.rect("dark", 8, 8, 21, 9)
    l.rect("dark", 8, 15, 21, 16)
    l.rect("orange", 19, 20, 26, 25)
    l.rect("dark", 19, 20, 26, 21)
    for x in (20, 22, 24): l.px(x, 22, "fff4d0")
    l.line([(1, 12), (26, 12)], "e2d4b6")
    return stack("ballista", l)

def ballista_hawk_1():
    # Long Sight: longer slim arms with blue tips, a blue scope on the stock, blue fletching
    l = Layer()
    l.poly("wood", [(0, 13.6), (3, 12.6), (3, 14.6), (0, 15.6)])
    l.poly("wood", [(28, 13.6), (25, 12.6), (25, 14.6), (28, 15.6)])
    l.rect("blue", 0, 13, 2, 16)
    l.rect("blue", 26, 13, 28, 16)
    l.rect("dark", 15, 9, 20, 11)
    l.ellipse("blue", 20.5, 10, 1.8, 1.8)
    l.rect("steel", 16, 11, 17, 13)
    l.poly("blue", [(10, 21), (12, 18), (12, 21)])
    l.poly("blue", [(16, 21), (14, 18), (14, 21)])
    l.px(20, 9, "ffffff")
    return stack("ballista", l)

def ballista_hawk_2():
    # Harpoon: a huge barbed harpoon with a rope drum, big telescope, long blue-tipped arms
    l = Layer()
    l.poly("wood", [(0, 11.5), (12, 9.5), (16, 9.5), (28, 11.5), (28, 14), (16, 12), (12, 12), (0, 14)])
    l.rect("blue", 0, 11, 2, 15)
    l.rect("blue", 26, 11, 28, 15)
    l.rect("wood", 13, 5, 15, 21)
    l.poly("blue", [(8.5, 8), (14, 0), (19.5, 8), (17, 6.5), (16, 8), (12, 8), (11, 6.5)])
    l.rect("dark", 12, 8, 16, 10)
    l.rect("dark", 16, 13, 23, 15)
    l.ellipse("blue", 23.5, 14, 2, 2)
    l.ellipse("cloth", 7.5, 19.5, 3, 2.4)
    l.line([(6, 19), (7, 20), (8, 19), (9, 20)], "8a7464")
    l.line([(10, 19), (11, 18), (12, 17)], "c0aa98")
    l.px(23, 13, "ffffff"); l.px(13, 2, "ffffff"); l.px(12, 3, "ffffff")
    return stack("ballista", l)


# --------------------------------------------------------------- Bell
# base: frame x 2-25 y 5-25, bell inside x 7-20 y 8-21, stone base y 22-27

def bell_toll_1():
    # Echo Peal: pink ribbons on the frame posts and a pink clapper rune on the bell
    l = Layer()
    l.poly("pink", [(3, 8), (6, 8), (6, 14), (4.5, 12.5), (3, 14)])
    l.poly("pink", [(22, 8), (25, 8), (25, 14), (23.5, 12.5), (22, 14)])
    l.ellipse("pink", 14, 2.6, 2, 2)
    l.rect("steel", 13, 4, 15, 6)
    l.px(13, 2, "ffffff")
    for (x, y) in ((13, 13), (14, 12), (15, 13), (14, 14)): l.px(x, y, "e060b8")
    return stack("bell", l)


def bell_toll_2():
    # Grand Toll: a pointed temple roof with a pink gem, a bigger gilded bell with a pink rune
    l = Layer()
    l.poly("pink", [(0, 7.5), (14, -0.5), (28, 7.5), (25, 9), (3, 9)])
    l.rect("dark", 2, 8, 26, 10)
    l.rect("steel", 13, 10, 15, 12)
    l.ellipse("gold", 14, 14, 4.6, 3.4)
    l.poly("gold", [(9.4, 14), (18.6, 14), (21, 20.5), (7, 20.5)])
    l.rect("gold", 5, 20, 23, 22.5)
    l.ellipse("gold", 14, 23, 1.6, 1.4)
    l.line([(10, 15), (10, 16), (9, 17), (9, 18)], "fff0a0")
    l.line([(6, 21), (22, 21)], "fff0a0")
    l.ellipse("pink", 14, 2.5, 1.8, 1.8)
    l.px(13, 2, "ffffff")
    for (x, y) in ((14, 15), (13, 16), (15, 16), (12, 17), (16, 17), (14, 18)): l.px(x, y, "e060b8")
    return stack("bell", l)

def bell_ward_1():
    # Quickening: green ivy on the frame and a leaf crest
    l = Layer()
    l.poly("green", [(11, 4), (14, 0.5), (17, 4), (14, 6)])
    l.ellipse("green", 4, 12, 1.6, 2.4)
    l.ellipse("green", 24, 16, 1.6, 2.4)
    l.ellipse("green", 4.5, 19, 1.5, 2)
    l.px(14, 2, "e8ffe0")
    for (x, y) in ((4, 9), (4, 15), (24, 13), (24, 19), (23, 21)): l.px(x, y, "3a8a48")
    return stack("bell", l)


def bell_ward_2():
    # Sanctuary: a green dome shrine roof, crystal-topped pillars and a halo ring
    l = Layer()
    l.ellipse("green", 14, 7, 11, 6)
    l.clear(0, 7, 28, 28)
    l.rect("dark", 2, 6, 26, 8)
    l.rect("steel", 1, 8, 5, 24)
    l.rect("steel", 23, 8, 27, 24)
    l.poly("green", [(1, 8), (3, 3), (5, 8)])
    l.poly("green", [(23, 8), (25, 3), (27, 8)])
    l.ellipse("gold", 14, 0.9, 1.4, 1.2)
    l.px(2, 5, "e8ffe0"); l.px(24, 5, "e8ffe0"); l.px(9, 3, "e8ffe0"); l.px(10, 2, "e8ffe0")
    for y in (12, 16, 20): l.px(3, y, "64c86a"); l.px(25, y, "64c86a")
    return stack("bell", l)


# --------------------------------------------------------------- Mortar
# base: barrel x 9-20 y 5-21 (orange muzzle y 6-9), wide stone base y 20-27

def mortar_barrage_1():
    # Cluster Shells: a second, smaller mortar tube beside the main one and a shell pile
    l = Layer()
    l.poly("steel", [(19.5, 10), (24.5, 10), (26, 21), (18, 21)])
    l.ellipse("steel", 22, 10, 2.8, 1.5)
    l.ellipse("orange", 22, 10, 1.9, 0.8)
    l.rect("orange", 19, 14, 26, 15)
    for (cx, cy) in ((3.5, 23.5), (6.5, 23.5), (5, 21)):
        l.ellipse("steel", cx, cy, 1.4, 1.4)
        l.px(int(cx), int(cy) - 1, "f08a3c")
    return stack("mortar", l)

def mortar_barrage_2():
    # Carpet Bombing: a three-tube battery with ammo crates and a hazard band
    l = Layer()
    for x0 in (1, 19):
        l.poly("steel", [(x0 + 1.5, 9.5), (x0 + 6.5, 9.5), (x0 + 8, 22), (x0, 22)])
        l.ellipse("steel", x0 + 4, 9.5, 3, 1.6)
        l.ellipse("orange", x0 + 4, 9.5, 2, 0.9)
        l.rect("orange", x0 + 1, 15, x0 + 7, 16)
    l.rect("orange", 9, 16, 19, 18)
    for x in (10, 13, 16): l.px(x, 16, "6e3010"); l.px(x + 1, 17, "6e3010")
    l.rect("wood", 0, 22, 6, 27)
    l.rect("wood", 22, 22, 28, 27)
    l.line([(1, 24), (2, 24), (3, 24), (4, 24)], "6e4020")
    l.line([(23, 24), (24, 24), (25, 24), (26, 24)], "6e4020")
    return stack("mortar", l)

def mortar_flak_1():
    # Airburst: a lavender sight ring and a short aiming antenna on the barrel
    l = Layer()
    l.ellipse("lav", 23, 8, 3, 3)
    l.ellipse(None, 23, 8, 1.6, 1.6)
    l.rect("dark", 19, 10, 22, 12)
    l.rect("lav", 10, 13, 20, 15)
    l.px(23, 8, "ff5a5a")
    return stack("mortar", l)


def mortar_flak_2():
    # Skyfall: a tall long-range tube aimed skyward, lavender bands, fins and a radar dish
    l = Layer()
    l.poly("steel", [(11, 2), (17, 2), (19.5, 18), (8.5, 18)])
    l.ellipse("steel", 14, 2.2, 3.6, 1.6)
    l.ellipse("dark", 14, 2.2, 2.4, 0.8)
    l.rect("lav", 10, 7, 19, 9)
    l.rect("lav", 9, 13, 20, 15)
    l.poly("lav", [(6, 19), (9, 12), (9, 19)])
    l.poly("lav", [(22, 19), (19, 12), (19, 19)])
    l.rect("dark", 22, 6, 24, 13)
    l.poly("lav", [(19.5, 2), (27, 3.5), (25, 7.5)])
    l.px(24, 4, "ff5a5a")
    l.line([(12, 4), (12, 5), (12, 6)], "ffffff")
    return stack("mortar", l)


# --------------------------------------------------------------- Coil
# base: orb x 7-19 y 4-12, pole x 11-16 y 12-21, rings y 15-19, stone base y 21-27

def coil_arc_1():
    # Fork: two side prongs with small orbs that the arc jumps from
    l = Layer()
    for (x, d) in ((4, 1), (22, -1)):
        l.rect("steel", x, 11, x + 2, 21)
        l.ellipse("cyan", x + 1, 10, 1.8, 1.8)
        l.px(x + 1, 9, "f0ffff")
    l.rect("dark", 5, 17, 23, 19)
    for (x, y) in ((7, 7), (8, 8), (20, 8), (21, 7)): l.px(x, y, "e8ffff")
    return stack("coil", l)


def coil_arc_2():
    # Storm Cloak: a dark storm cloud over a bigger orb, two prongs and lightning
    l = Layer()
    l.ellipse("storm", 8.5, 3.2, 4, 2.6)
    l.ellipse("storm", 14.5, 2.6, 5, 2.6)
    l.ellipse("storm", 20, 3.6, 3.8, 2.2)
    l.ellipse("cyan", 14, 10.5, 6.4, 4.8)
    for (x, top) in ((2, 11), (24, 11)):
        l.rect("steel", x, top, x + 2, 22)
        l.ellipse("cyan", x + 1, top - 1, 1.9, 1.9)
    l.rect("dark", 3, 18, 25, 20)
    l.line([(9, 5), (8, 6), (9, 7), (8, 8)], "ffe066")
    l.line([(19, 5), (20, 6), (19, 7)], "ffe066")
    for (x, y) in ((11, 8), (12, 8), (11, 9)): l.px(x, y, "ffffff")
    for (x, y) in ((6, 10), (5, 11), (22, 10), (23, 11)): l.px(x, y, "e8ffff")
    return stack("coil", l)

def coil_cap_1():
    # Conductor: yellow battery cells strapped to the pole and a cable to the base
    l = Layer()
    l.rect("yellow", 5, 15, 10, 22)
    l.rect("dark", 5, 15, 10, 16)
    l.rect("yellow", 18, 15, 23, 22)
    l.rect("dark", 18, 15, 23, 16)
    l.px(7, 14, "857a88"); l.px(20, 14, "857a88")
    l.line([(7, 18), (8, 18)], "5a400c"); l.line([(20, 18), (21, 18)], "5a400c")
    return stack("coil", l)


def coil_cap_2():
    # Relay Coil: a tall copper tesla coil with a yellow ring top and two ground rods
    l = Layer()
    l.rect("copper", 10, 9, 18, 22)
    for y in range(10, 21, 2): l.line([(10 + i, y) for i in range(8)], "a05a28")
    l.ellipse("yellow", 14, 6, 8, 3.2)
    l.ellipse(None, 14, 6, 3.4, 1.2)
    l.ellipse("cyan", 14, 2.6, 2.4, 2.4)
    for x in (2, 24):
        l.rect("steel", x, 13, x + 2, 24)
        l.poly("yellow", [(x - 0.5, 13.5), (x + 1, 10), (x + 2.5, 13.5)])
    l.px(13, 1, "ffffff")
    l.line([(9, 5), (10, 4)], "fff8c8")
    return stack("coil", l)


LOOKS = {
    "ballista": [(ballista_siege_1, ballista_siege_2), (ballista_hawk_1, ballista_hawk_2)],
    "bell": [(bell_toll_1, bell_toll_2), (bell_ward_1, bell_ward_2)],
    "mortar": [(mortar_barrage_1, mortar_barrage_2), (mortar_flak_1, mortar_flak_2)],
    "coil": [(coil_arc_1, coil_arc_2), (coil_cap_1, coil_cap_2)],
}

if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for t, paths in LOOKS.items():
        base(t).save(os.path.join(out, f"{t}_base.png"))
        for p, (s1, s2) in enumerate(paths):
            s1().save(os.path.join(out, f"{t}_{p}_1.png"))
            s2().save(os.path.join(out, f"{t}_{p}_2.png"))
    print("ok")
