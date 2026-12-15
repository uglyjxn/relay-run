"""0.42: the Emberbrook foes (ChatGPT; jan's full 48-foe version from piss1/tools/hibit, jan 2026-12-15).
The game uses 15 of them (tools/hibit/ember_anim.py). Solid Emberbrook studies, facing +Z with +Y up. One art unit = 5 cm.
HiBit SDF primitives plus revolved profiles, exported as indexed glTF 2.0."""
import math, struct, json, base64, itertools
import numpy as np
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b')]
from ember_foes import roster, OUT, ROOT, PAL
from sdf import Model, Prim,rot_x,rot_y,rot_z,deg
from math import sin,cos,pi
DEST=OUT/'3D'
D=(-1,1)
COL={k:bytes(v[3].astype('uint8')).hex() for k,v in PAL.items()}
COL.update(ink='211930',ash='535478',wood='924333',gold='f6aa40',red='d93d34',leaf='83ae3d',
    blue='368bb8',jade='23ac90',bone='f4d39c',white='fff0de',rose='f27391',purple='9250c2',
    dark='382239',brass='ac592d',teal='175467',sage='335737',cream='ffe996',
    sun='ffdb46',mint='5dffda',fire='ff7132',ice='7ee6ff',pink='ffa3eb')
LIGHT={'sun','mint','fire','ice','pink'}
V=lambda v:np.asarray(v,float)
def unit(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-10)
def basis(axis):
    y=unit(V(axis));x=unit(np.cross(y,[0,0,1] if abs(y[2])<.95 else [1,0,0]))
    return np.stack((x,y,np.cross(x,y)),axis=1)

class Profile(Prim):
    """SDF of the cross-section revolved around local Y, with optional Z squash."""
    def dist(self,P):
        q=self.local(P)
        scale=self.p['ratio']
        x=np.hypot(q[:,0],q[:,2]/scale)
        y=q[:,1]
        d=np.full(x.shape,np.inf)
        inside=np.zeros(x.shape,bool)
        pts=self.p['points']
        for (y0,x0),(y1,x1) in zip(pts,pts[1:]):
            dx,dy=x1-x0,y1-y0
            u,v=x-x0,y-y0
            h=np.clip((u*dx+v*dy)/(dx*dx+dy*dy),0,1)
            d=np.minimum(d,(u-h*dx)**2+(v-h*dy)**2)
            if dy:inside^=((y0>y)!=(y1>y)) & (u<v*dx/dy)
        return np.sqrt(d)*np.where(inside,-scale,scale)

class Figure(Model):
    def add(self,kind,*args,**kw):
        pr=super().add(kind,*args,**kw)
        if kind=='profile':pr.__class__=Profile
        return pr
    def ell(self,c,s,k,tilt=0):
        self.add('ell',k,c=c,r=(s,s,s) if np.isscalar(s) else s,R=rot_z(deg(tilt)))
    def rod(self,a,b,w,k,end=None):
        if np.linalg.norm(V(a)-b)<1e-5:return self.ell(a,w,k)
        self.add('cap',k,a=a,b=b,ra=w,rb=w if end is None else end)
    def path(self,pts,w,k):
        for a,b in zip(pts,pts[1:]):self.rod(a,b,w,k)
    def hoop(self,c,r,w,k,front=False):
        self.add('tor',k,c=c,r=w,R=rot_x(deg(90 if front else 0))).p['R']=r
    def profile(self,c,points,k,n=20,front=False,ratio=1):
        self.add('profile',k,c=c,R=rot_x(deg(90 if front else 0)),points=points,n=n,ratio=ratio)
    def cone(self,c,r,h,k,n=16,ratio=1):
        self.profile(c,[(0,.001),(0,r),(h,.01)],k,n,ratio=ratio)
    def gem(self,x,y,z,w,k='mint'):
        self.profile((x,y,z),[(-w*1.35,.001),(0,w),(w*1.35,.001)],k,5,ratio=.64)
    def leaf(self,a,b,w,k,depth=.34):
        mid=(V(a)+b)/2
        height=np.linalg.norm(V(a)-b)*.5
        R=basis(V(b)-a)
        self.add('profile',k,c=mid,R=R,points=[(-height,.01),(-height*.18,w),(height*.4,w*.69),(height,.01)],ratio=depth,n=8)
        self.rod(mid-R[:,1]*height*.69+R[:,2]*w*depth,mid+R[:,1]*height*.65+R[:,2]*w*depth*.52,w*.075,'cream',.05)
    def eyes(self,x,y,z,w=3,k='sun',scale=1):
        for s in D:
            u=x+s*w
            self.ell((u,y,z),(1.6*scale,2*scale,.9*scale),'ink')
            self.ell((u,y,z+.74*scale),(.86*scale,1.3*scale,.45*scale),k)
            self.ell((u-.22*scale,y+.62*scale,z+1.12*scale),.29*scale,'white')
    def face(self,x,y,z,w=6,k='sun'):
        self.ell((x,y,z),(w,.66*w,w*.34),'ink')
        self.eyes(x,y,z+w*.29,w*.48,k,max(.78,w*.145))
    def feet(self,w,h,k='wood',depth=0):
        for s in D:
            for z in ([-depth,depth] if depth else [0]):
                self.rod((s*w*.8,h,z*.8),(s*w,2,z),1.6,k,2)
                self.ell((s*w,2,z+1),(2.6,2,3.8),k)
                self.ell((s*w,3.6,z),(2.15,.57,2.1),'brass')
    def lamp(self,x,y,z,k='red',light='sun'):
        self.ell((x,y,z),(4.5,6,4.5),k)
        for i in range(-2,3): self.hoop((x,y+2*i,z),4.5*math.sqrt(1-(i/3)**2),.34,'brass')
        for s in D:self.ell((x,y+s*5.7,z),(3.3,1,3.3),'gold')
        self.ell((x,y,z+4.3),(1.4,3.4,.62),light)
        self.rod((x,y-6,z),(x,y-9,z),.4,'red',1.25)
    def flame(self,x,y,z,w,k='red'):
        self.ell((x,y,z),(w,w*1.3,w),k)
        self.rod((x,y+.25*w,z),(x+.46*w,y+w*2.7,z-.38*w),w*.88,k,.06)
        self.rod((x-.5*w,y,z),(x-w,y+w*1.75,z),w*.48,k,.05)
        self.ell((x,y,z+.76*w),(.52*w,w,.42*w),'sun' if k=='red' else 'ice')
    def cloak(self,x,y,z,w,k,light='sun'):
        self.profile((x,y,z),[(-1.75*w,.01),(-1.75*w,1.24*w),(-w,w),(0,.7*w),(.4*w,.01)],k,12,ratio=.85)
        self.ell((x,y-1.65*w,z),(1.26*w,.8,1.08*w),'brass')
        self.ell((x,y,z),(w,w*.94,w),k)
        if light:self.face(x,y-.8,z+w*.74,w*.78,light)
        self.gem(x,y-w*.78,z+w*.8,w*.24,'gold')
        for s in D:
            self.rod((x+s*w*.68,y-w*.67,z),(x+s*w*1.06,y-w*1.24,z+2),w*.24,k,w*.34)
    def bell(self,x,y,z,w):
        self.profile((x,y,z),[(-w,.01),(-w,w*1.1),(-w*.68,w*.88),(w*.38,w*.75),(w*.76,w*.56),(w,.01)],'gold')
        self.hoop((x,y-w*.85,z),w,.12*w,'brass')
        self.ell((x,y-w,z),w*.33,'brass')
        self.hoop((x,y+w,z),w*.24,w*.09,'gold',True)
    def mask(self,x,y,z,w,k='white',mark='red'):
        self.ell((x,y,z),(w,w*.82,w*.53),k)
        self.ell((x,y-w*.34,z+.23*w),(.48*w,.56*w,.47*w),k)
        for s in D:
            self.leaf((x+s*w*.54,y+.18*w,z),(x+s*w,y+1.34*w,z-w*.17),w*.38,k)
            self.rod((x+s*w*.63,y+w*.55,z+w*.15),(x+s*w*.91,y+w*1.14,z),w*.11,mark,.07)
            self.rod((x+s*w*.28,y,z+w*.52),(x+s*w*.72,y+w*.16,z+w*.36),w*.095,'ink',.2)
            self.rod((x+s*w*.36,y-w*.28,z+w*.54),(x+s*w*.76,y-w*.19,z+w*.34),w*.08,mark,.18)
            self.ell((x+s*w*.42,y+.03*w,z+w*.52),w*.078,'sun')
        self.gem(x,y+w*.44,z+w*.45,w*.22,mark)
        self.ell((x,y-w*.47,z+w*.68),(.15*w,.1*w,.08*w),'ink')
    def legs(self,w,y,n,k):
        for s in D:
            for i in range(n):
                z=(i-(n-1)/2)*5
                q=(s*(w+2*(i%2)),y+4,z*1.4)
                self.rod((s*4,y,z*.7),q,1.65,k,1.1)
                self.rod(q,(q[0]+s*4,.3,z*1.9),1.2,k,.32)
                self.ell(q,1.5,'gold')
    def wings(self,w,y,z,k):
        for s in D:
            for i in range(5):
                self.leaf((s*2,y,z),(s*(w-i*2),y+w*.62-i*4,z-6+i*1.6),4,k if i<4 else 'ash')
    def antlers(self,x,y,z,w):
        for s in D:
            u=x+s*w
            self.rod((x+s*w*.33,y,z),(u,y+6,z-2),2,'wood',1.5)
            self.rod((u,y+6,z-2),(u+s*2,y+15,z-4),1.5,'gold',.15)
            self.rod((u,y+7,z-2),(u+s*6,y+11,z),1.25,'wood',.15)
            self.rod((u-s*3,y+4,z-1),(u-s*5,y+12,z+2),1.2,'gold',.2)

def model(id):
    m=Figure()
    b,r,l,t,p,f,g=m.ell,m.rod,m.leaf,m.hoop,m.profile,m.face,m.gem
    if id=='A1':
        m.feet(4,8)
        b((0,11,0),(9,8,8),'leaf')
        for j in range(3):
            for i in range(10):
                a=(i+j*.5)*pi/5
                if cos(a)>.58:continue
                r((7*sin(a),6+4*j,7*cos(a)),(12*sin(a),4+6*j,12*cos(a)),2,'leaf',.08)
        f(0,11,6,6);b((0,17,0),(7,3,7),'wood');r((0,18,0),(2,23,-1),1.2,'wood')
        l((1,21,0),(-6,23,1),2,'leaf')
    elif id=='A2':
        m.feet(5,10,'ash');b((0,16,0),(9,10,9),'red')
        for j in range(-3,4):t((0,16+j*2.5,0),9*math.sqrt(1-(j/4)**2),.38,'brass')
        for y in [7,25]:b((0,y,0),(6,1.6,6),'gold')
        t((0,27,0),3,.8,'wood',True);f(0,16,7.8,6);m.flame(0,3,2,2)
    elif id=='A3':
        b((0,8,0),(7,8,6),'bone');f(0,8,5,5,'mint')
        b((0,15,0),(13,3,13),'purple');b((0,17,0),(12,8,12),'blue')
        for i in range(8):
            a=i*pi/4;b((8*sin(a),22.3,8*cos(a)),(2,1.1,2),'white')
        b((1,24.7,-1),(3,.8,3),'white')
    elif id=='A4':
        m.feet(5,8,'gold');b((0,12,0),(10,8,12),'blue')
        b((0,9,4),(8,5,9),'bone');m.eyes(0,13,11,4)
        for s in D:
            l((s*7,12,2),(s*16,9,-3),4,'jade')
            l((0,12,-9),(0,12+s*8,-21),5,'red',.6)
        for z in range(-9,6,4):r((0,16,z),(0,24,z-5),3,'red',.14)
    elif id=='A5':
        m.feet(4,9);m.cloak(0,18,0,8,'wood')
        m.cone((0,24,0),13,8,'gold');t((0,24,0),13,.6,'wood')
        for i in range(12):r((0,32,0),(13*sin(i*pi/6),24,13*cos(i*pi/6)),.24,'brass')
        t((0,12,0),7,1.3,'red');l((5,12,0),(15,15,-9),3,'red')
        r((-11,1,3),(-11,24,3),1,'wood')
        for y in [17,22]:b((-13,y,3),(2,3,2),'red')
    elif id=='A6':
        b((0,4,0),(7,4,14),'ash');b((0,8,9),6,'ash')
        b((0,13,-3),(9,10,10),'red')
        for s in D:
            m.path([(s*(9-u*.14),13+u*.44*sin(u),-3+u*.44*cos(u)) for u in np.arange(0,15,.46)],.62,'sun')
            r((3*s,10,10),(5*s,17,13),.85,'ash');b((5*s,17,13),1.65,'sun')
    elif id=='B1':
        m.feet(5,10,'ink');b((0,11,0),(8,9,7),'red')
        for s in D:
            r((s*2,7,-4),(s*12,12,-11),3,'red',6)
            r((s*12,12,-11),(s*17,17,-13),6,'red',4)
            r((s*17,17,-13),(s*18,24,-15),4,'bone',.14)
        m.mask(0,19,4,10)
    elif id=='B2':
        m.legs(8,8,2,'leaf');b((0,14,-2),(5,11,6),'jade');b((0,23,1),(9,5,6),'jade')
        for s in D:
            m.path([(s*3,25,1),(s*8,33,-2),(s*13,36,-2)],.5,'leaf')
            b((s*5,24,5),2.6,'sun');r((s*3,17,0),(s*13,9,1),2,'jade')
            l((s*13,9,1),(s*14,25,7),4,'leaf',.62)
            r((s*14,25,7),(s*9,13,11),1.6,'bone',.1)
    elif id=='B3':
        m.feet(6,11,'ash',8);b((0,12,0),(8,8,14),'ash')
        m.path([(0,11,-10),(3,16,-18),(2,22,-19)],1.9,'ink')
        for z in range(-9,10,5):m.flame(0,19,z,3)
        b((0,15,11),8,'ink');f(0,15,17,7);b((0,11,18),(6,3,4),'ash')
        for s in D:r((5*s,19,10),(8*s,26,8),3,'ink',.16)
        m.path([(-4,11,21),(-2,10,22),(1,12,22),(4,10,21)],.6,'fire')
    elif id=='B4':
        b((0,9,0),(8,8,8),'white');b((0,17,2),9,'purple')
        b((0,8,-8),4,'white')
        for s in D:
            b((s*7,4,2),(4,4,6),'purple')
            b((s*6,29,1),(3.6,11,3),'purple',-s*16)
            b((s*6,29,3.5),(1.9,9,1),'rose',-s*16)
        f(0,17,9,7,'pink');m.bell(0,6,8,4)
    elif id=='B5':
        m.legs(12,9,4,'purple')
        b((0,13,-4),(11,11,12),'purple');b((0,9,7),(9,7,7),'ink')
        for x in [-6,-2,2,6]:b((x,10,13-abs(x)*.2),1.4,'pink')
        for s in D:
            r((s*4,6,11),(s*3,2,15),1.45,'bone',.1)
            b((s*6,23,-4),(1,5,5),'gold')
        r((-5,23,-4),(5,23,-4),3.6,'white')
        for x in range(-4,6,2):b((x,23,-4),(.7,3.9,3.9),'rose')
    elif id=='B6':
        m.feet(6,12,'ink');m.cloak(0,21,0,10,'leaf',None)
        m.antlers(0,27,2,14)
        b((0,24,7),(8,8,5),'bone');r((0,23,10),(0,15,15),5,'bone',2.3)
        m.eyes(0,24,12.15,4,'mint',1.25);b((0,16,17),(1.6,.9,.8),'ink')
    else:heavy(m,id)
    return m

def heavy(m,id):
    b,r,l,t,p,f,g=m.ell,m.rod,m.leaf,m.hoop,m.profile,m.face,m.gem
    if id=='C1':
        m.feet(10,11,'ash',9);b((0,11,0),(16,11,16),'ash')
        t((0,9,0),15.5,1.3,'gold')
        for i in range(10):
            a=i*pi/5
            b((14*sin(a),15,14*cos(a)),(3.9,5,3.8),'ash')
            r((17.8*sin(a),14,17.8*cos(a)),(17.6*sin(a),17,17.6*cos(a)),.85,'fire')
        for s in D:
            x=s*7
            r((x,16,-3),(x,27,-3),3.7,'ash')
            t((x,26,-3),4,.9,'brass')
            m.flame(x,29,-3,3)
        b((0,10,15),(9,7,8),'ash');f(0,10,21,7)
    elif id=='C2':
        m.feet(9,12);r((0,11,0),(0,28,0),13,'wood',11)
        for i in range(14):
            a=i*math.tau/14
            r((12*sin(a),9,12*cos(a)),(11*sin(a+.13),31,11*cos(a+.13)),1.9,'brass' if i%4==0 else 'wood',1)
        for j in range(9):b((9*sin(j*.7),32+2*sin(3*j),9*cos(j*.7)),(6,5,6),'leaf' if j%2 else 'sage')
        b((0,34,0),(9,6,9),'leaf');f(1,25,11,9,'mint')
        for s in D:r((12*s,22,0),(16*s,11,7),5,'wood',6)
        b((-9,14,15),(14,14,4),'wood')
        b((-9,14,17),(12,12,3),'gold')
        for j in [4,7,10,13]:t((-9,14,20-j*j*.016),j,.68,'wood',True)
        g(-9,14,20,3,'mint')
    elif id=='C3':
        m.feet(8,12,'wood',10);b((0,14,0),(12,12,17),'wood')
        for z in [-11,-4,3,10]:
            b((0,17,z),(13,11,6),'ash')
            for s in D:b((s*12,18,z+2),1,'gold')
            l((0,26,z),(0,32,z-5),3,'ash')
        b((0,14,14),(11,10,9),'red')
        m.eyes(0,15,22,5)
        for s in D:
            r((s*6,10,18),(s*12,11,23),2.6,'bone',1.8)
            r((s*12,11,23),(s*15,19,24),1.8,'bone',.1)
            r((2*s,16,23),(9*s,20,18),1.4,'ink',2.4)
        b((0,10,23),(7,4,4),'wood')
        for x in [-3,3]:b((x,10,26.6),(1,1.8,.4),'ink')
    elif id=='C4':
        m.feet(10,9,'gold');t((13,17,0),11,2.4,'gold',True)
        r((-8,11,0),(-19,18,0),6,'jade',3)
        r((-19,18,0),(-23,25,0),3,'jade',4)
        t((-23,25,0),3.7,.85,'gold');b((-23,28.5,0),(2.6,.6,2.6),'ink')
        b((0,17,0),(16,14,16),'jade')
        t((0,26,0),12.4,1,'gold');b((0,28,0),(13,4,13),'jade');b((0,33,0),(4,3,4),'gold')
        for i in range(10):
            a=i*pi/5
            l((10*sin(a),6,10*cos(a)),(15*sin(a+.17),11,15*cos(a+.17)),1.7,'bone')
        m.path([(4,31.8,4),(2,31.6,6),(5,30.7,8),(3,28,12)],.44,'teal')
        f(0,17,14,9)
    elif id=='C5':
        m.legs(17,10,3,'red');b((0,12,0),(15,10,11),'ash')
        for x in [-8,0,8]:b((x,19,0),(5,4,6),'ash')
        for s in D:
            r((s*9,8,0),(s*19,11,10),3.4,'red')
            b((s*19,12,10),(9,8,7),'red')
            r((s*23,14,10),(s*26,26,8),5,'red',.5)
            r((s*15,13,11),(s*13,23,14),4,'red',.4)
        m.eyes(0,13,10,5,'sun',1.65)
    elif id=='C6':
        m.feet(8,13,'wood',10);b((0,16,0),(13,14,17),'ink')
        m.antlers(0,20,13,14)
        for s in D:
            x=s*15
            b((x,17,-2),(8,13,10),'gold')
            for i in range(-2,3):b((x,17+i*4,-2),(8.5-i*i*.4,1.2,10.5-i*i*.47),'brass')
            b((x,17,-2),(8.8,13.4,1.5),'red')
            b((x,17,-2),(1.6,13.5,11),'red')
        b((0,17,14),11,'wood')
        for j in range(-2,3):l((j*3,27,17),(j*3-2,18+abs(j),25),4,'ink',.68)
        m.eyes(0,16,24,5)
        b((0,11,24),(8,4,4),'wood');t((0,8,28),3.6,.79,'gold',True)
    elif id=='D1':
        b((0,15,0),(8,12,8),'white');f(0,19,7,6,'mint');t((0,29,0),8,.88,'gold')
        for i in range(10):
            a=i*pi/5
            l((0,1,0),(18*sin(a),6,18*cos(a)),5,'jade')
            l((0,0,0),(15*sin(a+.2),12+3*sin(a),15*cos(a+.2)),6,'rose',.46)
        b((0,11,11),3,'mint')
    elif id=='D2':
        m.feet(5,12,'gold');b((0,12,0),(9,9,8),'red');b((0,20,1),8,'ink')
        for s in D:
            l((s*6,17,3),(s*12,6,-8),5,'ash',.72)
        m.eyes(0,21,7.8,4)
        r((0,19,8),(0,17,16),3.2,'gold',.15)
        r((-5,14,1),(-12,13,1),1.8,'ink');r((-12,1,1),(-12,39,1),1.1,'wood')
        r((-11,34,1),(4,35,-3),4.8,'red',5)
        for s in D:r((4,35,-3),(13,35+5*s,-5),4,'red',.2)
        g(-4,34,4,3,'gold')
    elif id=='D3':
        b((0,10,-3),(9,10,10),'gold')
        for v in [-5,0,5]:t((0,10+v,-3),9-v*v*.05,.92,'wood')
        for s in D:
            b((10*s,21,-4),(10,6,2.4),'blue',s*32)
            r((3*s,17,-2),(16*s,25,-2),.55,'ice',.18)
            b((11*s,14,-4),(7,4,2),'blue',-s*13)
            r((s*2,23,2),(s*6,31,2),.5,'ink');b((s*6,31,2),1.6,'gold')
        b((0,19,3),8,'ink');f(0,19,9,6,'mint');g(0,8,7,4,'sun')
    elif id=='D4':
        m.cloak(0,16,0,9,'teal','ice')
        r((0,16,0),(0,34,0),1,'wood')
        m.cone((0,25,0),18,9,'blue',12)
        for i in range(12):
            x,z=18*sin(i*pi/6),18*cos(i*pi/6)
            r((0,34,0),(x,25,z),.4,'gold')
            if i%2 and i not in (1,11):
                r((x,25,z),(x,18,z),.3,'gold');g(x,17,z,2,'ice')
        b((0,34,0),2,'gold')
    elif id=='D5':
        m.cloak(0,15,0,8,'purple')
        m.path([(-18,24,0),(0,27,0),(18,24,0)],1.35,'wood')
        for s in D:
            r((s*15,24,0),(s*15,15,0),.5,'gold')
            m.lamp(s*15,10,0,'blue' if s<0 else 'gold','ice' if s<0 else 'sun')
        g(0,23,3,3,'pink')
    elif id=='D6':
        m.feet(6,9);m.cloak(-2,20,1,9,'gold','mint')
        b((10,12,-4),9,'gold');b((10,22,-4),6,'gold');t((10,19,-4),5.5,.9,'red')
        r((10,26,-4),(12,31,-5),1.3,'wood')
        for i in range(16):
            u=i*math.tau/16
            b((-2+9*sin(u),14-4*cos(u),1+10*cos(u)),1.45,'jade')
    else:mischief(m,id)

def mischief(m,id):
    b,r,l,t,p,f,g=m.ell,m.rod,m.leaf,m.hoop,m.profile,m.face,m.gem
    if id=='E1':
        m.feet(5,10);b((0,13,0),10,'purple')
        t((0,21,0),9,1.5,'wood');b((0,21.3,0),(9.5,2,9.5),'leaf')
        for i in range(9):
            u=i*math.tau/9
            r((9*sin(u),21,9*cos(u)),(10*sin(u),18+i%3,10*cos(u)),1.3,'leaf')
        r((6,6,2),(14,23,2),1,'wood');l((14,23,2),(16,31,2),3,'leaf',.77);f(0,12,9)
    elif id=='E2':
        m.feet(5,9);m.cloak(2,15,0,8,'ash');m.mask(2,17,6,7,'bone')
        for j in range(4):t((-6,15,-6),3+3*j,1.6,'red',True)
        m.path([(-16,9,-6),(-16,6,8),(-1,6,10),(13,8,7),(15,4,8)],1,'red')
        t((0,6,10),3,.7,'gold',True)
    elif id=='E3':
        m.feet(5,10,'ash');b((5,12,-5),10,'wood')
        for x in [2,8,14]:m.bell(x,20,-5,3)
        b((-3,12,3),8,'blue')
        for s in D:
            b((-4+s*6,23,4),4,'blue');b((-4+s*6,23,6),2.6,'rose')
        b((-4,17,5),(10,8,7),'blue');f(-4,17,11,8)
        b((-4,14,12),(4,2,2),'bone');b((-4,15,14),1.4,'ink')
        r((-7,12,6),(-11,11,10),1.6,'blue');m.bell(-11,7,10,4)
        m.path([(4,8,-9),(13,9,-13),(16,15,-11)],2.8,'ash')
    elif id=='E4':
        m.feet(6,9);p((0,6,0),[(0,0),(0,8),(15,11),(15,0)],'wood',14)
        for y in [7,20]:t((0,y,0),8+(y-6)*.2,.95,'gold')
        t((0,21,0),11.5,.72,'wood',True)
        b((0,21,0),(10,2,10),'blue');m.flame(3,22,0,3,'blue')
        f(0,13,9,6,'ice')
        r((8,7,2),(16,24,4),1.1,'gold');b((16,24,4),(4,3,4),'wood')
    elif id=='E5':
        p((0,13,0),[(-12,.01),(-12,10),(10,9),(10,.01)],'bone',12,ratio=.52)
        for y in [2,24]:r((-12,y,0),(12,y,0),2.15,'wood')
        g(0,15,5,6,'ink');b((0,15,8.5),2.4,'pink')
        for x in [-6,-3,3]:r((x,5,4),(x,9,5),.55,'red')
        r((10,3,4),(15,21,0),1.45,'red');l((15,21,0),(18,32,1),4,'ink',.86)
    elif id=='E6':
        m.feet(5,9);b((0,13,0),11,'wood')
        for s in D:
            b((s*10,8,4),5,'ash')
            for j in range(3):r((s*(7+j*3),8,7),(s*(7+j*3),4,11),1,'bone',.1)
            b((s*5,18,9),4,'blue');t((s*5,18,11),4.2,1,'gold',True)
        r((0,12,10),(0,9,23),5,'ash',.1)
        for i in range(4):t((0,12-.6*i,11+i*2.7),4.8-i,.5,'bone',True)
    else:sky(m,id)

def sky(m,id):
    b,r,l,t,p,f,g=m.ell,m.rod,m.leaf,m.hoop,m.profile,m.face,m.gem
    if id=='F1':
        b((0,15,0),(8,7,5),'red')
        for s in D:
            for x,y,w in [(17,13,5),(21,24,6),(11,32,5)]:
                l((0,14,0),(s*x,y,-5),w,'red',.5)
            l((0,1,1),(s*10,4,-3),3,'gold')
        l((0,15,0),(0,36,-4),6,'red',.5)
        r((0,14,0),(0,1,1),1.2,'wood');f(0,15,4,6)
    elif id=='F2':
        for s in D:
            m.path([(s*12,22,0),(s*16,13,-4),(s*11,7,-9),(s*17,2,-13)],1.2,'red')
            b((s*16,13,-4),1.6,'gold')
        g(0,23,0,14,'gold');g(0,22,6,10,'red');f(0,22,11,6)
        b((0,6,0),(6,5,6),'wood');t((0,10,0),3,.7,'gold');g(0,6,6,2,'sun')
    elif id=='F3':
        for s in D:
            l((0,14,0),(18*s,1,-7),8,'purple',.45)
            l((0,12,0),(25*s,30,-5),11,'purple',.42)
            b((s*14,22,1),(5,5,1.3),'ink')
            t((s*14,22,2),3.7,.76,'gold',True)
            b((s*14,22,2.4),2,'rose')
            g(s*11,7,0,2,'ice')
            m.path([(s*2,21,3),(s*7,29,1),(s*11,31,2)],.69,'bone')
        b((0,11,-1),(5,9,6),'purple');b((0,16,3),(7,5,6),'white');f(0,20,6,6,'pink')
    elif id=='F4':
        for i in range(7):b((0,13-i*1.6,-i*4),(3.3-.26*i,3-.23*i,3),'blue')
        b((0,14,1),(5,6,8),'jade')
        for s in D:
            for z in [8,-12]:
                l((0,15,0),(s*24,10 if z>0 else 24,z),5,'blue',.34)
                r((s*2,16,0),(s*23,10 if z>0 else 24,z),.4,'ice')
            b((s*4,15,7),3,'teal');b((s*4,16,9),2,'ice')
    elif id=='F5':
        p((0,12,0),[(-16,0),(-16,5),(9,10),(10,8),(3,5),(3,0)],'white',20,True)
        for z in [-11,-3,5]:t((0,12,z),5+(z+16)*.2,1.8,'red',True)
        t((0,12,10),9,1.5,'gold',True)
        b((0,12,5),(7,7,1),'ink')
        for s in D:
            b((s*8,19,7),2.8,'ink');b((s*8,19,9.3),1.45,'sun')
            l((s*6,11,0),(s*16,6,-11),4,'red')
        for i in [-1,0,1]:
            m.path([(0,12,-14),(5*i,13,-19),(8*i,9+4*i,-25),(10*i,12+4*i,-30)],1.25,'red')
    elif id=='F6':
        m.wings(27,16,-2,'ash');m.wings(23,18,1,'white')
        b((0,15,0),(8,6,11),'white')
        m.path([(0,15,4),(3,22,10),(0,30,7),(0,33,12)],2.8,'white')
        b((0,33,12),(4,4,6),'white')
        m.eyes(0,34,16,2.8,'sun',.8)
        r((0,32,16),(0,30,28),2,'gold',.1)
        m.path([(0,12,0),(4,10,-7),(6,6,-13)],.7,'gold');g(6,4,-13,3,'sun')
    elif id=='G1':
        t((0,20,0),18,1.3,'gold',True)
        for s in D:
            x,y=s*10,20-s*6
            m.mask(x,y,3,10,'red' if s>0 else 'white','gold')
            for j in D:
                r((x+j*7,y-4,2),(x+j*8,y-11,4),.6,'gold')
                b((x+j*8,y-11,4),2,'rose')
        g(0,38,0,3,'ice')
    elif id=='G2':
        m.legs(16,12,3,'wood')
        b((0,17,0),(15,14,15),'wood')
        for j in range(5):t((0,11+j*3,0),14.7-.16*(j-2)**2,1.28,'gold')
        for i in range(18):
            u=i*math.tau/18
            r((13*sin(u),9,13*cos(u)),(15*sin(u),23,15*cos(u)),.95,'brass')
        f(0,23,14.4,11,'mint');b((0,29,-1),(17,4,17),'wood',-8)
        t((0,30,-1),13,.9,'gold');g(0,15,16,3,'red')
        for s in D:l((0,32,0),(s*12,38,0),4,'leaf')
    elif id=='G3':
        m.cloak(0,19,-2,11,'blue',None)
        m.antlers(0,26,0,16)
        t((0,23,5),14,1.7,'gold',True)
        b((0,23,5),(13.5,13.5,3),'teal')
        g(0,23,7,12,'jade');f(0,23,12,7,'ice')
        for s in D:g(s*19,15,5,4,'mint');g(s*15,6,0,2.5,'blue')
    elif id=='G4':
        m.legs(15,10,3,'gold')
        b((0,17,-2),(15,15,12),'jade')
        for s in D:
            b((9*s,18,3),(6,13,8),'gold',s*12)
            r((s*8,13,11),(s*8,31,11),1.2,'brass')
            r((s*6,7,11),(s*4,2,16),2,'gold',.25)
        for y in [12,32]:b((0,y,11),(10,1.7,7),'brass')
        p((0,22,12),[(-9,0),(-9,6),(0,.9),(9,6),(9,0)],'blue')
        for y in [15,29]:t((0,y,12),4.6,.83,'sun')
        f(0,8,10,8,'mint')
    elif id=='G5':
        m.feet(10,12,'wood',6)
        p((0,9,0),[(0,0),(0,16),(20,16),(20,0)],'red',4)
        for s in D:
            for j in D:r((s*11,8,j*9),(s*11,30,j*9),2,'red')
            r((-16,9,10*s),(16,9,10*s),2,'wood')
        f(0,18,16,8)
        m.cone((0,28,0),23,12,'blue',8)
        for i in range(8):r((0,40,0),(23*sin(i*pi/4),28,23*cos(i*pi/4)),.75,'gold')
        t((0,28,0),21,1,'brass')
        m.path([(-15,27,11),(0,25,15),(15,27,11)],1.2,'bone');m.bell(0,11,14,2.4);g(0,40,0,3,'sun')
    elif id=='G6':
        m.cloak(0,21,0,12,'white',None)
        for s in D:
            r((s*7,19,0),(s*17,9,1),3,'white',6)
            t((s*17,9,1),6,.75,'purple')
        m.antlers(0,27,2,10);m.mask(0,23,10,10,'bone','purple')
        for x,y,z in [(-19,22,2),(19,26,-2),(0,5,13)]:m.flame(x,y,z,4,'blue')
    else:boss(m,id)

def boss(m,id):
    b,r,l,t,p,f,g=m.ell,m.rod,m.leaf,m.hoop,m.profile,m.face,m.gem
    if id=='H1':
        m.feet(12,21,'wood',6)
        b((0,27,0),(19,23,16),'wood')
        for s in D:
            for j in range(3):
                m.path([(s*(6+j*5),40,8),(s*(9+j*3),26,14-j*2),(s*(5+j*5),7,8)],2.3,'brass' if j==1 else 'wood')
            m.path([(s*7,37,-3),(s*18,53,-5),(s*34,61,-4)],4,'wood')
            r((s*16,33,0),(s*29,18,6),8,'wood',10)
            b((s*30,14,9),(11,12,10),'wood')
            for j in range(4):b((s*(23+j*5),11+j%2,16),(3.1,6,4),'brass')
            t((s*30,21,7),10,1.4,'gold')
            for u,v,z in [(14,58,-4),(24,63,-7),(32,55,-1),(27,54,6),(36,62,4),(24,59,2)]:
                b((s*u,v,z),(9,7,9),'red')
                for i in range(3):l((s*u,v,z),(s*(u+6+i*2),v+6+i*2,z+i*4),4,'gold' if i==1 else 'red')
            b((s*23,36,1),(10,6,10),'leaf')
            l((s*12,36,11),(s*7,24,17),5,'leaf')
        b((0,42,0),(16,14,15),'wood')
        f(0,42,13,14)
        g(0,22,17,9,'sun')
        t((0,51,0),15,2,'gold')
        for i in range(9):
            u=i*math.tau/9
            r((14*sin(u),51,14*cos(u)),(19*sin(u),65+5*cos(3*u),19*cos(u)),5,'gold',.1)
        g(0,57,18,4,'red')
    elif id=='H2':
        t((0,65,0),10,3.8,'gold',True)
        m.bell(0,37,0,26)
        for v,w in [(20,24),(26,23),(47,20),(51,19)]:t((0,v,0),w,1.7,'brass')
        for i in range(12):
            u=i*math.tau/12
            b((20*sin(u),49,20*cos(u)),2.3,'jade')
            r((24*sin(u),27,24*cos(u)),(20*sin(u),46,20*cos(u)),1.2,'gold')
        f(0,37,22,13,'mint')
        m.path([(11,11,26),(8,17,25),(12,20,22),(8,26,22)],1.25,'dark')
        for s in D:
            b((s*38,31,3),(9,12,10),'ash')
            for j in range(3):
                r((s*(32+j*6),34,4),(s*(33+j*6),46+j%2*4,7),3,'ash',2)
            t((s*38,23,3),8,2,'gold')
            g(s*38,31,13,4,'mint')
    elif id=='H3':
        for i in range(9):
            u=(i-4)*.53
            x,y,z=39*sin(u),39+35*cos(u),-14-10*cos(u)
            mid=(x*.74,14+.48*y,z*.92)
            r((0,12,-7),mid,5,'red',8)
            r(mid,(x,y,z),8,'red',6)
            m.flame(x,y,z,5)
            b((x,y-3,z),(7,8,7),'red')
            r((mid[0],mid[1],mid[2]+7),(x,y,z+6),1,'gold')
        m.cloak(0,34,0,17,'white',None)
        for s in D:
            r((s*10,26,0),(s*23,12,4),5,'red',9)
            t((s*23,10,4),9,1.2,'gold')
        m.mask(0,39,12,16)
        for i in range(16):
            u=i*math.tau/16
            b((18*sin(u),22-3*cos(u),16*cos(u)),2,'gold')
        g(0,46,20,5,'gold');g(0,15,18,4,'rose')
    elif id=='H4':
        # The dragon's spine loops under the boat and climbs beside the mast.
        for i in range(23):
            u=i*math.tau/22
            x,y,z=32*cos(u),13+5*sin(3*u),15*sin(u)
            b((x,y,z),(8,8,8),'teal' if i%2 else 'blue')
            r((x,y+5,z),(x+3,y+12,z),3.2,'red',.1)
        b((0,23,0),(37,10,14),'wood')
        b((0,27,0),(39,4,15),'brass')
        for x in range(-21,32,8):b((x,23,13-abs(x)*.1),2,'gold')
        r((5,25,0),(5,69,0),1.55,'wood')
        for j in range(6):
            w=[25,28,21,26,19,27][j]
            r((7,38+5*j,0),(w+5,38+5*j,-3),4.4,'red',3.3)
        g(18,50,3,6,'gold')
        for x in [9,29]:
            m.lamp(x,34,9);r((x,28,9),(x,42,9),.55,'wood')
        for j in range(7):
            x=-31-4*sin(j*.7)
            b((x,21+5*j,4),9,'jade')
            b((x+4,20+5*j,10),(5,4,4),'bone')
            l((x,21+5*j,2),(x-12,29+5*j,-2),5,'red')
        m.antlers(-27,57,5,13)
        b((-27,53,8),(14,12,10),'jade')
        b((-25,47,19),(11,6,10),'jade')
        m.eyes(-27,55,16,6,'sun',2)
        for s in D:
            m.path([(-25+s*6,48,25),(-25+s*15,43,29),(-25+s*20,49,26)],.85,'gold')
            b((-25+s*4,51,24),1.4,'teal')
    elif id=='H5':
        m.feet(15,18,'blue',14)
        for s in D:b((s*16,9,-15),(8,9,10),'blue')
        b((0,25,-5),(26,21,30),'teal')
        for i in range(16):
            u=math.tau*i/16
            x,y=30*cos(u),36+23*sin(u)
            b((x,y,6),9,'red')
            m.flame(x,y,10,5)
        for s in D:
            b((s*23,10,20),(11,10,13),'blue')
            for j in range(3):b((s*(17+j*6),6,30),3.8,'gold')
        b((0,37,15),(24,23,20),'blue')
        for s in D:
            t((s*19,54,17),9,3,'gold',True)
            m.path([(s*3,45,36),(s*17,51,29),(s*22,48,23)],3,'teal')
        m.eyes(0,43,32,11,'sun',2.4)
        t((0,25,35),15,2.4,'gold',True)
        b((0,25,34),(15,15,4),'ink')
        for x in [-8,0,8]:m.flame(x,18,38,5 if x==0 else 4)
        for s in D:r((s*12,33,38),(s*10,24,41),3,'bone',.1)
        b((0,37,37),(7,4,4),'ash');g(0,55,28,5,'red')
    elif id=='H6':
        t((0,45,-8),35,1.65,'gold',True)
        for i in range(12):
            u=math.tau*i/12
            x,y=35*cos(u),45+35*sin(u)
            p((x,y,-8),[(-8,0),(-8,5),(8,5),(8,0)],'bone',6,ratio=.4)
            m.path([(x-2,y+5,-6),(x+1,y+1,-6),(x-1,y-1,-6),(x+2,y-5,-6)],.8,'red')
        m.cloak(0,40,0,19,'purple',None)
        for s in D:
            r((s*12,38,2),(s*26,15,4),6,'purple',10)
            t((s*26,14,4),10,1.4,'gold')
            m.flame(s*27,39,10,5,'blue')
            for i in range(7):b((s*(8+i),43-i*4,19),1.85,'rose')
        for j in range(4):
            m.path([(-17+j,32-j*6,7),(0,24-j*6,18),(17-j,32-j*6,7)],1.2,'rose')
        m.mask(0,47,15,13,'white','purple')
        m.antlers(0,53,5,16);g(0,61,15,5,'ice');g(0,28,22,5,'gold')
    else:raise ValueError(id)
