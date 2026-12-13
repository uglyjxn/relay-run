"""0.39 Last Stand: dark-fantasy props for Hollow Hill (same SDF kit as props_lush): dead trees, graves, braziers,
stakes, a tattered banner, and dark-palette pillars / boulders / bushes (dpillar*, dboulder*, dbush*). add(lib) puts them in the map maker library."""
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg
from models2 import glow, none_arr
import props_lush as PL

def deadtree(seed=0, size=1.0):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        m.add('cap', 'bark', a=(0, 0, 0), b=(0.8, 20 * size, 0.4), ra=2.8 * size, rb=1.2 * size, k=0.5)
        for i in range(6):
            y = rng.uniform(9, 19) * size; a = rng.uniform(0, 2 * np.pi); L = rng.uniform(6, 11) * size
            tip = (np.cos(a) * L, y + rng.uniform(3, 8) * size, np.sin(a) * L * 0.7)
            m.add('cap', 'bark', a=(0.4, y, 0), b=tip, ra=1.0 * size, rb=0.3 * size, k=0.8)
            a2 = a + rng.uniform(-0.8, 0.8)
            m.add('cap', 'bark', a=tip, b=(tip[0] + np.cos(a2) * 4 * size, tip[1] + 3 * size, tip[2] + np.sin(a2) * 3 * size), ra=0.5 * size, rb=0.2 * size)
        for i in range(3):
            a = i * 2.1
            m.add('cap', 'bark', a=(0, 1, 0), b=(np.cos(a) * 6 * size, 0.2, np.sin(a) * 6 * size), ra=1.4 * size, rb=0.6 * size)
        return m
    return f

def grave(seed=0):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        tilt = rot_z(rng.uniform(-0.18, 0.18)) @ rot_x(rng.uniform(-0.12, 0.05))
        m.add('box', 'stone', c=(0, 6, 0), R=tilt, b=(4.2, 6.0, 1.3), r=0.8)
        m.add('cyl', 'stone', c=(0, 11.5, 0), R=tilt @ rot_x(deg(90)), h=1.3, r=4.2, rr=0.6)
        if seed % 2:
            m.add('box', 'stone2', c=(0, 19, 0), R=tilt, b=(0.9, 4.0, 0.9))
            m.add('box', 'stone2', c=(0, 20, 0), R=tilt, b=(3.0, 0.9, 0.9))
        m.add('ell', 'dirt', c=(0, 0.2, 4.5), r=(4.0, 0.9, 5.0))
        return m
    return f

def brazier():
    m = Model()
    m.add('cyl', 'iron', c=(0, 1.0, 0), h=1.0, r=3.6, rr=0.4)
    for i in range(3):
        a = i * 2 * np.pi / 3
        m.add('cap', 'iron', a=(np.cos(a) * 3.2, 1.5, np.sin(a) * 3.2), b=(np.cos(a) * 2.2, 13, np.sin(a) * 2.2), ra=0.7)
    m.add('cyl', 'iron', c=(0, 14.5, 0), h=1.8, r=4.6, rr=0.6)
    m.add('ell', 'fire', c=(0, 18.0, 0), r=(3.6, 4.4, 3.6))
    m.add('cap', 'fire', a=(0, 19, 0), b=(0.6, 25, 0.2), ra=2.4, rb=0.2)
    return m

def stakes(seed=0):
    def f():
        m = Model(); rng = np.random.default_rng(seed)
        for i in range(5):
            x = (i - 2) * 3.4
            h = rng.uniform(9, 13)
            lean = rot_x(deg(-28)) @ rot_z(rng.uniform(-0.1, 0.1))
            base = np.array([x, 0.5, 0.0])
            tip = base + lean @ np.array([0, h, 0])
            m.add('cap', 'wood', a=tuple(base), b=tuple(tip), ra=1.1, rb=0.15)
        m.add('box', 'wood2', c=(0, 3.5, -1.0), b=(9.0, 0.6, 0.6), r=0.2)
        return m
    return f

def banner_pole():
    m = Model()
    m.add('cap', 'wood', a=(0, 0, 0), b=(0, 30, 0), ra=0.9)
    m.add('cap', 'iron', a=(-5, 28, 0), b=(5, 28, 0), ra=0.5)
    def rag(lp, ln):
        out = none_arr(len(lp)); out[(lp[:, 1] < -6) & ((lp[:, 0] * 3).astype(int) % 2 == 0)] = 'clothdk'; return out
    m.add('box', 'cloth', c=(0, 20, 0.6), b=(4.4, 7.5, 0.3), r=0.2, paint=rag)
    return m

FIRE = dict(ramp=glow('#7a1e08', '#e8601a', '#ffb347', '#ffe8a0'), emit=True)
GHOST_LIGHT = dict(color='#ff9a4a', energy=1.0, radius=110, height=45, dy=-16)
STONE_D = {'stone': dict(base='#6e6a72'), 'stone2': dict(base='#5a5660'), 'dirt': dict(base='#4a3e36')}
def add(lib):
    L = PL.L
    bark = {'bark': dict(base='#3e3438')}
    lib['deadtree0'] = L(deadtree(1, 1.9), bark, (260, 300), sc=3.3, block=10)
    lib['deadtree1'] = L(deadtree(5, 2.4), bark, (320, 360), sc=3.3, block=12)
    lib['deadtree2'] = L(deadtree(9, 1.5), bark, (220, 240), sc=3.3, block=8)
    for i in range(4):
        lib[f'grave{i}'] = L(grave(i), STONE_D, (64, 90), sc=3.0, block=6, anchor=0.8)
    lib['brazier'] = L(brazier, {'iron': dict(base='#2e2a36', spec=True), 'fire': FIRE}, (50, 90), sc=2.4, block=8, light=GHOST_LIGHT)
    lib['stakes0'] = L(stakes(2), {'wood': dict(base='#5a4434'), 'wood2': dict(base='#4a382c')}, (70, 60), sc=2.4, block=6, anchor=0.8)
    lib['stakes1'] = L(stakes(7), {'wood': dict(base='#5a4434'), 'wood2': dict(base='#4a382c')}, (70, 60), sc=2.4, yaw=40, block=6, anchor=0.8)
    lib['banner'] = L(banner_pole, {'wood': dict(base='#4a382c'), 'iron': dict(base='#2e2a36', spec=True), 'cloth': dict(base='#6a1e24'), 'clothdk': dict(base='#4a1418')}, (50, 100), sc=2.4, block=6)
    for i in range(3):
        lib[f'dpillar{i}'] = L(PL.pillar(i), dict(STONE_D, **PL.tree_mats('#4e5a3e', '#3e4a34', '#5e6a48')), (70, 110), sc=2.9, block=8)
    for i in range(3):
        lib[f'dboulder{i}'] = L(PL.boulder(i), dict({'rock': dict(base='#5a5660'), 'rockdk': dict(base='#46424c')}, **PL.tree_mats('#4e5a3e', '#3e4a34', '#5e6a48')), (72, 60), sc=2.8, block=9, anchor=0.8)
        lib[f'dbush{i}'] = L(PL.bush(i), PL.tree_mats('#4a5236', '#3c442e', '#5a6240', '#3e3438'), (64, 50), sc=2.6, block=7, anchor=0.8)
    return lib
