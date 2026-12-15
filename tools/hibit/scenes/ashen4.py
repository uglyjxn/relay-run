"""Round 5 Ashen Court (fallen citadel yard, cozy dark fantasy, same layout rules as hamlet4). Was: Round 3 'Hearthwick': the hamlet redrawn in hand-pixel style (props2d + ground2). Units / towers still come from
the SDF models (their redesign is separate). World = the 854 x 480 view (1 art px = 2 screen px)."""
import sys, os
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b'), os.path.join(HERE, '..', 'mapmaker')]
import props2d as Q
import build_game as B, models8 as M8, models3 as T, models as A
from sdf import deg
import models_hb as MH
import models_r3 as R

W, H = 854, 480
CX, CY = 427, 296
ZOOM = 1.0
UZ = 1.35                     # unit / tower scale (same closer camera as round 2)
LIT = True


def P2(fn, ex=None, **kw):
    return ('pix', fn, kw, None, None, ex or {})


GROUND2 = dict(size=(W, H), seed=21,
    mats={'grass': '#3c3d38', 'dirt': '#7a6c5e', 'plaza': '#6e6a74', 'flags': '#45443f'},
    kinds={'grass': 'grass', 'dirt': 'dirt', 'plaza': 'rings', 'flags': 'flags'}, height={'grass': 1.0},
    layers=[dict(mat='grass', shape=('rect', 0, 0, W, H), ragged=False),
            # old courtyard paving, half buried, round the ruins
            dict(mat='flags', shape=('ellipse', (130, 180), (64, 20)), warp=8),
            dict(mat='flags', shape=('ellipse', (690, 160), (56, 18)), warp=8),
                        dict(mat='dirt', shape=('path', [(CX, CY), (CX + 8, 120), (CX - 6, -20)], 40), warp=6),
            dict(mat='dirt', shape=('path', [(CX, CY), (CX - 10, 400), (CX + 4, H + 20)], 40), warp=6),
            dict(mat='dirt', shape=('path', [(CX, CY), (200, CY + 12), (-20, CY + 2)], 40), warp=6),
            dict(mat='dirt', shape=('path', [(CX, CY), (660, CY - 8), (W + 20, CY - 4)], 40), warp=6),
            dict(mat='dirt', shape=('ellipse', (CX, CY), (130, 76)), warp=10),
            dict(mat='plaza', shape=('ellipse', (CX, CY), (96, 56)), warp=0, ragged=False)],
    calm=(CX, CY), calm_r=(200, 120), plaza=(CX, CY, 96 / 56), flag_row=7, tufts=0.022, flowers=0.0)

KDY = Q.KEEP_TALL_DECK
KINDS = {
    'wall0': P2(Q.ruin_wall, seed=1), 'wall1': P2(Q.ruin_wall, seed=4, w=54, h=28, arch=False),
    'pillar0': P2(Q.pillar, seed=1), 'pillar1': P2(Q.pillar, seed=2, broken=False, h=46),
    'statue': P2(Q.statue), 'chapel': P2(Q.chapel_ruin, dict(light=dict(color='#ffa050', energy=1.1, radius=90, dy=-14))),
    'arch': P2(Q.ruined_arch, dict(light=dict(color='#ffb050', energy=0.9, radius=70, dy=-40, dx=-8)), w=78, h=62),
    'rubble0': P2(Q.rubble, seed=1), 'rubble1': P2(Q.rubble, seed=5, n=6, w=20), 'rubble2': P2(Q.rubble, seed=9, n=12, w=40),
    'fallen0': P2(Q.fallen_pillar, seed=2), 'fallen1': P2(Q.fallen_pillar, seed=6, n=2),
    'bones0': P2(Q.bones, seed=1), 'bones1': P2(Q.bones, seed=4),
    'ifence0': P2(Q.iron_fence, seed=1, n=7), 'ifence1': P2(Q.iron_fence, seed=3, n=5), 'tent': P2(Q.tent), 'campfire': P2(Q.campfire, dict(light=dict(color='#ff8a3a', energy=1.4, radius=110, dy=-8))),
    'house0': P2(Q.old_house, seed=11, lean=0.04, lit=LIT, ivy=True),
    'house1': P2(Q.old_house, seed=12, tall=True, roof=2, lean=-0.05, lit=LIT),
    'house2': P2(Q.old_house, seed=13, roof=1, wall='stone', lit=LIT),
    'house3': P2(Q.old_house, seed=14, tall=True, roof=3, wall='planks', lean=0.05, lit=LIT, w=50),
    'tree0': P2(Q.tree, seed=1, green=3), 'tree1': P2(Q.tree, seed=2, size=0.8, green=3),
    'tree2': P2(Q.tree, seed=5, size=1.15, green=3),
    'dead0': P2(Q.dead_tree, seed=2), 'dead1': P2(Q.dead_tree, seed=7, size=0.8, lantern=False),
    'bush0': P2(Q.bush, seed=1, green=3), 'bush2': P2(Q.bush, seed=6, size=0.8, green=3),
    'lamp': P2(Q.lantern_post, dict(light=dict(color='#ffb050', energy=1.2, radius=100, dy=-30, dx=12)), lit=True),
    'brazier': P2(Q.brazier, dict(light=dict(color='#ff8a3a', energy=1.4, radius=110, dy=-22)), lit=True),
    'graves': P2(Q.graves, seed=3), 'graves2': P2(Q.graves, seed=9, n=2),
    'well': P2(Q.well), 'barrel': P2(Q.barrel), 'crate': P2(Q.crate), 'pumpkins': P2(Q.pumpkins),
    'fence': P2(Q.fence, n=4), 'signpost': P2(Q.signpost), 'banner': P2(Q.banner, cloth='#6a2030'),
    'keep': P2(Q.keep_tall, dict(light=dict(color='#ffb070', energy=1.0, radius=150, dy=-20)), lit=True),
    # units / towers: round 3 redesigns (models_r3)
    'runner': (R.chuddy, R.CHUDDY, 0.725, 25, 80, dict(zoom=UZ)),
    'ballista': (R.ballista_t, R.BALLISTA_T, 0.85, 0, 90, dict(zoom=UZ)),
    'bell': (R.bell_t, R.BELL_T, 0.85, 0, 90, dict(zoom=UZ)),
    'mortar': (R.mortar_t, R.MORTAR_T, 0.85, 0, 90, dict(zoom=UZ)),
    'coil': (R.coil_t, R.COIL_T, 0.85, 0, 90, dict(zoom=UZ)),
    'grunt': (R.grunt_f, R.GRUNT_F, 0.725, 90, 80, dict(zoom=UZ)),
    'grunt2': (R.grunt_f, R.GRUNT_F, 0.725, 60, 80, dict(zoom=UZ)),
    'heavy': (R.heavy_f, R.HEAVY_F, 0.725 * 2, 0, 180, dict(zoom=UZ)),
    'breaker': (R.breaker_f, R.BREAKER_F, 0.725 * 3, 20, 330, dict(zoom=UZ)),
    'hunter': (R.hunter_f, R.HUNTER_F, 0.725, -90, 80, dict(zoom=UZ)),
    'mender': (R.mender_f, R.MENDER_F, 0.725, 180, 80, dict(zoom=UZ)),
    'sapper': (R.sapper_f, R.SAPPER_F, 0.725, -120, 80, dict(zoom=UZ)),
    'harrier': (R.harrier_f, R.HARRIER_F, 0.725, -60, 110, dict(anchor=(0.5, 0.9), zoom=UZ)),
    'darter': (R.darter_f, R.DARTER_F, 0.725, 150, 80, dict(anchor=(0.5, 0.9), zoom=UZ)),
}
KX, KY = CX + 4, CY + 8
ITEMS = [
    # NW: roofless chapel on old paving, broken wall, pillars, rubble
    ('chapel', 130, 172), ('wall0', 262, 112), ('pillar0', 225, 150), ('pillar1', 36, 150), ('rubble2', 205, 190),
    ('fallen0', 70, 205), ('rubble1', 250, 210), ('bones0', 175, 222), ('dead1', 30, 250),
    # N: a lone gateway over the north road
    ('arch', 433, 72), ('rubble1', 380, 74), ('rubble0', 492, 70), ('wall1', 320, 64),
    # NE: hooded statue shrine among pillars
    ('statue', 690, 150), ('pillar0', 625, 118), ('pillar1', 760, 150), ('pillar0', 800, 112), ('wall1', 790, 72),
    ('fallen1', 640, 196), ('rubble0', 730, 186), ('bones1', 600, 205), ('dead1', 560, 66),
    # SW: a small camp
    ('tent', 150, 430), ('campfire', 215, 448), ('barrel', 100, 455), ('crate', 85, 445), ('lamp', 260, 400),
    ('rubble1', 40, 395), ('bones0', 290, 455),
    # SE: graveyard behind iron railings, dead trees
    ('dead0', 690, 430), ('ifence0', 735, 412), ('graves', 760, 440), ('graves2', 640, 470), ('ifence1', 830, 412),
    ('dead1', 830, 470), ('fallen0', 610, 410), ('rubble0', 560, 445),
    ('dead0', 20, 330), ('banner', 520, 205), ('banner', 330, 205), ('lamp', 600, 360), ('pillar0', 840, 300),
    ('keep', KX, KY),
    ('runner', KX, KY - KDY + 5, dict(z=80, shadow=False)),
    ('ballista', 300, 262), ('bell', 556, 340), ('mortar', 556, 252), ('coil', 300, 345),
    ('grunt', 230, 300), ('grunt2', 252, 314), ('grunt', 210, 322), ('heavy', 438, 150), ('breaker', 120, 330), ('hunter', 712, 288),
    ('mender', 420, 430), ('harrier', 646, 128, dict(shadow=False)),
]
ENV = dict(
    dusk=dict(ambient='#5e5470', sun='#ff7a4a', sun_energy=0.5, sun_dir=[-0.85, -0.3], height=0.35, shadow_skew=[-0.9, 0.42],
              shadow_alpha=0.4, dapple=True, rays=True, fog=False, lamps=True, windows=True, motes='#ffc070',
              grade_lift=[0.03, 0.01, 0.06], grade_gain=[1.04, 0.95, 0.92], grade_sat=0.98, vignette=0.7),
    night=dict(ambient='#2a3152', sun='#7a90d0', sun_energy=0.3, sun_dir=[0.5, -0.6], height=0.6, shadow_skew=[0.4, 0.3],
               shadow_alpha=0.25, dapple=False, rays=False, fog=True, lamps=True, windows=True, motes='#d0ff80',
               grade_lift=[0.015, 0.02, 0.06], grade_gain=[0.98, 0.98, 1.08], grade_sat=0.95, vignette=0.6),
)
