"""0.41: turn a baked Last Stand floor (stand_floor.py scene, Godot frame) into the game's floor files.
Usage: python3 make_floor.py SCENE_DIR FRAME.png FLOOR REPO
Writes art/floors/<FLOOR>_base.png (the frame at x2), _lamps.png (empty: the light is baked) and _build.png (2 world
units per px: prop footprints are not build ground).
0.44: the frame can be any size (the padded 1068 x 600 floors cover the zoomed-out view). The floor's world rect is
art px x 0.75 from OFF (env, the world position of the frame's top-left, default 0,0; padded floors: -80.25,-45), which
goes into the arena table as "floor_rect". Lanes come from make_walk.py (all Last Stand maps pathfind since 0.44)."""
import sys, json, os
import numpy as np
from PIL import Image, ImageDraw
SCENE, FRAME, FLOOR, REPO = sys.argv[1:5]
K = 0.75                                    # world units per art px
OFF = tuple(float(v) for v in os.environ.get('OFF', '0,0').split(','))
js = json.load(open(f'{SCENE}/scene.json'))
fr = Image.open(FRAME).convert('RGB')
FW, FH = fr.size
base = fr.resize((FW * 2, FH * 2), Image.NEAREST)
if (FW, FH) == (854, 480):
    base = base.crop((0, 0, 1707, 960))     # the old one-screen floors
dst = f'{REPO}/art/floors'
base.save(f'{dst}/{FLOOR}_base.png')
Image.new('RGBA', base.size, (0, 0, 0, 0)).save(f'{dst}/{FLOOR}_lamps.png')
MW, MH = int(round(FW * K / 2)), int(round(FH * K / 2))
bm = Image.new('L', (MW, MH), 255)
d = ImageDraw.Draw(bm)
for it in js['items']:
    s = js['sprites'][it['key']]
    x, y = it['x'] * K, it['y'] * K
    w = s['w'] * K
    rx = max(5.0, w * (0.42 if w > 20 else 0.6)); ry = max(4.0, min(w * 0.24, 16.0))
    d.ellipse([(x - rx) / 2, (y - ry * 1.4) / 2, (x + rx) / 2, (y + ry * 0.6) / 2], fill=0)
bm.save(f'{dst}/{FLOOR}_build.png')
print('floor', base.size, 'build', bm.size, 'floor_rect', [OFF[0], OFF[1], FW * K, FH * K])
