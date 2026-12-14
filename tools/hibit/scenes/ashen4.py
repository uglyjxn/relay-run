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
    mats={'grass': '#3c3d38', 'dirt': '#7a6c5e', 'plaza': '#6e6a74'},
    kinds={'grass': 'grass', 'dirt': 'dirt', 'plaza': 'rings'}, height={'grass': 1.0},
    layers=[dict(mat='grass', shape=('rect', 0, 0, W, H), ragged=False),
            dict(mat='dirt', shape=('path', [(CX, CY), (CX + 8, 120), (CX - 6, -20)], 40), warp=6),
            dict(mat='dirt', shape=('path', [(CX, CY), (CX - 10, 400), (CX + 4, H + 20)], 40), warp=6),
            dict(mat='dirt', shape=('path', [(CX, CY), (200, CY + 12), (-20, CY + 2)], 40), warp=6),
            dict(mat='dirt', shape=('path', [(CX, CY), (660, CY - 8), (W + 20, CY - 4)], 40), warp=6),
            dict(mat='dirt', shape=('ellipse', (CX, CY), (130, 76)), warp=10),
            dict(mat='plaza', shape=('ellipse', (CX, CY), (96, 56)), warp=0, ragged=False)],
    calm=(CX, CY), calm_r=(200, 120), plaza=(CX, CY, 96 / 56), tufts=0.022, flowers=0.0)

KDY = Q.KEEP_TALL_DECK
KINDS = {
    'wall0': P2(Q.ruin_wall, seed=1), 'wall1': P2(Q.ruin_wall, seed=4, w=54, h=28, arch=False),
    'pillar0': P2(Q.pillar, seed=1), 'pillar1': P2(Q.pillar, seed=2, broken=False, h=46),
    'statue': P2(Q.statue), 'tent': P2(Q.tent), 'campfire': P2(Q.campfire, dict(light=dict(color='#ff8a3a', energy=1.4, radius=110, dy=-8))),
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
    # NW: broken wall + pillars; NE: the hooded statue shrine; SW: a small camp; SE: graves + dead trees
    ('wall0', 120, 150), ('pillar0', 225, 120), ('pillar1', 250, 170), ('dead1', 40, 230),
    ('statue', 690, 150), ('pillar0', 620, 110), ('pillar1', 770, 170), ('wall1', 790, 95), ('bush0', 600, 175),
    ('tent', 150, 430), ('campfire', 215, 448), ('barrel', 100, 455), ('crate', 85, 445), ('lamp', 260, 400),
    ('dead0', 690, 430), ('graves', 760, 440), ('graves2', 640, 470), ('dead1', 830, 470),
    ('dead0', 20, 330), ('dead1', 560, 70), ('wall1', 320, 70), ('banner', 520, 205), ('banner', 330, 205),
    ('lamp', 600, 360), ('pillar0', 840, 300),
    ('keep', KX, KY),
    ('runner', KX, KY - KDY + 5, dict(z=80, shadow=False)),
    ('ballista', 300, 262), ('bell', 556, 340), ('mortar', 556, 252), ('coil', 300, 345),
    ('grunt', 230, 300), ('grunt2', 252, 314), ('grunt', 210, 322), ('heavy', 436, 95), ('breaker', 120, 330), ('hunter', 712, 288),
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
