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
    if mod.KINDS[key][0] == 'pix':                 # round 3: hand-pixel prop (final size, no 3D render)
        import pix
        _, fn, kw = mod.KINDS[key][:3]
        c, foot = fn(**kw)
        return key, pix.save(out, key, c, foot)
    fn, mats, sc, yaw, S, ex = mod.KINDS[key]
    Z = getattr(mod, 'ZOOM', 1.0) * ex.get('zoom', 1.0)
    S = int(S * Z) + 2
    anchor = ex.get('anchor', (0.5, 0.82))
    b = render_ss(fn(), S, S, yaw=deg(yaw), anchor=anchor, scale=sc * Z, ss=ex.get('ss', 3))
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


def zoom_spec(spec, Z):
    """scale a ground spec about the origin by Z (closer camera: the world grows, Godot shows the middle)"""
    import copy
    g = copy.deepcopy(spec)
    g['size'] = (int(spec['size'][0] * Z), int(spec['size'][1] * Z))
    def sc_shape(sh):
        k = sh[0]
        if k == 'ellipse':
            return ('ellipse', (sh[1][0] * Z, sh[1][1] * Z), (sh[2][0] * Z, sh[2][1] * Z))
        if k == 'path':
            return ('path', [(x * Z, y * Z) for x, y in sh[1]], sh[2] * Z)
        if k == 'rect':
            return ('rect',) + tuple(v * Z for v in sh[1:])
        return sh
    for L in g['layers']:
        L['shape'] = sc_shape(L['shape'])
        if 'warp' in L:
            L['warp'] *= Z
    for k in ('calm', 'calm_r'):
        if k in g:
            g[k] = (g[k][0] * Z, g[k][1] * Z)
    if 'cobble_size' in g:
        g['cobble_size'] *= Z
    return g


def build(path, out, look='east', workers=4):
    mod = load(path)
    Z = getattr(mod, 'ZOOM', 1.0)
    if Z != 1.0 and not hasattr(mod, 'GROUND2'):
        mod.GROUND = zoom_spec(mod.GROUND, Z)
    os.makedirs(f'{out}/spr', exist_ok=True)
    if hasattr(mod, 'GROUND2'):
        import ground2
        g = ground2.paint(mod.GROUND2)
        mod.GROUND = mod.GROUND2
    else:
        g = G.paint(mod.GROUND, look)
    if hasattr(mod, 'ground_post'):
        mod.ground_post(g)
    if 'rgba' in g:
        Image.fromarray(g['rgba'], 'RGBA').save(f'{out}/ground.png')
    else:
        Image.fromarray(g['albedo']).save(f'{out}/ground.png')
    if 'glow' in g:
        Image.fromarray(g['glow'], 'RGBA').save(f'{out}/ground_g.png')
    clouds = []
    for i, (seed, w, h, x, y) in enumerate(getattr(mod, 'CLOUDS', [])):
        import props_hb as PH
        PH.cloud_sprite(seed, w, h).save(f'{out}/spr/cloud{i}.png')
        clouds.append(dict(tex=f'cloud{i}', x=x * Z, y=y * Z, w=w, h=h))
    nrm = G.normal_from_height(g['height'], mod.GROUND.get('normal_strength', 1.0))
    Image.fromarray(nrm).save(f'{out}/ground_n.png')
    keys = sorted({it[0] for it in mod.ITEMS})
    old = {}
    if os.environ.get('HB_KEEP') == '1' and os.path.exists(f'{out}/scene.json'):   # reuse sprites already rendered
        old = json.load(open(f'{out}/scene.json'))['sprites']
    todo = [k for k in keys if k not in old]
    with ProcessPoolExecutor(workers) as ex:
        res = dict(ex.map(_render, [(path, k, look, out) for k in todo]))
    res.update({k: old[k] for k in keys if k in old})
    items = []
    for it in mod.ITEMS:
        key, x, y = it[:3]
        x, y = x * Z, y * Z
        opt = it[3] if len(it) > 3 else {}
        L = opt.get('light', mod.KINDS[key][5].get('light'))
        if L:
            L = dict(L); L['radius'] = L['radius'] * Z; L['dy'] = L.get('dy', 0) * Z; L['dx'] = L.get('dx', 0) * Z
        items.append(dict(key=key, x=x, y=y, flip=opt.get('flip', False), shadow=opt.get('shadow', True),
                          light=L, z=opt.get('z', 0)))
    json.dump(dict(ground_glow=[list(map(int, p)) for p in g.get('glow_pts', [])], zoom=Z, view=[854, 480], clouds=clouds, size=mod.GROUND['size'], sprites=res, items=items, env=mod.ENV, lights=getattr(mod, 'LIGHTS', [])),
              open(f'{out}/scene.json', 'w'), indent=1)
    print('scene', out, len(items), 'items', len(keys), 'sprites')


if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else 'east')
