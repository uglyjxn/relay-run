"""Mock-up B 'Skyhold' (Owlboy-like): the keep on a lush floating island ruin; sky and clouds below the island at the
screen corners, rope bridges in from all four sides, saturated greens and warm stone."""
import sys, os
import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b'), os.path.join(HERE, '..', 'mapmaker')]
from scipy import ndimage as ndi
import props_hb as PH, props as P, props_lush as PL
import build_game as B, models8 as M8, models3 as T, dark_stand as D, models as A, models2 as M2
from sdf import deg
import ground as G

W, H = 854, 480
CX, CY = 427, 246
NIGHT = os.environ.get("HB_NIGHT") == "1"
V = PH.mats_village(lit=NIGHT); VL = PH.mats_village(lit=True)
RU = dict(V, stone=dict(base='#c8b89a'), stone2=dict(base='#a08e78'), stonetop=dict(base='#dccca8'), moss=dict(base='#6ab040'), moss2=dict(base='#9ad050'),
          banner=dict(base='#d8483a'), bannerdk=dict(base='#a02e30'))
GROUND = dict(size=(W, H), seed=11,
    mats={'grass': dict(base='#5ea24c', spread=0.5), 'path': dict(base='#c8a476', spread=0.45),
          'cobble': dict(base='#c4b498', spread=0.6), 'rim': dict(base='#5a9a3e', spread=0.5)},
    kinds={'grass': 'grass', 'path': 'soil', 'cobble': 'cobble', 'rim': 'grass'},
    height_order={'grass': 1},
    layers=[dict(mat='grass', shape=('rect', 0, 0, W, H), ragged=False),
            dict(mat='path', shape=('path', [(CX, CY), (CX + 8, 100), (CX, -20)], 34), warp=6),
            dict(mat='path', shape=('path', [(CX, CY), (CX - 10, 380), (CX, H + 20)], 34), warp=6),
            dict(mat='path', shape=('path', [(CX, CY), (200, CY + 12), (-20, CY + 6)], 34), warp=6),
            dict(mat='path', shape=('path', [(CX, CY), (650, CY - 8), (W + 20, CY - 4)], 34), warp=6),
            dict(mat='cobble', shape=('ellipse', (CX, CY + 6), (150, 90)), warp=3)],
    calm=(CX, CY), calm_r=(240, 140), tufts=0.016, flowers=0.012, cobble_size=11, normal_strength=1.1,
    flower_cols=['#fff0b0', '#ff7a9a', '#9ad0ff'])

CLIFF = 30


def island_mask(rng):
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    m = ((xx - CX) / 335) ** 2 + ((yy - 236) / 178) ** 2 <= 1
    for (x, y, rx, ry) in ((235, 140, 150, 90), (640, 130, 140, 80), (230, 330, 140, 70), (620, 340, 150, 70),
                           (60, 52, 46, 26), (800, 400, 44, 24), (790, 62, 30, 18)):   # lobes + small islets in the corners
        m |= ((xx - x) / rx) ** 2 + ((yy - y) / ry) ** 2 <= 1
    n = G.vnoise(H, W, 22, rng, 3)
    d = ndi.distance_transform_edt(m) - ndi.distance_transform_edt(~m)
    m = d + (n - 0.5) * 22 > 0
    return ndi.binary_opening(m, np.ones((3, 3), bool))


def ground_post(g):
    rng = np.random.default_rng(5)
    isl = island_mask(rng)
    alb = g['albedo']; hgt = g['height']
    rgba = np.zeros((H, W, 4), np.uint8); rgba[..., :3] = alb; rgba[..., 3] = isl * 255
    # cliff face below the island: strata bands, darker with depth, grass lip, hanging roots
    rock = PH_RAMP = __import__('hibit').hb_ramp('#9a7a62', 'owl', 6, 0.8)
    soil = __import__('hibit').hb_ramp('#6a4a3a', 'owl', 6, 0.7)
    lip = __import__('hibit').hb_ramp('#4f9040', 'owl', 6, 0.6)
    k = np.zeros((H, W), int)                      # depth below the island edge, 0 = not cliff
    above = isl.copy()
    run = np.zeros((H, W), int)
    for y in range(1, H):
        run[y] = np.where(isl[y], 0, np.where(isl[y - 1] | (run[y - 1] > 0), run[y - 1] + 1, 0))
    strat = G.vnoise(H, W, 18, rng, 2)
    depth = CLIFF + (G.vnoise(1, W, 30, rng, 2)[0] * 16).astype(int)
    for x in range(W):
        for y in range(H):
            r = run[y, x]
            if r <= 0 or r > depth[x]:
                continue
            t = r / depth[x]
            if r <= 2:
                c = lip[1 if r == 2 else 2]
            else:
                band = int((y * 0.5 + strat[y, x] * 6) // 3) % 3
                tone = 4 - int(t * 3.2) - (1 if band == 1 else 0)
                c = (rock if band != 2 else soil)[max(tone, 0)]
                if r == depth[x]:
                    c = rock[0]
            rgba[y, x, :3] = c; rgba[y, x, 3] = 255
            hgt[y, x] = -r * 0.4
    # hanging roots / vines
    for _ in range(90):
        x = rng.integers(0, W)
        ys = np.nonzero(run[:, x] == 1)[0]
        if len(ys) == 0:
            continue
        y0 = ys[rng.integers(0, len(ys))]
        L = rng.integers(6, depth[x] + 10)
        for j in range(L):
            yy = y0 + j; xx = x + int(np.sin(j * 0.4 + x) * 1.2)
            if 0 <= yy < H and 0 <= xx < W:
                rgba[yy, xx, :3] = lip[1 if j % 4 else 3]; rgba[yy, xx, 3] = 255
    # island rim: a lit 1 px grass edge along the top of the island, darker along the sides
    up = np.roll(isl, 1, 0)
    top = isl & ~up
    rgba[top, :3] = lip[5]
    g['rgba'] = rgba; g['height'] = hgt


def tower(fn, **kw):
    return lambda: fn(**kw)


KINDS = {
    'tree0': (PH.tree_hb(2, 1.2), PH.tree_greens(0), 2.4, 0, 170, dict(look='owl')),
    'tree1': (PH.tree_hb(7, 0.95, True), PH.tree_greens(1), 2.4, 0, 150, dict(look='owl')),
    'tree2': (PH.tree_hb(9, 1.35), PH.tree_greens(2), 2.4, 0, 180, dict(look='owl')),
    'bush0': (PH.bush_hb(2, 1.0, True), RU, 1.8, 0, 70, {}), 'bush1': (PH.bush_hb(6, 1.3, True), RU, 1.8, 0, 80, {}),
    'arch': (PH.ruin_arch(1), RU, 2.6, 15, 150, {}), 'arch2': (PH.ruin_arch(4), RU, 2.6, -25, 150, {}),
    'pillar': (PH.broken_pillar(2, 14), RU, 2.4, 0, 90, {}), 'pillar2': (PH.broken_pillar(5, 9), RU, 2.4, 30, 80, {}),
    'pillar3': (PH.broken_pillar(8, 20), RU, 2.4, 10, 110, {}),
    'banner': (PH.banner_pole(), RU, 1.6, 30, 100, {}), 'flowerbed': (PH.flowerbed(3), RU, 1.6, 0, 60, {}),
    'lamp': (PH.lamppost(), VL, 1.7, 0, 80, dict(light=dict(color='#ffc46a', energy=1.1, radius=110, dy=-30, dx=6))),
    'bridge_v': (PH.rope_bridge(19), RU, 2.0, 90, 140, dict(anchor=(0.5, 0.5))), 'bridge_h': (PH.rope_bridge(17), RU, 2.0, 0, 140, dict(anchor=(0.5, 0.5))),
    'boulder': (PL.boulder(3, 1.0), dict(RU, rock=dict(base='#b0a08a'), rock2=dict(base='#8a7a6a')), 1.8, 0, 70, {}),
    'keep': (D.keep_model, dict(PH.keep_mats(), stone=dict(base='#c8b89a'), stonetop=dict(base='#d8c8a4'), banner=dict(base='#d8483a'), bannerdk=dict(base='#a02e30')), 1.1, 0, 240,
             dict(anchor=(0.5, 0.8), light=dict(color='#ffcf80', energy=0.7, radius=70, dy=-18))),
    'runner': (M8.kestrel_b, M8.KESTREL8, 0.725, 25, 80, {}),
    'prism': (B.T6_TOWERS['prism'][0], B.T6_TOWERS['prism'][1], 0.85, 0, 110, {}),
    'spore': (B.T6_TOWERS['spore'][0], B.T6_TOWERS['spore'][1], 0.85, 0, 110, {}),
    'coil': (tower(T.coil), T.COIL_MATS, 0.85, 0, 90, {}), 'cds': (tower(T.cds), T.CDS_MATS, 0.85, 0, 90, {}),
    'darter': (lambda: M2.darter(0.2), M2.DARTER_MATS, 0.725, 45, 80, dict(anchor=(0.5, 0.9))),
    'glimmer': (lambda: M2.glimmer(), M2.GLIM_MATS, 0.725, 0, 80, dict(anchor=(0.5, 0.9))),
    'broodsack': (B.WALKERS['broodsack'][1], B.WALKERS['broodsack'][2], 0.725, -90, 90, {}),
    'sapper': (B.WALKERS['sapper'][1], B.WALKERS['sapper'][2], 0.725, 180, 80, {}),
    'grunt': (B.WALKERS['grunt'][1], B.WALKERS['grunt'][2], 0.725, 90, 80, {}),
}
ITEMS = [
    ('bridge_v', CX + 2, 40, dict(shadow=False, z=-600)), ('bridge_v', CX - 4, H + 6, dict(shadow=False, z=-600)),
    ('bridge_h', 52, CY + 14, dict(shadow=False, z=-600)), ('bridge_h', W - 52, CY + 2, dict(shadow=False, z=-600)),
    ('tree1', 58, 50), ('bush0', 800, 396), ('pillar2', 790, 60),
    ('tree2', 160, 175), ('tree0', 700, 150), ('tree1', 250, 95), ('tree1', 600, 400, dict(flip=True)), ('tree0', 200, 385),
    ('tree1', 735, 330), ('tree2', 130, 320, dict(flip=True)),
    ('arch', 265, 140), ('arch2', 615, 360), ('pillar', 560, 112), ('pillar2', 300, 380), ('pillar3', 700, 220), ('pillar2', 160, 250, dict(flip=True)),
    ('bush0', 330, 115), ('bush1', 520, 400), ('bush0', 690, 290), ('bush1', 240, 300), ('bush0', 560, 70), ('bush0', 330, 430),
    ('flowerbed', 520, 130), ('flowerbed', 330, 360), ('boulder', 735, 262), ('boulder', 128, 222),
    ('banner', 330, 200), ('banner', 525, 200, dict(flip=True)), ('lamp', 300, 300), ('lamp', 560, 300),
    ('keep', CX, CY + 18), ('runner', CX, CY + 18 - 50),
    ('prism', 335, 255), ('spore', 520, 330), ('coil', 520, 225), ('cds', 345, 330),
    ('grunt', 30, 262), ('broodsack', 818, 248), ('sapper', 430, 72), ('darter', 640, 160, dict(shadow=False)),
    ('glimmer', 240, 360, dict(shadow=False)),
]
CLOUDS = [(1, 150, 60, 36, 4), (2, 120, 50, 760, 28), (3, 170, 64, 60, 420), (4, 140, 56, 790, 440),
          (5, 90, 36, 330, 466), (6, 100, 40, 560, 8), (7, 80, 32, 20, 140), (8, 90, 36, 838, 120)]
ENV = dict(
    day=dict(ambient='#c8d0e0', sun='#fff0c8', sun_energy=0.45, sun_dir=[-0.6, -0.55], height=0.55, grade='bright',
             shadow_skew=[-0.6, 0.38], shadow_alpha=0.28, dapple=False, motes='#ffffff', sky=['#3c7ad8', '#8ad4f0', '#e0f4ff']),
    night=dict(ambient='#46507c', sun='#a8b8f0', sun_energy=0.3, sun_dir=[0.5, -0.6], height=0.6, grade='night',
               shadow_skew=[0.4, 0.3], shadow_alpha=0.2, dapple=False, motes='#ffe890', windows=True, sky=['#141838', '#2a3466', '#4a5a90']),
)
