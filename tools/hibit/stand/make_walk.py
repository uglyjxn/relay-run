"""0.42: the walk map of a Last Stand floor for foe pathfinding (Stand flow field).
Usage: python3 make_walk.py SCENE_DIR WATER.png FLOOR REPO
WATER.png = the scene's art-px mask (white = ground, black = water; the scene writes it with HB_WALK).
Run after make_floor.py. Writes art/floors/<FLOOR>_walk.png, 320 x 180 (2 world units per px): white = walkable. Water and the footprints of big
baked props (houses, trees, rocks) are blocked; lamps, banners, fences, signs and low clutter are walked past."""
import sys, json
import numpy as np
from PIL import Image, ImageDraw
SCENE, WATER, FLOOR, REPO = sys.argv[1:5]
K = 0.75
js = json.load(open(f'{SCENE}/scene.json'))
w = Image.open(WATER).convert('L').resize((320, 180), Image.BOX)
walk = Image.fromarray(np.where(np.asarray(w) > 160, 255, 0).astype(np.uint8))
d = ImageDraw.Draw(walk)
for it in js['items']:
    s = js['sprites'][it['key']]
    if s['h'] * K <= 22 or s['w'] * K <= 12 or it['key'] in ('lamp', 'banner', 'flag', 'sign', 'post', 'fence', 'arch', 'signpost'):
        continue
    x, y = it['x'] * K, it['y'] * K
    rx = s['w'] * K * 0.36
    ry = min(s['w'] * K * 0.2, 12.0)
    d.ellipse([(x - rx) / 2, (y - ry * 1.3) / 2, (x + rx) / 2, (y + ry * 0.5) / 2], fill=0)
walk.save(f'{REPO}/art/floors/{FLOOR}_walk.png')
# water is not build ground either: AND it into the build mask make_floor.py wrote
bp = f'{REPO}/art/floors/{FLOOR}_build.png'
bm = np.asarray(Image.open(bp).convert('L')).copy()
bm[np.asarray(w) <= 160] = 0
Image.fromarray(bm).save(bp)
a = np.asarray(walk) > 0
print('walkable', round(a.mean(), 3))
# lane_ok for a pathfinding map: the radial spawn points (as Balance.stand_lanes) whose edge cell is walkable and
# connected to the keep through walkable cells
from scipy import ndimage as ndi
import math
A = np.asarray(Image.open(f'{REPO}/art/floors/{FLOOR}_walk.png').convert('L')) > 127
lab, _ = ndi.label(A)
cx, cy = 323.25, 228.0
keep = lab[int(cy / 2), int(cx / 2)]
ok = []
for i in range(64):
    a = 2 * math.pi * i / 64
    dx, dy = math.cos(a), math.sin(a)
    tx = math.inf if abs(dx) < 1e-4 else ((654 - cx) / dx if dx > 0 else (-14 - cx) / dx)
    ty = math.inf if abs(dy) < 1e-4 else ((374 - cy) / dy if dy > 0 else (-14 - cy) / dy)
    t = min(tx, ty)
    # the first walkable cell inside the screen along the ray, from the edge inward
    good = False
    for back in range(0, 60, 2):
        px, py = cx + dx * (t - 14 - back), cy + dy * (t - 14 - back)
        gx, gy = int(min(319, max(0, px / 2))), int(min(179, max(0, py / 2)))
        if A[gy, gx]:
            good = lab[gy, gx] == keep and back <= 24
            break
    if good:
        ok.append(i)
print('lane_ok', json.dumps(ok), len(ok))
