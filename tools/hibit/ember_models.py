"""0.42: the 15 Emberbrook foes (ChatGPT, from Claude-Handoff/Enemies/source, jan 2026-12-15).
Solid Emberbrook studies, facing +Z with +Y up. One art unit = 5 cm.
HiBit SDF primitives plus revolved profiles, exported as indexed glTF 2.0."""
import math, struct, json, base64, itertools
import numpy as np
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b')]
from sdf import Model, Prim,rot_x,rot_y,rot_z,deg
from math import sin,cos,pi
D=(-1,1)
COL={}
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
    elif id=='A5':
        m.feet(4,9);m.cloak(0,18,0,8,'wood')
        m.cone((0,24,0),13,8,'gold');t((0,24,0),13,.6,'wood')
        for i in range(12):r((0,32,0),(13*sin(i*pi/6),24,13*cos(i*pi/6)),.24,'brass')
        t((0,12,0),7,1.3,'red');l((5,12,0),(15,15,-9),3,'red')
        r((-11,1,3),(-11,24,3),1,'wood')
        for y in [17,22]:b((-13,y,3),(2,3,2),'red')
    elif id=='B4':
        b((0,9,0),(8,8,8),'white');b((0,17,2),9,'purple')
        b((0,8,-8),4,'white')
        for s in D:
            b((s*7,4,2),(4,4,6),'purple')
            b((s*6,29,1),(3.6,11,3),'purple',-s*16)
            b((s*6,29,3.5),(1.9,9,1),'rose',-s*16)
        f(0,17,9,7,'pink');m.bell(0,6,8,4)
    elif id=='B6':
        m.feet(6,12,'ink');m.cloak(0,21,0,10,'leaf',None)
        m.antlers(0,27,2,14)
        b((0,24,7),(8,8,5),'bone');r((0,23,10),(0,15,15),5,'bone',2.3)
        m.eyes(0,24,12.15,4,'mint',1.25);b((0,16,17),(1.6,.9,.8),'ink')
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
    elif id=='D6':
        m.feet(6,9);m.cloak(-2,20,1,9,'gold','mint')
        b((10,12,-4),9,'gold');b((10,22,-4),6,'gold');t((10,19,-4),5.5,.9,'red')
        r((10,26,-4),(12,31,-5),1.3,'wood')
        for i in range(16):
            u=i*math.tau/16
            b((-2+9*sin(u),14-4*cos(u),1+10*cos(u)),1.45,'jade')
    elif id=='E1':
        m.feet(5,10);b((0,13,0),10,'purple')
        t((0,21,0),9,1.5,'wood');b((0,21.3,0),(9.5,2,9.5),'leaf')
        for i in range(9):
            u=i*math.tau/9
            r((9*sin(u),21,9*cos(u)),(10*sin(u),18+i%3,10*cos(u)),1.3,'leaf')
        r((6,6,2),(14,23,2),1,'wood');l((14,23,2),(16,31,2),3,'leaf',.77);f(0,12,9)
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
    elif id=='G3':
        m.cloak(0,19,-2,11,'blue',None)
        m.antlers(0,26,0,16)
        t((0,23,5),14,1.7,'gold',True)
        b((0,23,5),(13.5,13.5,3),'teal')
        g(0,23,7,12,'jade');f(0,23,12,7,'ice')
        for s in D:g(s*19,15,5,4,'mint');g(s*15,6,0,2.5,'blue')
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
    return m
