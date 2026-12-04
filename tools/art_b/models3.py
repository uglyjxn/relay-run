"""Towers + core (style B). Base plinth fixed, the weapon part sits on a turntable joint so it can aim."""
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg
from models import spot, sph_dir
from models2 import glow, none_arr, WHITE

STONE = dict(base='#8f8794')
def plinth(m, r=13.0, h=3.2):
    def pp(lp, ln):
        out = none_arr(len(lp))
        a = np.degrees(np.arctan2(lp[:, 0], lp[:, 2]))
        seam = (np.abs(((a + 360) % 30) - 15) > 14.0) & (np.abs(ln[:, 1]) < 0.5)
        out[seam] = 'stonedk'
        out[ln[:, 1] > 0.8] = 'stonetop'
        return out
    m.add('cyl', 'stone', c=(0, h, 0), h=h, r=r, rr=1.6, k=0, paint=pp)
    m.add('cyl', 'trimwood', c=(0, 2 * h + 0.6, 0), h=0.6, r=r - 2.0, rr=0.4, k=0)
    return 2 * h + 1.2

BASE_MATS = {'stone': STONE, 'stonedk': dict(base='#6a6272'), 'stonetop': dict(base='#a49ca8'), 'trimwood': dict(base='#8a5a34')}


BALLISTA_MATS = dict(BASE_MATS, wood=dict(base='#a8703e'), wooddk=dict(base='#6e4428'), iron=dict(base='#59607a', spec=True),
                     string=dict(ramp=WHITE('#efe6cf')), bolt=dict(base='#c8a070'), tip=dict(base='#c8ccd6', spec=True),
                     fletch=dict(base='#c8413e'), fletchg=dict(base='#4a9a5a'), brass=dict(base='#e0b65a', spec=True),
                     irondk=dict(base='#353a4c'), lens=dict(ramp=glow('#2a5a7a', '#7ad0ff', '#d0f4ff'), emit=True), rope=dict(base='#c8a870'))

def ballista(aim=0.0, look=None, load=0):
    """look: None or (path, stage). path 0 Siege Rack (more bolts, iron), path 1 Hawkeye (sight, harpoon).
    load: 0 bolt loaded, 1 empty, 2 new bolt sliding in"""
    p, st = look if look else (-1, 0)
    m = Model(); top = plinth(m)
    if p == 0:
        m.add('tor', 'iron', c=(0, top - 3.0, 0), k=0, r=0.9); m.prims[-1].p['R'] = 13.2
    if p == 0 and st == 2:
        m.add('tor', 'brass', c=(0, top - 0.4, 0), k=0, r=0.7); m.prims[-1].p['R'] = 11.4
    m.add('cyl', 'iron', c=(0, top + 1.5, 0), h=1.5, r=5.5, rr=0.5)           # turntable
    R = rot_y(aim)
    P = lambda v: np.array([0, top + 9.0, 0]) + R @ np.asarray(v, float)
    m.add('box', 'wooddk', c=P((0, -4.5, 0)), R=R, b=(2.8, 4.6, 2.8), r=0.7)   # post
    m.add('box', 'wood', c=P((0, 0.8, 1.0)), R=R @ rot_x(deg(-14)), b=(2.4, 1.8, 12.5), r=0.8)  # stock
    for s in (-1, 1):
        a = P((0, 2.0, 9.0)); b = P((13.5 * s, 4.5, 3.5))
        m.add('cap', 'wood', a=a, b=b, ra=1.9, rb=1.1)
        m.add('sph', 'brass', c=b, r=1.4)
        m.add('cap', 'string', a=b, b=P((0, 2.8, -7.5)), ra=0.4)
    m.add('cyl', 'brass', c=P((0, 2.0, 9.0)), R=R @ rot_x(deg(76)), h=1.6, r=2.6, rr=0.4)
    back = {0: 0.0, 1: None, 2: -9.0}[load]
    lanes = [0.0]
    if p == 0:
        lanes = [-2.2, 2.2] if st == 1 else [-3.2, 0.0, 3.2]
    fl = 'fletch' if p != 1 else 'fletchg'
    if back is not None:
        for x in lanes:
            if p == 1 and st == 2:   # Harpoon: one big barbed bolt
                m.add('cap', 'bolt', a=P((x, 3.6, -8.0 + back)), b=P((x, 5.4, 12.0 + back)), ra=1.2)
                m.add('cap', 'tip', a=P((x, 5.3, 11.0 + back)), b=P((x, 6.0, 17.5 + back)), ra=2.4, rb=0.2)
                for s in (-1, 1):
                    m.add('cap', 'tip', a=P((x + 1.2 * s, 5.4, 13.0 + back)), b=P((x + 3.2 * s, 5.0, 10.5 + back)), ra=0.7, rb=0.2)
            else:
                m.add('cap', 'bolt', a=P((x, 3.6, -8.0 + back)), b=P((x, 5.4, 12.0 + back)), ra=0.8)
                m.add('cap', 'tip', a=P((x, 5.3, 11.5 + back)), b=P((x, 5.8, 15.5 + back)), ra=1.6, rb=0.2)
            for s in (-1, 1):
                m.add('box', fl, c=P((x + 1.1 * s, 3.8, -7.0 + back)), R=R, b=(1.1, 0.35, 2.0), r=0.2)
    for s in (-1, 1):
        m.add('cyl', 'iron', c=P((3.0 * s, 0.0, -8.5)), R=R @ rot_z(deg(90)), h=0.7, r=2.8, rr=0.3)
    if p == 0:   # iron plates on the bow arms
        for s in (-1, 1):
            m.add('box', 'iron', c=P((6.5 * s, 3.4, 6.4)), R=R @ rot_y(deg(22 * s)), b=(2.6, 1.0, 1.4), r=0.4)
        if st == 2:
            m.add('box', 'irondk', c=P((0, -1.2, -2.0)), R=R, b=(4.2, 1.4, 6.0), r=0.6)
    if p == 1:   # Hawkeye: a brass sighting scope on the stock
        m.add('cap', 'brass', a=P((2.6, 5.6, -3.0)), b=P((2.6, 6.2, 5.0)), ra=1.1, rb=1.3)
        m.add('sph', 'lens', c=P((2.6, 6.25, 5.6)), r=1.0)
        if st == 2:   # rope coil for the harpoon
            m.add('tor', 'rope', c=P((-4.0, 1.5, -5.0)), R=R @ rot_x(deg(90)), k=0, r=0.9); m.prims[-1].p['R'] = 2.6
    return m


BELL_MATS = dict(BASE_MATS, wood=dict(base='#8a5a3a'), roof=dict(base='#3f6b8a'), roofdk=dict(base='#2f4f6a'),
                 bronze=dict(base='#d09a3a', spec=True, spec_t=0.85), rope=dict(base='#d8c49a'), clap=dict(base='#59607a'),
                 gold=dict(base='#f0c860', spec=True, spec_t=0.85), rune=dict(ramp=glow('#2a5a9a', '#6ac8ff', '#d0f4ff'), emit=True),
                 ward=dict(ramp=glow('#2a4aa0', '#6aa8ff', '#b8e0ff', '#f0fbff'), emit=True))

def bell(look=None, swing=0.0):
    """path 0 Toll (bigger bronze, then gold + second bell), path 1 Ward (runes, then a ward crystal).
    swing: radians, the bell swings about the beam"""
    p, st = look if look else (-1, 0)
    m = Model(); top = plinth(m, r=12.0)
    if p == 1:
        m.add('tor', 'rune', c=(0, top - 0.5, 0), k=0, r=0.6); m.prims[-1].p['R'] = 12.2
    for s in (-1, 1):
        for z in (-1, 1):
            m.add('box', 'wood', c=(7.0 * s, top + 11.0, 5.0 * z), b=(1.3, 11.0, 1.3), r=0.4)
        m.add('box', 'wood', c=(7.0 * s, top + 5.0, 0), b=(1.0, 1.0, 5.0), r=0.3)
    m.add('box', 'wood', c=(0, top + 20.5, 0), b=(8.6, 1.2, 1.4), r=0.4)  # beam
    # pitched roof
    for s in (-1, 1):
        m.add('box', 'roof', c=(5.4 * s, top + 25.0, 0), R=rot_z(deg(-32 * s)), b=(6.8, 0.9, 8.2), r=0.4)
    m.add('cap', 'roofdk', a=(0, top + 28.6, -8.2), b=(0, top + 28.6, 8.2), ra=1.2)
    # bronze bell: flared cup with a lip, swinging about the beam
    bz = 'gold' if (p == 0 and st == 2) else 'bronze'
    big = 1.15 if p == 0 else 1.0
    piv = np.array([0, top + 20.0, 0]); Rs = rot_z(swing)
    Q = lambda v: piv + Rs @ (np.asarray(v, float) - piv)
    m.add('cap', bz, a=Q((0, top + 18.0, 0)), b=Q((0, top + 18.0 - 8.5 * big, 0)), ra=3.6 * big, rb=6.2 * big)
    m.add('tor', bz, c=Q((0, top + 18.0 - 8.4 * big, 0)), R=Rs, k=0.6, r=1.0)
    m.prims[-1].p['R'] = 5.8 * big
    m.add('cyl', bz, c=Q((0, top + 19.0, 0)), R=Rs, h=1.0, r=1.6, k=0.3)
    m.add('sph', 'clap', c=Q((0, top + 18.0 - 9.8 * big, 0.6)), r=1.5)
    if p == 1:   # glowing rune band on the bell
        m.add('tor', 'rune', c=Q((0, top + 13.0, 0)), R=Rs, k=0, r=0.5); m.prims[-1].p['R'] = 5.0
    m.add('cap', 'rope', a=(1.0, top + 8.0, 0.8), b=(3.0, top + 1.5, 4.0), ra=0.4)
    if p == 0 and st >= 1:   # brass finial on the roof
        m.add('cap', 'gold', a=(0, top + 29.0, 0), b=(0, top + 33.5, 0), ra=1.2, rb=0.3)
    if p == 0 and st == 2:   # second little bell hanging at the side
        m.add('cap', 'bronze', a=(-9.5, top + 14.0, 3.0), b=(-9.5, top + 10.0, 3.0), ra=1.6, rb=2.8)
        m.add('cap', 'rope', a=(-7.5, top + 20.0, 3.0), b=(-9.5, top + 14.0, 3.0), ra=0.35)
    if p == 1 and st == 2:   # ward crystal on the roof
        m.add('cap', 'ward', a=(0, top + 29.0, 0), b=(0, top + 37.0, 0), ra=2.4, rb=0.3)
        m.add('cap', 'ward', a=(0, top + 29.0, 0), b=(0, top + 26.5, 0), ra=2.4, rb=0.3)
    return m


MORTAR_MATS = dict(BASE_MATS, iron=dict(base='#4f566c', spec=True), irondk=dict(base='#2e3244'), brass=dict(base='#e0b65a', spec=True),
                   shell=dict(base='#3a3e4e', spec=True), fuse=dict(base='#d8c49a'), wood=dict(base='#8a5a34'),
                   ember=dict(ramp=glow('#7a2400', '#ff7a30', '#ffc080'), emit=True), fin=dict(base='#b8433e'))

def mortar(aim=0.0, look=None):
    """path 0 Barrage (shell racks, then twin barrels), path 1 Flak (long steep barrel with fins)"""
    p, st = look if look else (-1, 0)
    m = Model(); top = plinth(m, r=13.5)
    R = rot_y(aim)
    P = lambda v: np.array([0, top, 0]) + R @ np.asarray(v, float)
    # wooden cradle + squat barrel tilted up and forward
    m.add('box', 'wood', c=P((0, 2.6, 0)), R=R, b=(7.0, 2.4, 6.0), r=1.0)
    for s in (-1, 1):
        m.add('cyl', 'brass', c=P((6.2 * s, 6.0, 0)), R=R @ rot_z(deg(90)), h=1.0, r=1.8, rr=0.3)
    Rb = R @ rot_x(deg(40))
    def bp(lp, ln):
        out = none_arr(len(lp))
        out[np.abs(lp[:, 1] - 3.0) < 0.9] = 'brass'
        out[np.abs(lp[:, 1] + 3.0) < 0.9] = 'brass'
        return out
    if p == 1:
        Rb = R @ rot_x(deg(24))
        m.add('cyl', 'iron', c=P((0, 11.0, 0.5)), R=Rb, h=10.5 if st == 2 else 9.0, r=4.6, rr=1.0, paint=bp)
        m.add('cyl', 'irondk', c=P((0, 11.0, 0.5)) + Rb @ np.array([0, 10.6 if st == 2 else 9.1, 0]), R=Rb, h=3.5, r=3.0, rr=0.3, sub=True, k=0.4)
        for s_ in (-1, 1):   # red fins
            m.add('box', 'fin', c=P((5.0 * s_, 7.0, -2.0)), R=R @ rot_x(deg(24)), b=(0.5, 3.4, 2.4), r=0.3)
        if st == 2:
            for yy in (4.0, 8.0):
                m.add('tor', 'brass', c=P((0, 11.0, 0.5)) + Rb @ np.array([0, yy, 0]), R=Rb, k=0, r=0.6); m.prims[-1].p['R'] = 4.8
    elif p == 0 and st == 2:   # twin barrels
        for s_ in (-1, 1):
            c0 = P((3.8 * s_, 8.5, 1.0))
            m.add('cyl', 'iron', c=c0, R=Rb, h=6.8, r=4.4, rr=1.2, paint=bp)
            m.add('cyl', 'irondk', c=c0 + Rb @ np.array([0, 6.9, 0]), R=Rb, h=3.0, r=2.8, rr=0.3, sub=True, k=0.3)
    else:
        m.add('cyl', 'iron', c=P((0, 9.0, 1.0)), R=Rb, h=7.5, r=6.6, rr=1.4, paint=bp)
        m.add('cyl', 'irondk', c=P((0, 9.0, 1.0)) + Rb @ np.array([0, 7.6, 0]), R=Rb, h=3.5, r=4.6, rr=0.3, sub=True, k=0.4)
    # spare shells stacked on the plinth (Barrage: a full rack)
    shells = [(9.0, 5.0), (7.0, 8.0), (10.5, 2.0)]
    if p == 0:
        shells += [(-9.0, 5.0), (-7.0, 8.0), (-10.5, 2.0)]
    for (x, z) in shells:
        m.add('sph', 'shell', c=(x, top + 2.0, z), r=2.2)
    m.add('cap', 'fuse', a=(9.0, top + 4.0, 5.0), b=(9.6, top + 5.5, 5.4), ra=0.4)
    m.add('sph', 'ember', c=(9.7, top + 5.9, 5.5), r=0.8)
    return m


COIL_MATS = dict(BASE_MATS, copper=dict(base='#d0753a', spec=True), copperdk=dict(base='#8a4a2a'), iron=dict(base='#4f566c', spec=True),
                 glass=dict(base='#bfe6f2', spec=True), orb=dict(ramp=glow('#2a6a9a', '#3a9ad8', '#58c8f0', '#8ae0ff', '#b8f2ff'), emit=True),
                 spark=dict(ramp=glow('#4ab0e0', '#c8f8ff'), emit=True))

def coil(look=None):
    """path 0 Arc (bigger orb + crown, then a storm ring), path 1 Capacitor (glass jars, then a second orb mast)"""
    p, st = look if look else (-1, 0)
    m = Model(); top = plinth(m, r=12.0)
    m.add('cap', 'iron', a=(0, top, 0), b=(0, top + 4.0, 0), ra=6.0, rb=4.6)
    # copper winding: stacked rings
    m.add('cyl', 'copperdk', c=(0, top + 14.0, 0), h=10.0, r=2.6)
    for i in range(7):
        m.add('tor', 'copper', c=(0, top + 6.0 + i * 2.6, 0), k=0, r=1.1)
        m.prims[-1].p['R'] = 3.6 - i * 0.12
    # crown prongs + glowing orb
    m.add('cyl', 'iron', c=(0, top + 25.0, 0), h=0.8, r=4.0, rr=0.4)
    for i in range(4):
        a = deg(45 + 90 * i)
        m.add('cap', 'copper', a=(np.sin(a) * 3.2, top + 25.5, np.cos(a) * 3.2), b=(np.sin(a) * 4.6, top + 31.0, np.cos(a) * 4.6), ra=0.7, rb=0.4)
    orb_r = 4.0 + (0.8 if p == 0 else 0) + (0.6 if p == 0 and st == 2 else 0)
    m.add('sph', 'orb', c=(0, top + 30.0, 0), r=orb_r)
    if p == 0 and st == 2:
        m.add('tor', 'spark', c=(0, top + 30.0, 0), R=rot_x(deg(18)), k=0, r=0.45); m.prims[-1].p['R'] = 8.0
    if p == 1:
        for s_ in (-1, 1):
            m.add('cyl', 'glass', c=(8.0 * s_, top + 4.0, 3.0), h=4.0, r=2.2, rr=0.6)
            m.add('cyl', 'spark', c=(8.0 * s_, top + 3.5, 3.0), h=2.6, r=1.4, rr=0.4)
            m.add('cyl', 'copper', c=(8.0 * s_, top + 8.4, 3.0), h=0.6, r=2.4, rr=0.3)
        if st == 2:
            m.add('cap', 'iron', a=(-8.5, top, -4.0), b=(-8.5, top + 16.0, -4.0), ra=1.0, rb=0.7)
            m.add('sph', 'orb', c=(-8.5, top + 18.0, -4.0), r=2.4)
    # small arcs
    m.add('cap', 'spark', a=(4.6, top + 31.0, 0), b=(6.0, top + 28.5, 1.0), ra=0.35)
    m.add('cap', 'spark', a=(-4.0, top + 31.0, 2.0), b=(-6.5, top + 32.0, 1.0), ra=0.35)
    return m


CDS_MATS = dict(BASE_MATS, cab=dict(base='#b8433e'), cabdk=dict(base='#7a2a32'), trim=dict(base='#e0b65a', spec=True),
                glass=dict(base='#9ad0d8'), cage=dict(base='#59607a', spec=True), lock=dict(base='#e0b65a', spec=True),
                sign=dict(ramp=glow('#7a4a10', '#ffd060', '#fff0b0'), emit=True), slot=dict(ramp=['#1a1020'] * 9),
                spike=dict(base='#c8ccd6', spec=True), net=dict(base='#c8b088'), rope=dict(base='#c8a870'), wood=dict(base='#8a5a34'))

def cds(look=None, frame=0):
    """path 0 Barbs (spikes, then iron plates), path 1 Nets (net bundle, then a gallows arm).
    frame: dispense animation 0 idle, 1 cage drops from the slot, 2 cage on the ground, 3 hatch closes"""
    p, st = look if look else (-1, 0)
    m = Model(); top = plinth(m, r=12.5, h=2.6)
    def cab_paint(lp, ln):
        out = none_arr(len(lp))
        front = ln[:, 2] > 0.7
        win = front & (np.abs(lp[:, 0]) < 5.0) & (lp[:, 1] > -3.0) & (lp[:, 1] < 9.0)
        out[win] = 'glass'
        # cage bars seen through the glass
        out[win & (np.abs(((lp[:, 0] + 10) % 2.5) - 1.25) < 0.35)] = 'cage'
        out[win & (np.abs(lp[:, 1] - 3.0) < 0.5)] = 'cage'
        out[front & (np.abs(lp[:, 0] - 3.0) < 1.5) & (np.abs(lp[:, 1] + 7.0) < 0.6)] = 'slot'
        out[front & (np.abs(lp[:, 0] + 2.5) < 1.6) & (np.abs(lp[:, 1] + 7.0) < 1.6)] = 'lock'
        return out
    m.add('box', 'cab', c=(0, top + 12.0, 0), b=(7.6, 12.0, 6.0), r=1.4, paint=cab_paint)
    m.add('box', 'cabdk', c=(0, top + 0.8, 0), b=(8.2, 1.0, 6.6), r=0.5)
    m.add('box', 'trim', c=(0, top + 24.2, 0), b=(8.4, 0.8, 6.8), r=0.4)
    # lit sign on top
    m.add('box', 'sign', c=(0, top + 27.4, 0.5), b=(6.0, 2.4, 1.0), r=0.6)
    # a spare padlocked cage hanging on the side
    m.add('box', 'cage', c=(9.6, top + 7.0, 2.0), b=(2.4, 3.0, 2.4), r=0.5)
    m.add('tor', 'lock', c=(9.6, top + 11.0, 2.0), R=rot_x(deg(90)), k=0, r=0.4)
    m.prims[-1].p['R'] = 1.2
    # dispensed cage falling out of the front slot
    if frame in (1, 2):
        y = top + (-5.0 if frame == 1 else -10.0) + 4.0
        m.add('box', 'cage', c=(3.0, max(y, 2.0), 7.5 + frame * 1.5), b=(1.8, 1.8, 1.8), r=0.4)
    if frame == 3:
        m.add('box', 'cabdk', c=(3.0, top + 5.0, 6.3), b=(2.0, 0.8, 0.5), r=0.2)
    if p == 0:   # spikes along the roof trim
        for x in (-6.0, -2.0, 2.0, 6.0):
            m.add('cap', 'spike', a=(x, top + 24.6, 4.0), b=(x, top + 28.0 if st == 2 else top + 26.6, 6.5), ra=0.8, rb=0.15)
        if st == 2:
            for s_ in (-1, 1):
                m.add('box', 'cage', c=(8.4 * s_, top + 12.0, 0), b=(0.6, 9.0, 5.0), r=0.3)
    if p == 1:   # net bundle on the roof
        m.add('ell', 'net', c=(-3.5, top + 26.5, -1.0), r=(4.0, 2.2, 3.4))
        if st == 2:   # gallows arm with a hanging net
            m.add('box', 'wood', c=(-9.0, top + 15.0, -3.0), b=(1.0, 15.0, 1.0), r=0.3)
            m.add('box', 'wood', c=(-12.5, top + 29.5, -3.0), b=(4.5, 0.9, 0.9), r=0.3)
            m.add('cap', 'rope', a=(-16.0, top + 29.0, -3.0), b=(-16.0, top + 20.0, -3.0), ra=0.3)
            m.add('ell', 'net', c=(-16.0, top + 17.0, -3.0), r=(3.0, 3.6, 3.0))
    return m


CORE_MATS = dict(BASE_MATS, crystal=dict(base='#58a8e8', spec=True, spec_t=0.8), crystlt=dict(ramp=glow('#3a6ab0', '#7ad0ff', '#c8f4ff', '#f0ffff'), emit=True),
                 brass=dict(base='#e0b65a', spec=True), rune=dict(ramp=glow('#3a6ab0', '#8ae0ff', '#e0ffff'), emit=True))

def core():
    m = Model(); top = plinth(m, r=16.0, h=3.0)
    def rp(lp, ln):
        out = none_arr(len(lp))
        a = np.degrees(np.arctan2(lp[:, 0], lp[:, 2]))
        out[(np.abs(((a + 360) % 45) - 22.5) < 3) & (np.abs(lp[:, 1]) < 1.0)] = 'rune'
        return out
    m.add('cyl', 'stone', c=(0, top + 3.0, 0), h=3.0, r=10.0, rr=1.2, paint=rp)
    m.add('tor', 'brass', c=(0, top + 6.0, 0), k=0, r=1.0); m.prims[-1].p['R'] = 9.5
    # floating crystal cluster: tall central + 3 small
    def cut(lp, ln):
        out = none_arr(len(lp))
        out[(ln[:, 0] * -0.6 + ln[:, 1] * 0.5 + ln[:, 2] * 0.6) > 0.55] = 'crystlt'
        return out
    def shard(c, h, r, tilt):
        m.add('cap', 'crystal', a=np.array(c), b=np.array(c) + rot_z(deg(tilt)) @ np.array([0, h, 0]), ra=r, rb=0.3, k=0, paint=cut)
        m.add('cap', 'crystal', a=np.array(c), b=np.array(c) + rot_z(deg(tilt)) @ np.array([0, -h * 0.35, 0]), ra=r, rb=0.3, k=0, paint=cut)
    shard((0, top + 16.0, 0), 16.0, 5.0, 0)
    shard((-6.0, top + 11.0, 2.0), 7.0, 2.4, 25)
    shard((6.0, top + 12.0, 1.0), 8.0, 2.6, -20)
    shard((1.0, top + 10.0, 6.0), 5.0, 2.0, 8)
    return m
