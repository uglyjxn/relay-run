"""Mock-up A 'Hearthwick' (Eastward-like): a lived-in hamlet square round the keep; roads in from every side,
cottages, trees and clutter at the edges, a calm cobbled middle."""
import sys, os
import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b'), os.path.join(HERE, '..', 'mapmaker')]
import props_hb as PH, props as P, props_lush as PL
import build_game as B, models8 as M8, models3 as T, dark_stand as D, models as A, models2 as M2
from sdf import deg

W, H = 854, 480
CX, CY = 427, 262
import models_hb as MH
MH.patch()
ZOOM = 1.35          # round 2: closer, Eastward-like camera (the edges of this layout fall outside the view)
LIT = True           # dusk and night: windows lit


def dk(m, f=0.86):
    """darken a palette (round 2: 'a little darker')"""
    out = {}
    for k, v in m.items():
        if 'base' in v:
            h = v['base'].lstrip('#'); c = [int(h[i:i + 2], 16) for i in (0, 2, 4)]
            out[k] = dict(v, base='#%02x%02x%02x' % tuple(int(x * f) for x in c))
        else:
            out[k] = v
    return out


V = MH.mats_for(dk(PH.mats_village(lit=LIT))); VL = MH.mats_for(dk(PH.mats_village(lit=True)))
GROUND = dict(size=(W, H), seed=7,
    mats={'grass': dict(base='#66783e', spread=0.5), 'dirt': dict(base='#85705a', spread=0.45),
          'cobble': dict(base='#8a8478', spread=0.6), 'path': dict(base='#907860', spread=0.45)},
    kinds={'grass': 'grass', 'dirt': 'soil', 'cobble': 'cobble', 'path': 'soil'},
    height_order={'grass': 1},
    layers=[dict(mat='grass', shape=('rect', 0, 0, W, H), ragged=False),
            dict(mat='dirt', shape=('ellipse', (CX, CY), (215, 135)), warp=16),
            dict(mat='path', shape=('path', [(CX, CY), (CX + 10, 120), (CX - 6, -20)], 46), warp=7),
            dict(mat='path', shape=('path', [(CX, CY), (CX - 12, 400), (CX + 4, H + 20)], 46), warp=7),
            dict(mat='path', shape=('path', [(CX, CY), (180, CY + 14), (-20, CY + 4)], 46), warp=7),
            dict(mat='path', shape=('path', [(CX, CY), (690, CY - 10), (W + 20, CY - 2)], 46), warp=7),
            dict(mat='cobble', shape=('ellipse', (CX, CY + 4), (165, 98)), warp=5)],
    calm=(CX, CY), calm_r=(250, 150), tufts=0.014, flowers=0.005, cobble_size=7, normal_strength=1.1)

def tower(fn, **kw):
    return lambda: fn(**kw)

KINDS = {
    'cottage0': (PH.cottage(1), V, 3.0, -18, 200, dict(lightw=True)),
    'cottage1': (PH.cottage(2, sign=True), V, 3.0, 22, 200, dict(lightw=True)),
    'cottage2': (PH.cottage(3, width=14, depth=10, wall_h=10), V, 3.0, 8, 150, dict(lightw=True)),
    'cottage3': (PH.cottage(4, width=15, ivy=False), V, 3.0, -30, 150, dict(lightw=True)),
    'tree0': (PH.tree_hb(1, 1.15), PH.tree_greens(0), 2.4, 0, 170, {}),
    'tree1': (PH.tree_hb(3, 0.9, True), PH.tree_greens(1), 2.4, 0, 150, {}),
    'tree2': (PH.tree_hb(5, 1.3), PH.tree_greens(2), 2.4, 0, 180, {}),
    'bush0': (PH.bush_hb(2, 1.0, True), V, 1.8, 0, 70, {}),
    'bush1': (PH.bush_hb(5, 1.2), V, 1.8, 0, 70, {}),
    'lamp': (PH.lamppost(), VL, 1.7, 0, 80, dict(light=dict(color='#ffc46a', energy=1.3, radius=120, dy=-30, dx=6))),
    'well': (PH.well, V, 1.8, 20, 80, {}),
    'barrel': (P.barrel, V, 1.05, 0, 50, {}), 'crate': (P.crate, V, 1.05, 25, 50, {}),
    'sacks': (PH.sacks(2), V, 1.1, 0, 50, {}), 'fence': (PH.fence_run(4), V, 1.6, 0, 90, {}),
    'fence_v': (PH.fence_run(3), V, 1.6, 90, 90, {}), 'flowerbed': (PH.flowerbed(1), V, 1.6, 0, 60, {}),
    'banner': (PH.banner_pole(), V, 1.6, 30, 100, {}),
    'stall': (P.stall, dict(V, **P.stall_mats('#d8d0b8', '#4a7ab0')), 1.5, 0, 90, {}),
    'stall2': (P.stall, dict(V, **P.stall_mats('#e8dcc0', '#b0483a')), 1.5, -20, 90, {}),
    'signpost': (PL.signpost, V, 1.6, 20, 60, {}), 'haystack': (PL.haystack, V, 1.6, 0, 60, {}),
    'cart': (P.cart, dict(V, ore=dict(base='#c09a5a'), oreg=dict(base='#8aa050')), 1.4, 30, 80, {}),
    'keep': (MH.keep_hb, MH.keep_mats(dk(PH.keep_mats())), 1.1, 0, 260, dict(anchor=(0.5, 0.8), zoom=0.95, light=dict(color='#ffcf80', energy=0.7, radius=70, dy=-18))),
    # units / towers (same models as the game, new shading)
    'runner': (M8.chuddy_a, M8.CHUDDY8, 0.725, 25, 80, {}),
    'ballista': (tower(T.ballista, aim=deg(-35)), T.BALLISTA_MATS, 0.85, 0, 90, {}),
    'bell': (tower(T.bell), T.BELL_MATS, 0.85, 0, 90, {}),
    'mortar': (tower(T.mortar, aim=deg(30)), T.MORTAR_MATS, 0.85, 0, 90, {}),
    'coil': (tower(T.coil), T.COIL_MATS, 0.85, 0, 90, {}),
    'grunt': (B.WALKERS['grunt'][1], B.WALKERS['grunt'][2], 0.725, 90, 80, {}),
    'grunt2': (B.WALKERS['grunt'][1], B.WALKERS['grunt'][2], 0.725, 60, 80, {}),
    'heavy': (B.WALKERS['heavy'][1], B.WALKERS['heavy'][2], 0.725, 0, 90, {}),
    'hunter': (B.WALKERS['hunter'][1], B.WALKERS['hunter'][2], 0.725, -90, 80, {}),
    'mender': (B.WALKERS['mender'][1], B.WALKERS['mender'][2], 0.725, 180, 80, {}),
    'harrier': (lambda: A.harrier(0.3), A.HARRIER_MATS, 0.725, -60, 90, dict(anchor=(0.5, 0.9))),
}
ITEMS = [
    ('cottage0', 110, 150), ('cottage1', 748, 140), ('cottage2', 120, 455), ('cottage3', 735, 462),
    ('cottage2', 272, 62, dict(flip=True)), ('cottage0', 600, 70, dict(flip=True)),
    ('tree2', 22, 250), ('tree0', 838, 262), ('tree1', 210, 150), ('tree1', 650, 470, dict(flip=True)), ('tree0', 300, 478),
    ('tree1', 835, 60), ('tree0', 18, 70), ('tree2', 560, 478, dict(flip=True)),
    ('bush0', 180, 210), ('bush1', 690, 205), ('bush0', 240, 400), ('bush1', 610, 395), ('bush0', 520, 100), ('bush1', 350, 108),
    ('lamp', 285, 188), ('lamp', 575, 186), ('lamp', 282, 352), ('lamp', 578, 350),
    ('well', 205, 335), ('flowerbed', 655, 320), ('flowerbed', 380, 125),
    ('barrel', 178, 168), ('barrel', 190, 175), ('crate', 160, 182), ('sacks', 682, 160), ('crate', 790, 175), ('barrel', 805, 180),
    ('fence', 60, 225), ('fence', 795, 225), ('fence', 60, 300), ('fence', 790, 305), ('fence_v', 360, 455), ('fence_v', 500, 30),
    ('banner', 345, 205), ('banner', 515, 205, dict(flip=True)),
    ('stall', 222, 238), ('stall2', 640, 380), ('signpost', 478, 445), ('signpost', 100, 330, dict(flip=True)),
    ('haystack', 205, 440), ('haystack', 225, 452), ('cart', 760, 372), ('barrel', 612, 400), ('crate', 252, 222),
    ('keep', CX, CY + 18),
    ('runner', CX, CY + 18 - 47),
    ('ballista', 345, 262), ('bell', 520, 318), ('mortar', 512, 236), ('coil', 350, 330),
    ('grunt', 160, 268), ('grunt2', 188, 284), ('grunt', 138, 290), ('heavy', 436, 98), ('hunter', 708, 252),
    ('mender', 422, 405), ('harrier', 640, 130, dict(shadow=False)),
]
ENV = dict(
    dusk=dict(ambient='#857488', sun='#ff9a5a', sun_energy=0.6, sun_dir=[-0.85, -0.3], height=0.35, shadow_skew=[-0.9, 0.42],
              shadow_alpha=0.42, dapple=True, rays=True, fog=False, lamps=True, windows=True, motes='#ffc070',
              grade_lift=[0.035, 0.012, 0.06], grade_gain=[1.08, 0.97, 0.88], grade_sat=1.05, vignette=0.6),
    night=dict(ambient='#2c3150', sun='#7a90d0', sun_energy=0.3, sun_dir=[0.5, -0.6], height=0.6, shadow_skew=[0.4, 0.3],
               shadow_alpha=0.25, dapple=False, rays=False, fog=True, lamps=True, windows=True, motes='#d0ff80',
               grade_lift=[0.015, 0.02, 0.06], grade_gain=[0.98, 0.98, 1.08], grade_sat=0.95, vignette=0.65),
)
