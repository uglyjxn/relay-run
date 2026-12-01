"""Scale-aware Warm & Soft sprite canvas for the HD mock-ups.
Shapes are given in the ORIGINAL sprite units (the 24 px art), and rasterised at k pixels per
unit (k = 4/3 -> 32 px tier, k = 2 -> 48 px tier, k = 1 reproduces the current look).
Shading follows the Warm & Soft rules (5-tone ramps, lit top-left, 1 px coloured outline),
but the light/dark bands keep a 1 px crisp edge and grow inward with k, and k > 1 adds
material texture (wood grain, stone pits, metal seams) so the extra pixels carry detail
instead of just being bigger."""
import math, random
from PIL import Image


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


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
    "stone": ["dcc4a0", "ba9670", "9a7654", "7a5a40", "5a4030"],
    "tan": ["fff2c8", "e2d4b6", "c8b89a", "9a8a70", "6a5a48"],
    "crystal": ["f0ffff", "a8f0f8", "5cc8e0", "2f8fb0", "1e5c7a"],
    "pblue": ["c8dcf0", "94acc8", "7088ac", "52648a", "3a4862"],
    "teal": ["c8fff0", "76e4cc", "36bca8", "1e8a7c", "0b4d48"],
    "ember": ["ffd8b0", "f4a070", "de7448", "b84a32", "7a2418"],
    "plum": ["ecc4e0", "c492b8", "a26e9c", "80507e", "5e3860"],
    "olive": ["d8e8a0", "acbc70", "889a52", "66783e", "48582e"],
    "hide": ["5a4a3a", "4a3a2c", "3a2c22", "2a2018", "1c1510"],
}

# material texture used for k > 1 (applied to mid-tone pixels only)
TEXTURE_BUSY = {"wood": "grain", "stone": "pits", "steel": "brushed", "dark": "brushed", "gold": "sheen",
           "copper": "sheen", "plum": "pits", "ember": "pits", "olive": "pits", "cloth": "weave",
           "crystal": "facet", "pblue": "weave", "hide": "pits"}

# readability pass: no material texture, flat calm ramps read better at game size
TEXTURE = {}


class Sprite:
    def __init__(s, wu, hu, k, outline="1f1820", seed=7, ramps=None):
        s.k = k
        s.wu, s.hu = wu, hu
        s.W, s.H = max(1, round(wu * k)), max(1, round(hu * k))
        s.part = [[None] * s.W for _ in range(s.H)]
        s.outline = hexc(outline)
        s.ramps = {n: [hexc(c) for c in r] for n, r in RAMPS.items()}
        if ramps:
            for n, r in ramps.items(): s.ramps[n] = [hexc(c) for c in r]
        s.over = {}
        s.noline = set()
        s.rnd = random.Random(seed)
        s.tex = dict(TEXTURE)

    # ---- shapes, in sprite units
    def ramp(s, name, cols): s.ramps[name] = [hexc(c) for c in cols]

    def fill(s, name, test):
        k = s.k
        for y in range(s.H):
            for x in range(s.W):
                if test((x + 0.5) / k, (y + 0.5) / k): s.part[y][x] = name

    def ellipse(s, name, cx, cy, rx, ry):
        s.fill(name, lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0)

    def poly(s, name, pts):
        def inside(x, y):
            c = False; n = len(pts)
            for i in range(n):
                x1, y1 = pts[i]; x2, y2 = pts[(i + 1) % n]
                if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1: c = not c
            return c
        s.fill(name, inside)

    def rect(s, name, x0, y0, x1, y1):
        s.fill(name, lambda x, y: x0 <= x < x1 and y0 <= y < y1)

    def rrect(s, name, x0, y0, x1, y1, r):
        def t(x, y):
            if not (x0 <= x < x1 and y0 <= y < y1): return False
            cx = min(max(x, x0 + r), x1 - r); cy = min(max(y, y0 + r), y1 - r)
            return (x - cx) ** 2 + (y - cy) ** 2 <= r * r
        s.fill(name, t)

    def clear(s, x0, y0=None, x1=None, y1=None):
        if callable(x0): s.fill(None, x0); return
        s.fill(None, lambda x, y: x0 <= x < x1 and y0 <= y < y1)

    # ---- details, drawn after shading. Coordinates in units, sizes in output pixels.
    def P(s, x, y): return int(math.floor(x * s.k)), int(math.floor(y * s.k))

    def dot(s, x, y, col, size=None):
        """A detail dot. At k=1 it is one pixel; it grows slower than the sprite so details get finer."""
        n = size if size is not None else max(1, round(s.k * 0.75))
        px, py = s.P(x, y)
        for dy in range(n):
            for dx in range(n): s.over[(px + dx, py + dy)] = hexc(col)

    def px(s, x, y, col):
        """Legacy 1-unit pixel (cell) from the 24 px art, filled as a detail dot."""
        s.dot(x, y, col)

    def line(s, a, b, col, width=1):
        (x0, y0), (x1, y1) = s.P(*a), s.P(*b)
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            x = round(x0 + (x1 - x0) * i / n); y = round(y0 + (y1 - y0) * i / n)
            for w in range(width):
                s.over[(x, y + w) if abs(x1 - x0) >= abs(y1 - y0) else (x + w, y)] = hexc(col)

    def hd(s): return s.k > 1.01

    # ---- render
    def get(s, x, y):
        if 0 <= x < s.W and 0 <= y < s.H: return s.part[y][x]
        return None

    def run(s, x, y, dx, dy, cap=8):
        p = s.part[y][x]
        for n in range(1, cap + 1):
            if s.get(x + dx * n, y + dy * n) != p: return n
        return cap + 1

    def render(s, outline=True):
        img = Image.new("RGBA", (s.W, s.H), (0, 0, 0, 0))
        pxs = img.load()
        k = s.k
        b = max(1, round(k))
        tone = [[None] * s.W for _ in range(s.H)]
        for y in range(s.H):
            for x in range(s.W):
                p = s.part[y][x]
                if p is None:
                    if outline and any(s.get(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        pxs[x, y] = s.outline
                    continue
                up, ul, lf = s.run(x, y, 0, -1), s.run(x, y, -1, -1), s.run(x, y, -1, 0)
                dn, dr = s.run(x, y, 0, 1), s.run(x, y, 1, 1)
                t = 2
                if ul <= 1 or (up <= 1 and lf <= 1): t = 0
                elif ul <= 1 + b or up <= 1 + b: t = 1
                if dn <= 1: t = 4
                elif dr <= 1 or dn <= b or (dr <= 2 * b and t == 2): t = 3
                tone[y][x] = t
                pxs[x, y] = s.ramps[p][t]
        if s.hd():
            s._texture(pxs, tone)
        for (x, y), c in s.over.items():
            if 0 <= x < s.W and 0 <= y < s.H: pxs[x, y] = c
        return img

    def _texture(s, pxs, tone):
        rnd = random.Random(11)
        for y in range(s.H):
            for x in range(s.W):
                p = s.part[y][x]
                if p is None or tone[y][x] != 2: continue
                kind = s.tex.get(p)
                r = s.ramps[p]
                if kind == "grain":
                    # long grain streaks broken every few pixels
                    if (y * 7 + (x // 6) * 3) % 5 == 0 and rnd.random() < 0.8: pxs[x, y] = r[3]
                    elif (y * 7 + (x // 6) * 3) % 5 == 2 and rnd.random() < 0.35: pxs[x, y] = r[1]
                elif kind == "pits":
                    v = rnd.random()
                    if v < 0.06: pxs[x, y] = r[3]
                    elif v < 0.09: pxs[x, y] = r[1]
                elif kind == "brushed":
                    if (x + y * 3) % 9 == 0 and rnd.random() < 0.5: pxs[x, y] = r[1]
                elif kind == "sheen":
                    if (x - y) % 7 == 0: pxs[x, y] = r[1]
                elif kind == "weave":
                    if (x + y) % 4 == 0 and rnd.random() < 0.4: pxs[x, y] = r[3]
                elif kind == "facet":
                    if (x + y) % 6 == 0: pxs[x, y] = r[1]
