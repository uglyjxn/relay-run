"""0.28 towers from the ChatGPT concepts (jan's go, 2026-12-05): Prism Relay, Spore Still, Kite Winch.
phase = activation frame (0 idle, 1 wind-up, 2 fire, 3 recover); look = None or (path, stage 1|2), the upgrade looks
added by Claude: Prism path 0 Focus (gilt lens rings, halo), path 1 Split Lens (side prisms); Spore path 0 Corrosion
(acid vats), path 1 Mycelium (mushrooms, roots); Winch path 0 Twin Spool (second spool, second kite), path 1 Ground Crew
(sandbags, anchor hook)."""
from math import cos, sin, tau

import numpy as np
from models2 import glow
from models3 import BASE_MATS, plinth
from sdf import Model, deg, rot_x, rot_y, rot_z

PRISM_MATS = dict(
    BASE_MATS,
    frame=dict(base='#41526b', spec=True), gilt=dict(base='#cb994b', spec=True),
    aperture=dict(base='#2a263e'),
    quartz=dict(base='#aa72b5', spec=True, spec_t=0.76),
    facet=dict(base='#d795cf', spec=True, spec_t=0.8),
    vein=dict(ramp=glow('#763274', '#dc75cf', '#ffd4ed'), emit=True),
    flare=dict(ramp=glow('#ba488e', '#f991c9', '#fff2dc'), emit=True),
    mirror=dict(base='#c8d8e8', spec=True, spec_t=0.7), sun=dict(ramp=glow('#b8741a', '#ffc84a', '#fff4c0', '#ffffff'), emit=True),
)

STILL_MATS = dict(
    BASE_MATS,
    copper=dict(base='#bc6942', spec=True), copper_dark=dict(base='#754a40'),
    green=dict(base='#5b8c62'), variegation=dict(base='#7bae6e'),
    rim=dict(base='#d4a970', spec=True), ivory=dict(base='#c9be8f'),
    dark=dict(base='#354735'),
    culture=dict(ramp=glow('#3c7440', '#8abc5d', '#d2ed8a'), emit=True),
    spores=dict(ramp=glow('#699840', '#b7d474', '#faf3af'), emit=True),
    acid=dict(ramp=glow('#4f7a20', '#a8e04a', '#eaffb0'), emit=True), rust=dict(base='#9a4e32'),
    shroom=dict(base='#c0604e'), root=dict(base='#d8cfae'),
    fairy=dict(ramp=glow('#5a2a9a', '#a070e8', '#e0c8ff'), emit=True), stalk=dict(base='#e8e0cc'),
)

WINCH_MATS = dict(
    BASE_MATS,
    wood=dict(base='#835642'), rim=dict(base='#b78d59', spec=True),
    iron=dict(base='#414b5a', spec=True), rope=dict(base='#cfaf7b'),
    cloth=dict(base='#b66658'), seam=dict(base='#edb286'), vane=dict(base='#59858a'),
    lantern=dict(ramp=glow('#267575', '#62bfd0', '#cff2e8'), emit=True),
    cloth2=dict(base='#5e8aa0'), sack=dict(base='#b49a6a'),
    cloth3=dict(base='#e0a040'), sock=dict(base='#e8e0d0'), blade=dict(base='#c8ccd6', spec=True),
)

def gem(m, center, half_width, half_height, width_z, front_mat, side_mat, yaw=0.0, lean=0.0):
    """Layered crystal with a raised face and darker beveled rim."""
    c = np.array(center, float)
    gy = rot_y(yaw)
    g = gy @ rot_z(lean)
    # A thin dark backing and two partially offset sloping facets give the crystal depth.
    m.add('box', side_mat, c=c, R=g @ rot_z(deg(45)),
          b=(half_width, half_height, width_z), r=0.45)
    m.add('box', front_mat, c=c + g @ np.array((-0.45, 0.65, width_z * 0.74)),
          R=g @ rot_z(deg(45)), b=(half_width*0.69, half_height*0.69, width_z*0.34), r=0.3)

def prism_relay(phase=0, look=None):
    p, st = look if look else (-1, 0)
    m = Model()
    top = plinth(m, r=12.8)
    lean = deg([-11, -7, 0, -6][phase])
    cy = top + 23.7
    m.add('cyl', 'frame', c=(0, top+1, 0), h=1.2, r=8, rr=.7)
    m.add('cyl', 'gilt', c=(0, top+2.6, 0), h=.55, r=6.9, rr=.3)
    for s in (-1, 1):
        m.add('box', 'frame', c=(s*5.3, top+3, .7), b=(2.6, 3.2, 4), r=.65)
        m.add('cap', 'frame', a=(s*6.4,top+4,0),b=(s*8.6,cy-.5,0), ra=1.5, rb=.9)
        m.add('cap', 'gilt', a=(s*8.7,cy,0), b=(s*7.7,cy+4.4,0), ra=.9, rb=.55)
        m.add('sph', 'gilt', c=(s*8.6,cy-.5,0), r=1.3)
    m.add('cap', 'aperture', a=(0, top+2, -2.7), b=(0, cy-7.5, -1.6), ra=2.3, rb=1)
    m.add('tor', 'gilt', c=(0,cy,0), R=rot_x(deg(90)), r=.9).p['R'] = 8.6
    m.add('tor', 'frame', c=(0,cy,-1.3), R=rot_x(deg(90)), r=.75).p['R'] = 8.9
    gem(m, (0,cy,.65), 6.05, 6.05, 2.45, 'facet', 'quartz', lean=lean)
    shift = rot_z(lean) @ np.array((0,0,1.0))
    m.add('cap', 'flare' if phase == 2 else 'vein', a=(-3.0,cy-2.0,4.0+shift[2]),
          b=(1.9,cy+3.1,4.0+shift[2]), ra=1.05 if phase == 2 else .3, rb=.35 if phase == 2 else .2)
    if phase in (1, 2):
        for s in (-1,1):
            m.add('sph', 'flare', c=(s*(9.6 if phase==2 else 8.8),cy+1.6,2.4), r=1.35 if phase==2 else .8)
    if p == 0:   # Focus: a gilt lens ring in front of the crystal; stage 2 a second ring and a crown of gilt spikes
        m.add('tor', 'gilt', c=(0, cy, 4.2), R=rot_x(deg(90)), r=.55).p['R'] = 4.2
        if st >= 2:
            m.add('tor', 'gilt', c=(0, cy, 6.0), R=rot_x(deg(90)), r=.45).p['R'] = 2.6
            for a in (-40, -15, 15, 40):
                d = np.array((sin(deg(a)), cos(deg(a)), 0))
                m.add('cap', 'gilt', a=tuple(np.array((0, cy, 0)) + d * 9.4), b=tuple(np.array((0, cy, 0)) + d * 12.2), ra=.55, rb=.2)
    if p == 1:   # Split Lens: small prisms on the side arms (stage 2: two more low on the stand)
        for s in (-1, 1):
            gem(m, (s * 11.2, cy - 3.0, .8), 2.2, 2.2, 1.2, 'facet', 'quartz', lean=deg(s * 20))
            if st >= 2:
                m.add('cap', 'frame', a=(s * 5.3, top + 5.5, .7), b=(s * 9.6, top + 9.0, .7), ra=.7, rb=.5)
                gem(m, (s * 10.4, top + 10.2, 1.2), 1.8, 1.8, 1.0, 'facet', 'quartz', lean=deg(-s * 15))
    if p == 2:   # 0.36 Lattice: two mirror panels on gilt posts linked by a rod (stage 2: a third panel + a sun shard on top)
        posts = [(-12.0, 5.5), (12.0, 5.5)] + ([(-12.5, -5.0)] if st >= 2 else [])
        for x, z in posts:
            ry = rot_y(deg(np.degrees(np.arctan2(-x * .4, 1.0))))
            m.add('cap', 'gilt', a=(x, top - .5, z), b=(x, top + 10.0, z), ra=.6, rb=.5)
            m.add('box', 'gilt', c=(x, top + 13.0, z), R=ry, b=(2.9, 3.5, .25), r=.15)
            m.add('box', 'mirror', c=(x, top + 13.0, z + .3), R=ry, b=(2.5, 3.1, .3), r=.2)
        m.add('cap', 'gilt', a=(-12.0, top + 9.0, 5.5), b=(-6.0, top + 4.0, 2.0), ra=.4)
        m.add('cap', 'gilt', a=(12.0, top + 9.0, 5.5), b=(6.0, top + 4.0, 2.0), ra=.4)
        if st >= 2:
            sc = np.array((0, cy + 12.5, 0))
            m.add('cap', 'gilt', a=(0, cy + 8.6, 0), b=(0, cy + 9.6, 0), ra=.7)
            m.add('cap', 'sun', a=tuple(sc + (0, -2.6, 0)), b=tuple(sc + (0, 4.0, 0)), ra=2.4, rb=.3)
            m.add('cap', 'sun', a=tuple(sc + (0, -2.6, 0)), b=tuple(sc + (0, -4.2, 0)), ra=2.4, rb=.3)
            for s2 in (-1, 1):
                m.add('cap', 'sun', a=tuple(sc + (s2 * 1.4, -1.6, .5)), b=tuple(sc + (s2 * 3.8, .6, .5)), ra=1.0, rb=.2)
    return m

def spore_still(phase=0, look=None):
    p, st = look if look else (-1, 0)
    m = Model()
    top = plinth(m, r=13.0, h=2.8)
    lid = (0.0, 1.0, 3.6, 1.35)[phase]
    m.add('cyl', 'copper_dark', c=(0,top+1.4,0), h=1.8,r=9.0,rr=1.1)
    m.add('ell', 'copper', c=(0,top+5.4,0), r=(8.8,5.25,8.1))
    m.add('cyl', 'rim', c=(0,top+8.8,0), h=.9,r=8.05,rr=.55)
    m.add('cyl', 'dark', c=(0,top+9.65,0), h=.5,r=6.9,rr=.25)
    m.add('ell', 'culture' if phase==2 else 'green', c=(0,top+11.8+lid,-.25),r=(6.55,4.75,6.1))
    m.add('ell','variegation',c=(-1.5,top+14.75+lid,1.3),r=(2.8,1.55,2.65))
    m.add('cap','ivory', a=(-5.1,top+10.0,-2.8),b=(-6.55,top+14.85,-3.3),ra=.9,rb=.62)
    m.add('ell','green',c=(-6.55,top+15.35,-3.3),r=(2.43,1.28,2.05))
    for x,z,r in ((3.2,3.8,1.25),(-3.7,2.8,.85),(1.2,4.8,.7)):
        m.add('ell','ivory', c=(x,top+12.6+lid,z),r=(r,r*.68,r*.61))
    for s in (-1,1):
        m.add('cap','copper_dark',a=(s*6.8,top+2.4,4.0),b=(s*10.0,top+4.0,4.0),ra=1.55)
        m.add('cap','copper',a=(s*10,top+3.7,4.0),b=(s*10.1,top+7.0,4.0),ra=1.55)
        m.add('cyl','rim',c=(s*10.1,top+7.2,4.0),h=.73,r=2.0,rr=.4)
        m.add('cyl','culture',c=(s*10.1,top+8,4.0),h=.19,r=1.03)
    m.add('cyl','rim', c=(0,top+4.4,7.65),R=rot_x(deg(90)), h=.65,r=2.65,rr=.3)
    m.add('cyl','culture', c=(0,top+4.4,8.22),R=rot_x(deg(90)), h=.32,r=1.75,rr=.24)
    if phase in (1,2,3):
        spread = ((-.3, .5),(-1.3, 1.0),(-2.2,1.7))[phase-1]
        for x,y,z,r in ((-5.0,18,1,.85),(3.1,21,0,.74),(0,23,1,.6),(6,17,-2,.67)):
            m.add('sph','spores',c=(x+spread[0],top+y+spread[1],z),r=r)
    if p == 0:   # Corrosion: an acid vat with a glowing window on the right (stage 2: one on each side, rust bands)
        for s in ((1,) if st < 2 else (1, -1)):
            m.add('cyl', 'copper_dark', c=(s * 10.4, top + 2.6, -4.6), h=2.6, r=2.6, rr=.6)
            m.add('cyl', 'acid', c=(s * 10.4, top + 5.4, -4.6), h=.5, r=2.0, rr=.2)
            m.add('cap', 'acid', a=(s * 7.9, top + 3.0, -2.2), b=(s * 7.9, top + 5.2, -2.2), ra=.7)
        if st >= 2:
            m.add('tor', 'rust', c=(0, top + 6.6, 0), r=.55).p['R'] = 8.6
    if p == 1:   # Mycelium: mushrooms on the plinth (stage 2: more of them and pale roots over the stone)
        caps = [(-9.0, 5.0, 1.0), (8.5, 6.5, .8)] + ([(-4.0, 9.8, .9), (5.5, -8.5, .7), (-8.0, -6.0, .75)] if st >= 2 else [])
        for x, z, k in caps:
            m.add('cap', 'ivory', a=(x, top - .2, z), b=(x, top + 2.4 * k, z), ra=.55 * k)
            m.add('ell', 'shroom', c=(x, top + 2.6 * k, z), r=(1.9 * k, 1.0 * k, 1.9 * k))
            m.add('sph', 'ivory', c=(x + .6 * k, top + 3.2 * k, z + .9 * k), r=.35 * k)
        if st >= 2:
            for a in (20, 140, 250):
                d = np.array((sin(deg(a)), 0, cos(deg(a))))
                m.add('cap', 'root', a=tuple(d * 7.0 + np.array((0, top - .3, 0))), b=tuple(d * 12.6 + np.array((0, top - 2.6, 0))), ra=.5, rb=.3)
    if p == 2:   # 0.36 Fairy Ring: glowing pale caps in a ring round the plinth (stage 2: a full ring + one tall glowing toadstool)
        n = 6 if st < 2 else 11
        for i in range(n):
            a = deg(200 + i * (300 / (n - 1) if st < 2 else 360 / n))
            x, z = sin(a) * 11.6, cos(a) * 11.6
            k = 1.0 + .25 * ((i * 7) % 3) / 2
            m.add('cap', 'stalk', a=(x, top - .3, z), b=(x, top + 2.2 * k, z), ra=.5 * k)
            m.add('ell', 'fairy', c=(x, top + 2.4 * k, z), r=(1.6 * k, .9 * k, 1.6 * k))
        if st >= 2:
            x, z = -9.5, -6.5
            m.add('cap', 'stalk', a=(x, top - .3, z), b=(x, top + 9.0, z), ra=.9, rb=.7)
            m.add('ell', 'fairy', c=(x, top + 9.5, z), r=(3.4, 1.8, 3.4))
            for dx, dz in ((1.0, 2.0), (-1.6, 1.2), (1.8, -.8)):
                m.add('sph', 'stalk', c=(x + dx, top + 10.6, z + dz), r=.45)
    return m

def kite_winch(phase=0, look=None):
    p, st = look if look else (-1, 0)
    m = Model()
    top = plinth(m,r=13.1,h=2.9)
    axle = rot_z(deg(90))
    m.add('box','wood',c=(0,top+2.2,0),b=(8.4,2.65,5.4),r=.85)
    for s in (-1,1):
        m.add('box','iron',c=(s*6.0,top+5.4,-.8),b=(.9,3.9,1.65),r=.45)
    m.add('cyl','rope',c=(0,top+6.6,-.65),R=axle,h=4.8,r=2.95,rr=.35)
    for x in (-5.1,-3.5,-1.8,0,1.8,3.5,5.1):
        m.add('tor','rim' if abs(x)>5 else 'rope',c=(x,top+6.6,-.65),R=axle,r=.48).p['R']=3.05
    m.add('box','iron',c=(.2,top+13,-3.2),R=rot_z(deg(-14)),b=(.94,9.3,.94),r=.37)
    m.add('sph','rim',c=(2.6,top+21.4,-3.1),r=1.48)
    kite_center = np.array([3.2,top+24.0,-2.0]) + np.array([(0,3.8,7.5,2.1)[phase],
                         (0,1.6,4.7,2.4)[phase],(0,1.2,2.7,1.0)[phase]])
    tilt = rot_z(deg([-19,-10,-4,-12][phase]))
    left, right = kite_center + tilt @ np.array((-6.9,0,0)), kite_center + tilt @ np.array((6.9,0,0))
    up, down = kite_center + tilt @ np.array((0,7.1,0)), kite_center + tilt @ np.array((0,-7.5,0))
    # Diamond sail from two thin, near-coplanar SDF faces and a visible horizontal spar.
    m.add('box','cloth', c=kite_center,R=tilt @ rot_z(deg(45)),b=(5.05,5.05,.72),r=.23)
    m.add('cap','vane',a=left,b=right,ra=.65,rb=.59)
    m.add('cap','seam',a=down,b=up,ra=.48,rb=.36)
    m.add('sph','lantern',c=tuple(kite_center + np.array((0,0,.9))),r=1.28)
    m.add('cap','rope',a=(0,top+8.55,1.89),b=(2.6,top+21.4,-3.1),ra=.44)
    m.add('cap','rope',a=(2.6,top+21.4,-3.1),b=tuple(down),ra=.40)
    tail = down + np.array((2.25,-3.25,.25))
    far_tail = tail + np.array((2.25,-2.7,1.25))
    m.add('cap','seam',a=tuple(down),b=tuple(tail),ra=.76,rb=.48)
    m.add('cap','cloth',a=tuple(tail),b=tuple(far_tail),ra=.55,rb=.20)
    if p == 0:   # Twin Spool: a second, smaller spool in front (stage 2: a second little kite on the left)
        m.add('cyl', 'rope', c=(0, top + 4.6, 4.4), R=axle, h=3.4, r=1.9, rr=.3)
        for x in (-3.6, 3.6):
            m.add('tor', 'rim', c=(x, top + 4.6, 4.4), R=axle, r=.4).p['R'] = 2.0
        if st >= 2:
            kc = np.array((-6.5, top + 19.0, -1.0))
            m.add('cap', 'iron', a=(-5.5, top + 4.0, -.8), b=(-6.0, top + 14.0, -1.0), ra=.6, rb=.45)
            m.add('box', 'cloth2', c=tuple(kc), R=rot_z(deg(45 + 12)), b=(3.1, 3.1, .6), r=.2)
            m.add('sph', 'lantern', c=tuple(kc + np.array((0, 0, .8))), r=.9)
            m.add('cap', 'rope', a=(-6.0, top + 14.0, -1.0), b=tuple(kc + np.array((0, -3.6, 0))), ra=.3)
    if p == 1:   # Ground Crew: sandbags on the plinth (stage 2: an iron anchor hook on a chain)
        for x, z in ((-9.0, 4.5), (-6.5, 7.5), (8.8, 5.0)):
            m.add('ell', 'sack', c=(x, top + .9, z), r=(2.3, 1.3, 1.6))
        if st >= 2:
            m.add('cap', 'iron', a=(9.5, top + 1.0, -3.0), b=(9.5, top + 9.0, -3.0), ra=.45)
            m.add('tor', 'iron', c=(9.5, top + .8, -3.0), R=rot_x(deg(90)), r=.55).p['R'] = 2.2
            m.add('cap', 'iron', a=(7.3, top + .8, -3.0), b=(7.0, top + 3.0, -3.0), ra=.5, rb=.3)
            m.add('cap', 'iron', a=(11.7, top + .8, -3.0), b=(12.0, top + 3.0, -3.0), ra=.5, rb=.3)
    if p == 2:   # 0.36 Kite Corps: a striped windsock pole and a line-cutter blade (stage 2: a train of 3 small kites on the main line)
        x0, z0 = -10.0, -5.0
        m.add('cap', 'iron', a=(x0, top - .5, z0), b=(x0, top + 15.0, z0), ra=.5, rb=.4)
        for i in range(3):
            m.add('cap', 'cloth' if i % 2 == 0 else 'sock', a=(x0 - .5 - i * 2.2, top + 14.4 - i * .5, z0), b=(x0 - 2.7 - i * 2.2, top + 13.9 - i * .5, z0),
                  ra=1.3 - i * .25, rb=1.1 - i * .25)
        m.add('box', 'blade', c=(6.8, top + 9.2, 2.0), R=rot_z(deg(-30)), b=(.3, 1.8, .9), r=.15)
        if st >= 2:
            for i, f in enumerate((.35, .55, .75)):
                a0 = np.array((2.6, top + 21.4, -3.1))
                pt = a0 + (np.array(down) - a0) * 0 + np.array((-4.5 - 3.6 * i, -2.5 - 2.4 * i, 1.5))
                m.add('box', ('cloth3', 'cloth2', 'cloth3')[i], c=tuple(pt), R=rot_z(deg(45 - 10 * i)), b=(2.4, 2.4, .5), r=.15)
                m.add('cap', 'seam', a=tuple(pt + np.array((0, -1.9, 0))), b=tuple(pt + np.array((.8, -3.3, .2))), ra=.35, rb=.2)
            m.add('cap', 'rope', a=(2.6, top + 21.4, -3.1), b=(-11.7, top + 11.6, -1.6), ra=.3)
    return m

TOWERS = {
    'prism_relay': (prism_relay, PRISM_MATS, -12),
    'spore_still': (spore_still, STILL_MATS, 17),
    'kite_winch': (kite_winch, WINCH_MATS, -14),
}

