"""Copy the hd2 atlases + floors into the repo, add white flash atlases, .import stubs and scripts/hd2_meta.gd."""
import sys, os, json, shutil
import numpy as np
from PIL import Image
SRC, REPO = sys.argv[1], sys.argv[2]
FLOORS = sys.argv[3] if len(sys.argv) > 3 else None
dst = f'{REPO}/art/hd2'; os.makedirs(dst, exist_ok=True)
STUB = '[remap]\n\nimporter="image"\ntype="Image"\n'
def stub(path):
    if not os.path.exists(path + '.import'):
        open(path + '.import', 'w').write(STUB)
meta = json.load(open(f'{SRC}/meta.json'))
for key in meta:
    im = Image.open(f'{SRC}/{key}.png').convert('RGBA')
    im.save(f'{dst}/{key}.png', optimize=True)
    a = np.array(im)[..., 3] > 127
    w = np.zeros(a.shape + (4,), np.uint8); w[a] = 255
    Image.fromarray(w, 'RGBA').save(f'{dst}/{key}_w.png', optimize=True)
    stub(f'{dst}/{key}.png'); stub(f'{dst}/{key}_w.png')
def gd(v):
    if isinstance(v, dict):
        return '{' + ', '.join(f'"{k}": {gd(x)}' for k, x in sorted(v.items())) + '}'
    if isinstance(v, (list, tuple)):
        return '[' + ', '.join(gd(x) for x in v) + ']'
    if isinstance(v, str):
        return f'"{v}"'
    if isinstance(v, float):
        return repr(round(v, 3))
    return repr(v)
lines = ['class_name Hd2Meta', '## 0.24 style-B art: atlas layout of every res://art/hd2/<key>.png (written by tools/art_b/install_game.py).',
         '## w, h = cell size in texels (0.375 world each); foot = model origin (feet / tower base centre) inside a cell;',
         '## units: rows = dirs, cols = walk frames (+ dash); aim: cols = 32 aim steps (0 = right, clockwise), rows = reload frames;',
         '## swing: cols = bell swing angles; frames: C.D.S. dispense; pivot / muzzle / orb in cell texels.', '',
         'const META: Dictionary = {']
for k in sorted(meta):
    lines.append(f'\t"{k}": {gd(meta[k])},')
# 0.25: keep the entries of atlases not rebuilt this time (build_game.py OUT <keys> renders only some)
old = f'{REPO}/scripts/hd2_meta.gd'
if os.path.exists(old):
    have = set(meta)
    for ln in open(old).read().splitlines():
        s = ln.strip()
        if s.startswith('"') and '": {' in s and s.split('"')[1] not in have:
            lines.append(ln)
    head, body = lines[:7], sorted(lines[7:], key=lambda s: s.strip().split('"')[1])
    lines = head + body
lines.append('}')
open(f'{REPO}/scripts/hd2_meta.gd', 'w').write('\n'.join(lines) + '\n')
if FLOORS:
    for f in ('town2_base', 'town2_lamps', 'pass_base', 'pass_lamps'):
        p = f'{REPO}/art/floors/{f}.png'
        shutil.copy(f'{FLOORS}/{f}.png', p); stub(p)
print('installed', len(meta), 'atlases')
