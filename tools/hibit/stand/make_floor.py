"""0.41: turn a baked Last Stand floor (stand_floor.py scene, Godot frame) into the game's floor files and the
lane / build data. Usage: python3 make_floor.py SCENE_DIR FRAME.png FLOOR REPO
Writes art/floors/<FLOOR>_base.png (1707x960), _lamps.png (empty: the light is baked), _build.png (320x180: prop
footprints are not build ground) and prints stand.lane_ok (radial lanes whose road from the screen edge to the keep
passes no prop, so a foe never walks over a baked house) for the arena table."""
import sys, json, os
import numpy as np
from PIL import Image, ImageDraw
SCENE, FRAME, FLOOR, REPO = sys.argv[1:5]
CORE = tuple(float(v) for v in os.environ.get('CORE', '323.25,228').split(','))
K = 0.75                                    # world units per art px
js = json.load(open(f'{SCENE}/scene.json'))
fr = Image.open(FRAME).convert('RGB')
base = fr.resize((fr.width * 2, fr.height * 2), Image.NEAREST).crop((0, 0, 1707, 960))
dst = f'{REPO}/art/floors'
base.save(f'{dst}/{FLOOR}_base.png')
Image.new('RGBA', (1707, 960), (0, 0, 0, 0)).save(f'{dst}/{FLOOR}_lamps.png')
# build mask (320 x 180 = 2 world units per px)
bm = Image.new('L', (320, 180), 255)
d = ImageDraw.Draw(bm)
boxes = []
for it in js['items']:
    s = js['sprites'][it['key']]
    x, y = it['x'] * K, it['y'] * K
    w, h = s['w'] * K, s['h'] * K
    rx = max(5.0, w * (0.42 if w > 20 else 0.6)); ry = max(4.0, min(w * 0.24, 16.0))
    d.ellipse([(x - rx) / 2, (y - ry * 1.4) / 2, (x + rx) / 2, (y + ry * 0.6) / 2], fill=0)
    fx = s['fx'] * K
    x0 = x - (w - fx if it['flip'] else fx)
    # only big, tall props hide a foe walking behind them (lamps, banners, the road arch, low clutter are walked past)
    if h > 22 and w > 12 and it['key'] not in ('lamp', 'banner', 'arch', 'signpost', 'brazier'):
        boxes.append((x0 - 3, y - s['fy'] * K - 3, x0 + w + 3, y + 4))
bm.save(f'{dst}/{FLOOR}_build.png')
# lanes: 64 rays from the keep to the screen edge (as Balance.stand_lanes)
ok = []
for i in range(64):
    a = 2 * np.pi * i / 64
    dx, dy = np.cos(a), np.sin(a)
    bad = False
    for t in np.arange(40, 800, 3):
        px, py = CORE[0] + dx * t, CORE[1] + dy * t
        if px < -14 or py < -14 or px > 654 or py > 374:
            break
        if any(b[0] < px < b[2] and b[1] < py < b[3] for b in boxes):
            bad = True; break
    if not bad:
        ok.append(i)
print(json.dumps(ok), len(ok))
