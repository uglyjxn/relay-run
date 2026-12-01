"""HD Old Town Square floor, drawn at F pixels per world unit (F = 2 -> 1280x720, F = 4/3 -> 853x480).
Same layout, palette and day-to-night steps as the 0.6.1 floor (relay-run/floor-ideas-2, arena.tres),
with more detail: bevelled flagstones with cracks, chips and moss, a paving rosette around the core,
kerbed brick road with per-brick light, carved stone planters with leaves and flowers,
shaded market awnings with fruit crates, hooped barrels, iron lamp posts, pigeons.
Layers (like the game): base (day colours), lamps (alpha = lamp light), lanterns (night market).
  python3 hd_floor.py <out_dir> <F>"""
import math, random, sys, os
from PIL import Image, ImageDraw, ImageChops

W, H = 640, 360
TOP, BOT = 24, 340
LANE = [(-16, 96), (120, 96), (120, 280), (440, 280), (440, 188), (340, 188)]
SPOTS = [(180, 230), (60, 170), (264, 140), (376, 232), (500, 230), (470, 150), (180, 150),
         (276, 236), (390, 140), (60, 250), (280, 320), (440, 320), (190, 70), (60, 40)]
CORE = (320, 188)
LAMPS = [(150, 40), (380, 98), (580, 250), (30, 210), (600, 330), (340, 330), (220, 330), (520, 190)]
STALLS = [(256, TOP, ("c0503a", "f4f4f0")), (520, TOP, ("4a7ac8", "f4f4f0")),
          (580, BOT - 14, ("6fa04a", "f4ead0")), (6, BOT - 26, ("c8a050", "f4f4f0"))]
BARRELS = [(600, 120), (30, 120), (560, 200)]
STEPS = [("noon", "Waves 1-2", "Noon", None, False, False),
         ("golden", "Waves 3-4", "Golden hour", (255, 214, 168), False, False),
         ("dusk", "Waves 5-6", "Dusk, lamps on", (170, 150, 196), True, False),
         ("night", "Waves 7-8", "Night", (110, 116, 168), True, False),
         ("market", "Waves 9-10", "Night market", (104, 110, 164), True, True),
         ("deepest", "Waves 11-12", "Deepest night (boss)", (78, 82, 132), True, True)]


def C(h, a=None):
    h = h.lstrip("#"); c = tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
    return c + (a,) if a is not None else c


def shift(c, d): return tuple(max(0, min(255, v + d)) for v in c[:3])


def mixc(a, b, t): return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def segs(): return list(zip(LANE, LANE[1:]))


def lane_rects(width):
    h = width / 2; out = []
    for a, b in segs():
        x0, x1 = sorted((a[0], b[0])); y0, y1 = sorted((a[1], b[1]))
        out.append((x0 - h, y0 - h, x1 + h, y1 + h))
    return out


def in_lane(x, y, pad=0):
    return any(r[0] <= x <= r[2] and r[1] <= y <= r[3] for r in lane_rects(22 + pad * 2))


def near_spot(x, y, d=16):
    return any(abs(x - sx) < d and abs(y - sy) < d for sx, sy in SPOTS) or math.dist((x, y), CORE) < 28


def free(x, y, lane_pad=4, spot=18): return not in_lane(x, y, lane_pad) and not near_spot(x, y, spot)


def walk(step, phase=0):
    total = sum(math.dist(a, b) for a, b in segs()); dist = phase
    while dist < total:
        dd = dist
        for a, b in segs():
            l = math.dist(a, b)
            if dd <= l:
                dx, dy = (b[0] - a[0]) / l, (b[1] - a[1]) / l
                yield a[0] + dx * dd, a[1] + dy * dd, dx, dy; break
            dd -= l
        dist += step


class Painter:
    def __init__(s, F):
        s.F = F; s.img = Image.new("RGBA", (round(W * F), round(H * F)), (0, 0, 0, 255)); s.d = ImageDraw.Draw(s.img)

    def p(s, v): return int(round(v * s.F))

    def box(s, x0, y0, x1, y1): return (s.p(x0), s.p(y0), s.p(x1) - 1, s.p(y1) - 1)

    def rect(s, x0, y0, x1, y1, col): s.d.rectangle(s.box(x0, y0, x1, y1), fill=col)

    def ell(s, x0, y0, x1, y1, col): s.d.ellipse(s.box(x0, y0, x1, y1), fill=col)

    def hline(s, x0, x1, y, col): s.d.line([(s.p(x0), s.p(y)), (s.p(x1) - 1, s.p(y))], fill=col)

    def vline(s, x, y0, y1, col): s.d.line([(s.p(x), s.p(y0)), (s.p(x), s.p(y1) - 1)], fill=col)

    def pt(s, x, y, col): s.d.point((s.p(x), s.p(y)), fill=col)

    def overlay(s, fn):
        ov = Image.new("RGBA", s.img.size, (0, 0, 0, 0)); fn(ImageDraw.Draw(ov)); s.img.alpha_composite(ov); s.d = ImageDraw.Draw(s.img)

    def shadow(s, cx, cy, w, h, a=90):
        s.overlay(lambda o: o.ellipse(s.box(cx - w, cy - h, cx + w, cy + h), fill=(20, 12, 28, a)))


P = dict(pave=["b8a890", "b0a088", "c0b098", "b4a48c"], grout="8e7e70", hi="d4c8b0", lo="9a8a76",
         brick_edge="4a2a24", brick=["a04a36", "9a4432", "a85038", "94402e"], brick_hi="c0603e", brick_lo="6e3024",
         kerb="cfc4b4", kerb_lo="8a7e72", rim="d0c8c0", rim_lo="6a6070", rim_hi="f4f4f0",
         hedge=["3e7a3a", "4a8a40", "34683a", "5a9a48"], soil="5a3e2a", moss=["6a8a4a", "7a9a52"])


def paving(pt, rnd):
    F = pt.F
    pt.rect(0, 0, W, H, C(P["grout"]))
    for row, y in enumerate(range(TOP - 8, BOT + 8, 16)):
        off = (row % 2) * 8
        for x in range(-16 + off, W + 16, 16):
            # some flags are split in two for variety
            parts = [(x, y, x + 16, y + 16)]
            r = rnd.random()
            if r < 0.18: parts = [(x, y, x + 8, y + 16), (x + 8, y, x + 16, y + 16)]
            elif r < 0.30: parts = [(x, y, x + 16, y + 8), (x, y + 8, x + 16, y + 16)]
            for (a, b, c, d) in parts:
                stone(pt, rnd, a, b, c, d)


def stone(pt, rnd, x0, y0, x1, y1, cols=None, hi=None, lo=None):
    base = C(rnd.choice(cols or P["pave"])); base = shift(base, rnd.randint(-5, 5))
    g = 1 / pt.F   # one screen pixel in world units
    pt.rect(x0, y0, x1 - g, y1 - g, base)
    pt.hline(x0, x1 - g, y0, C(hi or P["hi"]))
    pt.vline(x0, y0, y1 - g, mixc(base, C(hi or P["hi"]), 0.5))
    pt.hline(x0 + g, x1 - g, y1 - 2 * g, C(lo or P["lo"]))
    pt.vline(x1 - 2 * g, y0 + g, y1 - g, mixc(base, C(lo or P["lo"]), 0.6))
    if pt.F < 1.2: return
    w, h = x1 - x0, y1 - y0
    # pits and wear
    for _ in range(int(w * h / 14)):
        px, py = x0 + 1 + rnd.random() * (w - 2.5), y0 + 1 + rnd.random() * (h - 2.5)
        pt.pt(px, py, shift(base, rnd.choice((-14, -9, 10))))
    # a worn, lighter patch
    if rnd.random() < 0.35:
        cx, cy = x0 + rnd.random() * w * 0.6 + 2, y0 + rnd.random() * h * 0.6 + 2
        pt.ell(cx, cy, cx + 4 + rnd.random() * 3, cy + 2 + rnd.random() * 2, shift(base, 6))
    # crack
    if rnd.random() < 0.06:
        cx, cy = x0 + rnd.random() * w, y0 + 1
        pts = [(pt.p(cx), pt.p(cy))]
        for _ in range(4):
            cx = min(x1 - 1.5, max(x0 + 1, cx + rnd.uniform(-2.5, 2.5))); cy = min(y1 - 1.5, cy + rnd.uniform(2, 4))
            pts.append((pt.p(cx), pt.p(cy)))
        pt.d.line(pts, fill=shift(base, -24))
    # chipped corner
    if rnd.random() < 0.12:
        pt.rect(x1 - 2.5, y1 - 2.5, x1, y1, C(P["grout"]))
    # moss in the joint
    if rnd.random() < 0.10:
        for _ in range(5):
            pt.pt(x0 + rnd.random() * w, y1 - 1 / pt.F + rnd.uniform(-0.5, 0.3), C(rnd.choice(P["moss"])))


def rosette(pt, rnd):
    """A ring of darker setts around the core: the square's centrepiece."""
    cx, cy = CORE
    for ring, (r0, r1, cols) in enumerate([(22, 30, ["8e8478", "968c80", "887e72"]), (30, 34, ["d8ccb4", "e0d4bc"])]):
        n = 18 if ring == 0 else 26
        for i in range(n):
            a0, a1 = i / n * math.tau, (i + 1) / n * math.tau
            col = C(rnd.choice(cols))
            pts = [(pt.p(cx + math.cos(a) * r), pt.p(cy + math.sin(a) * r * 0.86))
                   for r, a in ((r0, a0), (r1, a0), (r1, a1), (r0, a1))]
            pt.d.polygon(pts, fill=col, outline=C(P["grout"]))
    pt.ell(cx - 22, cy - 19, cx + 22, cy + 19, C("a89a86"))


def road(pt, rnd):
    for r in lane_rects(26): pt.rect(*r, C(P["kerb_lo"]))
    for r in lane_rects(25): pt.rect(*r, C(P["kerb"]))
    for r in lane_rects(22): pt.rect(*r, C(P["brick_edge"]))
    for r in lane_rects(20):
        x0, y0, x1, y1 = r
        vertical = (y1 - y0) > (x1 - x0)
        bw, bh = (4, 8) if vertical else (8, 4)
        if not vertical:
            for row, yy in enumerate(frange(y0, y1, bh)):
                off = (row % 2) * bw / 2
                for xx in frange(x0 - off, x1, bw):
                    brick(pt, rnd, max(xx, x0), yy, min(xx + bw, x1), min(yy + bh, y1))
        else:
            for col, xx in enumerate(frange(x0, x1, bw)):
                off = (col % 2) * bh / 2
                for yy in frange(y0 - off, y1, bh):
                    brick(pt, rnd, xx, max(yy, y0), min(xx + bw, x1), min(yy + bh, y1))
    # kerb joints
    for r in lane_rects(25):
        x0, y0, x1, y1 = r
        for x in frange(x0, x1, 10):
            pt.vline(x, y0, y0 + 1.5, C(P["kerb_lo"])); pt.vline(x, y1 - 1.5, y1, C(P["kerb_lo"]))
        for y in frange(y0, y1, 10):
            pt.hline(x0, x0 + 1.5, y, C(P["kerb_lo"])); pt.hline(x1 - 1.5, x1, y, C(P["kerb_lo"]))


def frange(a, b, st):
    v = a
    while v < b - 0.01: yield v; v += st


def brick(pt, rnd, x0, y0, x1, y1):
    if x1 - x0 < 0.5 or y1 - y0 < 0.5: return
    g = 1 / pt.F
    base = shift(C(rnd.choice(P["brick"])), rnd.randint(-6, 6))
    pt.rect(x0, y0, x1, y1, C(P["brick_lo"]))
    pt.rect(x0, y0, x1 - g, y1 - g, base)
    if pt.F >= 1.2:
        pt.hline(x0, x1 - g, y0, C(P["brick_hi"]))
        if rnd.random() < 0.3: pt.pt(x0 + (x1 - x0) * rnd.random(), y0 + (y1 - y0) * 0.6, shift(base, -20))
    else:
        pt.hline(x0, x1 - g, y0, C(P["brick_hi"]))


def chevrons(pt, col, step=24, phase=0):
    for px, py, dx, dy in walk(step, phase):
        nx, ny = -dy, dx
        for s in (1, -1):
            for w in (0, 0.5):
                pt.d.line([(pt.p(px - dx * (3.5 + w) + nx * 3.5 * s), pt.p(py - dy * (3.5 + w) + ny * 3.5 * s)),
                           (pt.p(px - dx * w), pt.p(py - dy * w))], fill=col, width=1)


def planter(pt, rnd, x, y):
    pt.shadow(x + 1, y + 9, 15, 3.5, 80)
    pt.ell(x - 14, y - 9, x + 14, y + 11, C(P["rim_lo"]))
    pt.ell(x - 14, y - 11, x + 14, y + 9, C(P["rim"]))
    # carved blocks around the rim
    for i in range(12):
        a = i / 12 * math.tau
        pt.d.line([(pt.p(x + math.cos(a) * 11.2), pt.p(y - 1 + math.sin(a) * 8.2)),
                   (pt.p(x + math.cos(a) * 13.8), pt.p(y - 1 + math.sin(a) * 9.8))], fill=C("a8a0a4"))
    pt.d.arc(pt.box(x - 14, y - 11, x + 14, y + 9), 190, 340, fill=C(P["rim_hi"]))
    pt.d.arc(pt.box(x - 14, y - 9, x + 14, y + 11), 20, 160, fill=C("4a4256"))
    pt.ell(x - 11, y - 9, x + 11, y + 6, C(P["hedge"][2]))
    # leaves
    for _ in range(int(70 * pt.F)):
        a = rnd.random() * math.tau; rr = math.sqrt(rnd.random())
        lx, ly = x + math.cos(a) * rr * 10, y - 1.5 + math.sin(a) * rr * 7
        if math.dist((lx, ly), (x, y - 2)) < 6: continue
        col = C(rnd.choice(P["hedge"])) if ly > y - 4 else C(rnd.choice(["5a9a48", "6aaa52", "4a8a40"]))
        pt.pt(lx, ly, col)
    pt.ell(x - 7.5, y - 7, x + 7.5, y + 3, C(P["soil"]))
    for _ in range(int(12 * pt.F)):
        pt.pt(x + rnd.uniform(-6, 6), y - 2 + rnd.uniform(-4, 4) * 0.8, C(rnd.choice(["4a3222", "6a4a32"])))
    # a few flowers on the hedge
    for _ in range(5):
        a = rnd.random() * math.tau
        fx, fy = x + math.cos(a) * 9, y - 1.5 + math.sin(a) * 6.4
        col = C(rnd.choice(["e8506a", "ffd84a", "f4f0ff", "f08ac0"]))
        pt.pt(fx, fy, col); pt.pt(fx + 1 / pt.F, fy, col)


def awning(pt, x, y, cols):
    pt.shadow(x + 23, y + 17, 25, 4.5, 90)
    for k in range(0, 44, 6):
        c = C(cols[(k // 6) % 2])
        pt.rect(x + k, y, x + k + 6, y + 12, c)
        if pt.F >= 1.2:
            pt.rect(x + k, y, x + k + 6, y + 2, shift(c, 18))           # light catches the top
            pt.vline(x + k + 5.4, y, y + 12, shift(c, -40))            # fold
            pt.rect(x + k + 4, y + 8, x + k + 6, y + 12, shift(c, -22))
    pt.hline(x, x + 44, y + 12, C("4a2e1a"))
    for k in range(0, 44, 6):
        c = C(cols[(k // 6) % 2])
        pt.ell(x + k, y + 11, x + k + 6, y + 14.5, c)
        pt.d.arc(pt.box(x + k, y + 11, x + k + 6, y + 14.5), 20, 160, fill=shift(c, -45))
    pt.rect(x - 1, y + 2, x + 1, y + 14, C("4a2e1a")); pt.rect(x + 43, y + 2, x + 45, y + 14, C("4a2e1a"))


def crate(pt, rnd, x, y, fruit):
    pt.shadow(x + 5, y + 8, 6, 2, 80)
    pt.rect(x, y, x + 10, y + 8, C("8a5a32")); pt.rect(x + 0.5, y + 0.5, x + 9.5, y + 7.5, C("b8783c"))
    pt.hline(x, x + 10, y + 4, C("6e4020"))
    for _ in range(9):
        fx, fy = x + 1.5 + rnd.random() * 7, y + 1 + rnd.random() * 2.6
        pt.ell(fx - 1.2, fy - 1.2, fx + 1.2, fy + 1.2, C(fruit)); pt.pt(fx - 0.5, fy - 0.6, C("fff4d0"))


def barrel(pt, x, y):
    pt.shadow(x, y + 6, 6.5, 2, 90)
    pt.ell(x - 5.5, y - 6, x + 5.5, y + 6.5, C("6e4020"))
    pt.ell(x - 5, y - 6, x + 5, y + 6, C("8a5a32"))
    for dx in (-2.5, 0, 2.5): pt.vline(x + dx, y - 4, y + 5, C("74482a"))
    for yy in (-2, 2.5): pt.hline(x - 5, x + 5, y + yy, C("3a3448"))
    pt.ell(x - 4.2, y - 7, x + 4.2, y - 3.6, C("c08a52"))
    pt.hline(x - 3, x + 3, y - 5.4, C("9a6a3a"))
    pt.pt(x - 3, y - 6.2, C("e8c08a"))


def lamp(pt, x, y, lit):
    pt.shadow(x + 1, y + 2, 4.5, 2, 90)
    pt.ell(x - 2.5, y - 1, x + 2.5, y + 2, C("2a2630"))
    pt.rect(x - 1, y - 15, x + 1, y + 1, C("2a2630"))
    pt.vline(x - 0.5, y - 14, y, C("4a4656"))
    pt.rect(x - 3.5, y - 19, x + 3.5, y - 13, C("2a2630"))
    pt.rect(x - 2.5, y - 18, x + 2.5, y - 14, C("fff0b0") if lit else C("8a8a98"))
    if pt.F >= 1.2:
        pt.vline(x, y - 18, y - 14, C("2a2630"))
        pt.rect(x - 2.5, y - 18, x - 1, y - 16.5, C("fffbe0") if lit else C("b0b0c0"))
    pt.rect(x - 2, y - 20.5, x + 2, y - 19, C("2a2630"))


def pigeon(pt, x, y, rnd):
    pt.shadow(x, y + 1.5, 2.5, 0.8, 70)
    pt.ell(x - 2, y - 1.2, x + 2, y + 1.2, C("8a8a9a"))
    pt.ell(x + 1, y - 2, x + 3, y, C("6a6a7c"))
    pt.pt(x + 3, y - 1, C("e8a040")); pt.pt(x - 1, y - 0.5, C("b0b0c0"))


def base_layer(F):
    pt = Painter(F); rnd = random.Random(61)
    paving(pt, rnd)
    rosette(pt, rnd)
    for x, y, cols in STALLS:
        awning(pt, x, y, cols)
    for (x, y, fr) in [(306, TOP + 6, "e84a3a"), (570, TOP + 6, "f0b040"), (568, BOT - 10, "6ab84a"), (56, BOT - 22, "e8d04a")]:
        if free(x + 5, y + 4, 4, 18): crate(pt, rnd, x, y, fr)
    for x, y in BARRELS:
        if free(x, y, 6, 18): barrel(pt, x, y)
    road(pt, rnd)
    for x, y in SPOTS: planter(pt, rnd, x, y)
    for x, y in [(236, 62), (243, 66), (600, 290), (40, 300)]:
        if free(x, y, 6, 18): pigeon(pt, x, y, rnd)
    for x, y in LAMPS:
        if free(x, y, 6, 18): lamp(pt, x, y, False)
    return pt.img


def glow(pt_img, F, lanterns=False):
    """Lamp light layer: quantised radial pools (4 steps, keeps the pixel look) + lit bulbs + warm road/spots."""
    ov = Image.new("RGBA", pt_img.size, (0, 0, 0, 0)); g = ImageDraw.Draw(ov)
    pt = Painter(F); pt.img = ov; pt.d = g
    for x, y in LAMPS:
        if not free(x, y, 6, 18): continue
        for r, a in [(40, 12), (34, 14), (28, 16), (22, 18), (16, 22), (10, 28)]:
            l = Image.new("RGBA", ov.size, (0, 0, 0, 0))
            ImageDraw.Draw(l).ellipse(pt.box(x - r, y - 6 - r * .7, x + r, y - 6 + r * .7), fill=(255, 190, 90, a))
            ov = Image.alpha_composite(ov, l)
    l = Image.new("RGBA", ov.size, (0, 0, 0, 0)); ld = ImageDraw.Draw(l)
    for r in lane_rects(20): ld.rectangle(pt.box(*r), fill=(255, 190, 130, 46))
    for x, y in SPOTS: ld.ellipse(pt.box(x - 15, y - 12, x + 15, y + 10), fill=(255, 220, 170, 40))
    ov = Image.alpha_composite(ov, l)
    pt.img = ov; pt.d = ImageDraw.Draw(ov)
    for x, y in LAMPS:
        if free(x, y, 6, 18):
            pt.rect(x - 2.5, y - 18, x + 2.5, y - 14, C("fff4c0", 255))
            pt.rect(x - 2.5, y - 18, x - 1, y - 16.5, C("ffffff", 255))
            pt.vline(x, y - 18, y - 14, C("2a2630", 255))
    return ov


def lantern_layer(size, F):
    ov = Image.new("RGBA", size, (0, 0, 0, 0)); pt = Painter(F); pt.img = ov; pt.d = ImageDraw.Draw(ov)
    for x, y, _ in STALLS:
        l = Image.new("RGBA", size, (0, 0, 0, 0))
        ImageDraw.Draw(l).ellipse(pt.box(x - 10, y - 4, x + 54, y + 34), fill=(255, 170, 90, 40))
        ov = Image.alpha_composite(ov, l)
    pt.img = ov; pt.d = ImageDraw.Draw(ov)
    for (ax, ay), (bx, by) in [((0, 30), (250, 34)), ((310, 34), (515, 30)), ((570, 30), (640, 36)),
                               ((0, 330), (120, 326)), ((470, 330), (575, 334))]:
        n = int(math.dist((ax, ay), (bx, by)) // 14)
        pts = [(ax + (bx - ax) * t / n, ay + (by - ay) * t / n + 5 * math.sin(math.pi * t / n)) for t in range(n + 1)]
        pt.d.line([(pt.p(a), pt.p(b)) for a, b in pts], fill=C("1a1620", 255))
        for k, (px, py) in enumerate(pts[1:-1]):
            col = ["ff9a5a", "ffd84a", "f0a0c0"][k % 3]
            l = Image.new("RGBA", size, (0, 0, 0, 0))
            ImageDraw.Draw(l).ellipse(pt.box(px - 3.5, py - 0.5, px + 4, py + 6.5), fill=C(col, 34))
            ov = Image.alpha_composite(ov, l); pt.img = ov; pt.d = ImageDraw.Draw(ov)
            pt.ell(px - 1.1, py + 0.8, px + 1.6, py + 4.2, C(col, 255))
            pt.hline(px - 1, px + 1.6, py + 0.8, C("1a1620", 255))
            pt.pt(px, py + 2.2, C("fff4c0", 255))
    return ov


def compose(F, step, chev=True):
    key, waves, name, grade, lamps, lanterns = step
    img = base_layer(F)
    if chev:
        pt = Painter(F); pt.img = img; pt.d = ImageDraw.Draw(img)
        chevrons(pt, C("ffe8b0") if lamps else C("f4e0c0"))
    if grade:
        img = ImageChops.multiply(img, Image.new("RGBA", img.size, grade + (255,)))
    if lamps:
        img = Image.alpha_composite(img, glow(img, F))
    if lanterns:
        img = Image.alpha_composite(img, lantern_layer(img.size, F))
    return img


if __name__ == "__main__":
    out, F = sys.argv[1], float(sys.argv[2])
    os.makedirs(out, exist_ok=True)
    base = base_layer(F); base.save(os.path.join(out, "town_base.png"))
    glow(base, F).save(os.path.join(out, "town_lamps.png"))
    lantern_layer(base.size, F).save(os.path.join(out, "town_lanterns.png"))
    for st in STEPS: compose(F, st).save(os.path.join(out, f"floor_{st[0]}.png"))
    print("ok", base.size)
