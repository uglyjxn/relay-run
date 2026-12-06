"""0.28: the four ChatGPT foe concepts (jan 2026-12-05), rendered ~25% bigger and a little brighter in build_game.py.
Original enemies for chud-run's Style B SDF renderer."""
from math import cos, sin, tau

import numpy as np
from models2 import glow, none_arr
from sdf import Model, deg, rot_x, rot_y, rot_z

KILN_MATS = {
    'coal':dict(base='#443648'), 'stone':dict(base='#a1584d'), 'glaze':dict(base='#cf8061'),
    'bands':dict(base='#713d49'), 'nose':dict(base='#352734'),
    'hot':dict(ramp=glow('#a23939','#ed6c38','#ffb347','#fff1ac'),emit=True),
    'eye':dict(ramp=glow('#8f4323','#ffc54c','#fff0ad'),emit=True),
    'dust':dict(base='#e7ad89'),
}
STANDARD_MATS = {
    'cloth':dict(base='#9a4662'), 'hem':dict(base='#d98d97'), 'stripe':dict(base='#e9c27f'),
    'mask':dict(base='#e7cd99'), 'hide':dict(base='#66786f'), 'void':dict(base='#2a2131'),
    'wrap':dict(base='#403850'), 'bronze':dict(base='#9d7149',spec=True),
    'wood':dict(base='#816152'), 'eye':dict(ramp=glow('#687033','#edda7c','#fff3b1'),emit=True),
    'active':dict(ramp=glow('#a84949','#ed9986','#ffe0a6'),emit=True),
}
WEAVER_MATS = {
    'leg':dict(base='#6b5b79'), 'joint':dict(base='#57465e',spec=True), 'body':dict(base='#365765'),
    'mask':dict(base='#64808b'), 'rim':dict(base='#bd9771',spec=True),
    'eye':dict(ramp=glow('#366881','#80cbe8','#d0f0eb'),emit=True),
    'thread':dict(ramp=glow('#395e75','#64a4b9','#bdf9dd'),emit=True),
}
TOLL_MATS = {
    'body':dict(base='#594874'), 'wing':dict(base='#a56383'), 'wing_tip':dict(base='#714b77'),
    'wing_edge':dict(base='#c98799'), 'mask':dict(base='#d69d71'), 'beak':dict(base='#563443'),
    'brass':dict(base='#d6a453',spec=True), 'bag':dict(base='#8f5b52'),
    'eye':dict(ramp=glow('#4e325d','#ba8dc8','#f4e3e7'),emit=True),
    'gold':dict(ramp=glow('#8e5519','#eeb255','#ffe9ac'),emit=True),
}

def kilnback(phase, state):
    m=Model()
    stride=sin(tau*phase)
    light_state=state==2
    bob=0.5*cos(2*tau*phase)
    for s in (-1,1):
        for z in (-1,1):
            gait=s*z*stride*(3.25 if light_state else 1.8)
            y=1.6+max(0,gait)*.43
            x=s*(6.4 if z<0 else 6.1)
            m.add('ell','coal',c=(x,y,z*6+gait),r=(2.65,2.1,3.55))
            m.add('cap','bands',a=(x,y+1,z*6+gait),b=(x*.82,7.6+bob,z*5.2),ra=2.5,rb=3.0,k=.6)
    m.add('ell','coal',c=(0,8.9+bob,-.8),r=(8.4,6.65,10.5),k=.8)
    m.add('ell','bands',c=(0,5.7+bob,1.5),r=(6.55,3.7,8.4))
    m.add('ell','coal',c=(0,7.6+bob,9.7),r=(5.4,4.0,6.15),k=.9)
    m.add('ell','nose',c=(0,6.75+bob,13.3),r=(4.75,2.5,3.55),k=.35)
    for s in (-1,1):
        m.add('sph','eye',c=(s*3.25,8.8+bob,13.3),r=1.12)
        m.add('cap','bands',a=(s*3.35,9.0+bob,10),b=(s*5.5,10.5+bob,7.4),ra=1.5,rb=.7)
    if light_state:
        for i,z in enumerate((-8.3,-4.9,-1.7,1.6,4.2)):
            m.add('cap','hot',a=(0,11.0+bob,z),b=(0,15.2+bob+(i%2)*.7,z-.7),ra=1.6,rb=.3)
        for s in (-1,1):
            m.add('cap','hot',a=(s*6.8,10+bob,-6),b=(s*7.9,10+bob,4.8),ra=.78,rb=.48)
    else:
        for i,z in enumerate((-7.45,-3.9,-.35,3.2,6.6)):
            width=(5.8,7.7,8.05,7.75,5.7)[i]
            tilt=rot_x(deg(10-i*5))
            m.add('box','hot',c=(0,11.6+bob,z),R=tilt,b=(width-.2,1.8,1.25),r=.95)
            m.add('box','glaze' if i in (0,2,4) else 'stone',
                  c=(0,13.0+bob+(i in (1,2,3))*.75,z-.45),R=tilt,b=(width,2.45,1.53),r=1.25)
            for s in (-1,1):
                m.add('cap','stone',a=(s*(width-1),12.8+bob,z-.4),b=(s*(width+.5),9.2+bob,z+.15),ra=1.5,rb=.9)
        if state==1:
            for x,y,z in [(-8.1,17.4,-1.6),(6.1,19.5,2.3),(3.1,19.1,-3.2)]:
                m.add('box','dust',c=(x,y,z),R=rot_z(deg(x*9)),b=(1.34,.83,.94),r=.34)
    # Thick tapered tail breaks the silhouette of the squat ceramic back.
    m.add('cap','bands',a=(0,7,-9),b=(1.75,4.7,-14),ra=2.25,rb=1.0)
    return m

def standardbearer(phase, state):
    m=Model()
    step=sin(tau*phase)
    bob=.6*cos(2*tau*phase)
    lift=(0,3.1,5.25)[state]
    for s in (-1,1):
        z=3*s*step
        y=1.65+max(0,z)*.35
        m.add('ell','wrap',c=(s*3.0,y,z+1.35),r=(2.33,1.85,3.3))
        m.add('cap','hide',a=(s*2.85,y+1,z),b=(s*2.65,10.65+bob,0),ra=1.37,rb=1.8,k=.45)
    m.add('ell','cloth',c=(0,13.0+bob,-1.2),r=(5.35,6.6,4.3),k=.8)
    m.add('box','bronze',c=(0,9.2+bob,2.6),b=(4.25,.78,1.2),r=.35)
    m.add('ell','wrap',c=(0,21.8+bob,.15),r=(5.4,5.83,4.8),k=.4)
    m.add('ell','void',c=(0,21.15+bob,3.5),r=(3.6,3.2,2.95))
    for s in (-1,1):
        m.add('box','mask',c=(s*2.7,21.3+bob,4.55),R=rot_z(deg(-s*14)),b=(.66,3.15,.84),r=.4)
        m.add('sph','eye',c=(s*1.36,21.4+bob,5.72),r=.85)
    m.add('box','mask',c=(0,24.3+bob,4.78),b=(2.5,.7,1.02),r=.35)
    m.add('cap','hide',a=(-4.4,16+bob,0),b=(-5.4,11+bob,-1.8*step),ra=1.6,rb=1.42)
    m.add('cap','hide',a=(4.65,16+bob,.2),b=(7.1,16+bob+lift,2.5),ra=1.55,rb=1.8)
    m.add('cap','wood',a=(7.35,2.8+lift,2.5),b=(7.35,34.9+lift,1.1),ra=.85,rb=.68)
    m.add('sph','active' if state else 'bronze',c=(7.35,35.65+lift,1.1),r=(1.58,1.85,2.25)[state])
    m.add('cap','bronze',a=(1.1,32.4+lift,.6),b=(13.45,32.4+lift,1.6),ra=.58)
    def weave(lp,ln):
        mat=none_arr(len(lp))
        mat[np.abs(lp[:,0])>4.22]='hem'
        mat[(np.abs(lp[:,0])<1.17)&(np.abs(lp[:,1])<2.1)]='stripe'
        return mat
    sway=deg(6*step+(0,18,28)[state])
    drape=rot_y(sway)
    m.add('box','cloth',c=(7.35,27.0+lift,1.1),R=drape,b=(5.33,5.25,.46),r=.3,paint=weave)
    for s in (-1,1):
        m.add('cap','cloth',a=(7.35+3.01*s,22.2+lift,1.15),b=(7.35+3.65*s,18.75+lift+.55*s*step,1.45),ra=1.65,rb=.16)
    return m

def threadkeeper(phase, state):
    m=Model()
    step=sin(tau*phase)
    bob=.55*cos(2*tau*phase)
    reach=(0,1,3)[state]
    for s in (-1,1):
        for i,z in enumerate((-5.7,0,6.1)):
            gait=sin(tau*phase+i*tau/3 + (tau/2 if s<0 else 0))*2.2
            x=(10.8,13.6,11.8)[i] + (reach if i==2 else 0)
            knee=(s*(x-2.2),8.35+bob,z+gait*.5+(2 if i==2 else -1))
            end=(s*x,1.0+max(0,gait)*.55,z+gait+reach*(i==2))
            m.add('cap','leg',a=(s*3.35,9.4+bob,z*.65),b=knee,ra=1.15,rb=.91)
            m.add('cap','leg',a=knee,b=end,ra=.92,rb=.48)
            m.add('sph','joint',c=knee,r=1.13)
    m.add('ell','body',c=(0,10.65+bob,-3.0),r=(5.3,4.8,6.0),k=.85)
    m.add('ell','mask',c=(0,9.15+bob,4.4),r=(4.45,3.9,4.3),k=.65)
    for s in (-1,1):
        m.add('sph','eye',c=(s*2.0,9.5+bob,7.87),r=.97)
        m.add('cap','rim',a=(s*2.6,8.1+bob,7.7),b=(s*(2.5+reach),6.95+bob,10.5+reach),ra=.68,rb=.21)
    # Thread spool rotates across the rump, with thick bright windings.
    spool=rot_z(deg(90))
    m.add('cyl','thread',c=(0,14.4+bob,-3.2),R=spool,h=4.2,r=2.94,rr=.55)
    for x in (-4.2,-2.1,0,2.1,4.2):
        m.add('tor','rim' if abs(x)>4 else 'thread',c=(x,14.4+bob,-3.2),R=spool,r=.57).p['R']=3.05
    if state:
        for s in (-1,1):
            m.add('cap','thread',a=(s*1.4,8.6+bob,7.8),b=(s*(2.4+reach),7.2+bob,12.9),ra=.25,rb=.16)
        if state==2:
            m.add('cap','thread',a=(-5.4,7.2+bob,12.9),b=(5.4,7.2+bob,12.9),ra=.32)
    return m

def tollwing(phase, state):
    m=Model()
    flap=sin(tau*phase)
    bob=.65*cos(2*tau*phase)
    # The origin sits below the body, but the game still supplies its ordinary hover offset.
    m.add('ell','body',c=(0,11+bob,-1.9),r=(4.85,5.05,6.2),k=.65)
    m.add('ell','mask',c=(0,13.4+bob,4.1),r=(4.55,3.8,3.4),k=.4)
    m.add('cap','beak',a=(0,12.5+bob,6.0),b=(0,10.0+bob,9.0),ra=1.95,rb=.3)
    for s in (-1,1):
        m.add('sph','eye',c=(s*2.2,13.85+bob,6.84),r=.92)
        m.add('cap','wing_tip',a=(s*2.9,15.15+bob,-.7),b=(s*4.7,20.0+bob,-2.05),ra=1.60,rb=.35)
        dy=flap*(6.7 if state==0 else 4.0)
        wing=rot_z(deg(s*(6+dy*3.0)))@rot_y(deg(s*-14))
        m.add('ell','wing',c=(s*8.15,12.0+bob+dy*.43,-1.25),R=wing,r=(6.45,1.37,3.95),k=.64)
        m.add('cap','wing_edge',a=(s*4.25,12.2+bob,.7),b=(s*14.75,13.45+bob+dy,1.4),ra=.98,rb=.30)
        for i in range(3):
            x=s*(7.1+2.55*i)
            y=11.8+bob+dy*(i+1)/3
            m.add('cap','wing_tip',a=(x,y,-2.95),b=(x+1.95*s,y-1.0,-6.1+.5*i),ra=1.48,rb=.28,k=.35)
        m.add('cap','brass',a=(s*2.6,9.2+bob,2.8),b=(s*2.33,6.3+bob,3.95),ra=.61)
    bag_y=4.8+bob-(.65 if state==2 else 0)
    m.add('ell','bag',c=(0,bag_y,3.7),r=(3.25 if state<2 else 3.98,3.0,2.97))
    m.add('cyl','brass',c=(0,bag_y+2.1,3.7),h=.48,r=2.2,rr=.27)
    m.add('cyl','gold' if state else 'brass',c=(0,bag_y,6.27),R=rot_x(deg(90)),h=.48,r=1.48 if state<2 else 1.82,rr=.24)
    if state==1:
        m.add('cyl','gold',c=(0,1.1,7.05),R=rot_x(deg(70)),h=.36,r=1.23,rr=.22)
    if state==2:
        for i,(x,y) in enumerate(((-2.2,3.5),(1.6,4.05),(.25,5.8))):
            m.add('cyl','gold',c=(x,y+bob,6.11),R=rot_x(deg(65+i*12)),h=.36,r=1.09,rr=.21)
    return m

ENEMIES = {
    'kilnback':(kilnback,KILN_MATS,False), 'standardbearer':(standardbearer,STANDARD_MATS,False),
    'threadkeeper':(threadkeeper,WEAVER_MATS,False), 'tollwing':(tollwing,TOLL_MATS,True),
}



# 0.28 (jan's go on the ChatGPT pack): the concept colours read dull next to Grunt / Heavy; lift value and saturation a bit
import colorsys
def _lift(h, v=1.14, sat=1.12):
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))
    hh, ss, vv = colorsys.rgb_to_hsv(r, g, b)
    r, g, b = colorsys.hsv_to_rgb(hh, min(1, ss * sat), min(1, vv * v))
    return '#%02x%02x%02x' % (round(r * 255), round(g * 255), round(b * 255))
for _m in (KILN_MATS, STANDARD_MATS, WEAVER_MATS, TOLL_MATS):
    for _k, _d in _m.items():
        if 'base' in _d:
            _d['base'] = _lift(_d['base'])
