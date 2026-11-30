"""Relay Run floor ideas, round 3: fresh concepts on the alpha 0.4/0.5 single-lane layout.
Game size 640x360, saved at 2x. Usage: python3 floors3.py <out_dir>"""
import math, random, sys
from PIL import Image, ImageDraw, ImageFont

ROOT = __import__("os").path.dirname(__import__("os").path.abspath(__file__)) + "/../../"
SPR = ROOT + "art/sprites/"
STG = ROOT + "art/sprites/"
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
W, H = 640, 360
TOP, BOT = 24, 340
# geometry copied from data/arena.tres (alpha 0.4+)
LANE = [(-16, 96), (120, 96), (120, 280), (440, 280), (440, 188), (340, 188)]
SPOTS = [(180, 230), (60, 170), (264, 140), (376, 232), (500, 230), (470, 150), (180, 150),
         (276, 236), (390, 140), (60, 250), (280, 320), (440, 320), (190, 70), (60, 40)]
CORE = (320, 188)
TOWERS = {0: SPR + "ballista", 3: SPR + "coil", 2: STG + "mortar_0_2", 4: SPR + "bell", 5: STG + "ballista_1_1"}
ZONES = {0: (240, 200, 120), 3: (90, 210, 255)}
ZR = 26
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FONTB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def C(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def segs():
    return list(zip(LANE, LANE[1:]))


def lane_rects(width):
    h = width // 2
    out = []
    for a, b in segs():
        x0, x1 = sorted((a[0], b[0])); y0, y1 = sorted((a[1], b[1]))
        out.append((x0 - h, y0 - h, x1 + h, y1 + h))
    return out


def in_lane(x, y, pad=0):
    return any(r[0] <= x <= r[2] and r[1] <= y <= r[3] for r in lane_rects(22 + pad * 2))


def near_spot(x, y, d=16):
    return any(abs(x - sx) < d and abs(y - sy) < d for sx, sy in SPOTS) or math.dist((x, y), CORE) < 28


def free(x, y, lane_pad=4, spot=18):
    return not in_lane(x, y, lane_pad) and not near_spot(x, y, spot)


def lane_fill(d, width, col):
    for r in lane_rects(width):
        d.rectangle(r, fill=col)


def walk(step, phase=0):
    """Yield (x, y, dx, dy) every `step` px along the lane."""
    total = sum(math.dist(a, b) for a, b in segs())
    dist = phase
    while dist < total:
        dd = dist
        for a, b in segs():
            l = math.dist(a, b)
            if dd <= l:
                dx, dy = (b[0] - a[0]) / l, (b[1] - a[1]) / l
                yield a[0] + dx * dd, a[1] + dy * dd, dx, dy
                break
            dd -= l
        dist += step


def chevrons(d, col, step=24, phase=0):
    for px, py, dx, dy in walk(step, phase):
        nx, ny = -dy, dx
        for s in (1, -1):
            d.line([(round(px - dx * 3 + nx * 3 * s), round(py - dy * 3 + ny * 3 * s)), (round(px), round(py))], fill=col)


def dashed_circle(d, c, r, col, n=20, on=0.55):
    for i in range(n):
        a0 = i / n * math.tau; a1 = a0 + on / n * math.tau
        pts = [(round(c[0] + math.cos(a0 + (a1 - a0) * j / 6) * r), round(c[1] + math.sin(a0 + (a1 - a0) * j / 6) * r)) for j in range(7)]
        d.line(pts, fill=col)


def diamond(c, w=13, h=11):
    x, y = c
    return [(x, y - h), (x + w, y), (x, y + h), (x - w, y)]


def overlay(img, fn):
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    fn(ImageDraw.Draw(ov))
    img.alpha_composite(ov)


def shadow(img, c, w, h, a=110):
    overlay(img, lambda o: o.ellipse((c[0] - w, c[1] - h, c[0] + w, c[1] + h), fill=(10, 6, 14, a)))


def speckle(d, rnd, rect, cols, density, avoid_lane=False):
    x0, y0, x1, y1 = rect
    for _ in range(int((x1 - x0) * (y1 - y0) * density)):
        x, y = rnd.randrange(x0, x1), rnd.randrange(y0, y1)
        if avoid_lane and in_lane(x, y, 1):
            continue
        d.point((x, y), fill=rnd.choice(cols))


def paste(img, path, c, foot=True):
    s = Image.open(path + ".png").convert("RGBA")
    if foot:
        shadow(img, (c[0], c[1] + 3), s.width // 2 - 2, 3)
    img.alpha_composite(s, (c[0] - s.width // 2, c[1] - s.height + 4))


def actors(img, zone_fill=34):
    d = ImageDraw.Draw(img)
    for i, col in ZONES.items():
        p = SPOTS[i]
        overlay(img, lambda o, p=p, col=col: o.ellipse((p[0] - ZR, p[1] - ZR, p[0] + ZR, p[1] + ZR), fill=col + (zone_fill,)))
        dashed_circle(d, p, ZR, col)
    overlay(img, lambda o: o.ellipse((CORE[0] - 20, CORE[1] - 20, CORE[0] + 20, CORE[1] + 20), fill=(50, 150, 230, 40)))
    for i, path in TOWERS.items():
        paste(img, path, SPOTS[i])
    shadow(img, (CORE[0], CORE[1] + 9), 12, 5, 100)
    img.alpha_composite(Image.open(SPR + "core.png").convert("RGBA"), (CORE[0] - 13, CORE[1] - 26))
    d.rectangle((CORE[0] - 14, CORE[1] + 14, CORE[0] + 14, CORE[1] + 16), fill=(0, 0, 0))
    d.rectangle((CORE[0] - 14, CORE[1] + 14, CORE[0] + 8, CORE[1] + 16), fill=C("5ad2ff"))
    for name, p in [("grunt", (60, 102)), ("grunt", (120, 150)), ("grunt", (120, 176)), ("mender", (120, 210)),
                    ("heavy", (300, 286)), ("grunt", (440, 250)), ("hunter", (600, 70))]:
        paste(img, SPR + name, p)
    shadow(img, (560, 108), 6, 2, 90)  # flyer + its ground shadow
    img.alpha_composite(Image.open(SPR + "darter.png").convert("RGBA"), (552, 82))
    paste(img, SPR + "player", (236, 196))
    # a gold drop, since 0.5+ enemies drop gold where they die
    for gx, gy in [(214, 286), (220, 291)]:
        d.ellipse((gx - 2, gy - 2, gx + 2, gy + 2), fill=C("8a5a10"))
        d.ellipse((gx - 2, gy - 3, gx + 2, gy + 1), fill=C("ffd84a"))
        d.point((gx - 1, gy - 2), fill=C("fff4c0"))


def hud(img):
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, W, TOP - 2), fill=C("1c1820"))
    d.rectangle((0, BOT + 2, W, H), fill=C("1c1820"))
    d.text((6, 6), "WAVE 1/12   (HUD placeholder)", font=ImageFont.truetype(FONT, 8), fill=C("8a8a98"))


# ================================================================ G1 Orchard Lane
def theme_orchard(img):
    """Autumn orchard: dark loam with fallen leaves, cobbled cart lane, round stone well-rings as spots."""
    d = ImageDraw.Draw(img)
    rnd = random.Random(21)
    d.rectangle((0, 0, W, H), fill=C("5a4a32"))
    for _ in range(36):
        x, y, r = rnd.randrange(W), rnd.randrange(TOP, BOT), rnd.randrange(16, 40)
        d.ellipse((x - r, y - r * .6, x + r, y + r * .6), fill=rnd.choice([C("604e34"), C("54452e"), C("5e5a34")]))
    # fruit trees: round autumn crowns, only in pockets away from lane and spots
    trees = [(24, 120), (16, 300), (232, 40), (560, 46), (620, 120), (614, 280),
             (360, 330), (528, 326), (140, 330), (340, 88), (560, 150)]
    for x, y in trees:
        if not free(x, y, 12, 26):
            continue
        overlay(img, lambda o, x=x, y=y: o.ellipse((x - 15, y - 2, x + 17, y + 12), fill=(30, 18, 8, 90)))
        d.rectangle((x - 2, y + 2, x + 2, y + 8), fill=C("4a2e1a"))
        d.ellipse((x - 13, y - 14, x + 13, y + 6), fill=C("6a3a1e"))
        d.ellipse((x - 12, y - 15, x + 11, y + 3), fill=C("c8602a"))
        d.ellipse((x - 9, y - 14, x + 6, y - 3), fill=C("e08a2a"))
        d.ellipse((x - 6, y - 13, x + 1, y - 8), fill=C("f0b040"))
        for _ in range(4):
            ax, ay = x + rnd.randrange(-9, 9), y + rnd.randrange(-11, 2)
            d.rectangle((ax, ay, ax + 1, ay + 1), fill=C("d03a2a"))
    # fallen leaves everywhere except the lane
    for _ in range(900):
        x, y = rnd.randrange(W), rnd.randrange(TOP, BOT)
        if in_lane(x, y, 2) or near_spot(x, y, 14):
            continue
        col = rnd.choice([C("e08a2a"), C("c8602a"), C("f0b040"), C("a8452a"), C("8a7a3a")])
        d.point((x, y), fill=col)
        if rnd.random() < .5:
            d.point((x + 1, y), fill=col)
    # cobbled lane: dark edge, cobbles in rows
    lane_fill(d, 24, C("3a2a22"))
    lane_fill(d, 20, C("8a7a6a"))
    for r in lane_rects(18):
        x0, y0, x1, y1 = r
        for yy in range(y0, y1, 5):
            off = (yy // 5) % 2 * 3
            for xx in range(x0 - off, x1, 6):
                cx0, cx1 = max(xx, x0), min(xx + 4, x1)
                if cx1 > cx0:
                    d.rectangle((cx0, yy, cx1, min(yy + 3, y1)), fill=rnd.choice([C("a09080"), C("988878"), C("aa9a88")]))
                    d.line([(cx0, yy), (cx1, yy)], fill=C("c0b0a0"))
    for _ in range(40):  # a few leaves blown onto the lane
        px, py, _, _ = next(walk(1, rnd.randrange(0, 860)))
        d.point((round(px + rnd.randrange(-8, 9)), round(py + rnd.randrange(-8, 9))), fill=rnd.choice([C("e08a2a"), C("f0b040")]))
    chevrons(d, C("f4e8d0"))
    # build spots: round stone rings with a straw bed
    for x, y in SPOTS:
        shadow(img, (x, y + 9), 14, 3, 70)
        d.ellipse((x - 14, y - 9, x + 14, y + 11), fill=C("3a3034"))
        d.ellipse((x - 14, y - 11, x + 14, y + 9), fill=C("8a8a98"))
        d.ellipse((x - 10, y - 8, x + 10, y + 6), fill=C("c8a050"))
        speckle(d, rnd, (x - 8, y - 6, x + 8, y + 5), [C("e0c070"), C("a88038")], 1 / 4)
        d.arc((x - 14, y - 11, x + 14, y + 9), 190, 340, fill=C("c8c8d4"))
    return 38


# ================================================================ G2 Red Mesa
def theme_mesa(img):
    """Desert canyon floor: red sand, a dry riverbed as the lane, flat sandstone slabs as spots."""
    d = ImageDraw.Draw(img)
    rnd = random.Random(31)
    d.rectangle((0, 0, W, H), fill=C("b4643e"))
    # wind ripples
    for y in range(TOP, BOT, 7):
        for x in range(0, W, 2):
            yy = y + round(2 * math.sin((x + y * 3) / 11))
            if rnd.random() < .55 and not in_lane(x, yy, 3):
                d.point((x, yy), fill=C("a2563a"))
    speckle(d, rnd, (0, TOP, W, BOT), [C("c87650"), C("9a4e34")], 1 / 30, True)
    # rock outcrops (stepped mesa blocks) in the empty corners
    for x, y, w, h in [(560, 36, 60, 26), (8, 300, 42, 28), (520, 300, 56, 26), (232, 30, 40, 22), (580, 100, 40, 40)]:
        if not free(x + w // 2, y + h // 2, 10, 24):
            continue
        d.rectangle((x, y + 6, x + w, y + h + 6), fill=C("5a2a24"))
        d.rectangle((x, y, x + w, y + h), fill=C("8a3e2e"))
        d.rectangle((x + 4, y - 4, x + w - 6, y + h - 8), fill=C("a24e36"))
        d.line([(x + 4, y - 4), (x + w - 6, y - 4)], fill=C("e09060"))
        for k in range(y + 2, y + h, 5):
            d.line([(x + 1, k), (x + w - 1, k)], fill=C("7a3628"))
    # cacti and bleached bones as tiny props
    for x, y in [(30, 60), (250, 190), (520, 120), (600, 220), (360, 100), (160, 320)]:
        if not free(x, y, 6, 18):
            continue
        shadow(img, (x + 3, y + 6), 5, 2, 80)
        d.rectangle((x - 1, y - 8, x + 1, y + 5), fill=C("3e7a3a"))
        d.rectangle((x - 4, y - 4, x - 3, y), fill=C("3e7a3a")); d.point((x - 4, y - 5), fill=C("3e7a3a"))
        d.rectangle((x + 3, y - 6, x + 4, y - 2), fill=C("3e7a3a"))
        d.line([(x, y - 8), (x, y + 4)], fill=C("6fd36b"))
    # dry riverbed: darker sunken channel, cracked mud plates, pebble edge
    lane_fill(d, 26, C("8a4630"))
    lane_fill(d, 22, C("5a2e26"))
    lane_fill(d, 18, C("d8a880"))
    for r in lane_rects(18):
        x0, y0, x1, y1 = r
        for yy in range(y0, y1, 11):
            for xx in range(x0, x1, 13):
                jx = rnd.randrange(-2, 3)
                d.line([(xx, yy + rnd.randrange(-1, 2)), (xx + 13, yy + rnd.randrange(-1, 2))], fill=C("8a5440"))
                d.line([(xx + jx + (yy // 11) % 2 * 6, yy), (xx + jx + (yy // 11) % 2 * 6 + rnd.randrange(-2, 3), yy + 11)], fill=C("8a5440"))
    for px, py, dx, dy in walk(5, 2):
        nx, ny = -dy, dx
        for s in (1, -1):
            if rnd.random() < .6:
                d.point((round(px + nx * 11 * s), round(py + ny * 11 * s)), fill=rnd.choice([C("e0c0a0"), C("6a3a2a")]))
    chevrons(d, C("5a2e26"))
    # sandstone slabs (raised, with a carved ring)
    for x, y in SPOTS:
        d.polygon(diamond((x, y + 4), 15, 12), fill=C("5a2a24"))
        d.polygon(diamond((x, y), 15, 12), fill=C("e0a870"))
        d.polygon(diamond((x, y), 10, 8), outline=C("b07848"))
        d.line([diamond((x, y), 15, 12)[3], diamond((x, y), 15, 12)[0], diamond((x, y), 15, 12)[1]], fill=C("fad8a8"))
        d.point((x, y), fill=C("8a4630"))
    return 46


# ================================================================ G3 Sky Dock
def theme_sky(img):
    """A wooden dock floating above clouds: deck planks, edges open to the sky, a painted runway lane."""
    d = ImageDraw.Draw(img)
    rnd = random.Random(41)
    # sky + clouds below, visible around the deck edges
    d.rectangle((0, 0, W, H), fill=C("8ac8e8"))
    for _ in range(40):
        x, y, r = rnd.randrange(-20, W + 20), rnd.randrange(TOP, BOT), rnd.randrange(10, 26)
        d.ellipse((x - r, y - r * .5, x + r, y + r * .5), fill=C("f4f4f0"))
        d.ellipse((x - r + 3, y - r * .5 + 4, x + r - 3, y + r * .5), fill=C("d8e8f0"))
    # deck shape: big irregular platform covering the play area, with small gaps at the corners
    deck = [(10, TOP + 8), (W - 14, TOP + 4), (W - 6, BOT - 30), (W - 70, BOT - 6), (80, BOT - 8), (4, BOT - 40)]
    d.polygon([(x, y + 8) for x, y in deck], fill=C("4a2e1a"))   # thickness
    d.polygon(deck, fill=C("a8703c"))
    mask = Image.new("L", (W, H), 0); ImageDraw.Draw(mask).polygon(deck, fill=255)
    planks = Image.new("RGBA", (W, H), (0, 0, 0, 0)); pd = ImageDraw.Draw(planks)
    for y in range(0, H, 8):
        pd.line([(0, y), (W, y)], fill=C("7a4c28") + (255,))
        off = rnd.randrange(0, 60)
        for x in range(off, W, rnd.choice([56, 72, 88])):
            pd.line([(x, y), (x, y + 7)], fill=C("7a4c28") + (255,))
            pd.point((x + 2, y + 2), fill=C("4a2e1a") + (255,)); pd.point((x + 2, y + 5), fill=C("4a2e1a") + (255,))
        pd.line([(0, y + 1), (W, y + 1)], fill=C("c08a52") + (120,))
    img.paste(planks, (0, 0), Image.composite(planks, Image.new("RGBA", (W, H)), mask))
    # rope railing posts along the edge
    for i in range(len(deck)):
        a, b = deck[i], deck[(i + 1) % len(deck)]
        L = math.dist(a, b)
        for t in range(0, int(L), 40):
            x = a[0] + (b[0] - a[0]) * t / L; y = a[1] + (b[1] - a[1]) * t / L
            d.rectangle((x - 1, y - 6, x + 1, y + 1), fill=C("4a2e1a"))
            d.point((x, y - 6), fill=C("e8b878"))
    # crates and a coiled rope as props
    for x, y in [(560, 60), (40, 290), (600, 300)]:
        if free(x, y, 8, 20):
            shadow(img, (x + 2, y + 8), 9, 3, 80)
            d.rectangle((x - 8, y - 6, x + 8, y + 8), fill=C("6e4a2a"))
            d.rectangle((x - 7, y - 7, x + 7, y + 6), fill=C("c08a52"))
            d.line([(x - 7, y - 7), (x + 7, y + 6)], fill=C("8a5a32")); d.line([(x - 7, y + 6), (x + 7, y - 7)], fill=C("8a5a32"))
    # lane: painted canvas runway with blue edge stripes
    lane_fill(d, 24, C("2a3a5a"))
    lane_fill(d, 20, C("e8dcc0"))
    lane_fill(d, 14, C("f4ead0"))
    for px, py, dx, dy in walk(6):
        nx, ny = -dy, dx
        for s in (1, -1):
            d.point((round(px + nx * 9 * s), round(py + ny * 9 * s)), fill=C("4a7ac8"))
    chevrons(d, C("c0503a"))
    # spots: round brass mooring hatches
    for x, y in SPOTS:
        shadow(img, (x, y + 8), 13, 3, 70)
        d.ellipse((x - 13, y - 9, x + 13, y + 11), fill=C("4a3a2a"))
        d.ellipse((x - 13, y - 11, x + 13, y + 9), fill=C("c8a050"))
        d.ellipse((x - 9, y - 8, x + 9, y + 6), fill=C("8a6a30"))
        for a in range(0, 360, 60):
            d.point((round(x + 11 * math.cos(math.radians(a))), round(y - 1 + 9 * math.sin(math.radians(a)))), fill=C("fff4c0"))
        d.arc((x - 13, y - 11, x + 13, y + 9), 200, 330, fill=C("fff4c0"))
    return 44


# ================================================================ G4 Glowcap Hollow
def theme_glow(img):
    """Night forest floor: dark moss and roots, a pale stone path, glowing mushroom rings as spots."""
    d = ImageDraw.Draw(img)
    rnd = random.Random(51)
    d.rectangle((0, 0, W, H), fill=C("1e2a2a"))
    for _ in range(40):
        x, y, r = rnd.randrange(W), rnd.randrange(TOP, BOT), rnd.randrange(16, 40)
        d.ellipse((x - r, y - r * .6, x + r, y + r * .6), fill=rnd.choice([C("223030"), C("1a2626"), C("243228")]))
    speckle(d, rnd, (0, TOP, W, BOT), [C("2e403a"), C("18201e")], 1 / 12, True)
    # roots winding across empty ground
    for _ in range(16):
        x, y = rnd.randrange(W), rnd.randrange(TOP, BOT)
        pts = [(x, y)]
        ang = rnd.random() * math.tau
        for _ in range(7):
            ang += rnd.uniform(-.5, .5); x += round(9 * math.cos(ang)); y += round(6 * math.sin(ang)); pts.append((x, y))
        if any(not free(a, b, 6, 18) for a, b in pts):
            continue
        d.line(pts, fill=C("10161a"), width=3); d.line(pts, fill=C("3a3034"))
    # tiny glowing spores
    for _ in range(70):
        x, y = rnd.randrange(W), rnd.randrange(TOP, BOT)
        if free(x, y, 3, 14):
            d.point((x, y), fill=rnd.choice([C("5ad2ff"), C("9ff0a0"), C("6fd36b")]))
    # pale stone path: stepping-stone slabs
    lane_fill(d, 24, C("0e1416"))
    lane_fill(d, 20, C("4a5a5a"))
    for px, py, dx, dy in walk(9, 3):
        j = rnd.randrange(-1, 2)
        d.rounded_rectangle((px - 7 + j, py - 7, px + 7 + j, py + 6), 3, fill=C("8a9a98"))
        d.line([(px - 5 + j, py - 7), (px + 5 + j, py - 7)], fill=C("b8c8c4"))
    chevrons(d, C("3a4a4a"))
    # build spots: mushroom rings (circle of small glowing caps around a mossy pad)
    for x, y in SPOTS:
        overlay(img, lambda o, x=x, y=y: o.ellipse((x - 17, y - 13, x + 17, y + 13), fill=(110, 230, 170, 26)))
        d.ellipse((x - 11, y - 8, x + 11, y + 8), fill=C("2e4a3a"))
        d.ellipse((x - 9, y - 7, x + 9, y + 5), fill=C("3e6a4a"))
        for k in range(9):
            a = k / 9 * math.tau
            mx, my = round(x + 14 * math.cos(a)), round(y + 10 * math.sin(a))
            d.rectangle((mx, my, mx, my + 2), fill=C("c8c8d4"))
            d.rectangle((mx - 1, my - 1, mx + 1, my), fill=C("9ff0a0"))
            d.point((mx, my - 1), fill=C("e8fff0"))
    return 50


# ================================================================ G5 Old Town Square
def theme_town(img):
    """A market square: patterned paving, a red-brick road as the lane, market stalls at the edges,
    round planters as build spots."""
    d = ImageDraw.Draw(img)
    rnd = random.Random(61)
    d.rectangle((0, 0, W, H), fill=C("b8a890"))
    # paving: large square flags with alternating tone, offset rows
    for y in range(TOP - 8, BOT, 16):
        off = (y // 16) % 2 * 8
        for x in range(-16 + off, W, 16):
            d.rectangle((x, y, x + 15, y + 15), fill=rnd.choice([C("b8a890"), C("b0a088"), C("c0b098")]))
            d.line([(x, y + 15), (x + 15, y + 15)], fill=C("98887a")); d.line([(x + 15, y), (x + 15, y + 15)], fill=C("98887a"))
            d.line([(x, y), (x + 14, y)], fill=C("d0c4ac"))
    # market stalls with striped awnings, at the top and bottom edges (cut off by the camera)
    for x, y, cols in [(256, TOP, ("c0503a", "f4f4f0")), (520, TOP, ("4a7ac8", "f4f4f0")),
                       (580, BOT - 14, ("6fa04a", "f4ead0")), (6, BOT - 26, ("c8a050", "f4f4f0"))]:
        shadow(img, (x + 22, y + 16), 24, 4, 90)
        for k in range(0, 44, 6):
            d.rectangle((x + k, y, x + k + 5, y + 12), fill=C(cols[(k // 6) % 2]))
        d.line([(x, y + 12), (x + 44, y + 12)], fill=C("4a2e1a"))
        for k in range(0, 44, 6):
            d.ellipse((x + k, y + 11, x + k + 5, y + 14), fill=C(cols[(k // 6) % 2]))
    # barrels and a lamp post
    for x, y in [(600, 120), (30, 120), (560, 200)]:
        if free(x, y, 6, 18):
            shadow(img, (x, y + 6), 6, 2, 90)
            d.ellipse((x - 5, y - 6, x + 5, y + 6), fill=C("8a5a32"))
            d.line([(x - 5, y - 2), (x + 5, y - 2)], fill=C("3a3448")); d.line([(x - 5, y + 2), (x + 5, y + 2)], fill=C("3a3448"))
            d.ellipse((x - 4, y - 7, x + 4, y - 4), fill=C("c08a52"))
    # brick road lane, herringbone-ish
    lane_fill(d, 24, C("4a2a24"))
    lane_fill(d, 20, C("a04a36"))
    for r in lane_rects(20):
        x0, y0, x1, y1 = r
        for yy in range(y0, y1, 4):
            off = (yy // 4) % 2 * 4
            for xx in range(x0 - off, x1, 8):
                d.line([(max(xx, x0), yy), (min(xx + 7, x1), yy)], fill=C("c0603e"))
                if x0 <= xx <= x1:
                    d.line([(xx, yy), (xx, min(yy + 3, y1))], fill=C("7a3628"))
    chevrons(d, C("f4e0c0"))
    # spots: round stone planters with a low hedge rim
    for x, y in SPOTS:
        shadow(img, (x, y + 9), 14, 3, 80)
        d.ellipse((x - 14, y - 9, x + 14, y + 11), fill=C("5a5060"))
        d.ellipse((x - 14, y - 11, x + 14, y + 9), fill=C("d0c8c0"))
        d.ellipse((x - 11, y - 9, x + 11, y + 6), fill=C("3e7a3a"))
        d.ellipse((x - 8, y - 7, x + 8, y + 3), fill=C("5a3e2a"))
        d.arc((x - 14, y - 11, x + 14, y + 9), 190, 340, fill=C("f4f4f0"))
    return 40


THEMES = [("G1_orchard_lane", "G1  Orchard Lane", theme_orchard),
          ("G2_red_mesa", "G2  Red Mesa Riverbed", theme_mesa),
          ("G3_sky_dock", "G3  Sky Dock", theme_sky),
          ("G4_glowcap_hollow", "G4  Glowcap Hollow", theme_glow),
          ("G5_old_town_square", "G5  Old Town Square", theme_town)]

def main():
    singles = []
    for key, label, fn in THEMES:
        img = Image.new("RGBA", (W, H))
        zf = fn(img)
        actors(img, zf)
        hud(img)
        img.resize((W * 2, H * 2), Image.NEAREST).save(f"{OUT}/{key}.png")
        singles.append((label, img))

    f = ImageFont.truetype(FONTB, 22)
    sheet = Image.new("RGBA", (2 * (W * 2) + 60, 3 * (H * 2 + 50) + 20), C("15121a") + (255,))
    d = ImageDraw.Draw(sheet)
    for n, (label, img) in enumerate(singles):
        cx, cy = 20 + (n % 2) * (W * 2 + 20), 20 + (n // 2) * (H * 2 + 50)
        d.text((cx, cy), label + ("   (recommended)" if label.startswith("G5") else ""), font=f, fill=C("ffd84a"))
        sheet.alpha_composite(img.resize((W * 2, H * 2), Image.NEAREST), (cx, cy + 34))
    cx, cy = 20 + W * 2 + 20, 20 + 2 * (H * 2 + 50)
    d.text((cx, cy), "Zoom 4x: lane corner, build spot, Ballista zone", font=f, fill=C("c8c8d4"))
    cw, ch = 70, 66
    for n, (label, img) in enumerate(singles):
        crop = img.crop((130, 214, 130 + cw, 214 + ch)).resize((cw * 4 - 30, ch * 4 - 30), Image.NEAREST)
        x = cx + (n % 3) * (cw * 4 - 18); y = cy + 34 + (n // 3) * (ch * 4 - 22)
        sheet.alpha_composite(crop, (x, y))
        d.text((x + 4, y + 2), label[:2], font=f, fill=C("ffffff"), stroke_width=2, stroke_fill=C("000000"))
    sheet.save(f"{OUT}/floor-ideas-2-overview.png")
    print("ok")


if __name__ == '__main__':
    main()
