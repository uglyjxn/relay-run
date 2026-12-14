"""Build a hi-bit mock-up scene for the Godot renderer (tools/hibit/godot).
Usage: python3 build_scene.py SCENE_MODULE OUTDIR [look]
SCENE_MODULE (scenes/<name>.py) defines GROUND (ground.paint spec), ITEMS [(key, x, y), ...] with x, y = foot position
in art px, KINDS {key: (model fn, mats, scale, yaw, canvas, extra)} and LIGHTS / ENV for Godot.
Writes OUTDIR/ground.png + ground_n.png, OUTDIR/spr/<key>.png (+ _n normal map, _e emission mask), OUTDIR/scene.json."""
import sys, os, json, importlib.util
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b'), os.path.join(HERE, '..', 'mapmaker')]
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from sdf import deg
from hibit import shade_hb, crop, render_ss
import ground as G

_MOD = None


def load(path):
    spec = importlib.util.spec_from_file_location('scene_mod', path)
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    return m


def _render(args):
    path, key, look, out = args
    mod = load(path)
    fn, mats, sc, yaw, S, ex = mod.KINDS[key]
    anchor = ex.get('anchor', (0.5, 0.82))
    b = render_ss(fn(), S, S, yaw=deg(yaw), anchor=anchor, scale=sc, ss=ex.get('ss', 3))
    a, n, e = shade_hb(b, mats, ex.get('look', look), flat_for_lights=ex.get('flat', False))
    (a, n, e), box = crop(a, n, e)
    a.save(f'{out}/spr/{key}.png'); n.save(f'{out}/spr/{key}_n.png')
    g = np.array(a).copy(); g[..., 3] = np.where(np.array(e) > 0, 255, 0)
    Image.fromarray(g, 'RGBA').save(f'{out}/spr/{key}_g.png')     # emissive pixels only, drawn unshaded in Godot
    foot = (S * anchor[0] - box[0], S * anchor[1] - box[1])
    from scipy import ndimage as ndi
    lab, n_ = ndi.label(np.array(e) > 0)
    pts = [[float(c[1]), float(c[0])] for c in ndi.center_of_mass(lab > 0, lab, range(1, n_ + 1))] if n_ else []
    return key, dict(w=a.width, h=a.height, fx=foot[0], fy=foot[1], emit=bool(n_), glow=pts)


def build(path, out, look='east', workers=4):
    mod = load(path)
    os.makedirs(f'{out}/spr', exist_ok=True)
    g = G.paint(mod.GROUND, look)
    if hasattr(mod, 'ground_post'):
        mod.ground_post(g)
    if 'rgba' in g:
        Image.fromarray(g['rgba'], 'RGBA').save(f'{out}/ground.png')
    else:
        Image.fromarray(g['albedo']).save(f'{out}/ground.png')
    clouds = []
    for i, (seed, w, h, x, y) in enumerate(getattr(mod, 'CLOUDS', [])):
        import props_hb as PH
        PH.cloud_sprite(seed, w, h).save(f'{out}/spr/cloud{i}.png')
        clouds.append(dict(tex=f'cloud{i}', x=x, y=y, w=w, h=h))
    nrm = G.normal_from_height(g['height'], mod.GROUND.get('normal_strength', 1.0))
    Image.fromarray(nrm).save(f'{out}/ground_n.png')
    keys = sorted({it[0] for it in mod.ITEMS})
    with ProcessPoolExecutor(workers) as ex:
        res = dict(ex.map(_render, [(path, k, look, out) for k in keys]))
    items = []
    for it in mod.ITEMS:
        key, x, y = it[:3]
        opt = it[3] if len(it) > 3 else {}
        items.append(dict(key=key, x=x, y=y, flip=opt.get('flip', False), shadow=opt.get('shadow', True),
                          light=opt.get('light', mod.KINDS[key][5].get('light')), z=opt.get('z', 0)))
    json.dump(dict(clouds=clouds, size=mod.GROUND['size'], sprites=res, items=items, env=mod.ENV, lights=getattr(mod, 'LIGHTS', [])),
              open(f'{out}/scene.json', 'w'), indent=1)
    print('scene', out, len(items), 'items', len(keys), 'sprites')


if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else 'east')
