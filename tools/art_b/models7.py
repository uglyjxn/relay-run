"""0.32 runner workshop (ChatGPT concept, jan 2026-12-06): Vesper (Prism), Bracken (Spore Still), Rook (Kite Winch),
Latch (C.D.S.). Models + rigs from ChatGPT's runner_models.py, unchanged; build_game.py renders them x R7_SCALE so they
stand as tall as the first four runners. ACTIONS = the two kit-action poses per runner (<key>_action atlases)."""
import anim
from math import cos, sin, tau

import numpy as np
from models2 import glow, legs_boots
from sdf import Model, deg, rot_x, rot_y, rot_z

COMMON = {
    'void':dict(base='#231C31',spread=.52), 'boot':dict(base='#484456'),
    'pants':dict(base='#5C5969'), 'glove':dict(base='#B28A65'),
}
VESPER = dict(
    COMMON, hood=dict(base='#564E82'), brim=dict(base='#715D9B'),
    coat=dict(base='#514A73'), trim=dict(base='#CF9A61',spec=True),
    plate=dict(base='#A887BC',spec=True), metal=dict(base='#705886'),
    glass=dict(ramp=glow('#633B7A','#BE80C4','#F3BCE3'),emit=True),
    eye=dict(ramp=glow('#6F4A9D','#E2AEFB','#FDE4FE'),emit=True),
)
BRACKEN = dict(
    COMMON, hood=dict(base='#5F7958'), coat=dict(base='#818456'),
    brim=dict(base='#B36F59'), trim=dict(base='#C3B479'), pack=dict(base='#845638'),
    metal=dict(base='#684D38'), gill=dict(base='#E2C49A'), patches=dict(base='#E9B18A'),
    glass=dict(ramp=glow('#466B46','#86B86D','#E0E2A3'),emit=True),
    eye=dict(ramp=glow('#607545','#C9D78A','#FCF2BA'),emit=True),
)
ROOK = dict(
    COMMON, hood=dict(base='#43808B'), coat=dict(base='#416874'),
    brim=dict(base='#9CC0BB'), trim=dict(base='#EAAD77'), pack=dict(base='#834E4E'),
    metal=dict(base='#526470'), cloth=dict(base='#C87962'),
    glass=dict(ramp=glow('#346979','#73CBD0','#CEF4ED'),emit=True),
    eye=dict(ramp=glow('#2C7D87','#A5E6E0','#E4FFF5'),emit=True),
)
LATCH = dict(
    COMMON, hood=dict(base='#AD644B'), coat=dict(base='#9B584B'),
    brim=dict(base='#D09066'), trim=dict(base='#DBAA53',spec=True),
    plate=dict(base='#AD9E99',spec=True), metal=dict(base='#514656'),
    pack=dict(base='#65515B'), glass=dict(ramp=glow('#995037','#DB9261','#FFE1A8'),emit=True),
    eye=dict(ramp=glow('#714F3B','#EFBF6A','#FFF0B1'),emit=True),
)

def body(width=1.0, shoulder=18.4):
    m=Model()
    legs_boots(m,x=3.25*width,hip=11.5,boot_r=(2.65*width,2.4,3.8))
    m.add('ell','coat',c=(0,14.4,-.8),r=(5.65*width,5.9,4.35),k=.75)
    m.add('box','trim',c=(0,11.4,2.95),b=(4.5*width,.68,1.18),r=.35)
    for s in (-1,1):
        m.add('cap','coat',a=(s*5.15*width,shoulder,0),b=(s*6.05*width,11.4,2.5),ra=1.82*width,rb=1.38)
        m.add('sph','glove',c=(s*6.1*width,10.75,2.7),r=1.6)
    return m

def eyes(m,y=23.85,z=6.9,separation=1.5,height=.65):
    for s in (-1,1):
        m.add('ell','eye',c=(s*separation,y,z),R=rot_z(deg(s*6)),r=(.69,height,.33))

def hood(m,y=23.6,width=5.8):
    m.add('ell','hood',c=(0,y,0),r=(width,6.2,5.7),k=.60)
    m.add('ell','void',c=(0,y-.15,4.65),r=(3.55,3.32,2.5))

def vesper():
    m=body(.91,18.75)
    hood(m,24.4,5.7)
    m.add('box','brim',c=(0,28.7,1),R=rot_z(deg(-10)),b=(5.95,1.8,4.65),r=.85)
    m.add('cap','brim',a=(-4.65,29.3,-1),b=(-2.5,32.8,-1.7),ra=2.03,rb=.34)
    m.add('cap','trim',a=(-4.90,27.7,4.06),b=(3.7,29.0,4.55),ra=.56,rb=.37)
    eyes(m,24.4,7.0)
    # The half-mask is a large oblique lens with a gold edge.
    m.add('box','trim',c=(2.98,24.2,6.55),R=rot_z(deg(34))@rot_y(deg(12)),b=(2.0,2.68,.56),r=.39)
    m.add('box','glass',c=(3.02,24.25,7.0),R=rot_z(deg(34))@rot_y(deg(12)),b=(1.34,2.06,.43),r=.33)
    m.add('ell','brim',c=(0,19.65,.3),r=(6.1,2.4,5.14))
    m.add('cap','coat',a=(-1.8,17.4,-4.4),b=(-6.3,7.8,-7.8),ra=3.35,rb=1.35)
    m.add('box','metal',c=(2.4,14.5,-4.2),R=rot_z(deg(-20)),b=(2.95,3.5,1.25),r=.68)
    m.add('box','plate',c=(2.0,15.2,-5.22),R=rot_z(deg(-20)),b=(2.31,2.42,.48),r=.38)
    return m

def bracken():
    m=body(1.02,18.1)
    hood(m,22.95,6.5)
    m.add('ell','gill',c=(0,26.8,0),r=(9.85,1.53,7.95))
    m.add('ell','brim',c=(-.9,28.18,-.3),R=rot_z(deg(-7)),r=(9.32,4.2,7.42))
    for x,z,r in [(-3.7,1.75,1.62),(2.1,3.3,1.48),(4.1,-.82,1.22),(-2.2,-4.05,1.15)]:
        m.add('sph','patches',c=(x,32.1-(abs(x)*.22+abs(z)*.22),z),r=r)
    eyes(m,23.05,6.95,1.35)
    m.add('ell','hood',c=(0,19.25,1.0),r=(6.15,1.9,5.2))
    m.add('box','pack',c=(-4.19,13.2,-3.45),R=rot_z(deg(12)),b=(3.25,3.75,2.6),r=1.0)
    m.add('cap','trim',a=(3.75,17.8,3.35),b=(-2.8,11.7,4.0),ra=.7)
    for x,z,h in [(-5.3,-6.0,4.2),(-2.2,-5.6,3.5)]:
        m.add('cyl','pack',c=(x,13.5,z),h=h,r=1.42,rr=.35)
        m.add('cyl','glass',c=(x,14.5,z-.8),h=h*.48,r=1.04,rr=.43)
        m.add('cyl','trim',c=(x,13.65+h,z),h=.44,r=1.52,rr=.25)
    return m

def rook():
    m=body(.86,18.7)
    hood(m,24.45,5.65)
    m.add('ell','hood',c=(0,27.2,-1.35),r=(6.25,4.78,5.78))
    m.add('cap','hood',a=(0,28.1,-4.34),b=(.4,28.01,-8.25),ra=3.0,rb=.45)
    m.add('ell','brim',c=(0,26.1,4.3),r=(4.78,1.05,2.7))
    eyes(m,24.7,6.93,1.6)
    for s in (-1,1):
        m.add('cyl','metal',c=(s*5.5,24.9,-.35),R=rot_z(deg(90)),h=.86,r=1.78,rr=.29)
        m.add('sph','glass',c=(s*6.22,25.0,-.35),r=.85)
    m.add('ell','trim',c=(0,19.46,.92),r=(6.32,1.94,5.12))
    m.add('box','pack',c=(0,15.05,-4.05),b=(3.85,4.25,1.38),r=.65)
    for s in (-1,1):
        m.add('cap','cloth',a=(s*2.7,17.55,-4.9),b=(s*12.7,18.05,-7.7),ra=2.4,rb=.60)
        m.add('cap','metal',a=(s*1.6,12.25,-5.78),b=(s*11.7,18.35,-7.7),ra=.82,rb=.35)
    m.add('cap','trim',a=(-3.85,19.4,-3.6),b=(-6.86,15.1,-8.5),ra=1.19,rb=.32)
    return m

def latch():
    m=body(1.16,18.4)
    hood(m,23.05,6.35)
    m.add('box','hood',c=(0,23.6,-.65),b=(6.12,5.5,4.85),r=1.45)
    m.add('box','plate',c=(0,23.85,4.78),b=(5.1,3.85,1.4),r=.66)
    m.add('box','void',c=(0,24.45,6.12),b=(4.11,1.03,.82),r=.46)
    eyes(m,24.45,6.98,1.5,.57)
    m.add('box','brim',c=(0,27.62,3.34),b=(6.3,1.06,2.6),r=.65)
    for s in (-1,1):
        m.add('sph','trim',c=(s*4.07,21.64,6.19),r=.73)
    m.add('box','pack',c=(0,15.42,-4.9),b=(4.55,4.0,2.35),r=.83)
    m.add('cap','trim',a=(-5.0,14.35,-5.4),b=(6.3,19.86,-6.1),ra=.78,rb=.74)
    ring=m.add('tor','trim',c=(6.9,21.0,-6.1),R=rot_x(deg(86)),r=.64)
    ring.p['R']=1.85
    for z in (-.65,.45):
        m.add('cap','trim',a=(-4.2+z,14.48+z*.44,-5.52),b=(-4.9+z,15.8+z*.44,-7.2),ra=.58)
    m.add('box','metal',c=(6.3,12.67,1.1),b=(1.3,2.1,2.21),r=.48)
    knob=m.add('tor','trim',c=(6.8,12.2,3.02),R=rot_x(deg(90)),r=.66)
    knob.p['R']=2.05
    return m

RUNNERS={
    'vesper':(vesper,VESPER,dict(hip=11.0,legx=2.97,arm_x=4.8,arm_y=(8,19.2),sh=18.75,keep=('brim','metal','plate'),A=24,B=22,bob=.9)),
    'bracken':(bracken,BRACKEN,dict(hip=10.4,legx=3.32,arm_x=5.5,arm_y=(8,19.5),sh=18.1,keep=('pack','trim','glass'),A=22,B=18,bob=.85)),
    'rook':(rook,ROOK,dict(hip=11.0,legx=2.8,arm_x=4.6,arm_y=(8,19.5),sh=18.7,keep=('brim','trim','cloth','metal','pack'),A=29,B=22,bob=1.05)),
    'latch':(latch,LATCH,dict(hip=10.6,legx=3.77,arm_x=6.0,arm_y=(8,19.5),sh=18.4,keep=('trim','metal','pack'),A=22,B=20,bob=.9)),
}

# One visible contact pose per custom action, rendered in all five facings.
ACTIONS={
    'vesper':[dict(legL=20,legR=-20,pitch=17,armR=20,roll=-7),
              dict(legL=-13,legR=12,armR=75,sprR=20,crouch=1.25)],
    'bracken':[dict(legL=-11,legR=19,armR=22,sprR=48,pitch=-6),
               dict(legL=16,legR=-15,armR=88,sprR=13,pitch=13)],
    'rook':[dict(legL=12,legR=-22,armL=24,armR=64,sprL=20,sprR=26,pitch=11),
            dict(legL=24,legR=32,liftL=1,liftR=2,sprL=52,sprR=54,pitch=13)],
    'latch':[dict(legL=23,legR=-21,armL=52,armR=-16,pitch=15),
             dict(legL=-16,legR=11,armR=65,sprR=22,crouch=1.85,pitch=13)],
}


for _k, (_fn, _mats, _rig) in RUNNERS.items():
    anim.RIG.setdefault(_k, _rig)
