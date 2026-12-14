"""Hi-bit props for the 2026-12-14 Eastward / Owlboy style mock-ups. Same SDF kit as tools/art_b, with more painted
detail (shingles, timber framing, window frames, ivy, flower boxes, moss) because at 2x pixels every material edge
becomes a drawn line. LIB[key] = dict(fn, mats, sc (art px per model unit), yaw, light (Godot light or None))."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b'), os.path.join(HERE, '..', 'mapmaker')]
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg
from models2 import glow, none_arr
import props as P
import props_lush as PL

GLASS_DAY = dict(base='#5a7a9a', spec=True, spec_t=0.8)
GLASS_LIT = dict(ramp=glow('#8a4a14', '#e8902e', '#ffc35a', '#ffe7a8'), emit=True)
FLAME = dict(ramp=glow('#7a2a08', '#d8581a', '#ff9a2a', '#ffd070', '#fff0c0'), emit=True)


def _noise3(p, f=1.0):
    return (np.sin(p[:, 0] * 1.7 * f + np.sin(p[:, 1] * 2.3 * f)) * np.sin(p[:, 1] * 1.9 * f + np.sin(p[:, 2] * 1.6 * f))
            * np.sin(p[:, 2] * 2.1 * f + p[:, 0] * 0.7 * f))


def shingles(dark='roofdk', alt='roof2', moss=None):
    """rows of shingles on a roof slab (local x along the ridge, local z down the slope)"""
    def f(lp, ln):
        out = none_arr(len(lp))
        row = np.floor((lp[:, 2] + 20) / 2.4).astype(int)
        u = lp[:, 0] + (row % 2) * 1.6
        out[(row % 3) == 1] = alt
        out[((lp[:, 2] + 20) % 2.4) < 0.55] = dark            # row shadow line
        out[(np.abs((u % 3.2) - 1.6) > 1.35) & (((lp[:, 2] + 20) % 2.4) > 0.55)] = dark   # gaps between shingles
        if moss:
            out[_noise3(lp / 1.6) > 0.55] = moss
        out[ln[:, 1] < -0.2] = dark
        return out
    return f


def plaster(ivy=None, seed=0):
    def f(lp, ln):
        out = none_arr(len(lp))
        n = _noise3(lp / 2.2 + seed)
        out[n > 0.42] = 'white2'
        if ivy is not None:
            iv = _noise3(lp / 3.4 + seed * 3.1) + (2.0 - lp[:, 1] / 10.0) * 0.25
            out[(iv > 0.55)] = 'ivy'
            out[(iv > 0.80)] = 'ivy2'
        return out
    return f


def cottage(seed=0, lit=False, ivy=True, width=18.0, depth=12.0, wall_h=11.0, chimney=True, sign=False):
    """timber-frame cottage: stone footing, plaster with dark beams, shingled roof with moss, chimney, framed windows,
    plank door, flower box"""
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        W_, D_ = width, depth
        m.add('box', 'stone', c=(0, 1.8, 0), b=(W_ + 0.8, 1.8, D_ + 0.8), r=0.6, paint=PL._moss if ivy else None)
        y0 = 3.6
        m.add('box', 'white', c=(0, y0 + wall_h / 2, 0), b=(W_, wall_h / 2, D_), r=0.4, paint=plaster(ivy, seed))
        # timber frame on the front (z+) and side (x+)
        for x in np.linspace(-W_ + 0.6, W_ - 0.6, 4):
            m.add('box', 'beam', c=(x, y0 + wall_h / 2, D_ + 0.15), b=(0.75, wall_h / 2, 0.35))
        m.add('box', 'beam', c=(0, y0 + 0.5, D_ + 0.2), b=(W_, 0.6, 0.4))
        m.add('box', 'beam', c=(0, y0 + wall_h - 0.4, D_ + 0.2), b=(W_ + 0.3, 0.7, 0.45))
        for z in np.linspace(-D_ + 0.6, D_ - 0.6, 3):
            m.add('box', 'beam', c=(W_ + 0.15, y0 + wall_h / 2, z), b=(0.35, wall_h / 2, 0.75))
        # diagonal braces in the outer bays
        bay = (2 * W_ - 1.2) / 3
        for sx in (-1, 1):
            cx = sx * (W_ - 0.6 - bay / 2)
            m.add('cap', 'beam', a=(cx - bay / 2 * sx * 0.8, y0 + 1.0, D_ + 0.15), b=(cx + bay / 2 * sx * 0.8, y0 + wall_h - 1.2, D_ + 0.15), ra=0.45)
        # door (middle bay) with frame
        m.add('box', 'beam', c=(0, y0 + 4.0, D_ + 0.25), b=(3.0, 4.3, 0.4), r=0.2)
        def planks(lp, ln):
            out = none_arr(len(lp)); out[(np.abs(((lp[:, 0] + 10) % 1.6) - 0.8) > 0.62)] = 'doordk'
            out[np.abs(lp[:, 1] - 1.2) < 0.35] = 'iron'
            return out
        m.add('box', 'door', c=(0, y0 + 3.7, D_ + 0.5), b=(2.2, 3.7, 0.3), r=0.15, paint=planks)
        m.add('sph', 'iron', c=(1.3, y0 + 3.6, D_ + 0.85), r=0.35)
        # windows: frame, glass with cross bars, sill + flower box
        for wx in (-W_ + 0.6 + bay / 2, W_ - 0.6 - bay / 2):
            m.add('box', 'frame', c=(wx, y0 + 6.2, D_ + 0.3), b=(2.7, 2.6, 0.35), r=0.2)
            def bars(lp, ln):
                out = none_arr(len(lp)); out[(np.abs(lp[:, 0]) < 0.28) | (np.abs(lp[:, 1]) < 0.28)] = 'frame'; return out
            m.add('box', 'glass', c=(wx, y0 + 6.2, D_ + 0.55), b=(2.0, 1.9, 0.2), paint=bars)
            m.add('box', 'box', c=(wx, y0 + 3.1, D_ + 1.1), b=(2.9, 0.8, 0.9), r=0.25)
            for i in range(5):
                fx = wx - 2.2 + i * 1.1
                m.add('sph', 'leaf' if i % 2 else 'flower' if rng.random() < 0.6 else 'flower2', c=(fx, y0 + 4.1 + rng.uniform(0, 0.4), D_ + 1.2), r=0.75)
        # side window
        m.add('box', 'frame', c=(W_ + 0.3, y0 + 6.2, -3.0), b=(0.35, 2.4, 2.2), r=0.2)
        m.add('box', 'glass', c=(W_ + 0.55, y0 + 6.2, -3.0), b=(0.2, 1.8, 1.6))
        top = y0 + wall_h
        # roof: two slabs + ridge beam, overhanging
        for s_ in (-1, 1):
            m.add('box', 'roof', c=(0, top + 5.4, 6.8 * s_), R=rot_x(deg(38 * s_)), b=(W_ + 2.2, 0.9, 9.4), r=0.3,
                  paint=shingles(moss='moss' if ivy else None))
        m.add('cap', 'beam', a=(-W_ - 2.2, top + 11.2, 0), b=(W_ + 2.2, top + 11.2, 0), ra=0.9)
        # gable triangle walls (plaster)
        for sx in (-1, 1):
            m.add('tri', 'white', c=(sx * (W_ - 0.4), top + 4.6, 0), R=rot_y(deg(90)), w=D_ - 0.5, h=9.4, d=0.5, paint=plaster(None, seed))
        if chimney:
            cx = W_ * 0.5 * (1 if seed % 2 else -1)
            def bricks(lp, ln):
                out = none_arr(len(lp)); row = np.floor(lp[:, 1] / 1.1).astype(int)
                out[((lp[:, 1] % 1.1) < 0.25) | (np.abs(((lp[:, 0] + lp[:, 2] + (row % 2) * 1.0) % 2.0) - 1.0) > 0.85)] = 'brickdk'
                return out
            m.add('box', 'brick', c=(cx, top + 11, -3.5), b=(1.8, 5.2, 1.8), r=0.2, paint=bricks)
            m.add('box', 'stone', c=(cx, top + 16.4, -3.5), b=(2.2, 0.5, 2.2), r=0.2)
        if sign:
            m.add('cap', 'iron', a=(W_ - 1, y0 + 9.5, D_ + 0.4), b=(W_ - 1, y0 + 9.5, D_ + 4.4), ra=0.3)
            m.add('box', 'sign', c=(W_ - 1, y0 + 7.6, D_ + 3.6), b=(0.3, 1.6, 2.4), r=0.2)
        return m
    return f


def well():
    m = Model()
    def bricks(lp, ln):
        out = none_arr(len(lp)); a = np.degrees(np.arctan2(lp[:, 0], lp[:, 2])); row = np.floor(lp[:, 1] / 1.4).astype(int)
        out[((lp[:, 1] % 1.4) < 0.3) | (np.abs(((a + row * 11 + 720) % 22) - 11) > 10)] = 'stone2'
        out[ln[:, 1] > 0.7] = 'stone'
        return out
    m.add('cyl', 'stone', c=(0, 3.0, 0), h=3.0, r=6.0, rr=0.5, paint=bricks)
    m.add('cyl', 'water', c=(0, 5.3, 0), h=0.4, r=4.6, sub=False)
    for s in (-1, 1):
        m.add('box', 'beam', c=(5.2 * s, 9.0, 0), b=(0.6, 6.0, 0.6), r=0.2)
    m.add('cap', 'beam', a=(-5.8, 14.2, 0), b=(5.8, 14.2, 0), ra=0.5)
    for s in (-1, 1):
        m.add('box', 'roof', c=(0, 16.0, 2.6 * s), R=rot_x(deg(35 * s)), b=(7.6, 0.5, 3.6), r=0.2, paint=shingles())
    m.add('cap', 'rope', a=(0, 14.0, 0), b=(0, 9.5, 0), ra=0.2)
    m.add('cyl', 'wood', c=(0, 8.6, 0), h=1.0, r=1.2, rr=0.2)
    return m


def lamppost(lit=True):
    def f():
        m = Model()
        m.add('cyl', 'stone', c=(0, 0.8, 0), h=0.8, r=2.2, rr=0.3)
        m.add('cap', 'iron', a=(0, 1, 0), b=(0, 22, 0), ra=0.6, rb=0.45)
        m.add('cap', 'iron', a=(0, 21, 0), b=(3.2, 22.5, 0), ra=0.35)
        m.add('box', 'iron', c=(3.4, 20.6, 0), b=(1.5, 0.3, 1.5), r=0.1)
        m.add('box', 'glass' if lit else 'glassoff', c=(3.4, 18.6, 0), b=(1.1, 1.7, 1.1), r=0.25)
        m.add('box', 'iron', c=(3.4, 16.7, 0), b=(1.3, 0.3, 1.3), r=0.1)
        return m
    return f


def sacks(seed=0):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        for i in range(3):
            x, z = rng.uniform(-4, 4), rng.uniform(-3, 3)
            m.add('ell', 'sack', c=(x, 3.2, z), r=(3.0, 3.4, 2.6), k=0.8)
            m.add('cap', 'rope', a=(x, 6.2, z), b=(x + 0.3, 7.4, z), ra=0.6, rb=0.3)
        return m
    return f


def fence_run(n=4):
    def f():
        m = Model()
        for i in range(n):
            x = (i - (n - 1) / 2) * 7
            m.add('box', 'wood', c=(x, 4.2, 0), b=(0.8, 4.2, 0.8), r=0.25)
            m.add('box', 'wood', c=(x, 8.6, 0), R=rot_y(deg(45)), b=(0.7, 0.4, 0.7))
        for y in (3.2, 6.6):
            m.add('box', 'wood2', c=(0, y, 0.4), b=((n - 1) * 3.5 + 1.6, 0.55, 0.3), r=0.15)
        return m
    return f


def market_cart():
    m = P.cart() if hasattr(P, 'cart') else Model()
    return m


def flowerbed(seed=0):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        m.add('box', 'stone', c=(0, 1.2, 0), b=(9, 1.2, 4), r=0.6)
        m.add('box', 'soil', c=(0, 2.2, 0), b=(8.2, 0.6, 3.2), r=0.4)
        for i in range(14):
            x, z = rng.uniform(-7.5, 7.5), rng.uniform(-2.6, 2.6)
            m.add('sph', 'leaf', c=(x, 3.4, z), r=1.4, k=0.6)
            if rng.random() < 0.6:
                m.add('sph', ['flower', 'flower2', 'flower3'][i % 3], c=(x + 0.3, 4.6, z + 0.5), r=0.7)
        return m
    return f


def ruin_arch(seed=0):
    """broken stone arch with moss (sky island)"""
    def f():
        m = Model()
        def blocks(lp, ln):
            out = none_arr(len(lp)); row = np.floor(lp[:, 1] / 2.6).astype(int)
            out[((lp[:, 1] % 2.6) < 0.45) | (np.abs(((lp[:, 0] + lp[:, 2] + (row % 2) * 2.0 + 40) % 4.0) - 2.0) > 1.75)] = 'stone2'
            out[(_noise3(lp / 3.0 + seed) > 0.35) & (ln[:, 1] > -0.1)] = 'moss'
            out[(_noise3(lp / 2.2 + seed) > 0.6) & (ln[:, 1] > 0.3)] = 'moss2'
            return out
        m.add('tor', 'stone', c=(0, 22, 0), R=rot_x(deg(90)), paint=blocks).p.update(R=9.0, r=2.6)
        m.add('box', 'stone', c=(0, 11, 0), b=(14, 11, 4), sub=True)      # cut away the lower half of the ring
        m.add('box', 'stone', c=(9, 30, 0), b=(6, 10, 4), sub=True)       # broken right side
        m.add('box', 'stone', c=(-9, 12, 0), b=(3, 12, 3), r=0.5, paint=blocks)
        m.add('box', 'stone', c=(9, 7, 0), b=(3, 7, 3), r=0.5, paint=blocks)
        m.add('box', 'stone', c=(13, 1.0, 6), R=rot_y(deg(20)), b=(2.4, 1.0, 1.6), r=0.4, paint=blocks)
        m.add('box', 'stone', c=(-14, 1.0, 5), R=rot_y(deg(-10)), b=(1.8, 1.0, 1.4), r=0.4, paint=blocks)
        return m
    return f


def broken_pillar(seed=0, h=14):
    def f():
        m = Model()
        def fl(lp, ln):
            out = none_arr(len(lp)); a = np.degrees(np.arctan2(lp[:, 0], lp[:, 2]))
            out[np.abs(((a + 720) % 30) - 15) > 12.5] = 'stone2'
            out[(_noise3(lp / 2.8 + seed) > 0.3) & (ln[:, 1] > 0.0)] = 'moss'
            out[ln[:, 1] > 0.8] = 'stonetop'
            return out
        m.add('box', 'stone', c=(0, 1.2, 0), b=(4.2, 1.2, 4.2), r=0.4, paint=fl)
        m.add('cyl', 'stone', c=(0, 2.4 + h / 2, 0), h=h / 2, r=2.8, rr=0.3, paint=fl)
        m.add('box', 'stone', c=(1.5, 2.4 + h + 1.0, 0), R=rot_z(deg(25)), b=(3, 2.0, 3.4), sub=True)
        return m
    return f


def banner_pole(col='banner'):
    def f():
        m = Model()
        m.add('cap', 'wood', a=(0, 0, 0), b=(0, 30, 0), ra=0.6)
        m.add('sph', 'gold', c=(0, 30.6, 0), r=1.0)
        m.add('cap', 'wood', a=(0, 28, 0), b=(7, 28, 0), ra=0.35)
        def stripe(lp, ln):
            out = none_arr(len(lp)); out[np.abs(lp[:, 1] + 2) < 1.0] = 'gold'; out[lp[:, 1] < -6.5] = col + 'dk'; return out
        m.add('box', col, c=(3.6, 20.5, 0), R=rot_z(deg(-3)), b=(3.0, 7.5, 0.3), r=0.2, paint=stripe)
        return m
    return f


# ----------------------------------------------------------------------------------------------- palettes
def mats_village(lit=False):
    return {'stone': dict(base='#9a948a'), 'stone2': dict(base='#7e786e'), 'white': dict(base='#e6d6b4'), 'white2': dict(base='#d6c19a'),
            'beam': dict(base='#6a4630'), 'roof': dict(base='#b0563a'), 'roof2': dict(base='#9a4a34'), 'roofdk': dict(base='#6a2e28'),
            'moss': dict(base='#7a9a40'), 'ivy': dict(base='#4f8a3a'), 'ivy2': dict(base='#6aa848'),
            'door': dict(base='#7a4e2e'), 'doordk': dict(base='#5a3622'), 'iron': dict(base='#3e4252', spec=True),
            'frame': dict(base='#5a3a28'), 'glass': GLASS_LIT if lit else GLASS_DAY, 'box': dict(base='#8a5a34'),
            'leaf': dict(base='#5a9040'), 'flower': dict(base='#e85a6a'), 'flower2': dict(base='#f0c050'), 'flower3': dict(base='#8a7ae0'),
            'brick': dict(base='#a0503a'), 'brickdk': dict(base='#6a3028'), 'sign': dict(base='#c08a4a'),
            'water': dict(base='#3a6a9a', spec=True), 'rope': dict(base='#c8a878'), 'wood': dict(base='#8a5e3c'), 'wood2': dict(base='#a0703e'),
            'glassoff': dict(base='#6a7a8a'), 'sack': dict(base='#d8c08a'), 'soil': dict(base='#6a4a34'), 'gold': dict(base='#e8b84a', spec=True),
            'banner': dict(base='#3a6ac0'), 'bannerdk': dict(base='#2a4a90'), 'stonetop': dict(base='#b0aa9e'), 'moss2': dict(base='#9ab850'),
            'hoop': dict(base='#4a4a58', spec=True), 'lid': dict(base='#a87848'), 'plank': dict(base='#6a4428'),
            'leaf2': dict(base='#467a36'), 'leaf3': dict(base='#7ab050'), 'bark': dict(base='#6a4a36'), 'bloom': dict(base='#f0b8c8'),
            'hay': dict(base='#e0b860'), 'hay2': dict(base='#c89a48')}


def tree_greens(k=0):
    g = [('#5a9a3e', '#3e7a3a', '#86c050'), ('#4a8a48', '#346a42', '#72b050'), ('#6a9a38', '#4e7e34', '#98c44e')][k % 3]
    return {'leaf': dict(base=g[0]), 'leaf2': dict(base=g[1]), 'leaf3': dict(base=g[2]), 'bark': dict(base='#6a4a36'),
            'bloom': dict(base='#f6c0d0'), 'stem': dict(base='#5a7a34')}


LIGHT_LAMP = dict(color='#ffc46a', energy=1.4, radius=110, height=40, dy=-37)
LIGHT_WIN = dict(color='#ffb258', energy=0.9, radius=70, height=20, dy=-20)


def tree_hb(seed=0, size=1.0, blossom=False):
    """Owlboy-style tree: the canopy is many round leaf clumps (each gets its own lit top and shadowed underside once
    shaded), a short thick trunk with root flares"""
    def f():
        m = Model(); rng = np.random.default_rng(seed); s = size
        m.add('cap', 'bark', a=(0, 0, 0), b=(0, 13 * s, 0), ra=3.0 * s, rb=2.2 * s, k=0.6)
        for a in range(4):
            ang = a * np.pi / 2 + 0.6
            m.add('cap', 'bark', a=(0, 2.0 * s, 0), b=(np.sin(ang) * 5 * s, 0.2, np.cos(ang) * 5 * s), ra=1.6 * s, rb=0.6 * s, k=1.0)
        for sx in (-1, 1):
            m.add('cap', 'bark', a=(0, 10 * s, 0), b=(6 * sx * s, 17 * s, 0.5), ra=1.2 * s, rb=0.8 * s, k=0.8)
        # clumps on an ellipsoid shell + a core
        m.add('ell', 'leaf2', c=(0, 24 * s, 0), r=(12 * s, 9.5 * s, 10 * s))
        n = 26
        for i in range(n):
            u = rng.uniform(-1, 1); th = rng.uniform(0, 2 * np.pi)
            d = np.array([np.sqrt(1 - u * u) * np.cos(th), u * 0.85, np.sqrt(1 - u * u) * np.sin(th)])
            c = np.array([0, 24 * s, 0]) + d * np.array([12, 9.5, 10]) * s * 0.92
            r = rng.uniform(3.2, 4.6) * s
            mat = 'leaf3' if d[1] > 0.35 else 'leaf' if d[1] > -0.3 else 'leaf2'
            m.add('sph', mat, c=tuple(c), r=r, k=0.25 * s)
            if blossom and rng.random() < 0.5 and d[1] > -0.2:
                m.add('sph', 'bloom', c=tuple(c + d * r * 0.8), r=0.9 * s)
        return m
    return f


def bush_hb(seed=0, size=1.0, flowers=False):
    def f():
        m = Model(); rng = np.random.default_rng(seed); s = size
        for i in range(9):
            a = rng.uniform(0, 2 * np.pi); rr = rng.uniform(0, 4.5) * s
            c = (np.cos(a) * rr, 3.2 * s + rng.uniform(0, 2.5) * s, np.sin(a) * rr * 0.8)
            m.add('sph', 'leaf3' if c[1] > 4.5 * s else 'leaf', c=c, r=rng.uniform(2.4, 3.4) * s, k=0.2)
            if flowers and rng.random() < 0.6:
                m.add('sph', ['flower', 'flower2', 'flower3'][i % 3], c=(c[0], c[1] + 2.4 * s, c[2] + 1.0), r=0.7 * s)
        return m
    return f


def keep_mats(look='day'):
    return {'stone': dict(base='#b4aa9a'), 'stonedk': dict(base='#857a6e'), 'stonetop': dict(base='#cbbfa8'), 'spike': dict(base='#5a5662', spec=True),
            'iron': dict(base='#4a4e60', spec=True), 'wood': dict(base='#9a6a40'), 'wooddk': dict(base='#5a3a28'),
            'ember': GLASS_LIT, 'banner': dict(base='#3a64c0'), 'bannerdk': dict(base='#28448a')}


def rope_bridge(n=9, vertical=False):
    """plank bridge with rope rails and posts (sky island gaps)"""
    def f():
        m = Model(); rng = np.random.default_rng(n)
        L = n * 3.2
        for i in range(n):
            x = -L / 2 + 1.6 + i * 3.2
            m.add('box', 'wood2' if i % 2 else 'wood', c=(x, 0.6 + rng.uniform(-0.15, 0.15), 0), R=rot_y(deg(rng.uniform(-4, 4))), b=(1.35, 0.4, 5.2), r=0.2)
        for s in (-1, 1):
            m.add('cap', 'rope', a=(-L / 2, 5.5, 5.6 * s), b=(L / 2, 5.5, 5.6 * s), ra=0.35)
            for x in (-L / 2, L / 2):
                m.add('cyl', 'wood', c=(x, 3.2, 5.6 * s), h=3.2, r=0.75, rr=0.2)
            for i in range(0, n, 2):
                x = -L / 2 + 1.6 + i * 3.2
                m.add('cap', 'rope', a=(x, 1.0, 5.6 * s), b=(x, 5.5, 5.6 * s), ra=0.2)
        return m
    return f


def cloud_sprite(seed, w, h):
    """Owlboy-style cloud: overlapping round puffs, 4 tones (lit tops, blue-violet undersides), no outline"""
    from PIL import Image
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    val = np.full((h, w), -1.0)
    for i in range(int(w / 9)):
        cx = rng.uniform(0.12, 0.88) * w; r = rng.uniform(0.18, 0.42) * h * (1.2 - abs(cx / w - 0.5))
        cy = h * 0.72 - r * rng.uniform(0.2, 0.9)
        d = np.hypot(xx - cx, (yy - cy) * 1.1)
        inside = d < r
        shade_ = 1 - ((yy - (cy - r * 0.55)) / (r * 1.6)).clip(0, 1)     # lit from above
        val = np.where(inside, np.maximum(val, shade_ * 0.85 + 0.15), val)
    val = np.where(yy > h * 0.74, -1, val)
    cols = np.array([(150, 160, 214), (186, 200, 236), (226, 236, 250), (255, 255, 255)], np.uint8)
    q = np.clip((val * 4).astype(int), 0, 3)
    img = np.zeros((h, w, 4), np.uint8)
    img[val >= 0, :3] = cols[q[val >= 0]]; img[val >= 0, 3] = 255
    return Image.fromarray(img, 'RGBA')


def ruin_wall(length=30.0, seed=0, h=12.0):
    """broken courtyard wall: stone courses, crenels, a jagged broken top, rubble at the foot"""
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        def courses(lp, ln):
            out = none_arr(len(lp)); row = np.floor((lp[:, 1] + 30) / 2.2).astype(int)
            out[(((lp[:, 1] + 30) % 2.2) < 0.45) | (np.abs(((lp[:, 0] + (row % 2) * 2.2 + 60) % 4.4) - 2.2) > 1.95)] = 'stone2'
            out[(_noise3(lp / 2.6 + seed) > 0.5) & (lp[:, 1] < -3)] = 'moss'
            out[ln[:, 1] > 0.8] = 'stonetop'
            return out
        m.add('box', 'stone', c=(0, h / 2, 0), b=(length / 2, h / 2, 2.4), r=0.4, paint=courses)
        n = int(length / 5)
        for i in range(n):
            x = -length / 2 + 2.5 + i * 5
            if rng.random() < 0.75:
                m.add('box', 'stone', c=(x, h + 1.4, 0), b=(1.6, 1.4, 2.4), r=0.3, paint=courses)
        for i in range(3):   # broken notches
            x = rng.uniform(-length / 2, length / 2)
            m.add('box', 'stone', c=(x, h + 1, 0), R=rot_z(deg(rng.uniform(-30, 30))), b=(rng.uniform(2, 4), rng.uniform(3, 6), 4), sub=True)
        for i in range(5):
            m.add('box', 'stone', c=(rng.uniform(-length / 2, length / 2), 0.8, rng.uniform(2.5, 5)), R=rot_y(rng.uniform(0, 3)),
                  b=(rng.uniform(0.8, 1.6), 0.8, rng.uniform(0.8, 1.4)), r=0.3)
        return m
    return f


def brazier_hb():
    m = Model()
    def fl(lp, ln):
        out = none_arr(len(lp)); a = np.degrees(np.arctan2(lp[:, 0], lp[:, 2]))
        out[np.abs(((a + 720) % 45) - 22.5) > 20] = 'stone2'; out[ln[:, 1] > 0.8] = 'stonetop'; return out
    m.add('box', 'stone', c=(0, 1.2, 0), b=(4.6, 1.2, 4.6), r=0.4, paint=fl)
    m.add('cyl', 'stone', c=(0, 7, 0), h=4.6, r=1.8, rr=0.3, paint=fl)
    m.add('cap', 'iron', a=(0, 11.4, 0), b=(0, 14.2, 0), ra=2.0, rb=4.4, k=0.6)
    for i in range(6):
        a = i / 6 * 2 * np.pi
        m.add('cap', 'iron', a=(np.sin(a) * 4.0, 13.6, np.cos(a) * 4.0), b=(np.sin(a) * 5.0, 16.0, np.cos(a) * 5.0), ra=0.5, rb=0.1)
    m.add('ell', 'flame', c=(0, 14.8, 0), r=(3.6, 1.6, 3.6))
    m.add('cap', 'flame', a=(0, 15, 0), b=(0.6, 21, 0.2), ra=2.6, rb=0.3)
    m.add('cap', 'flame', a=(-1.6, 15, 0.6), b=(-2.4, 19, 0.6), ra=1.4, rb=0.2)
    return m


def winged_statue():
    m = Model()
    def fl(lp, ln):
        out = none_arr(len(lp)); out[(_noise3(lp / 2.0) > 0.45) & (ln[:, 1] > 0.2)] = 'moss'; return out
    m.add('box', 'stone', c=(0, 4, 0), b=(6, 4, 6), r=0.8)
    m.add('box', 'stonetop', c=(0, 8.4, 0), b=(6.4, 0.4, 6.4), r=0.2)
    m.add('cap', 'statue', a=(0, 9, 0), b=(0, 22, 0), ra=4.0, rb=2.6, k=0.6, paint=fl)
    m.add('sph', 'statue', c=(0, 25.0, 0.6), r=2.9, k=0.8, paint=fl)
    m.add('cap', 'statue', a=(0, 22, 1.2), b=(0, 12, 6.0), ra=1.0, rb=0.8)     # sword held down
    for s in (-1, 1):
        m.add('ell', 'statue', c=(6.0 * s, 21, -1.5), R=rot_z(deg(-35 * s)), r=(6.0, 1.0, 3.2), k=0.5, paint=fl)
        m.add('ell', 'statue', c=(8.5 * s, 25, -2.0), R=rot_z(deg(-55 * s)), r=(4.0, 0.8, 2.2), k=0.4, paint=fl)
    m.add('sph', 'rune', c=(-0.9, 25.4, 3.3), r=0.5); m.add('sph', 'rune', c=(0.9, 25.4, 3.3), r=0.5)
    return m
