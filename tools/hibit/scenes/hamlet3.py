"""Round 3 'Hearthwick': the hamlet redrawn in hand-pixel style (props2d + ground2). Units / towers still come from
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
CX, CY = 427, 262
ZOOM = 1.0
UZ = 1.35                     # unit / tower scale (same closer camera as round 2)
LIT = True


def P2(fn, ex=None, **kw):
    return ('pix', fn, kw, None, None, ex or {})


GROUND2 = dict(size=(W, H), seed=11,
    mats={'grass': '#55783a', 'dirt': '#8a6c50', 'plaza': '#8c8578'},
    kinds={'grass': 'grass', 'dirt': 'dirt', 'plaza': 'rings'}, height={'grass': 1.0},
    layers=[dict(mat='grass', shape=('rect', 0, 0, W, H), ragged=False),
            dict(mat='dirt', shape=('path', [(CX, CY), (CX + 8, 120), (CX - 6, -20)], 40), warp=6),
            dict(mat='dirt', shape=('path', [(CX, CY), (CX - 10, 400), (CX + 4, H + 20)], 40), warp=6),
            dict(mat='dirt', shape=('path', [(CX, CY), (200, CY + 12), (-20, CY + 2)], 40), warp=6),
            dict(mat='dirt', shape=('path', [(CX, CY), (660, CY - 8), (W + 20, CY - 4)], 40), warp=6),
            dict(mat='dirt', shape=('ellipse', (CX, CY + 8), (196, 112)), warp=10),
            dict(mat='plaza', shape=('ellipse', (CX, CY + 10), (164, 94)), warp=0, ragged=False)],
    calm=(CX, CY + 10), calm_r=(200, 120), plaza=(CX, CY + 10, 164 / 94), tufts=0.04, flowers=0.006)

KDY = Q.KEEP_DECK
KINDS = {
    'cottage0': P2(Q.cottage, seed=1, ivy=True, lit=LIT),
    'cottage1': P2(Q.cottage, seed=2, wall='planks', roof=1, sign=True, lit=LIT),
    'cottage2': P2(Q.cottage, seed=3, wall='stone', roof=2, dormer=True, w=60, lit=LIT),
    'cottage3': P2(Q.cottage, seed=4, roof=0, w=64, wall_h=36, dormer=True, lit=LIT),
    'cottage4': P2(Q.cottage, seed=5, wall='planks', roof=2, w=58, lit=LIT, ivy=True),
    'tree0': P2(Q.tree, seed=1), 'tree1': P2(Q.tree, seed=2, size=0.8, green=1, fruit=True),
    'tree2': P2(Q.tree, seed=5, size=1.15, green=2), 'tree3': P2(Q.tree, seed=8, size=0.95, green=1),
    'bush0': P2(Q.bush, seed=1), 'bush1': P2(Q.bush, seed=3, flowers='#e07a9a'), 'bush2': P2(Q.bush, seed=6, size=0.8, flowers='#f0e0a0', green=0),
    'lamp': P2(Q.lamppost, dict(light=dict(color='#ffc46a', energy=1.3, radius=110, dy=-37, dx=0)), lit=True),
    'well': P2(Q.well), 'barrel': P2(Q.barrel), 'crate': P2(Q.crate), 'sacks': P2(Q.sacks),
    'fence': P2(Q.fence, n=4), 'fence_v': P2(Q.fence, n=3, vertical=True), 'flowerbed': P2(Q.flowerbed),
    'signpost': P2(Q.signpost), 'stall': P2(Q.stall), 'stall2': P2(Q.stall, seed=2, cloth='#3a6a9a'),
    'cart': P2(Q.cart), 'haystack': P2(Q.haystack), 'banner': P2(Q.banner),
    'keep': P2(Q.keep, dict(light=dict(color='#ffb060', energy=0.8, radius=80, dy=-26)), lit=True),
    # units / towers: round 3 redesigns (models_r3)
    'runner': (R.chuddy, R.CHUDDY, 0.725, 25, 80, dict(zoom=UZ)),
    'ballista': (R.ballista_t, R.BALLISTA_T, 0.85, 0, 90, dict(zoom=UZ)),
    'bell': (R.bell_t, R.BELL_T, 0.85, 0, 90, dict(zoom=UZ)),
    'mortar': (R.mortar_t, R.MORTAR_T, 0.85, 0, 90, dict(zoom=UZ)),
    'coil': (R.coil_t, R.COIL_T, 0.85, 0, 90, dict(zoom=UZ)),
    'grunt': (R.grunt_f, R.GRUNT_F, 0.725, 90, 80, dict(zoom=UZ)),
    'grunt2': (R.grunt_f, R.GRUNT_F, 0.725, 60, 80, dict(zoom=UZ)),
    'heavy': (R.heavy_f, R.HEAVY_F, 0.725, 0, 90, dict(zoom=UZ)),
    'hunter': (R.hunter_f, R.HUNTER_F, 0.725, -90, 80, dict(zoom=UZ)),
    'mender': (R.mender_f, R.MENDER_F, 0.725, 180, 80, dict(zoom=UZ)),
    'sapper': (R.sapper_f, R.SAPPER_F, 0.725, -120, 80, dict(zoom=UZ)),
    'harrier': (R.harrier_f, R.HARRIER_F, 0.725, -60, 110, dict(anchor=(0.5, 0.9), zoom=UZ)),
    'darter': (R.darter_f, R.DARTER_F, 0.725, 150, 80, dict(anchor=(0.5, 0.9), zoom=UZ)),
}
KX, KY = CX, CY + 52
ITEMS = [
    # houses round the edges
    ('cottage0', 92, 128), ('cottage1', 765, 122), ('cottage2', 250, 70), ('cottage3', 612, 72),
    ('cottage4', 96, 478), ('cottage2', 760, 478),
    ('tree2', 22, 230), ('tree0', 840, 250), ('tree1', 330, 70), ('tree3', 525, 60), ('tree0', 230, 478), ('tree3', 640, 478),
    ('tree1', 850, 410), ('tree1', 6, 395), ('tree3', 175, 120),
    ('bush0', 165, 205), ('bush1', 700, 200), ('bush2', 250, 420), ('bush1', 590, 420), ('bush0', 545, 106), ('bush2', 315, 112),
    ('bush0', 830, 330), ('bush2', 40, 315), ('bush1', 690, 455), ('bush0', 160, 455),
    ('lamp', 262, 205), ('lamp', 594, 200), ('lamp', 268, 345), ('lamp', 588, 348),
    ('well', 195, 340), ('flowerbed', 650, 315), ('flowerbed', 375, 118),
    ('barrel', 150, 150), ('barrel', 162, 156), ('crate', 136, 158), ('sacks', 700, 150), ('crate', 800, 150), ('barrel', 815, 156),
    ('fence', 40, 215), ('fence', 812, 212), ('fence', 40, 300), ('fence', 812, 300), ('fence_v', 370, 470), ('fence_v', 488, 52),
    ('banner', 342, 190), ('banner', 506, 190),
    ('stall', 215, 260), ('stall2', 650, 392), ('signpost', 470, 452), ('signpost', 118, 335),
    ('haystack', 210, 440), ('haystack', 228, 450), ('cart', 760, 380), ('barrel', 616, 396), ('crate', 238, 268),
    ('keep', KX, KY),
    ('runner', KX, KY - KDY + 5, dict(z=80, shadow=False)),
    ('ballista', 318, 262), ('bell', 545, 330), ('mortar', 540, 222), ('coil', 322, 330),
    ('grunt', 130, 268), ('grunt2', 158, 284), ('grunt', 108, 290), ('heavy', 436, 96), ('hunter', 712, 252),
    ('mender', 420, 418), ('harrier', 646, 128, dict(shadow=False)), ('sapper', 600, 150), ('darter', 230, 150, dict(shadow=False)),
]
ENV = dict(
    dusk=dict(ambient='#8a7a8c', sun='#ff9a5a', sun_energy=0.55, sun_dir=[-0.85, -0.3], height=0.35, shadow_skew=[-0.9, 0.42],
              shadow_alpha=0.4, dapple=True, rays=True, fog=False, lamps=True, windows=True, motes='#ffc070',
              grade_lift=[0.03, 0.012, 0.055], grade_gain=[1.06, 0.98, 0.9], grade_sat=1.04, vignette=0.55),
    night=dict(ambient='#323a5c', sun='#7a90d0', sun_energy=0.3, sun_dir=[0.5, -0.6], height=0.6, shadow_skew=[0.4, 0.3],
               shadow_alpha=0.25, dapple=False, rays=False, fog=True, lamps=True, windows=True, motes='#d0ff80',
               grade_lift=[0.015, 0.02, 0.06], grade_gain=[0.98, 0.98, 1.08], grade_sat=0.95, vignette=0.6),
)
