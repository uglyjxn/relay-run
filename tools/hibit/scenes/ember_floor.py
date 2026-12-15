"""0.42: the Emberbrook Last Stand floor bake (like stand_floor.py): emberbrook_ls without the keep sprite (the game
draws the keep), the keep's glow kept as a free light, dusk without motes or rays."""
import os, importlib.util
HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location('ember_base', os.path.join(HERE, 'emberbrook_ls.py'))
_b = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(_b)
for _k in dir(_b):
    if not _k.startswith('__'):
        globals()[_k] = getattr(_b, _k)
_core = [it for it in _b.ITEMS if it[0] == 'core'][0]
_kl = _b.KINDS['core'][5].get('light', {})
ITEMS = [it for it in _b.ITEMS if it[0] != 'core']
LIGHTS = [dict(x=_core[1], y=_core[2] + _kl.get('dy', 0), color=_kl.get('color'), energy=_kl.get('energy', 1.0),
               radius=_kl.get('radius', 150))]
ENV = dict(_b.ENV)
ENV['bake'] = dict(_b.ENV['dusk'], motes='#00000000', rays=False)

# 0.44: the zoomed-out Last Stand view needs a bigger floor (HB_PAD=0 bakes the old 854 x 480 one). The middle is the
# original ground (painted and settled at 854 x 480 as before, then pasted in); the new border gets the same grass and
# roads, the river runs on to the top and bottom edges, and maples, bushes and rocks fill the rest.
if os.environ.get('HB_PAD', '1') == '1':
    import sys as _sys
    import numpy as _np
    from PIL import Image as _Image
    _sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import stand_pad, ground2 as _g2, pix as _pix
    W, H = 854, 480
    _W0, _H0 = 854, 480
    GROUND2 = _b.GROUND2
    HAS_WATER = True
    _G_IN = dict(_b.GROUND2)
    _trees = sorted(k for k in KINDS if k.startswith('t') and '_' in k)
    _FILL = [(k, 6.0 / max(1, len(_trees)), 14) for k in _trees] + [('b%d' % i, 1.0, 6) for i in range(4)] \
        + [('rock%d' % i, 0.5, 8) for i in range(4)] + [('pumpkins', 0.4, 4), ('fence', 0.3, 10)]
    _walk_env = os.environ.pop('HB_WALK', '')
    stand_pad.pad(globals(), _FILL, seed=43)
    PX, PY = stand_pad.PX, stand_pad.PY

    def ground_post(g):
        NH, NW = g['albedo'].shape[:2]
        gi = _g2.paint(_G_IN)
        if _walk_env:
            os.environ['HB_WALK'] = '/tmp/_ember_walk_in.png'
        _b.ground_post(gi)
        if _walk_env:
            os.environ.pop('HB_WALK')
        # the river in the border (same bands as emberbrook_ls, its centre line held past the old top / bottom)
        Yp, Xp = _np.mgrid[:NH, :NW]
        mid = _np.interp(Yp - PY, [0, 88, 157, 191, 249, 324, 388, 480], [130, 145, 185, 173, 173, 112, 102, 172])
        dist = abs(Xp - PX - mid) + _pix.noise(NH, NW, 17, 84, 3) * 18
        outer = _np.ones((NH, NW), bool)
        outer[PY:PY + _H0, PX:PX + _W0] = False
        a = g['albedo']
        for limit, col in [(50, '#683347'), (46, '#354064'), (41, '#89e0c3'), (38, '#39aba4'), (30, '#207994'), (18, '#275884')]:
            a[outer & (dist < limit)] = _Image.new('RGB', (1, 1), col).getpixel((0, 0))
        g['height'][outer & (dist < 46)] = 0
        for k in ('albedo', 'height', 'lab'):
            src = _np.asarray(gi[k])
            g[k][PY:PY + _H0, PX:PX + _W0] = src
        if _walk_env:
            wi = _np.asarray(_Image.open('/tmp/_ember_walk_in.png').convert('L'))
            walk = _np.where(dist < 41, 0, 255).astype(_np.uint8)
            walk[~outer] = 255
            walk[PY:PY + _H0, PX:PX + _W0] = wi
            _Image.fromarray(walk).save(_walk_env)
