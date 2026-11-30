"""Write the in-game Old Town Square floor layers (640x360, 1x):
town_base.png (daylight floor, no chevrons: the game animates those),
town_lamps.png (lamp light pools + lit bulbs + light on road and spots, drawn with alpha = lamp amount),
town_lanterns.png (lantern strings + warm light under the stalls).
The game tints town_base with the step colour from data/arena.tres. Usage: python3 make_floor_layers.py <out_dir>"""
import math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw
from floors3 import C, W, H, SPOTS, lane_rects, free
from town_variants import BASE, floor, LAMPS, STALLS

OUT = sys.argv[1]
base = floor(dict(BASE), chev=False)
base.save(f"{OUT}/town_base.png")

lamps = Image.new("RGBA", (W, H), (0, 0, 0, 0))
g = ImageDraw.Draw(lamps)
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0)); gg = ImageDraw.Draw(glow)
for x, y in LAMPS:
    if not free(x, y, 6, 18):
        continue
    for r, a in [(34, 26), (24, 34), (14, 48)]:
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(layer).ellipse((x - r, y - r * .7, x + r, y + r * .7), fill=(255, 190, 90, a))
        glow = Image.alpha_composite(glow, layer)
lift = Image.new("RGBA", (W, H), (0, 0, 0, 0)); ld = ImageDraw.Draw(lift)
for r in lane_rects(20):
    ld.rectangle(r, fill=(255, 190, 130, 46))
for x, y in SPOTS:
    ld.ellipse((x - 15, y - 12, x + 15, y + 10), fill=(255, 220, 170, 40))
lamps = Image.alpha_composite(glow, lift)
d = ImageDraw.Draw(lamps)
for x, y in LAMPS:
    if free(x, y, 6, 18):
        d.rectangle((x - 2, y - 17, x + 2, y - 14), fill=C("fff4c0") + (255,))
lamps.save(f"{OUT}/town_lamps.png")

lan = Image.new("RGBA", (W, H), (0, 0, 0, 0))
for x, y, _ in STALLS:
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse((x - 10, y - 4, x + 54, y + 34), fill=(255, 170, 90, 40))
    lan = Image.alpha_composite(lan, layer)
d = ImageDraw.Draw(lan)
for (ax, ay), (bx, by) in [((0, 30), (250, 34)), ((310, 34), (515, 30)), ((570, 30), (640, 36)),
                           ((0, 330), (120, 326)), ((470, 330), (575, 334))]:
    n = int(math.dist((ax, ay), (bx, by)) // 14)
    pts = [(ax + (bx - ax) * t / n, ay + (by - ay) * t / n + 5 * math.sin(math.pi * t / n)) for t in range(n + 1)]
    d.line(pts, fill=C("1a1620") + (255,))
    for k, (px, py) in enumerate(pts[1:-1]):
        d.rectangle((px - 1, py + 1, px + 2, py + 4), fill=C(["ff9a5a", "ffd84a", "f0a0c0"][k % 3]) + (255,))
        d.point((px, py + 2), fill=C("fff4c0") + (255,))
lan.save(f"{OUT}/town_lanterns.png")
print("ok")
