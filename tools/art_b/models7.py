"""0.32 runner workshop (ChatGPT concept, jan 2026-12-06): Vesper (Prism), Bracken (Spore Still), Rook (Kite Winch),
Latch (C.D.S.). Models + rigs from ChatGPT's runner_models.py, unchanged; build_game.py renders them x R7_SCALE so they
stand as tall as the first four runners. ACTIONS = the two kit-action poses per runner (<key>_action atlases)."""
import copy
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
    crystal=dict(base='#7d62b6', spec=True, spec_t=0.82), facet=dict(base='#cfa8e8', spec=True, spec_t=0.78),
    gilt=dict(base='#cb994b', spec=True),
    ray_r=dict(ramp=glow('#a0405a', '#ff8fa8', '#ffe0e8'), emit=True),
    ray_y=dict(ramp=glow('#a07a30', '#ffd870', '#fff4d0'), emit=True),
    ray_c=dict(ramp=glow('#307a80', '#80e8e0', '#e0fff8'), emit=True),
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

def vesper_prism():
    """0.32 (jan): Vesper's hood is a crystal prism (triangular, apex up, gilt edges, a little spectrum off one side)."""
    m=body(.91,18.75)
    H,W,Y0=12.8,6.6,18.4              # pyramid height, base half width, base height
    m.add('pyr','crystal',c=(0,Y0,0),w=W,h=H,rr=.35)
    # gilt edges: the front two rising edges and the front base edge
    ap=np.array((0,Y0+H+.2,0)); fl=np.array((-W-.15,Y0,W+.15)); fr=np.array((W+.15,Y0,W+.15))
    for a_,b_ in ((ap,fl),(ap,fr),(fl,fr)):
        m.add('cap','gilt',a=tuple(a_),b=tuple(b_),ra=.4)
    m.add('ell','crystal',c=(0,21.7,W*.7),r=(3.6,3.2,2.6),sub=True)     # the face opening
    m.add('ell','void',c=(0,21.7,W*.7-1.6),r=(3.3,2.9,1.6))
    eyes(m,21.9,W*.7-.15,1.35,.62)
    m.add('sph','ray_r',c=tuple(ap+np.array((0,.3,0))),r=.7)
    # refraction: a tiny spectrum leaving the right face
    o=np.array((W*.45,Y0+H*.42,W*.2))
    for mat,ang in (('ray_r',-8),('ray_y',-20),('ray_c',-32)):
        d=np.array((cos(deg(ang)),sin(deg(ang)),.25))
        m.add('cap',mat,a=tuple(o+d*1.6),b=tuple(o+d*5.4),ra=.34,rb=.2)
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

def bracken_short():
    """0.32 (jan): Bracken at about half his height, same width: stubby legs, squat body, the same wide cap."""
    m=Model()
    for sx in (-1,1):
        m.add('ell','boot',c=(sx*3.3,1.55,.8),r=(2.55,1.65,3.2),k=0)
        m.add('cap','pants',a=(sx*3.3,2.5,0),b=(sx*3.0,4.6,0),ra=2.0,rb=2.3,k=1.0)
    m.add('ell','coat',c=(0,6.9,-.6),r=(5.9,3.3,4.6),k=.75)
    m.add('box','trim',c=(0,4.9,2.7),b=(4.6,.6,1.1),r=.3)
    for sx in (-1,1):
        m.add('cap','coat',a=(sx*5.4,8.9,0),b=(sx*6.3,5.3,2.2),ra=1.7,rb=1.3)
        m.add('sph','glove',c=(sx*6.4,4.9,2.5),r=1.45)
    m.add('ell','hood',c=(0,10.6,0),r=(6.3,3.6,5.5),k=.6)
    m.add('ell','void',c=(0,10.4,4.3),r=(3.6,2.3,2.3))
    eyes(m,10.55,6.25,1.35,.6)
    m.add('ell','hood',c=(0,8.7,1.0),r=(6.2,1.3,5.1))
    m.add('ell','gill',c=(0,12.9,0),r=(9.85,1.1,7.95))
    m.add('ell','brim',c=(-.9,13.85,-.3),R=rot_z(deg(-7)),r=(9.32,2.5,7.42))
    for x,z,r in [(-3.7,1.75,1.5),(2.1,3.3,1.4),(4.1,-.82,1.15),(-2.2,-4.05,1.1)]:
        m.add('sph','patches',c=(x,15.9-(abs(x)*.2+abs(z)*.2),z),r=r*.9)
    m.add('box','pack',c=(-4.3,6.9,-3.2),R=rot_z(deg(12)),b=(3.0,2.7,2.3),r=.9)
    m.add('cap','trim',a=(3.7,8.6,3.2),b=(-2.8,5.0,3.8),ra=.65)
    for x,z,h in [(-5.2,-5.6,2.6),(-2.2,-5.3,2.2)]:
        m.add('cyl','pack',c=(x,6.6,z),h=h,r=1.35,rr=.35)
        m.add('cyl','glass',c=(x,7.3,z-.75),h=h*.48,r=1.0,rr=.4)
        m.add('cyl','trim',c=(x,6.75+h,z),h=.42,r=1.45,rr=.25)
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
    'vesper':(vesper_prism,VESPER,dict(hip=11.0,legx=2.97,arm_x=4.8,arm_y=(8,19.2),sh=18.75,keep=('brim','metal','plate','crystal','facet','gilt','ray_r','ray_y','ray_c'),A=24,B=22,bob=.9)),
    'bracken':(bracken_short,BRACKEN,dict(hip=4.6,legx=3.2,arm_x=5.0,arm_y=(3,9.5),sh=8.9,keep=('pack','trim','glass'),A=26,B=18,bob=.55)),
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



# ---------------------------------------------------------------- 0.32 round 3 (jan 2026-12-06)
# own legs and torsos per runner (they all shared body() before); Latch keeps his torso under the padlock head.
VESPER.update(tights=dict(base='#3b3352'), robe=dict(base='#6d5ea0'), cut=dict(base='#000000'))
BRACKEN.update(stem=dict(base='#E4D2AE'), moss=dict(base='#7d9a52'))
ROOK.update(sock=dict(base='#E3D6BA'), stripe=dict(base='#C87962'), kite=dict(base='#E8B26A'), kite2=dict(base='#C8604E'),
            stick=dict(base='#6E5440'), line=dict(base='#EDE3CF'))
LATCH.update(pants=dict(base='#4d3f52'), lockbody=dict(base='#c9a24a', spec=True), steel=dict(base='#5a5f6e', spec=True), shin=dict(base='#7a7f8c', spec=True))


def arms(m, x, top_y, low, mat='coat', ra=1.82, rb=1.38, glove_r=1.6):
    for s in (-1, 1):
        m.add('cap', mat, a=(s*x, top_y, 0), b=(s*(x+.9), low, 2.5), ra=ra, rb=rb)
        m.add('sph', 'glove', c=(s*(x+.95), low-.65, 2.7), r=glove_r)


def vesper3():
    """robe that flares like a prism over thin dark legs with crystal-tipped shoes, wide sleeves, gilt seam, short capelet"""
    m = Model()
    m.add('cap', 'robe', a=(0, 15.5, -.3), b=(0, 10.6, -.3), ra=3.6, rb=5.4)
    m.add('box', 'cut', c=(0, 0, 0), b=(12, 6.4, 12), sub=True)            # flat hem
    m.add('tor', 'gilt', c=(0, 6.75, -.3), r=.42).p['R'] = 4.75
    for s in (-1, 1):
        m.add('cap', 'tights', a=(s*2.2, 2.0, 0), b=(s*2.4, 10.5, 0), ra=1.1, rb=1.4)
        m.add('cap', 'crystal', a=(s*2.2, 1.05, -.8), b=(s*2.3, .9, 3.6), ra=1.25, rb=.3)
    m.add('ell', 'coat', c=(0, 15.6, -.4), r=(4.3, 4.0, 3.5), k=.6)
    m.add('cap', 'gilt', a=(0, 17.3, 3.25), b=(0, 5.2, 5.75), ra=.42)
    m.add('pyr', 'facet', c=(0, 15.4, 3.4), R=rot_x(deg(90)), w=1.15, h=1.6)
    for s in (-1, 1):
        m.add('cap', 'robe', a=(s*4.4, 18.0, 0), b=(s*5.5, 12.0, 2.0), ra=1.4, rb=1.95)
        m.add('sph', 'glove', c=(s*5.75, 10.4, 2.4), r=1.35)
    m.add('ell', 'brim', c=(0, 18.6, -.2), r=(6.2, 2.1, 4.9))
    m2 = vesper_prism()
    keep = [pr for pr in m2.prims if pr.mat in ('crystal', 'gilt', 'void', 'eye', 'ray_r', 'ray_y', 'ray_c') and pr.c[1] > 18.0 or pr.sub]
    m.prims += keep
    return m


def bracken3():
    """mushroom-stalk legs (no boots), a round mossy belly with a moss scarf and glowing spore pouches"""
    m = Model()
    for s in (-1, 1):
        m.add('ell', 'stem', c=(s*3.1, .75, .8), r=(2.25, .9, 2.55))
        m.add('cyl', 'stem', c=(s*2.9, 2.6, 0), h=2.0, r=1.75, rr=.6)
    m.add('ell', 'coat', c=(0, 6.9, -.3), r=(5.6, 3.7, 4.9), k=.6)
    m.add('tor', 'trim', c=(0, 5.3, -.3), r=.55).p['R'] = 5.05
    for x in (-2.6, 0.4, 3.1):
        m.add('sph', 'glass', c=(x, 4.7, 5.0 - abs(x) * .4), r=1.15)
    m.add('tor', 'moss', c=(0, 8.9, 0), r=1.15).p['R'] = 4.4
    for a in (-30, 20, 75, 140, 200):
        d = np.array((cos(deg(a)), 0, sin(deg(a))))
        m.add('cap', 'moss', a=tuple(np.array((0, 8.9, 0)) + d * 4.6), b=tuple(np.array((0, 8.0, 0)) + d * 6.6), ra=.9, rb=.3)
    arms(m, 5.0, 8.6, 5.3, ra=1.6, rb=1.25, glove_r=1.4)
    for pr in bracken_short().prims:
        if pr.c[1] > 9.0 or pr.mat in ('pack', 'glass') or (pr.mat == 'trim' and pr.kind == 'cyl'):
            if pr.kind == 'cap' and pr.mat == 'trim':
                continue
            if pr.mat == 'hood' and pr.c[1] < 9.0:
                continue
            m.prims.append(pr)
    return m


def rook3(kite=True):
    """striped stockings with pointed toes (she hovers, no boots), a short flight jacket with a fleece collar,
    crossed tether straps and a line spool on the chest. kite=True: the suggestion, a kite on a line above her."""
    m = Model()
    for s in (-1, 1):
        m.add('cap', 'sock', a=(s*2.4, 1.4, 0), b=(s*2.7, 11.2, 0), ra=1.05, rb=1.45)
        for y in (3.4, 5.9, 8.4):
            m.add('tor', 'stripe', c=(s*(2.4 + .03 * y), y, 0), r=.45).p['R'] = 1.0 + .045 * y
        m.add('cap', 'stripe', a=(s*2.4, 1.1, -.2), b=(s*2.35, .55, 2.5), ra=1.0, rb=.3)
    m.add('ell', 'coat', c=(0, 15.0, -.5), r=(5.0, 4.4, 4.1), k=.6)
    m.add('tor', 'trim', c=(0, 11.4, -.4), r=.55).p['R'] = 4.6
    for s in (-1, 1):
        m.add('cap', 'pack', a=(s*3.4, 18.4, 3.0), b=(-s*3.2, 11.8, 3.9), ra=.5)
    m.add('cyl', 'metal', c=(0, 15.0, 4.3), R=rot_x(deg(90)), h=.75, r=1.9, rr=.3)
    m.add('tor', 'line', c=(0, 15.0, 4.35), R=rot_x(deg(90)), r=.55).p['R'] = 1.15
    arms(m, 4.6, 18.4, 11.0, ra=1.65, rb=1.3, glove_r=1.45)
    m.add('tor', 'brim', c=(0, 19.1, -.3), r=1.35).p['R'] = 4.4
    for pr in rook().prims:
        if pr.c[1] > 19.5 or pr.mat == 'cloth' or (pr.mat == 'metal' and pr.kind == 'cap'):
            m.prims.append(pr)
    if kite:
        k = np.array((-11.0, 39.0, -10.0)); R = rot_y(deg(35)) @ rot_x(deg(-20))
        m.add('box', 'kite', c=tuple(k), R=R @ rot_z(deg(45)), b=(5.2, 5.2, .35), r=.25)
        m.add('box', 'kite2', c=tuple(k + R @ np.array((-1.9, 1.9, .3))), R=R @ rot_z(deg(45)), b=(2.5, 2.5, .3), r=.2)
        m.add('cap', 'stick', a=tuple(k + R @ np.array((0, -7.3, .45))), b=tuple(k + R @ np.array((0, 7.3, .45))), ra=.3)
        m.add('cap', 'stick', a=tuple(k + R @ np.array((-7.3, 0, .45))), b=tuple(k + R @ np.array((7.3, 0, .45))), ra=.3)
        prev = k + R @ np.array((0, -7.3, 0))
        for i in range(3):
            nxt = prev + np.array((1.2, -2.6, .6))
            m.add('cap', 'line', a=tuple(prev), b=tuple(nxt), ra=.18)
            m.add('sph', 'kite2', c=tuple(nxt), r=.6)
            prev = nxt
        m.add('cap', 'line', a=(0.0, 15.0, 3.0), b=tuple(k + R @ np.array((0, -1.0, 0))), ra=.14)
    return m


def latch3():
    """padlock head (jan's pick B) on Latch's own torso; heavy iron-shod legs: thick trousers, steel shin plates, square boots"""
    m = Model()
    for s in (-1, 1):
        m.add('box', 'boot', c=(s*3.9, 1.55, .9), b=(2.45, 1.55, 3.35), r=.75)
        m.add('box', 'shin', c=(s*3.9, 1.9, 3.75), b=(2.2, 1.2, .75), r=.5)
        m.add('cap', 'pants', a=(s*3.9, 3.6, 0), b=(s*3.5, 11.0, 0), ra=2.55, rb=3.05, k=1.0)
        m.add('box', 'shin', c=(s*3.95, 6.0, 2.4), b=(1.7, 2.2, .55), r=.45)
    m.add('ell', 'coat', c=(0, 14.4, -.8), r=(5.65*1.16, 5.9, 4.35), k=.75)
    m.add('box', 'trim', c=(0, 11.4, 2.95), b=(4.5*1.16, .68, 1.18), r=.35)
    arms(m, 5.15*1.16, 18.4, 11.4, ra=1.82*1.16, rb=1.38)
    m.add('box', 'lockbody', c=(0, 23.4, 0), b=(6.4, 5.0, 5.0), r=1.6)
    shk = m.add('tor', 'steel', c=(0, 28.6, 0), R=rot_x(deg(90)), r=1.25); shk.p['R'] = 4.3
    m.add('box', 'lockbody', c=(0, 27.2, 0), b=(6.0, 1.4, 4.6), r=.6)
    m.add('box', 'trim', c=(0, 18.9, 0), b=(6.6, .7, 5.2), r=.35)
    m.add('ell', 'void', c=(0, 24.4, 4.7), r=(3.0, 2.3, 1.0))
    m.add('box', 'void', c=(0, 21.3, 4.7), b=(1.1, 1.9, .7), r=.4)
    eyes(m, 24.5, 5.6, 1.35, .6)
    for s in (-1, 1):
        m.add('sph', 'trim', c=(s*4.9, 26.2, 4.6), r=.55)
        m.add('sph', 'trim', c=(s*4.9, 20.4, 4.6), r=.55)
    m.add('box', 'pack', c=(0, 15.42, -4.9), b=(4.55, 4.0, 2.35), r=.83)
    m.add('cap', 'trim', a=(-5.0, 14.35, -5.4), b=(6.3, 19.86, -6.1), ra=.78, rb=.74)
    ring = m.add('tor', 'trim', c=(6.9, 21.0, -6.1), R=rot_x(deg(86)), r=.64); ring.p['R'] = 1.85
    m.add('box', 'metal', c=(6.3, 12.67, 1.1), b=(1.3, 2.1, 2.21), r=.48)
    knob = m.add('tor', 'trim', c=(6.8, 12.2, 3.02), R=rot_x(deg(90)), r=.66); knob.p['R'] = 2.05
    return m


RUNNERS['vesper'] = (vesper3, VESPER, dict(hip=10.8, legx=2.3, arm_x=4.3, arm_y=(8, 19.2), sh=18.0,
                     keep=('robe', 'cut', 'brim', 'gilt', 'crystal', 'facet', 'ray_r', 'ray_y', 'ray_c'), A=22, B=16, bob=.8))
RUNNERS['bracken'] = (bracken3, BRACKEN, dict(hip=4.6, legx=3.0, arm_x=4.8, arm_y=(3, 9.5), sh=8.6, keep=('pack', 'trim', 'glass', 'moss'), A=26, B=18, bob=.55))
RUNNERS['rook'] = (rook3, ROOK, dict(hip=11.2, legx=2.6, arm_x=4.5, arm_y=(8, 19.5), sh=18.4, keep=('brim', 'trim', 'cloth', 'metal', 'pack', 'line', 'kite', 'kite2', 'stick'), A=29, B=22, bob=1.05))
RUNNERS['latch'] = (latch3, LATCH, dict(hip=11.0, legx=3.8, arm_x=6.0, arm_y=(8, 19.5), sh=18.4, keep=('trim', 'metal', 'pack', 'lockbody', 'steel'), A=20, B=18, bob=.9))
for _k, (_fn, _mats, _rig) in RUNNERS.items():
    anim.RIG[_k] = _rig

def rook_hover(model, phase=0.0, amount=1.0, lean=0.0):
    """0.32 (jan): Rook hovers low instead of walking (the game lifts the sprite, `hover` in characters.tres) and
    lands when she stands still (rook_idle). Legs hang and paddle a little, the cloth tails flutter; the dash
    (lean > 0) hovers too, leaned well forward with legs and arms swept back."""
    cfg = anim.RIG['rook']
    m = copy.deepcopy(model)
    dash = lean > 0.0
    ph = phase * 2 * np.pi
    sn = np.sin(ph)
    for pr in m.prims:
        g = anim.part_of(pr, cfg)
        if g in ('legL', 'legR'):
            sg = -1 if g == 'legL' else 1
            back = 48.0 if dash else 20.0 + 7.0 * sn * sg
            anim.move(pr, rot_x(deg(back)), (sg * cfg['legx'], cfg['hip'], 0), (0, 0, 0))
        elif g in ('armL', 'armR'):
            sg = -1 if g == 'armL' else 1
            back = 55.0 if dash else 12.0 + 5.0 * sn * sg
            anim.move(pr, rot_x(deg(back)) @ rot_z(deg(sg * 10.0)), (sg * cfg['arm_x'], cfg['sh'], 0), (0, 0, 0))
        elif pr.mat in ('cloth',) or (pr.mat == 'metal' and pr.kind == 'cap'):
            x = float(pr.p['a'][0]) if 'a' in pr.p else 0.0
            sg = 1 if x > 0 else -1
            flap = (14.0 if dash else 9.0) * np.sin(ph * (2 if dash else 1) + 1.0)
            anim.move(pr, rot_z(deg(sg * flap)), (sg * 2.7, 17.6, -4.9), (0, 0, 0))
        if pr.mat in ('kite', 'kite2', 'stick') or (pr.mat == 'line' and pr.kind != 'tor'):
            sway = (3.0 if dash else 5.0) * np.sin(ph + 2.0)     # the kite sways on its line
            anim.move(pr, rot_z(deg(sway)) @ rot_x(deg(18.0 if dash else 0.0)), (0, 15.0, 3.0), (0, 0, 0))
    tip = 30.0 if dash else 7.0
    for pr in m.prims:
        anim.move(pr, rot_x(deg(tip)), (0, cfg['hip'], 0), (0, 0, 0))
    return m


POSES = {'rook': rook_hover}      # runners whose walk / dash frames use their own pose
IDLE = ('rook',)                  # runners with a <key>_idle atlas (standing still looks different from frame 0)
