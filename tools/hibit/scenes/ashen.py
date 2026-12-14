"""Round 2 mock-up B 'Ashen Court' (Eastward drawing, Hades tone): the keep in the walled courtyard of a fallen citadel.
Dark flagstones split by glowing ember seams, braziers, winged statues, broken walls with gaps on all four sides."""
import sys, os
import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b'), os.path.join(HERE, '..', 'mapmaker')]
import props_hb as PH, props as P, props_lush as PL, props_dark as PD
import models_hb as MH
MH.patch()
import build_game as B, models8 as M8, models3 as T, models as A, models2 as M2
from sdf import deg
import ground as G

ZOOM = 1.35
W, H = 854, 480
CX, CY = 427, 262
ST = {'stone': dict(base='#5e5866'), 'stone2': dict(base='#45404e'), 'stonetop': dict(base='#726a76'), 'moss': dict(base='#3e5a3a'),
      'statue': dict(base='#6a6672'), 'iron': dict(base='#2e2c36', spec=True), 'banner': dict(base='#8a1a22'), 'bannerdk': dict(base='#5a1018'),
      'gold': dict(base='#c09040', spec=True), 'wood': dict(base='#4a3428'), 'bark': dict(base='#3a302e'), 'grave': dict(base='#5a5662'),
      'bone': dict(base='#b8ac94'), 'socket': dict(base='#161216'), 'dirt': dict(base='#3a3030'), 'stake': dict(base='#4a3a30')}
ST = MH.mats_for(ST)
GROUND = dict(size=(W, H), seed=21,
    mats={'ash': dict(base='#4e4650', spread=0.5), 'flag': dict(base='#6a6270', spread=0.6), 'moss': dict(base='#3e5236', spread=0.5),
          'path': dict(base='#5a4a48', spread=0.45)},
    kinds={'ash': 'soil', 'flag': 'cobble', 'moss': 'grass', 'path': 'soil'},
    height_order={'moss': 1},
    layers=[dict(mat='ash', shape=('rect', 0, 0, W, H), ragged=False),
            dict(mat='moss', shape=('ellipse', (110, 90), (150, 80)), warp=20), dict(mat='moss', shape=('ellipse', (760, 400), (150, 90)), warp=20),
            dict(mat='moss', shape=('ellipse', (780, 80), (110, 60)), warp=20), dict(mat='moss', shape=('ellipse', (90, 420), (110, 70)), warp=20),
            dict(mat='path', shape=('path', [(CX, CY), (CX, -20)], 54), warp=6), dict(mat='path', shape=('path', [(CX, CY), (CX, H + 20)], 54), warp=6),
            dict(mat='path', shape=('path', [(CX, CY), (-20, CY)], 54), warp=6), dict(mat='path', shape=('path', [(CX, CY), (W + 20, CY)], 54), warp=6),
            dict(mat='flag', shape=('ellipse', (CX, CY + 4), (188, 116)), warp=4)],
    calm=(CX, CY), calm_r=(250, 150), tufts=0.008, flowers=0.0, cobble_size=9, normal_strength=1.3, pebbles=0.006)


def ground_post(g):
    """ember seams: glowing cracks that wander across the flagstones (an unshaded glow layer + a few lights)"""
    Hh, Ww = g['albedo'].shape[:2]
    rng = np.random.default_rng(8)
    glow = np.zeros((Hh, Ww, 4), np.uint8)
    hot = [(110, 20, 10), (220, 70, 20), (255, 150, 60), (255, 220, 140)]
    pts = []
    cx, cy = Ww / 2, Hh / 2
    for k in range(16):
        a = rng.uniform(0, 2 * np.pi); r = rng.uniform(0.35, 0.9)
        x = cx + np.cos(a) * r * Ww * 0.32; y = cy + np.sin(a) * r * Hh * 0.33
        d = rng.uniform(0, 2 * np.pi)
        L = rng.integers(30, 90)
        for i in range(L):
            d += rng.normal(0, 0.35)
            x += np.cos(d) * 1.0; y += np.sin(d) * 0.75
            xi, yi = int(x), int(y)
            if not (1 <= xi < Ww - 1 and 1 <= yi < Hh - 1):
                break
            if np.hypot((xi - cx) / 150, (yi - cy) / 100) < 1.0:     # keep the middle calm
                continue
            core = 2 if (i % 9) < 6 else 3
            glow[yi, xi, :3] = hot[core]; glow[yi, xi, 3] = 255
            for dy, dx in ((0, 1), (1, 0)):
                if glow[yi + dy, xi + dx, 3] == 0:
                    glow[yi + dy, xi + dx, :3] = hot[1]; glow[yi + dy, xi + dx, 3] = 200
            g['albedo'][yi, xi] = (40, 18, 16)
            if i == L // 2:
                pts.append([xi, yi])
    g['glow'] = glow; g['glow_pts'] = pts


def tower(fn, **kw):
    return lambda: fn(**kw)


KINDS = {
    'wall_h': (PH.ruin_wall(36, 1), ST, 2.2, 0, 140, {}), 'wall_h2': (PH.ruin_wall(30, 4), ST, 2.2, 0, 130, {}),
    'wall_v': (PH.ruin_wall(26, 7), ST, 2.2, 62, 140, {}), 'wall_v2': (PH.ruin_wall(22, 9), ST, 2.2, -58, 130, {}),
    'brazier': (PH.brazier_hb, ST, 1.7, 0, 70, dict(light=dict(color='#ff8a3a', energy=1.5, radius=130, dy=-34, day=True))),
    'statue': (PH.winged_statue, ST, 1.9, 20, 100, {}), 'statue2': (PH.winged_statue, ST, 1.9, -25, 100, {}),
    'pillar': (PH.broken_pillar(2, 16), ST, 2.2, 0, 90, {}), 'pillar2': (PH.broken_pillar(5, 9), ST, 2.2, 30, 80, {}),
    'arch': (PH.ruin_arch(1), ST, 2.4, 10, 140, {}),
    'deadtree': (PD.deadtree(2, 1.3), ST, 2.0, 0, 140, {}), 'deadtree2': (PD.deadtree(5, 1.0), ST, 2.0, 0, 120, {}),
    'grave': (PD.grave(1), ST, 1.8, 10, 60, {}), 'grave2': (PD.grave(3), ST, 1.8, -15, 60, {}),
    'banner': (PH.banner_pole(), ST, 1.7, 30, 100, {}),
    'keep': (MH.keep_hb, MH.keep_mats(dict(MH.NEW, stone=dict(base='#6a6270'), stonedk=dict(base='#45404e'), stonetop=dict(base='#7a7280'),
                                              spike=dict(base='#3a3640', spec=True), iron=dict(base='#2e2c36', spec=True), wood=dict(base='#5a3e2c'),
                                              wooddk=dict(base='#3a281e'), ember=PH.GLASS_LIT, banner=dict(base='#8a1a22'), bannerdk=dict(base='#5a1018'))),
             1.1, 0, 260, dict(anchor=(0.5, 0.8), zoom=0.95, light=dict(color='#ff9a4a', energy=0.9, radius=80, dy=-20, day=True))),
    'runner': (B.WALKERS['warden'][1], B.WALKERS['warden'][2], 0.725, 25, 80, {}),
    'ballista': (tower(T.ballista, aim=deg(-35)), T.BALLISTA_MATS, 0.85, 0, 90, {}),
    'mortar': (tower(T.mortar, aim=deg(30)), T.MORTAR_MATS, 0.85, 0, 90, {}),
    'bell': (tower(T.bell), T.BELL_MATS, 0.85, 0, 90, {}),
    'winch': (B.T6_TOWERS['winch'][0], B.T6_TOWERS['winch'][1], 0.85, 0, 110, {}),
    'grunt': (B.WALKERS['grunt'][1], B.WALKERS['grunt'][2], 0.725, 90, 80, {}),
    'heavy': (B.WALKERS['heavy'][1], B.WALKERS['heavy'][2], 0.725, -90, 90, {}),
    'hunter': (B.WALKERS['hunter'][1], B.WALKERS['hunter'][2], 0.725, 180, 80, {}),
    'sapper': (B.WALKERS['sapper'][1], B.WALKERS['sapper'][2], 0.725, 0, 80, {}),
    'darter': (lambda: M2.darter(0.2), M2.DARTER_MATS, 0.725, 45, 80, dict(anchor=(0.5, 0.9))),
}
ITEMS = [
    ('wall_h', 250, 128), ('wall_h2', 612, 122), ('wall_h', 250, 418), ('wall_h2', 610, 420),
    ('wall_v2', 158, 196), ('wall_v', 156, 362), ('wall_v', 700, 196), ('wall_v2', 704, 364),
    ('arch', 300, 116), ('deadtree', 170, 110), ('deadtree2', 690, 420), ('deadtree2', 700, 112, dict(flip=True)),
    ('statue', 315, 178), ('statue2', 545, 178), ('pillar', 300, 360), ('pillar2', 560, 372), ('pillar2', 200, 270, dict(flip=True)),
    ('grave', 220, 400), ('grave2', 640, 160), ('grave', 650, 395),
    ('brazier', 330, 220), ('brazier', 530, 220), ('brazier', 330, 330), ('brazier', 530, 330),
    ('banner', 380, 175), ('banner', 482, 175, dict(flip=True)),
    ('keep', CX, CY + 18), ('runner', CX, CY + 18 - 47),
    ('ballista', 362, 268), ('mortar', 500, 240), ('bell', 498, 318), ('winch', 368, 330),
    ('grunt', 200, 262), ('grunt', 222, 276), ('heavy', 650, 258), ('hunter', 430, 112), ('sapper', 418, 410),
    ('darter', 590, 140, dict(shadow=False)),
]
ENV = dict(
    dusk=dict(ambient='#4c4666', sun='#ff8a5a', sun_energy=0.42, sun_dir=[-0.85, -0.3], height=0.35, shadow_skew=[-0.9, 0.42],
              shadow_alpha=0.45, dapple=False, rays=False, fog=True, lamps=True, windows=True, motes='#ff9a50',
              grade_lift=[0.03, 0.01, 0.07], grade_gain=[1.05, 0.97, 0.95], grade_sat=1.06, vignette=0.65),
    night=dict(ambient='#262a44', sun='#6a80c8', sun_energy=0.3, sun_dir=[0.5, -0.6], height=0.6, shadow_skew=[0.4, 0.3],
               shadow_alpha=0.25, dapple=False, rays=False, fog=True, lamps=True, windows=True, motes='#ff9a50',
               grade_lift=[0.02, 0.01, 0.06], grade_gain=[1.02, 0.96, 1.04], grade_sat=1.0, vignette=0.7),
)
