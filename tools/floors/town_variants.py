"""Old Town Square variations (lighter to darker). Usage: python3 town_variants.py <out_dir>"""
import math, random, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont, ImageChops
from floors3 import (C, W, H, TOP, BOT, SPOTS, CORE, FONTB, lane_fill, lane_rects, chevrons, free,
                     overlay, shadow, actors, hud)

OUT = sys.argv[1]

BASE = dict(pave=["b8a890", "b0a088", "c0b098"], grout="98887a", hi="d0c4ac",
            brick_edge="4a2a24", brick="a04a36", brick_hi="c0603e", brick_lo="7a3628", chev="f4e0c0",
            rim="d0c8c0", rim_lo="5a5060", rim_hi="f4f4f0", hedge="3e7a3a", soil="5a3e2a",
            grade=None, lamps=False, lanterns=False, puddles=False, zone=40)

VARIANTS = [
    ("T1_noon", "T1  Noon (original)", {}),
    ("T2_golden_hour", "T2  Golden hour", dict(grade=(255, 214, 168), zone=44)),
    ("T3_after_rain", "T3  After the rain", dict(pave=["8e8a88", "86827e", "96928e"], grout="6a6670", hi="aaa6a4",
                                                  brick="8a3e30", brick_hi="a4503a", brick_lo="642a22",
                                                  rim="a8a4a4", puddles=True, grade=(214, 222, 240), zone=50)),
    ("T4_slate_quarter", "T4  Slate quarter", dict(pave=["6e7280", "686c7a", "767a88"], grout="4e5262", hi="8a8e9c",
                                                   brick_edge="2e1a1e", brick="8a3a2e", brick_hi="a84a36", brick_lo="5e2622",
                                                   rim="9a98a4", rim_lo="2e2a3a", hedge="2f6a34", chev="f4d8b0", zone=52)),
    ("T5_dusk", "T5  Dusk, lamps lit", dict(grade=(150, 140, 196), lamps=True, chev="ffe8b0", zone=60)),
    ("T6_night_market", "T6  Night market", dict(pave=["6e7280", "686c7a", "767a88"], grout="4e5262", hi="8a8e9c",
                                                 brick_edge="2e1a1e", brick="8a3a2e", brick_hi="a84a36", brick_lo="5e2622",
                                                 rim="9a98a4", rim_lo="2e2a3a", chev="ffe8b0",
                                                 grade=(96, 104, 156), lamps=True, lanterns=True, zone=70)),
]

LAMPS = [(150, 40), (380, 98), (580, 250), (30, 210), (600, 330), (340, 330), (220, 330), (520, 190)]
STALLS = [(256, TOP, ("c0503a", "f4f4f0")), (520, TOP, ("4a7ac8", "f4f4f0")),
          (580, BOT - 14, ("6fa04a", "f4ead0")), (6, BOT - 26, ("c8a050", "f4f4f0"))]


def floor(P, chev=True):
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    rnd = random.Random(61)
    d.rectangle((0, 0, W, H), fill=C(P["pave"][0]))
    for y in range(TOP - 8, BOT, 16):
        off = (y // 16) % 2 * 8
        for x in range(-16 + off, W, 16):
            d.rectangle((x, y, x + 15, y + 15), fill=C(rnd.choice(P["pave"])))
            d.line([(x, y + 15), (x + 15, y + 15)], fill=C(P["grout"])); d.line([(x + 15, y), (x + 15, y + 15)], fill=C(P["grout"]))
            d.line([(x, y), (x + 14, y)], fill=C(P["hi"]))
    if P["puddles"]:
        for x, y, w, h in [(30, 290, 34, 10), (250, 100, 28, 8), (590, 180, 30, 9), (390, 312, 26, 7), (470, 60, 22, 7), (150, 190, 18, 6)]:
            if free(x, y, 6, 20):
                d.ellipse((x - w // 2, y - h // 2, x + w // 2, y + h // 2), fill=C("4e5a70"))
                d.ellipse((x - w // 2 + 2, y - h // 2 + 1, x + w // 2 - 4, y + h // 2 - 2), fill=C("6a7a98"))
                d.line([(x - w // 4, y - 1), (x + w // 6, y - 1)], fill=C("c8d8f0"))
    for x, y, cols in STALLS:
        shadow(img, (x + 22, y + 16), 24, 4, 90)
        for k in range(0, 44, 6):
            d.rectangle((x + k, y, x + k + 5, y + 12), fill=C(cols[(k // 6) % 2]))
        d.line([(x, y + 12), (x + 44, y + 12)], fill=C("4a2e1a"))
        for k in range(0, 44, 6):
            d.ellipse((x + k, y + 11, x + k + 5, y + 14), fill=C(cols[(k // 6) % 2]))
    for x, y in [(600, 120), (30, 120), (560, 200)]:
        if free(x, y, 6, 18):
            shadow(img, (x, y + 6), 6, 2, 90)
            d.ellipse((x - 5, y - 6, x + 5, y + 6), fill=C("8a5a32"))
            d.line([(x - 5, y - 2), (x + 5, y - 2)], fill=C("3a3448")); d.line([(x - 5, y + 2), (x + 5, y + 2)], fill=C("3a3448"))
            d.ellipse((x - 4, y - 7, x + 4, y - 4), fill=C("c08a52"))
    lane_fill(d, 24, C(P["brick_edge"]))
    lane_fill(d, 20, C(P["brick"]))
    for r in lane_rects(20):
        x0, y0, x1, y1 = r
        for yy in range(y0, y1, 4):
            off = (yy // 4) % 2 * 4
            for xx in range(x0 - off, x1, 8):
                d.line([(max(xx, x0), yy), (min(xx + 7, x1), yy)], fill=C(P["brick_hi"]))
                if x0 <= xx <= x1:
                    d.line([(xx, yy), (xx, min(yy + 3, y1))], fill=C(P["brick_lo"]))
    for x, y in SPOTS:
        shadow(img, (x, y + 9), 14, 3, 80)
        d.ellipse((x - 14, y - 9, x + 14, y + 11), fill=C(P["rim_lo"]))
        d.ellipse((x - 14, y - 11, x + 14, y + 9), fill=C(P["rim"]))
        d.ellipse((x - 11, y - 9, x + 11, y + 6), fill=C(P["hedge"]))
        d.ellipse((x - 8, y - 7, x + 8, y + 3), fill=C(P["soil"]))
        d.arc((x - 14, y - 11, x + 14, y + 9), 190, 340, fill=C(P["rim_hi"]))
    # lamp posts (drawn in all variants, lit only at dusk/night)
    for x, y in LAMPS:
        if not free(x, y, 6, 18):
            continue
        shadow(img, (x, y + 2), 4, 2, 90)
        d.rectangle((x - 1, y - 14, x + 1, y + 1), fill=C("2a2630"))
        d.rectangle((x - 3, y - 18, x + 3, y - 13), fill=C("2a2630"))
        d.rectangle((x - 2, y - 17, x + 2, y - 14), fill=C("fff0b0") if P["lamps"] else C("8a8a98"))
    if P["grade"]:
        img = ImageChops.multiply(img, Image.new("RGBA", (W, H), P["grade"] + (255,)))
        d = ImageDraw.Draw(img)
    if P["lamps"]:
        glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        g = ImageDraw.Draw(glow)
        for x, y in LAMPS:
            if not free(x, y, 6, 18):
                continue
            for r, a in [(34, 26), (24, 34), (14, 48)]:
                g.ellipse((x - r, y - r * .7, x + r, y + r * .7), fill=(255, 190, 90, a))
        # the road and build spots catch the lamplight, so they stay the clearest shapes after dark
        for r in lane_rects(20):
            g.rectangle(r, fill=(255, 190, 130, 46))
        for x, y in SPOTS:
            g.ellipse((x - 15, y - 12, x + 15, y + 10), fill=(255, 220, 170, 40))
        img = Image.alpha_composite(img, glow)
        d = ImageDraw.Draw(img)
        for x, y in LAMPS:
            if free(x, y, 6, 18):
                d.rectangle((x - 2, y - 17, x + 2, y - 14), fill=C("fff4c0"))
    if P["lanterns"]:
        # strings of paper lanterns across the stall rows + warm pools under the stalls
        glow = Image.new("RGBA", (W, H), (0, 0, 0, 0)); g = ImageDraw.Draw(glow)
        for x, y, _ in STALLS:
            g.ellipse((x - 10, y - 4, x + 54, y + 34), fill=(255, 170, 90, 40))
        img = Image.alpha_composite(img, glow); d = ImageDraw.Draw(img)
        for (ax, ay), (bx, by) in [((0, 30), (250, 34)), ((310, 34), (515, 30)), ((570, 30), (640, 36)),
                                   ((0, 330), (120, 326)), ((470, 330), (575, 334))]:
            n = int(math.dist((ax, ay), (bx, by)) // 14)
            pts = [(ax + (bx - ax) * t / n, ay + (by - ay) * t / n + 5 * math.sin(math.pi * t / n)) for t in range(n + 1)]
            d.line(pts, fill=C("1a1620"))
            for k, (px, py) in enumerate(pts[1:-1]):
                col = ["ff9a5a", "ffd84a", "f0a0c0"][k % 3]
                d.rectangle((px - 1, py + 1, px + 2, py + 4), fill=C(col))
                d.point((px, py + 2), fill=C("fff4c0"))
    if chev:
        chevrons(d, C(P["chev"]))
    return img


def main():
    singles = []
    for key, label, over in VARIANTS:
        P = dict(BASE); P.update(over)
        img = floor(P)
        actors(img, P["zone"])
        hud(img)
        img.resize((W * 2, H * 2), Image.NEAREST).save(f"{OUT}/{key}.png")
        singles.append((label, img))
    f = ImageFont.truetype(FONTB, 22)
    sheet = Image.new("RGBA", (2 * (W * 2) + 60, 3 * (H * 2 + 50) + 20), C("15121a") + (255,))
    d = ImageDraw.Draw(sheet)
    for n, (label, img) in enumerate(singles):
        cx, cy = 20 + (n % 2) * (W * 2 + 20), 20 + (n // 2) * (H * 2 + 50)
        d.text((cx, cy), label, font=f, fill=C("ffd84a"))
        sheet.alpha_composite(img.resize((W * 2, H * 2), Image.NEAREST), (cx, cy + 34))
    sheet.save(f"{OUT}/old-town-variants-overview.png")
    print("ok")


if __name__ == "__main__":
    main()
