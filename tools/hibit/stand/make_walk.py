"""0.42: the walk map of a Last Stand floor for foe pathfinding (Stand flow field).
Usage: python3 make_walk.py SCENE_DIR WATER.png FLOOR REPO [ROAD.png]
WATER.png = the scene's art-px mask (white = ground, black = water; the scene writes it with HB_WALK).
Run after make_floor.py. Writes art/floors/<FLOOR>_walk.png (2 world units per px, the floor's size): white = walkable.
Water and the footprints of big baked props (houses, trees, rocks) are blocked; lamps, banners, fences, signs and low
clutter are walked past. 0.44: ROAD.png (the scene's HB_ROAD mask) becomes <FLOOR>_road.png (foes prefer roads), and
the floor may be padded: OFF (env) = the floor's world top-left, VIEW (env, x,y,w,h) = the camera view whose edges the
spawn rays leave, CORE (env) = the keep's foot in world units."""
import sys, json, os, math
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
SCENE, WATER, FLOOR, REPO = sys.argv[1:5]
ROAD = sys.argv[5] if len(sys.argv) > 5 else ''
K = 0.75
OFF = tuple(float(v) for v in os.environ.get('OFF', '0,0').split(','))
VIEW = tuple(float(v) for v in os.environ.get('VIEW', '0,0,640,360').split(','))
cx, cy = (float(v) for v in os.environ.get('CORE', '323.25,228').split(','))
js = json.load(open(f'{SCENE}/scene.json'))
wimg = Image.open(WATER).convert('L')
MW, MH = int(round(wimg.width * K / 2)), int(round(wimg.height * K / 2))
w = wimg.resize((MW, MH), Image.BOX)
walk = Image.fromarray(np.where(np.asarray(w) > 160, 255, 0).astype(np.uint8))
d = ImageDraw.Draw(walk)
for it in js['items']:
    s = js['sprites'][it['key']]
    key = it['key'].rstrip('0123456789')
    if s['h'] * K <= 22 or s['w'] * K <= 12 or key in ('lamp', 'banner', 'flag', 'sign', 'post', 'fence', 'arch', 'signpost', 'ifence'):
        continue
    x, y = it['x'] * K, it['y'] * K
    rx = s['w'] * K * 0.36
    ry = min(s['w'] * K * 0.2, 12.0)
    d.ellipse([(x - rx) / 2, (y - ry * 1.3) / 2, (x + rx) / 2, (y + ry * 0.5) / 2], fill=0)
walk.save(f'{REPO}/art/floors/{FLOOR}_walk.png')
if ROAD:
    r = Image.open(ROAD).convert('L').resize((MW, MH), Image.BOX)
    Image.fromarray(np.where(np.asarray(r) > 100, 255, 0).astype(np.uint8)).save(f'{REPO}/art/floors/{FLOOR}_road.png')
# water is not build ground either: AND it into the build mask make_floor.py wrote
bp = f'{REPO}/art/floors/{FLOOR}_build.png'
bm = np.asarray(Image.open(bp).convert('L')).copy()
bm[np.asarray(w) <= 160] = 0
Image.fromarray(bm).save(bp)
A = np.asarray(walk) > 127
print('walkable', round(A.mean(), 3))
# lane_ok: the radial spawn rays (as Balance.stand_lanes) whose first walkable cell inside the view is connected to the keep
lab, _ = ndi.label(A)
def cell(px, py):
    return int(min(MW - 1, max(0, (px - OFF[0]) / 2))), int(min(MH - 1, max(0, (py - OFF[1]) / 2)))
kx, ky = cell(cx, cy)
keep = lab[ky, kx]
x0, y0, x1, y1 = VIEW[0], VIEW[1], VIEW[0] + VIEW[2], VIEW[1] + VIEW[3]
ok = []
for i in range(64):
    a = 2 * math.pi * i / 64
    dx, dy = math.cos(a), math.sin(a)
    tx = math.inf if abs(dx) < 1e-4 else ((x1 + 14 - cx) / dx if dx > 0 else (x0 - 14 - cx) / dx)
    ty = math.inf if abs(dy) < 1e-4 else ((y1 + 14 - cy) / dy if dy > 0 else (y0 - 14 - cy) / dy)
    t = min(tx, ty)
    good = False
    for back in range(0, 60, 2):
        gx, gy = cell(cx + dx * (t - 14 - back), cy + dy * (t - 14 - back))
        if A[gy, gx]:
            good = lab[gy, gx] == keep and back <= 24
            break
    if good:
        ok.append(i)
print('lane_ok', json.dumps(ok), len(ok))
