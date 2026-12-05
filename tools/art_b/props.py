"""Map props (style B), rendered with the same SDF pipeline as the units."""
import numpy as np
from sdf import Model, render, rot_x, rot_y, rot_z, deg
from shade import shade
from models2 import glow, none_arr, WHITE

SC = 1.45

def sprite(fn, mats, size, yaw=0.0, anchor=0.85, sc=SC):
    W, H = size if isinstance(size, tuple) else (size, size)
    b = render(fn(), W, H, yaw=deg(yaw), anchor=(0.5, anchor), scale=sc)
    return shade(b, mats, 'painted')

# ---- street lamp
LAMP = {'iron': dict(base='#3e4458', spec=True), 'stone': dict(base='#8f8794'),
        'glass': dict(ramp=glow('#a8501a', '#ffb347', '#ffd677', '#ffeeb2'), emit=True)}
def lamp():
    m = Model()
    m.add('cyl', 'stone', c=(0, 1.8, 0), h=1.8, r=4.6, rr=0.8)
    m.add('cyl', 'iron', c=(0, 18, 0), h=16, r=1.3, k=1.5)
    m.add('cyl', 'iron', c=(0, 34.5, 0), h=0.8, r=4.2, rr=0.4, k=0.5)
    m.add('box', 'glass', c=(0, 39.0, 0), b=(3.2, 4.0, 3.2), r=0.8)
    m.add('cap', 'iron', a=(0, 43.6, 0), b=(0, 47, 0), ra=4.4, rb=0.8)
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.add('cap', 'iron', a=(3.0 * sx, 35, 3.0 * sz), b=(3.0 * sx, 43, 3.0 * sz), ra=0.6)
    return m

# ---- barrel
BARREL = {'wood': dict(base='#9a6a3e'), 'hoop': dict(base='#4a4f62', spec=True), 'lid': dict(base='#b88a58')}
def barrel():
    m = Model()
    def bp(lp, ln):
        out = none_arr(len(lp))
        out[(np.abs(lp[:, 1] - 4.0) < 0.8) | (np.abs(lp[:, 1] + 4.0) < 0.8)] = 'hoop'
        out[ln[:, 1] > 0.85] = 'lid'
        return out
    m.add('cap', 'wood', c=(0, 7.5, 0), a=(0, -6.5, 0), b=(0, 6.5, 0), ra=5.2, rb=5.2, paint=bp)
    m.add('ell', 'wood', c=(0, 7.5, 0), r=(6.0, 6.5, 6.0), k=2.0, paint=bp)
    return m

# ---- crate
CRATE = {'wood': dict(base='#a8763e'), 'plank': dict(base='#7a5030')}
def crate():
    m = Model()
    def cp(lp, ln):
        out = none_arr(len(lp))
        edge = (np.abs(lp) > 4.8).sum(-1) >= 2
        out[edge] = 'plank'
        out[(np.abs(lp[:, 0] - lp[:, 1]) < 0.9) & (np.abs(ln[:, 2]) > 0.8)] = 'plank'
        return out
    m.add('box', 'wood', c=(0, 6, 0), b=(6, 6, 6), r=0.8, paint=cp)
    return m

# ---- market stall with striped awning
def stall_mats(c1, c2):
    return {'cloth': dict(base=c1), 'cloth2': dict(base=c2), 'wood': dict(base='#8a5a34'), 'table': dict(base='#b08050'),
            'fruitR': dict(base='#d8453a'), 'fruitO': dict(base='#f0a040'), 'fruitG': dict(base='#8ac050'), 'basket': dict(base='#c8a060')}
def stall():
    m = Model()
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.add('cyl', 'wood', c=(15.0 * sx, 12, 7.0 * sz), h=12, r=0.9)
    m.add('box', 'table', c=(0, 9, 3), b=(16, 1.2, 6), r=0.5)
    m.add('box', 'wood', c=(0, 5, 3), b=(15.5, 4, 5.5), r=0.5)
    def aw(lp, ln):
        out = none_arr(len(lp))
        out[(np.floor((lp[:, 0] + 40) / 4.0) % 2) == 0] = 'cloth2'
        return out
    m.add('box', 'cloth', c=(0, 25.5, 1), R=rot_x(deg(18)), b=(17.5, 0.8, 9.5), r=0.4, paint=aw)
    # scalloped valance at the front
    for i in range(9):
        x = -16 + i * 4.0
        m.add('sph', 'cloth' if i % 2 else 'cloth2', c=(x + 2, 22.8, 10.2), r=2.1)
    rng = np.random.default_rng(3)
    for i in range(14):
        m.add('sph', ['fruitR', 'fruitO', 'fruitG'][i % 3], c=(rng.uniform(-13, 13), 11.4, rng.uniform(0, 6.5)), r=1.6)
    m.add('cyl', 'basket', c=(-11, 11.5, 4), h=1.2, r=3.0, rr=0.4)
    return m

# ---- stone brazier (temple plaza)
BRAZIER = {'stone': dict(base='#c8b8a0'), 'bowl': dict(base='#5a5060', spec=True),
           'fire': dict(ramp=glow('#a03010', '#ff7a2a', '#ffb050', '#ffe0a0'), emit=True)}
def brazier():
    m = Model()
    m.add('cyl', 'stone', c=(0, 2, 0), h=2, r=6, rr=1)
    m.add('cap', 'stone', a=(0, 3, 0), b=(0, 16, 0), ra=2.4, rb=2.0, k=1)
    m.add('cap', 'bowl', a=(0, 17, 0), b=(0, 21, 0), ra=3.0, rb=6.0, k=1)
    m.add('ell', 'fire', c=(0, 22.5, 0), r=(4.6, 2.6, 4.6))
    m.add('cap', 'fire', a=(0, 23, 0), b=(0.6, 28, 0), ra=2.6, rb=0.6)
    return m

# ---- banner pole
def banner_mats(c):
    return {'pole': dict(base='#5a4a5a', spec=True), 'flag': dict(base=c), 'gold': dict(base='#e0b65a', spec=True), 'stone': dict(base='#c8b8a0')}
def banner():
    m = Model()
    m.add('cyl', 'stone', c=(0, 1.5, 0), h=1.5, r=4, rr=0.6)
    m.add('cyl', 'pole', c=(0, 24, 0), h=22, r=0.8)
    m.add('cap', 'pole', a=(-6, 44, 0), b=(6, 44, 0), ra=0.6)
    m.add('sph', 'gold', c=(0, 47, 0), r=1.6)
    def fp(lp, ln):
        out = none_arr(len(lp))
        out[np.abs(lp[:, 1] + 3.0) < 1.0] = 'gold'
        out[(np.abs(lp[:, 0]) < 1.4) & (np.abs(lp[:, 1] - 3) < 1.4)] = 'gold'
        return out
    m.add('box', 'flag', c=(0, 35, 0.8), b=(5.2, 8.5, 0.5), r=0.4, paint=fp)
    for x in (-3.5, 0, 3.5):
        m.add('cap', 'flag', a=(x, 26.5, 0.8), b=(x, 24.5, 0.8), ra=1.6, rb=0.3)
    return m

# ---- statue on plinth (temple plaza)
STATUE = {'stone': dict(base='#c8b8a0'), 'statue': dict(base='#9aa8a0'), 'gold': dict(base='#e0b65a', spec=True)}
def statue():
    m = Model()
    m.add('box', 'stone', c=(0, 5, 0), b=(7, 5, 7), r=1)
    m.add('box', 'gold', c=(0, 10.4, 0), b=(7.4, 0.5, 7.4), r=0.3)
    m.add('cap', 'statue', a=(0, 11, 0), b=(0, 24, 0), ra=4.2, rb=3.0, k=0.5)
    m.add('sph', 'statue', c=(0, 27.5, 0.5), r=3.2, k=1)
    for s in (-1, 1):
        m.add('ell', 'statue', c=(5.0 * s, 23, -1), R=rot_z(deg(-30 * s)), r=(5.0, 1.0, 3.5), k=0.5)  # wings
    return m

# ---- rocks / pine for the mountain pass
ROCK = {'rock': dict(base='#8a8478'), 'rockdk': dict(base='#6a6460')}
def rock(seed=0):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        for i in range(4):
            m.add('ell', 'rock' if i else 'rockdk', c=(rng.uniform(-5, 5), rng.uniform(2, 5), rng.uniform(-3, 3)),
                  R=rot_y(rng.uniform(0, 3)) @ rot_z(rng.uniform(-0.4, 0.4)), r=(rng.uniform(4, 7), rng.uniform(3, 5.5), rng.uniform(3.5, 6)), k=1.5)
        return m
    return f

PINE = {'needle': dict(base='#3f6a4a'), 'trunk': dict(base='#6a4a34'), 'snow': dict(base='#e8eef0')}
def pine():
    m = Model()
    m.add('cyl', 'trunk', c=(0, 4, 0), h=4, r=1.6)
    for i, (y, r) in enumerate(((10, 10), (17, 8), (23, 6), (28, 4))):
        m.add('cap', 'needle', a=(0, y - 3, 0), b=(0, y + 5, 0), ra=r, rb=0.4, k=0.8)
    return m

# ---- quarry: crystal cluster, mine lantern post, cart
CRYST = {'cryst': dict(ramp=glow('#3a2a7a', '#6a5ad0', '#9a8af0', '#d0c8ff'), emit=True), 'rock': dict(base='#4a4652')}
def crystals(seed=0):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        m.add('ell', 'rock', c=(0, 1.5, 0), r=(7, 2.5, 6))
        for i in range(4):
            a = rng.uniform(-0.5, 0.5); b = rng.uniform(-0.5, 0.5); h = rng.uniform(7, 14)
            base = np.array([rng.uniform(-4, 4), 2, rng.uniform(-3, 3)])
            m.add('cap', 'cryst', a=base, b=base + rot_z(a) @ rot_x(b) @ np.array([0, h, 0]), ra=rng.uniform(1.6, 2.6), rb=0.2)
        return m
    return f

MINELAMP = {'wood': dict(base='#7a5434'), 'iron': dict(base='#3e4458', spec=True),
            'glass': dict(ramp=glow('#a8501a', '#ffb347', '#ffd677', '#ffeeb2'), emit=True)}
def minelamp():
    m = Model()
    m.add('box', 'wood', c=(0, 18, 0), b=(1.4, 18, 1.4), r=0.3)
    m.add('box', 'wood', c=(4, 34, 0), b=(5, 1.2, 1.2), r=0.3)
    m.add('cap', 'iron', a=(8, 33, 0), b=(8, 30, 0), ra=0.4)
    m.add('box', 'glass', c=(8, 27, 0), b=(2.2, 3.0, 2.2), r=0.6)
    m.add('cap', 'iron', a=(8, 30.5, 0), b=(8, 31.5, 0), ra=2.6, rb=0.6)
    m.add('cyl', 'iron', c=(8, 23.8, 0), h=0.5, r=2.6)
    return m

CART = {'iron': dict(base='#4f566c', spec=True), 'wood': dict(base='#8a5a34'), 'ore': dict(base='#6a6474'),
        'oreg': dict(ramp=glow('#3a2a7a', '#8a7ae0', '#c0b0ff'), emit=True)}
def cart():
    m = Model()
    m.add('box', 'wood', c=(0, 9, 0), b=(9, 5, 6), r=1)
    m.add('box', 'iron', c=(0, 13.6, 0), b=(9.4, 0.8, 6.4), r=0.3)
    rng = np.random.default_rng(2)
    for i in range(10):
        m.add('sph', 'ore' if i % 3 else 'oreg', c=(rng.uniform(-7, 7), 14.5, rng.uniform(-4, 4)), r=rng.uniform(1.8, 2.8))
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.add('cyl', 'iron', c=(6 * sx, 3, 6.6 * sz), R=rot_x(deg(90)), h=0.8, r=3, rr=0.3)
    return m
