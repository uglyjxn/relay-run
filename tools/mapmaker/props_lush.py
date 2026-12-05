"""Props for the 0.26 maps (Royal Hedge Garden, Lush Cliffside), SDF models like tools/art_b/props.py.
Each entry of LIB: key -> (model fn, materials, canvas size (w, h), scale, yaw, anchor, block radius (world), light or None).
A light is dict(color, energy, radius, height, dy) for the night render; block = no-build radius around the feet."""
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg
from models2 import glow, none_arr
import props as P


def _leafy(lp, ln, a='leaf', b='leaf2', c='leaf3'):
    """painted leaf clumps: soft blobs (smooth 3D noise), lighter where the clump faces up, darker underneath"""
    out = none_arr(len(lp))
    p = lp / 3.2
    n = np.sin(p[:, 0] * 1.7 + np.sin(p[:, 1] * 2.3)) * np.sin(p[:, 1] * 1.9 + np.sin(p[:, 2] * 1.6)) * np.sin(p[:, 2] * 2.1 + p[:, 0] * 0.7)
    out[(n > 0.25) & (ln[:, 1] > 0.15)] = c
    out[(n < -0.3) | (ln[:, 1] < -0.45)] = b
    return out


# ---------------------------------------------------------------- trees and shrubs
def tree_mats(leaf='#5e8a4a', leaf2='#4e7a42', leaf3='#78a058', bark='#6a4a36'):
    return {'leaf': dict(base=leaf), 'leaf2': dict(base=leaf2), 'leaf3': dict(base=leaf3), 'bark': dict(base=bark)}


def tree_round(seed=0, size=1.0):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        m.add('cap', 'bark', a=(0, 0, 0), b=(0, 16 * size, 0), ra=2.6 * size, rb=1.8 * size, k=0.5)
        for s in (-1, 1):
            m.add('cap', 'bark', a=(0, 12 * size, 0), b=(5 * s * size, 19 * size, 1), ra=1.2 * size, rb=0.8 * size, k=1)
        pts = [(0, 27, 0, 11)] + [(rng.uniform(-9, 9), rng.uniform(20, 32), rng.uniform(-5, 5), rng.uniform(6, 9)) for _ in range(6)]
        for (x, y, z, r) in pts:
            m.add('sph', 'leaf', c=(x * size, y * size, z * size), r=r * size, k=3 * size, paint=_leafy)
        return m
    return f


def tree_bloom(seed=0):
    """small ornamental tree with pale blossoms (garden)"""
    def f():
        m = tree_round(seed, 0.8)()
        rng = np.random.default_rng(seed + 9)
        for _ in range(16):
            a = rng.uniform(0, 6.28); r = rng.uniform(4, 9)
            m.add('sph', 'bloom', c=(np.cos(a) * r, rng.uniform(19, 30), np.sin(a) * r * 0.6 + 3), r=1.4)
        return m
    return f


def pine_tall():
    m = Model()
    m.add('cyl', 'bark', c=(0, 5, 0), h=5, r=1.8)
    for y, r in ((12, 11), (20, 9), (27, 7), (33, 5), (38, 3)):
        m.add('cap', 'leaf', a=(0, y - 4, 0), b=(0, y + 5, 0), ra=r, rb=0.5, k=0.8, paint=_leafy)
    return m


def bush(seed=0, size=1.0):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        for i in range(5):
            m.add('sph', 'leaf', c=(rng.uniform(-5, 5) * size, (4 + rng.uniform(0, 3)) * size, rng.uniform(-2, 3) * size),
                  r=rng.uniform(4, 6) * size, k=2.5 * size, paint=_leafy)
        return m
    return f


def flower_bush(seed=0):
    def f():
        m = bush(seed, 0.9)()
        rng = np.random.default_rng(seed + 3)
        for _ in range(12):
            a = rng.uniform(0, 6.28)
            m.add('sph', 'bloom', c=(np.cos(a) * rng.uniform(2, 6), rng.uniform(5, 10), np.sin(a) * 3 + 3), r=1.1)
        return m
    return f


def fern(seed=0):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        for i in range(7):
            a = i / 7 * 6.28 + rng.uniform(-0.2, 0.2)
            d = np.array([np.cos(a), 0, np.sin(a)])
            m.add('cap', 'leaf', a=(0, 1, 0), b=tuple(d * 8 + np.array([0, 5, 0])), ra=1.6, rb=0.4, paint=_leafy)
        return m
    return f


def topiary_ball():
    m = Model()
    m.add('cyl', 'pot', c=(0, 3, 0), h=3, r=4.5, rr=0.8)
    m.add('cyl', 'potrim', c=(0, 6, 0), h=0.6, r=5.2, rr=0.3)
    m.add('cyl', 'bark', c=(0, 10, 0), h=4, r=0.8)
    m.add('sph', 'leaf', c=(0, 18, 0), r=7, paint=_leafy)
    return m


def topiary_cone():
    m = Model()
    m.add('cyl', 'pot', c=(0, 3, 0), h=3, r=4.5, rr=0.8)
    m.add('cyl', 'potrim', c=(0, 6, 0), h=0.6, r=5.2, rr=0.3)
    m.add('cap', 'leaf', a=(0, 8, 0), b=(0, 30, 0), ra=6.5, rb=0.8, paint=_leafy)
    return m


def urn():
    """stone urn with flowers spilling over"""
    m = Model()
    m.add('cyl', 'stone', c=(0, 1.5, 0), h=1.5, r=4.2, rr=0.5)
    m.add('cap', 'stone', a=(0, 3, 0), b=(0, 6, 0), ra=1.8, rb=1.6)
    m.add('cap', 'stone', a=(0, 6, 0), b=(0, 11, 0), ra=3.0, rb=5.2, k=1)
    m.add('cyl', 'stone2', c=(0, 11.2, 0), h=0.6, r=5.6, rr=0.3)
    rng = np.random.default_rng(4)
    for i in range(9):
        a = rng.uniform(0, 6.28)
        m.add('sph', 'leaf', c=(np.cos(a) * 3, 13, np.sin(a) * 3), r=2.6, k=1, paint=_leafy)
    for i in range(10):
        a = rng.uniform(0, 6.28)
        m.add('sph', 'bloom', c=(np.cos(a) * rng.uniform(1, 4.5), rng.uniform(13, 16), np.sin(a) * rng.uniform(1, 4.5) + 1), r=1.2)
    return m


def bench():
    m = Model()
    m.add('box', 'wood', c=(0, 6, 0), b=(11, 0.8, 2.6), r=0.4)
    m.add('box', 'wood', c=(0, 10.5, -2.6), R=rot_x(deg(-12)), b=(11, 2.4, 0.5), r=0.3)
    for s in (-1, 1):
        m.add('box', 'iron', c=(9.5 * s, 3, 0), b=(0.6, 3, 2.4), r=0.2)
        m.add('box', 'iron', c=(9.5 * s, 9, -2.4), b=(0.6, 3.5, 0.5), r=0.2)
    return m


def arbor():
    """rose arch (stands beside the path, not over it)"""
    m = Model()
    for s in (-1, 1):
        m.add('box', 'wood', c=(9 * s, 13, 0), b=(0.9, 13, 0.9), r=0.2)
    m.add('box', 'wood', c=(0, 26.5, 0), b=(10.5, 0.9, 1.2), r=0.2)
    rng = np.random.default_rng(6)
    for i in range(18):
        x = rng.uniform(-10, 10); y = rng.uniform(8, 28) if abs(x) > 7 else rng.uniform(25, 29)
        m.add('sph', 'leaf', c=(x, y, rng.uniform(-1, 1.5)), r=rng.uniform(1.8, 2.8), k=1, paint=_leafy)
    for i in range(14):
        x = rng.uniform(-10, 10); y = rng.uniform(10, 28) if abs(x) > 7 else rng.uniform(25, 29)
        m.add('sph', 'bloom', c=(x, y, 1.6), r=1.1)
    return m


def gazebo():
    m = Model()
    m.add('cyl', 'stone', c=(0, 1.5, 0), h=1.5, r=17, rr=0.6)
    for i in range(6):
        a = i / 6 * 6.28
        m.add('cyl', 'white', c=(np.cos(a) * 14, 13, np.sin(a) * 14), h=11, r=1.1)
    m.add('cyl', 'white', c=(0, 24.5, 0), h=1, r=16.5, rr=0.4)
    m.add('cap', 'roof', a=(0, 25, 0), b=(0, 36, 0), ra=18, rb=1.5, k=1)
    m.add('sph', 'gold', c=(0, 37.5, 0), r=1.6)
    return m


def fence():
    """wooden rail fence, one segment along x"""
    m = Model()
    for x in (-12, 0, 12):
        m.add('box', 'wood', c=(x, 6, 0), b=(0.9, 6, 0.9), r=0.2)
    for y in (5, 10):
        m.add('box', 'wood2', c=(0, y, 0.3), b=(13.5, 0.7, 0.4), r=0.2)
    return m


def signpost():
    m = Model()
    m.add('box', 'wood', c=(0, 11, 0), b=(0.9, 11, 0.9), r=0.2)
    m.add('box', 'wood2', c=(3.5, 18, 0.8), R=rot_z(deg(-6)), b=(5.5, 1.6, 0.3), r=0.3)
    m.add('box', 'wood2', c=(-3, 14, 0.8), R=rot_z(deg(5)), b=(4.5, 1.4, 0.3), r=0.3)
    return m


def garden_lamp():
    """slim garden lantern on a post"""
    m = Model()
    m.add('cyl', 'stone', c=(0, 1.2, 0), h=1.2, r=3.2, rr=0.5)
    m.add('cyl', 'iron', c=(0, 12, 0), h=10, r=0.9)
    m.add('box', 'glass', c=(0, 25, 0), b=(2.4, 3.0, 2.4), r=0.6)
    m.add('cap', 'iron', a=(0, 28.5, 0), b=(0, 31, 0), ra=3.2, rb=0.6)
    m.add('cyl', 'iron', c=(0, 21.6, 0), h=0.5, r=2.8)
    return m


def boulder(seed=0, size=1.0, moss=True):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        for i in range(4):
            m.add('ell', 'rock' if i else 'rockdk', c=(rng.uniform(-5, 5) * size, rng.uniform(2, 5) * size, rng.uniform(-3, 3) * size),
                  R=rot_y(rng.uniform(0, 3)) @ rot_z(rng.uniform(-0.4, 0.4)),
                  r=(rng.uniform(4, 7) * size, rng.uniform(3, 5.5) * size, rng.uniform(3.5, 6) * size), k=1.5 * size,
                  paint=(lambda lp, ln: _moss(lp, ln)) if moss else None)
        return m
    return f


def _moss(lp, ln):
    out = none_arr(len(lp))
    out[ln[:, 1] > 0.55] = 'leaf'
    return out


def stump():
    m = Model()
    m.add('cyl', 'bark', c=(0, 3, 0), h=3, r=4.5, rr=0.6)
    m.add('cyl', 'ring', c=(0, 6.1, 0), h=0.2, r=3.9)
    for i in range(4):
        a = i * 1.6
        m.add('cap', 'bark', a=(0, 1, 0), b=(np.cos(a) * 7, 0.2, np.sin(a) * 7), ra=1.6, rb=0.8)
    return m


def bridge_rail():
    """stone parapet segment along x (bridges)"""
    m = Model()
    m.add('box', 'stone', c=(0, 4.5, 0), b=(14, 4.5, 1.8), r=0.6)
    m.add('box', 'stone2', c=(0, 9.4, 0), b=(14.6, 0.7, 2.2), r=0.3)
    return m


STONE = {'stone': dict(base='#b8b0a4'), 'stone2': dict(base='#a49c90')}
WOOD = {'wood': dict(base='#8a5e3c'), 'wood2': dict(base='#9c6c44'), 'iron': dict(base='#3e4458', spec=True)}
LAMPG = {'iron': dict(base='#3e4458', spec=True), 'stone': dict(base='#a8a09a'),
         'glass': dict(ramp=glow('#a8501a', '#ffb347', '#ffd677', '#ffeeb2'), emit=True)}
LIGHT_WARM = dict(color='#ffc27a', energy=1.35, radius=130, height=55, dy=-11)


def L(fn, mats, size, sc=2.4, yaw=0.0, anchor=0.85, block=6.0, light=None):
    return dict(fn=fn, mats=mats, size=size, sc=sc, yaw=yaw, anchor=anchor, block=block, light=light)


def build_lib():
    lib = {}
    greens = [('#5e8a4a', '#4e7a42', '#7aa258'), ('#4f8048', '#3f6c40', '#6a9a52'), ('#6a8e44', '#587a3c', '#86a85a')]
    for i in range(3):
        lib[f'tree{i}'] = L(tree_round(i), tree_mats(*greens[i]), (130, 150), sc=2.6, block=11)
        lib[f'bigtree{i}'] = L(tree_round(i + 10, 1.35), tree_mats(*greens[i]), (180, 200), sc=2.6, block=14)
    lib['pine0'] = L(pine_tall, tree_mats('#3f6a4a', '#335a40', '#4f7a54'), (90, 150), sc=2.8, block=9)
    lib['bloomtree'] = L(tree_bloom(2), dict(tree_mats('#6a9050', '#587a44', '#82a862'), bloom=dict(base='#f0c8d4')), (120, 130), sc=2.6, block=10)
    for i in range(3):
        lib[f'bush{i}'] = L(bush(i), tree_mats(*greens[i]), (64, 50), sc=2.6, block=7, anchor=0.8)
    lib['rosebush0'] = L(flower_bush(1), dict(tree_mats(*greens[0]), bloom=dict(base='#e05a6a')), (64, 54), sc=2.6, block=7, anchor=0.8)
    lib['rosebush1'] = L(flower_bush(2), dict(tree_mats(*greens[1]), bloom=dict(base='#f4e2b0')), (64, 54), sc=2.6, block=7, anchor=0.8)
    lib['rosebush2'] = L(flower_bush(3), dict(tree_mats(*greens[2]), bloom=dict(base='#b48ad8')), (64, 54), sc=2.6, block=7, anchor=0.8)
    for i in range(2):
        lib[f'fern{i}'] = L(fern(i), tree_mats('#4e8a50', '#3e7444', '#62a060'), (60, 40), sc=2.4, block=0, anchor=0.75)
    lib['topiary_ball'] = L(topiary_ball, dict(tree_mats('#4f8048', '#3f6c40', '#6a9a52'), pot=dict(base='#b86a48'), potrim=dict(base='#c87e58')), (50, 80), sc=2.4, block=7)
    lib['topiary_cone'] = L(topiary_cone, dict(tree_mats('#4f8048', '#3f6c40', '#6a9a52'), pot=dict(base='#b86a48'), potrim=dict(base='#c87e58')), (50, 96), sc=2.4, block=7)
    lib['urn'] = L(urn, dict(STONE, **tree_mats(), bloom=dict(base='#e87a8a')), (50, 60), sc=2.4, block=7)
    lib['bench'] = L(bench, WOOD, (70, 50), sc=2.4, block=8, anchor=0.8)
    lib['arbor'] = L(arbor, dict(WOOD, **tree_mats(), bloom=dict(base='#f08aa0')), (80, 100), sc=2.4, block=9)
    lib['gazebo'] = L(gazebo, dict(stone=dict(base='#c8c0b4'), white=dict(base='#ece6dc'), roof=dict(base='#5a7a8e'), gold=dict(base='#e0b65a', spec=True)), (130, 150), sc=2.6, block=20)
    lib['statue'] = L(P.statue, P.STATUE, (90, 120), sc=2.6, block=8)
    lib['fence'] = L(fence, WOOD, (80, 50), sc=2.4, block=0, anchor=0.8)
    lib['signpost'] = L(signpost, WOOD, (50, 70), sc=2.4, block=5)
    lib['lamp'] = L(garden_lamp, LAMPG, (40, 100), sc=2.2, block=8, light=LIGHT_WARM)
    lib['minelamp'] = L(P.minelamp, P.MINELAMP, (70, 130), sc=2.4, block=8, light=dict(LIGHT_WARM, dx=3, dy=-12))
    for i in range(3):
        lib[f'boulder{i}'] = L(boulder(i), dict(P.ROCK, **tree_mats()), (72, 60), sc=2.8, block=9, anchor=0.8)
        lib[f'rock{i}'] = L(boulder(i + 5, 0.7, False), P.ROCK, (54, 44), sc=2.8, block=0, anchor=0.8)
    lib['stump'] = L(stump, dict(bark=dict(base='#6a4a36'), ring=dict(base='#c09a70')), (50, 40), sc=2.4, block=6, anchor=0.8)
    lib['rail'] = L(bridge_rail, STONE, (80, 40), sc=2.4, block=0, anchor=0.75)
    lib['barrel'] = L(P.barrel, P.BARREL, (64, 64), sc=2.6, block=6)
    lib['crate'] = L(P.crate, P.CRATE, (64, 64), sc=2.6, yaw=25, block=6)
    return lib
