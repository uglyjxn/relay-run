"""Emberbrook bestiary. Native pixel geometry, surface normals and emissive masks.
Run 'python ember_foes.py' inside HiBit to rebuild the sprites and field guide."""
from pathlib import Path
import math, json, random
import build_scene
from PIL import Image,ImageDraw,ImageFont
import numpy as np
from scipy import ndimage as ndi
import pix

ROOT=Path(__file__).resolve().parent
OUT=ROOT/'out'/'emberbrook'/'bestiary'
S=116
O=S//2
Y,X=np.mgrid[:S,:S]-O
PAL={
 'ink':'180f26 21152f 2b1c3b 392849 504062 796089 ab89aa',
 'ash':'17182d 24223c 333653 45496a 66698c 9398b1 c8d4de',
 'wood':'251528 452039 65313b 8b4940 b46543 df9052 ffc16f',
 'red':'36152e 661737 98263c c53238 ee5031 ff8551 ffd27c',
 'gold':'462037 773338 a4522f d67d26 f9ac32 ffda61 fff2ac',
 'bone':'432841 725064 97756d c7a78a e8cb9d ffe4b9 fff8dc',
 'white':'343050 574869 887b95 bcb0bb e9dfd6 fff4de ffffee',
 'leaf':'172337 183a3b 235448 427744 78a241 afce49 e2ef83',
 'jade':'142443 14404c 156065 18877b 30b793 6de5aa c7ffd1',
 'blue':'18193a 202957 254877 2e6997 419bbb 81d6de bcfdf4',
 'purple':'261735 442351 663076 8846a6 af70d3 e59de7 ffd6ec',
 'rose':'401639 722152 a4356c d54f81 fa81a0 ffb4ba ffe3cd'}
PAL={k:np.array([list(bytes.fromhex(c)) for c in v.split()]) for k,v in PAL.items()}
D=(-1,1)

class Art:
    def __init__(self):
        self.c=pix.Canvas(S,S)
    def paint(self,m,k,t,n=None,e=0):
        self.c.part(m,PAL[k],t,n,emit=e,clean=False)
    def dot(self,x,y,k='gold',t=6,e=0):
        self.c.px([(O+int(x),O+int(y))],PAL[k][t],e)
    def line(self,pts,k='ink',t=0,w=1,e=0):
        m=self.c.m('line',[(x+O,y+O) for x,y in pts],w)
        self.paint(m,k,t,None,e)
    def rod(self,pts,k='wood',w=3):
        self.line(pts,'ink',0,w+2)
        self.line(pts,k,2,w)
        self.line([(x-1,y-1) for x,y in pts],k,4,max(1,w-2))
    def ball(self,x,y,a,b,k,t=0,edge=True,glow=False):
        a,b=max(a,.7),max(b,.7)
        m=((X-x)/a)**2+((Y-y)/b)**2<=1
        n,l=pix.sphere(S,S,x+O+.5,y+O+.5,a,b)
        if edge: self.paint(ndi.binary_dilation(m),'ink',0)
        self.paint(m,k,1.3+4*l+t,n,int(glow))
    def poly(self,pts,k,t=3,edge=True):
        m=self.c.m('poly',[(x+O,y+O) for x,y in pts])
        if edge: self.paint(ndi.binary_dilation(m),'ink',0)
        tone=np.where(~np.roll(m,1,0)|~np.roll(m,1,1),t+1,
                      np.where(~np.roll(m,-1,0),t-1,t))
        self.paint(m,k,tone)
    def gem(self,x,y,a,b,k='jade',glow=True):
        self.poly([(x,y-b),(x+a,y),(x,y+b),(x-a,y)],k,2)
        self.poly([(x,y-b),(x,y+1),(x-a,y)],k,5,False)
        self.line([(x,y-b+1),(x,y+b//2)],k,5,1,int(glow))
        self.dot(x,y-1,'white',6,1)
    def eye(self,x,y,k='gold',w=1):
        self.ball(x,y,w+1,w+1,'ink',-3,False)
        self.ball(x,y,w,w,k,2,False,True)
        self.dot(x,y,'bone',6,1)
    def face(self,x,y,w=6,k='gold'):
        self.ball(x,y,w,max(3,w*.66),'ink',-3)
        for s in D:self.eye(x+s*round(w*.53),y,k,max(1,w//5))
    def feet(self,w,y,k='wood',n=2):
        for s in D:
            for i in range(n//2):
                u=s*(w-6*i)
                self.rod([(u-s*2,y-8),(u,y-4),(u-s,y)],k,3)
                self.ball(u-s,y,3,2,k)
    def flame(self,x,y,a,k='red'):
        for j,c in enumerate([k,'gold' if k=='red' else k,'bone']):
            b=max(1,a-j*a//3)
            self.poly([(x-b,y),(x-b,y-b),(x-b//2,y-b+2),(x+1,y-3*b),
                       (x+2,y-b),(x+b,y-b*2),(x+b,y-1),(x,y+2)],c,3+j,j==0)
        self.dot(x,y-1,'gold',6,1)
    def lamp(self,x,y,k='red'):
        self.line([(x,y-9),(x,y+9)],'wood',1)
        self.ball(x,y,5,6,k)
        for v in [-6,6]:
            self.rod([(x-3,y+v),(x+3,y+v)],'gold',1)
        for v in [-3,0,3]:
            self.line([(x-4,y+v),(x+4,y+v)],k,2)
        self.line([(x,y-4),(x,y+4)],'gold',6,2,1)
        self.line([(x,y+7),(x-1,y+10)],k,4,2)
    def bell(self,x,y,b=5):
        self.ball(x,y+b,2,2,'gold')
        self.ball(x,y,b-1,b,'gold')
        self.rod([(x-b,y+b-1),(x+b,y+b-1)],'gold',2)
        self.dot(x-1,y-1,'bone',6)
    def cloak(self,x,y,w,h,k='red',eyes='gold'):
        self.poly([(x-w,y+h),(x-w+3,y),(x,y-5),(x+w-3,y),(x+w+2,y+h-1),
                   (x+3,y+h-3),(x,y+h),(x-4,y+h-3)],k,2)
        self.line([(x-w+1,y+h-2),(x-3,y+3)],k,5,2)
        self.line([(x+3,y+4),(x+w-2,y+h-2)],k,1,3)
        self.ball(x,y,w,w*.9,k)
        self.face(x,y+2,w-2,eyes)
        self.gem(x,y+int(w*.8)+2,2,3,'gold')
    def horns(self,x,y,a,k='bone'):
        for s in D:
            self.poly([(x+s*4,y),(x+s*a,y-5),(x+s*(a+2),y-14),
                       (x+s*(a-2),y-8),(x+s*3,y-6)],k)
    def leaf(self,x,y,dx,dy,w,k='red'):
        b=math.hypot(dx,dy)
        a=(x+dx*.5-dy*w/b,y+dy*.5+dx*w/b)
        c=(x+dx*.5+dy*w/b,y+dy*.5-dx*w/b)
        self.poly([(x,y),a,(x+dx,y+dy),c],k,3)
        self.line([(x,y),(x+dx,y+dy)],k,5)
    def ring(self,x,y,a,b,k='gold',w=2):
        d=((X-x)/a)**2+((Y-y)/b)**2
        inner=((X-x)/(a-w))**2+((Y-y)/(b-w))**2
        m=(d<=1)&(inner>=1)
        self.paint(ndi.binary_dilation(m),'ink',0)
        self.paint(m,k,3+np.cos((X+Y)*.45)*1.6)
    def mask(self,x,y,a=9,k='white',accent='red'):
        for s in D:
            self.poly([(x+s*2,y-a//2),(x+s*(a+1),y-a-4),(x+s*(a-1),y+1)],k)
            self.line([(x+s*(a-1),y-a),(x+s*(a-3),y-2)],accent,3,2)
        self.poly([(x-a,y-2),(x-a//2,y-a+1),(x+a//2,y-a+1),(x+a,y-2),
                   (x+a-1,y+3),(x,y+a),(x-a+1,y+3)],k,4)
        for s in D:
            self.line([(x+s*(a-2),y-2),(x+s*2,y+1)],'ink',0,2)
            self.dot(x+s*3,y,'gold',5,1)
            self.line([(x+s*(a-2),y+2),(x+s*3,y+4)],accent,3)
        self.gem(x,y-a//2,2,3,accent)
        self.dot(x,y+a-3,'ink',0)
    def wing(self,x,y,s,w,k='blue'):
        for i in reversed(range(4)):
            u=x+s*(w-i*3)
            v=y-w*.7+i*5
            self.poly([(x,y),(u,v),(u-s*3,v+6),(x+s*4,y+6)],k,4-i*.6)
    def legs(self,x,y,w,n,k='ash'):
        for s in D:
            for i in range(n):
                u=x+s*(w+i*2)
                self.rod([(x+s*3,y+i*2),(u,y-5+i*5),(u+s*(5-i),y+3+i*5)],k,2)

def draw(code):
    a=Art()
    b,p,l,r,f,g=a.ball,a.poly,a.line,a.rod,a.face,a.gem
    if code=='A1':
        a.feet(4,10)
        for i in range(10):
            t=i*math.pi/5
            a.leaf(0,0,int(math.cos(t)*13),int(math.sin(t)*11),3,'leaf')
        b(0,0,9,8,'leaf');f(0,1,6)
        b(0,-6,7,3,'wood')
        r([(0,-7),(2,-11)],'wood',1)
    elif code=='A2':
        a.feet(4,13,'ash')
        b(0,-2,9,10,'red')
        for v in [-7,-3,1,5]:l([(-7,v),(7,v)],'red',1)
        for v in [-11,7]:r([(-6,v),(6,v)],'gold',2)
        a.ring(0,-13,4,4,'wood',1)
        f(0,-2,6);a.flame(0,14,2)
    elif code=='A3':
        b(0,5,7,8,'bone');f(0,4,5,'jade')
        b(-1,-3,13,5,'purple')
        b(-1,-6,11,8,'blue')
        for x,y,w in [(-8,-7,2),(-2,-11,2),(5,-7,3),(0,-5,1)]:
            b(x,y,w,w,'white',1,False)
        l([(-12,-3),(0,-1),(10,-3)],'blue',5)
    elif code=='A4':
        for s in D:p([(s*3,5),(s*10,10),(s*2,10)],'gold')
        p([(5,0),(17,-9),(15,-1),(18,4)],'red')
        p([(-8,-5),(-1,-14),(0,-11),(6,-13),(7,-5)],'red')
        b(-2,0,12,8,'blue');b(-5,4,7,3,'bone',0,False)
        a.eye(-9,-2,'gold',2);a.eye(0,-1)
        a.leaf(3,0,7,6,3,'jade')
    elif code=='A5':
        a.feet(5,14);a.cloak(0,-3,8,14,'wood')
        l([(-5,5),(6,5),(14,1)],'red',4,3)
        p([(-14,-4),(-2,-15),(14,-5),(3,-3)],'gold')
        for j in [-9,-3,4,10]:l([(-2,-14),(j,-5)],'wood',3)
        r([(-12,14),(-12,-9)],'wood',2)
        for y in [-7,-1]:b(-14,y,2,3,'red')
    elif code=='A6':
        b(0,6,14,4,'ash')
        b(3,-1,10,10,'red')
        l([(4,0),(6,-2),(4,-5),(0,-4),(-2,0),(1,4),(7,4),(10,-2)],'gold',5,2,1)
        for x in [-15,-9]:
            r([(x,4),(x-1,-5)],'ash',1);a.eye(x-1,-6,'gold')
        b(-11,3,5,5,'ash')
    elif code=='B1':
        for s in D:
            a.leaf(0,7,s*20,-13,7,'red')
            p([(s*14,-6),(s*21,-10),(s*18,0)],'bone')
        a.feet(6,14,'ink');b(0,5,9,7,'red')
        a.mask(0,-4,9)
    elif code=='B2':
        a.legs(0,5,8,2,'leaf')
        b(0,2,5,10,'jade')
        for s in D:
            l([(s*3,-8),(s*9,-19),(s*13,-20)],'leaf',5)
            p([(s*6,7),(s*14,-8),(s*17,-3),(s*9,13)],'leaf')
            l([(s*14,-6),(s*9,7)],'bone',5)
        p([(-9,-12),(9,-12),(4,-3),(0,-1),(-5,-4)],'jade')
        for s in D:a.eye(s*5,-9,'gold',2)
    elif code=='B3':
        a.feet(10,12,'ash',4)
        r([(8,1),(17,-2),(20,-8)],'ink',3)
        for x in range(-9,12,5):a.flame(x,-4,3+(x%2))
        b(2,1,13,7,'ash',-1)
        for x in [-14,-6]:p([(x-3,-3),(x-4,-13),(x+4,-5)],'ink')
        b(-10,0,9,8,'ink');f(-11,-1,7)
        b(-13,4,6,3,'ash')
        l([(-18,4),(-15,5),(-12,3),(-9,5)],'red',5,1,1)
    elif code=='B4':
        for s in D:
            b(s*7,10,5,4,'purple')
            a.leaf(s*3,-4,s*(9 if s==1 else 2),-19,4,'purple')
        b(0,6,8,6,'white');b(0,-3,9,8,'purple')
        f(0,-2,7,'rose');a.bell(0,9,4)
    elif code=='B5':
        a.legs(0,-4,14,4,'purple')
        b(1,-5,11,10,'purple')
        for x in [-5,5]:r([(x,-14),(x,-5)],'gold',2)
        for y in range(-12,-5,2):l([(-4,y),(4,y+1)],'white',5)
        b(0,5,9,6,'ink')
        for x in [-6,-2,2,6]:a.eye(x,4,'rose')
        for s in D:a.leaf(s*4,8,-s,5,2,'bone')
    elif code=='B6':
        a.feet(6,17,'ink');a.cloak(0,-1,11,15,'leaf')
        for s in D:
            r([(s*4,-9),(s*13,-14),(s*15,-22)],'wood',3)
            r([(s*11,-14),(s*8,-21)],'gold',1)
            r([(s*14,-17),(s*19,-18),(s*20,-22)],'wood',2)
        p([(-9,-11),(0,-14),(9,-11),(5,-3),(2,5),(-2,5),(-5,-3)],'bone',4)
        for s in D:a.eye(s*4,-6,'jade')
        l([(-1,1),(1,1)],'ink',1,2)
    else: advanced(a,code)
    return a.c

def advanced(a,code):
    b,p,l,r,f,g=a.ball,a.poly,a.line,a.rod,a.face,a.gem
    if code=='C1':
        a.feet(14,14,'ash',4)
        for x in [-5,9]:
            r([(x,-9),(x,-18)],'ash',6)
            r([(x-4,-18),(x+4,-18)],'wood',2)
            a.flame(x,-20,2)
        b(3,0,18,14,'ash')
        for x in [-5,5,15]:
            p([(x-5,-6),(x,-11),(x+5,-6),(x+3,1),(x-4,2)],'ash')
            l([(x-2,-4),(x+2,-5)],'red',5,2,1)
        r([(-13,6),(4,9),(20,6)],'gold',2)
        b(-15,5,9,7,'ash');f(-16,5,7)
    elif code=='C2':
        a.feet(10,21,'wood')
        b(1,1,14,16,'wood')
        for j in range(-10,14,5):l([(j,-9),(j+2,11)],'wood',1,2)
        for x,y in [(-9,-16),(1,-19),(8,-16),(14,-13)]:
            b(x,y,7,5,'leaf')
        f(3,-7,9,'jade')
        b(14,8,7,9,'wood')
        b(-9,6,14,15,'wood');b(-10,5,12,13,'gold',-1)
        for w in [10,7,4]:a.ring(-10,5,w,w+1,'wood',1)
        g(-10,5,3,4,'jade')
    elif code=='C3':
        a.feet(12,16,'wood',4);b(1,1,19,13,'wood')
        for x in [14,6,-2]:
            p([(x-6,-11),(x,-15),(x+5,-9),(x+4,3),(x,7),(x-5,0)],'ash')
            a.dot(x,-9,'gold',5)
        b(-10,1,12,11,'red',-1)
        for s in D:
            u=-10+s*9
            p([(u,9),(u+s*6,5),(u+s*8,-5),(u+s*2,2),(u-s*3,5)],'bone',4)
            l([(-10+s*10,-6),(-10+s*3,-3)],'ink',0,3)
            a.eye(-10+s*5,-1)
        b(-11,6,7,4,'wood')
        for x in [-14,-9]:b(x,6,1,2,'ink',-2,False)
    elif code=='C4':
        a.feet(10,17,'gold')
        a.ring(14,-2,10,11,'gold',4)
        p([(-10,-5),(-23,-10),(-19,1),(-9,8)],'jade')
        b(-22,-9,4,2,'gold');b(0,0,16,14,'jade')
        for x in [-9,0,9]:a.leaf(x,9,3,-5,2,'bone')
        b(0,-11,14,4,'gold');b(-1,-14,11,4,'jade')
        b(-1,-19,4,3,'gold')
        l([(5,-16),(2,-13),(5,-10)],'ink',1)
        f(-1,0,9)
    elif code=='C5':
        a.legs(0,0,15,3,'red')
        b(0,0,14,11,'ash')
        for x in [-7,1,7]:b(x,-6,5,4,'ash',0,False)
        for s in D:
            a.eye(s*5,1,'gold',2)
            b(s*17,3,9,9,'red')
            p([(s*24,3),(s*26,-10),(s*19,-5),(s*17,0),(s*11,-8),(s*10,3)],'red',4)
            l([(s*21,5),(s*18,7),(s*13,5)],'red',2)
        a.dot(-1,7,'bone');a.dot(1,7,'bone')
    elif code=='C6':
        a.feet(11,17,'wood',4);b(0,1,16,14,'ink')
        for s in D:
            x=s*15
            b(x,-1,8,13,'gold',-1)
            for v in range(-8,10,4):l([(x-5,v),(x,v+1),(x+6,v)],'wood',2)
            r([(x,-13),(x,10)],'red',2)
        a.horns(0,-5,15)
        b(0,-1,11,11,'wood',-1)
        for u in [-7,-2,3,7]:a.leaf(u,-10,-2,9,4,'ink')
        for s in D:a.eye(s*5,2)
        b(0,7,7,4,'wood')
        a.ring(0,11,4,4,'gold',1)
    elif code=='D1':
        for s in D:
            a.leaf(0,12,15*s,-17,6,'rose')
            a.leaf(0,14,18*s,-5,5,'jade')
        b(0,-3,8,11,'white')
        f(0,-4,6,'jade')
        a.ring(0,-15,8,3,'gold',1)
        for i in [-1,1,0]:a.leaf(0,16,12*i,-11,5,'rose')
        b(0,5,4,4,'jade',1,True,True)
    elif code=='D2':
        a.feet(5,15,'gold')
        r([(-12,-19),(-12,16)],'wood',2)
        p([(-11,-17),(4,-19),(14,-16),(7,-11),(14,-7),(-11,-9)],'red')
        g(-3,-13,3,4,'gold')
        b(1,6,9,7,'red')
        a.wing(5,4,1,13,'ink')
        b(0,-2,8,7,'ink')
        p([(-6,-3),(-15,0),(-6,2)],'gold')
        a.eye(-3,-3);b(-11,6,3,3,'ash')
    elif code=='D3':
        for s in D:
            b(s*11,-7,8,6,'blue',2)
            b(s*10,-1,6,4,'jade',2)
            l([(s*4,1),(s*16,-9)],'white',5)
            r([(s*2,-8),(s*5,-15)],'ink',1)
            b(s*5,-15,2,2,'gold')
        b(0,5,9,10,'gold')
        for y in [4,9]:l([(-7,y),(0,y+2),(7,y)],'wood',0,2)
        b(0,-4,8,6,'ink');f(0,-4,6,'jade')
        g(0,9,4,5,'gold')
    elif code=='D4':
        a.cloak(0,0,9,15,'jade')
        r([(2,-15),(2,8)],'wood',1)
        p([(-18,-5),(-12,-12),(0,-17),(12,-12),(18,-5),(0,-3)],'blue',4)
        for x in [-15,-7,0,7,15]:
            l([(0,-16),(x,-5)],'blue',2)
            if abs(x)==15:
                l([(x,-4),(x,3)],'gold',4)
                g(x,5,2,3,'blue')
        b(0,-17,2,2,'gold')
    elif code=='D5':
        a.cloak(0,-2,7,15,'purple')
        r([(-17,-9),(0,-12),(17,-9)],'wood',2)
        for s in D:
            l([(s*14,-8),(s*14,-2)],'wood',4)
            a.lamp(s*14,4,'blue' if s<0 else 'gold')
        g(0,-10,3,4,'rose')
    elif code=='D6':
        a.feet(6,15)
        b(9,4,9,10,'gold');b(9,-7,6,6,'gold')
        r([(8,-12),(10,-16)],'wood',2)
        l([(5,-2),(14,-2)],'red',3,2)
        a.cloak(-4,-5,9,17,'gold','jade')
        for i in range(7):
            b(-11+i*2,4+int(math.sin(i*.52)*4),1.6,1.6,'jade')
    elif code=='E1':
        a.feet(5,12)
        r([(6,7),(14,-9)],'wood',2);a.leaf(13,-8,3,-8,3,'leaf')
        b(0,0,10,10,'purple')
        b(0,-8,11,4,'wood')
        b(0,-9,9,2,'leaf',1,False)
        for x,h in [(-7,6),(-3,3),(5,5)]:
            l([(x,-9),(x,-9+h)],'leaf',5,2)
        f(0,2,6,'leaf')
    elif code=='E2':
        for j in [12,8,4]:a.ring(-4,-1,j+1,j+1,'red',3)
        a.feet(4,14);a.cloak(5,0,8,12,'ash')
        a.mask(5,-3,6,'bone','red')
        l([(-12,6),(-2,10),(10,7),(17,11)],'red',4,2)
        a.ring(0,8,4,3,'gold',1)
    elif code=='E3':
        a.feet(5,13,'ash')
        b(7,3,10,10,'wood')
        for u in [4,9,14]:a.bell(u,-4,3)
        for s in D:b(-5+s*6,-9,4,4,'blue')
        b(-5,-2,10,8,'blue')
        f(-5,-2,8);b(-5,3,4,2,'bone')
        b(-5,2,1,1,'ink',-2,False)
        a.bell(-11,10,4)
    elif code=='E4':
        a.feet(6,14)
        a.ring(0,-4,11,12,'wood',2)
        p([(-11,-4),(11,-4),(8,10),(-8,10)],'wood')
        for x in [-7,-3,3,7]:l([(x,-3),(x,9)],'wood',1)
        for v in [-4,8]:l([(-9,v),(9,v)],'gold',4,2)
        f(0,2,6,'blue')
        p([(-10,-5),(-6,-11),(-1,-7),(4,-13),(10,-5)],'blue',4)
        r([(9,7),(16,-9)],'gold',2);b(16,-9,4,3,'wood')
    elif code=='E5':
        p([(-10,-11),(7,-12),(10,8),(3,13),(-4,10),(-10,14)],'bone',4)
        r([(-13,-12),(10,-13)],'wood',3)
        g(-1,-2,7,6,'ink',False);a.eye(-1,-2,'rose',2)
        for j in [-7,-4,2]:l([(j,4),(j,8)],'red',2)
        r([(9,12),(15,-7)],'red',2)
        a.leaf(14,-5,4,-12,4,'ink')
    elif code=='E6':
        a.feet(6,13)
        b(0,1,11,11,'wood')
        for s in D:
            b(s*10,6,5,4,'ash')
            for j in range(3):l([(s*(8+j*3),7),(s*(9+j*3),11)],'bone',5)
            b(s*5,-4,5,5,'gold');b(s*5,-4,3,3,'blue')
        p([(-6,2),(6,2),(-2,15)],'ash',4)
        for j in [4,7,10]:l([(-5+j//4,j+1),(6-j//2,j-1)],'ash',1)
    else: rare(a,code)

def rare(a,code):
    b,p,l,r,f,g=a.ball,a.poly,a.line,a.rod,a.face,a.gem
    if code=='F1':
        r([(0,3),(4,14),(0,17)],'wood',1)
        for s in D:a.leaf(1,15,s*9,-3,2,'gold')
        p([(0,-17),(4,-7),(12,-11),(10,-4),(18,-5),(13,1),(14,4),(7,5),(9,9),
           (0,7),(-10,9),(-8,5),(-15,4),(-13,1),(-18,-5),(-10,-4),(-12,-11),(-4,-7)],'red',4)
        for u,v in [(-14,-3),(-10,-8),(0,-15),(10,-8),(14,-3)]:
            l([(0,3),(u,v)],'gold',4)
        f(0,3,6,'gold')
    elif code=='F2':
        for s in D:
            l([(s*12,-5),(s*16,4),(s*11,11),(s*17,16)],'red',3,3)
            l([(s*12,-5),(s*16,4),(s*11,11)],'gold',5)
        g(0,-5,13,14,'gold',False)
        p([(-10,-5),(0,-11),(10,-5),(0,5)],'red')
        f(0,-4,6);b(1,13,6,5,'wood')
        r([(-2,9),(3,9)],'gold',2);g(1,13,2,3,'gold')
    elif code=='F3':
        for s in D:
            a.leaf(s*2,4,13*s,13,7,'purple')
            p([(0,2),(s*9,-12),(s*22,-15),(s*19,-3),(s*13,5),(s*6,7)],'purple',4)
            l([(s*20,-11),(s*16,-2),(s*9,2)],'rose',5,2)
            b(s*12,-5,5,5,'ink');b(s*12,-5,3,3,'gold')
            b(s*13,-6,2,2,'purple',-2,False)
            g(s*11,10,2,3,'blue')
            r([(s*2,-6),(s*6,-15),(s*10,-17)],'bone',1)
        b(0,5,4,8,'purple');b(0,0,6,5,'white');f(0,-4,5,'rose')
    elif code=='F4':
        for s in D:
            for v in [-12,6]:
                a.leaf(0,-4,22*s,v,5,'blue')
                l([(2*s,-5),(s*13,-5+v*.5),(s*19,-5+v*.8)],'blue',6)
        for i in reversed(range(6)):b(i//2,i*4,3-i*.3,3,'blue')
        b(0,-5,5,7,'jade')
        for s in D:a.eye(s*4,-10,'blue',2)
    elif code=='F5':
        for v in [-8,0,8]:
            l([(8,0),(14,v),(20,v-3),(24,v+2)],'red',4,3)
        p([(-10,-9),(13,-5),(13,5),(-10,10)],'white',4)
        for u in [-4,4,10]:
            l([(u,-6),(u+3,0),(u,6)],'red',3,3)
        a.leaf(-6,4,12,8,4,'red')
        b(-10,0,9,10,'red');b(-15,1,6,8,'bone')
        b(-16,1,4,6,'ink',-2);a.eye(-7,-4,'gold',2)
    elif code=='F6':
        for s in D:a.wing(s*2,0,s,25,'ash')
        for s in D:a.wing(s*2,-3,s,21,'white')
        b(0,4,8,6,'white')
        r([(0,5),(5,-4),(1,-12),(-6,-12)],'white',4)
        b(-6,-12,5,4,'white');a.eye(-7,-13)
        p([(-9,-12),(-20,-9),(-9,-9)],'gold')
        l([(3,8),(10,15),(9,19)],'gold',3)
        g(9,18,3,5,'gold')
    elif code=='G1':
        a.ring(0,0,18,16,'gold',2)
        for s in D:
            x,y=s*10,s*6
            a.mask(x,y,10,'red' if s>0 else 'white','gold')
            for j in [-1,1]:
                l([(x+j*7,y+6),(x+j*9,y+13)],'gold',4)
                b(x+j*9,y+14,2,2,'rose')
        g(-1,-16,3,4,'blue')
    elif code=='G2':
        a.legs(0,4,16,3,'wood')
        b(0,0,16,15,'gold',-1)
        for v in range(-2,13,4):
            l([(-13,v),(0,v+2),(13,v)],'wood',2,2)
            for x in range(-11,13,5):
                l([(x,v),(x+1,v+2)],'bone',4)
        f(0,-5,14,'leaf')
        b(-2,-11,17,5,'wood')
        r([(-17,-12),(11,-16)],'gold',2)
        for s in D:a.leaf(-2,-14,11*s,-6,4,'leaf')
        g(0,5,3,5,'red')
    elif code=='G3':
        a.cloak(0,4,11,14,'blue')
        a.horns(0,-4,16,'gold')
        b(0,-3,14,15,'gold')
        g(0,-3,12,14,'jade')
        l([(-9,-4),(0,-10),(9,-5),(0,5),(-9,-4)],'white',5)
        f(0,-2,7,'blue')
        for s in D:
            g(s*19,6,3,6,'jade');g(s*14,14,2,4,'blue')
    elif code=='G4':
        a.legs(0,-3,16,3,'gold')
        b(0,-2,15,16,'jade')
        for s in D:
            a.leaf(s*2,-12,s*12,18,6,'gold')
            r([(s*8,-12),(s*8,6)],'wood',2)
        for v in [-13,7]:r([(-9,v),(9,v)],'gold',2)
        for s in D:
            p([(-6,-3+s*8),(6,-3+s*8),(0,-3)],'blue',4)
            p([(-4,-3+s*6),(4,-3+s*6),(0,-3+s*2)],'gold',5,False)
        l([(0,-6),(0,4)],'gold',6,1,1)
        f(0,12,8,'jade')
        for s in D:a.leaf(s*6,12,-2*s,7,3,'gold')
    elif code=='G5':
        a.feet(11,19,'wood',4)
        p([(-14,-9),(14,-9),(14,10),(-14,10)],'red',2)
        for x in [-12,12]:r([(x,-10),(x,11)],'red',4)
        f(0,2,8)
        r([(-16,11),(16,11)],'wood',3)
        p([(-21,-10),(-14,-11),(0,-21),(14,-11),(21,-10),(14,-6),(-14,-6)],'blue')
        for j in range(-14,15,5):l([(0,-20),(j,-9)],'blue',5)
        r([(-19,-9),(0,-7),(19,-9)],'gold',1)
        r([(-14,-6),(0,-2),(14,-6)],'bone',2)
        a.bell(0,7,3);g(0,-18,3,5,'gold')
    elif code=='G6':
        for s in D:
            p([(s*4,-4),(s*17,1),(s*19,17),(s*11,12),(s*6,16)],'white',3)
            l([(s*16,3),(s*16,13)],'purple',3,2)
        a.cloak(0,-2,11,22,'white','blue')
        a.horns(0,-9,10,'ash');a.mask(0,-6,8,'bone','purple')
        for x,y in [(-18,-3),(17,-9),(0,17)]:a.flame(x,y,4,'blue')
    else: sovereign(a,code)

def sovereign(a,code):
    b,p,l,r,f,g=a.ball,a.poly,a.line,a.rod,a.face,a.gem
    if code=='H1':
        a.feet(14,32,'wood',4)
        for s in D:
            r([(s*6,0),(s*16,-15),(s*30,-24),(s*37,-34)],'wood',6)
            r([(s*22,-17),(s*18,-33)],'wood',3)
            for j,(u,v) in enumerate([(14,-25),(26,-31),(34,-28),(29,-21),(20,-23),(35,-17)]):
                x=s*u
                b(x,v,9,7,'red',-1)
                for k in range(5):
                    a.leaf(x-5+k*2,v+2,s*(k+1),-6-(k+j)%5,3,'gold' if (j+k)%4==0 else 'red')
            r([(s*13,-3),(s*28,3),(s*30,14)],'wood',10)
            b(s*30,17,11,12,'wood')
            for j in range(4):
                b(s*(23+j*5),22-j%2,3,6,'wood')
                a.dot(s*(23+j*5),19,'gold')
            b(s*25,1,9,6,'leaf')
        b(0,6,19,23,'wood')
        for s in D:
            for i in range(3):
                r([(s*(6+i*5),-5),(s*(9+i*3),9),(s*(4+i*6),26)],'wood',3)
        g(0,10,9,13,'gold')
        f(0,-11,15,'gold')
        for s in D:
            p([(s*2,-12),(s*18,-19),(s*14,-12),(s*7,-10)],'wood')
            a.eye(s*7,-8,'gold',2)
            a.leaf(s*11,-5,-s*4,12,4,'leaf')
        p([(-14,-16),(-18,-32),(-7,-25),(0,-38),(7,-25),(18,-32),(14,-16)],'gold')
        g(0,-24,5,8,'red')
    elif code=='H2':
        a.ring(0,-27,11,12,'gold',5)
        b(0,-5,23,21,'gold',-1)
        p([(-21,-12),(21,-12),(24,11),(29,21),(-29,21),(-24,11)],'gold',2)
        for x in range(-18,20,6):l([(x,-10),(int(x*1.25),16)],'gold',3 if x<5 else 1,3)
        for y in [-16,-11,10,16]:r([(-23,y),(0,y+3),(23,y)],'gold',3)
        for x in range(-16,18,8):b(x,-16,2,2,'jade')
        b(0,22,30,8,'gold');b(0,24,26,5,'ink',-2)
        b(0,28,6,8,'jade')
        l([(14,26),(10,20),(14,16),(7,10),(10,6)],'ink',0,3)
        f(0,0,14,'jade')
        for s in D:
            b(s*37,2,9,11,'ash')
            for j in range(3):
                r([(s*(31+j*6),0),(s*(32+j*6),-10-j%2*4)],'ash',4)
            r([(s*34,10),(s*41,10)],'gold',4)
            g(s*37,2,4,6,'jade')
    elif code=='H3':
        for i in range(9):
            ang=(i-4)*.57
            x,y=round(math.sin(ang)*38),round(-math.cos(ang)*36)
            s=1 if i%2 else -1
            r([(0,11),(round(x*.8),round(y*.5)+5),(x,y)],'red',12)
            b(x,y,7,9,'red')
            a.flame(x,y,5)
            l([(x,y+3),(round(x*.78),round(y*.5)+6)],'gold',4,2)
        a.cloak(0,2,17,28,'white')
        for s in D:
            p([(s*10,4),(s*24,16),(s*26,31),(s*14,25)],'red')
            l([(s*22,16),(s*24,27)],'gold',5,2)
        a.mask(0,-5,15)
        for s in D:a.eye(s*6,-5,'red',1)
        for x in range(-12,13,4):b(x,12+round(4*math.cos(x/8)),2,2,'gold')
        g(0,-12,4,7,'gold');g(0,19,4,7,'rose')
    elif code=='H4':
        for i in range(12):
            x=-33+i*6
            y=23+int(math.sin(i*.44)*7)
            b(x,y,8,8,'blue')
            a.leaf(x,y-3,6,-9,4,'red')
        r([(4,8),(4,-35)],'wood',3)
        p([(7,-34),(32,-30),(25,-24),(32,-22),(29,-14),(34,-9),(7,-6)],'red',4)
        for y in [-28,-19,-10]:l([(7,y),(28,y+1)],'red',1)
        g(17,-20,5,7,'gold')
        p([(-35,3),(0,9),(38,2),(25,18),(-23,19)],'wood')
        r([(-34,4),(0,8),(37,3)],'gold',2)
        for x in range(-18,25,9):b(x,13,2,2,'gold')
        for x in [9,28]:a.lamp(x,0)
        r([(-27,13),(-34,3),(-34,-13)],'jade',14)
        for j in range(5):
            a.leaf(-34,-j*5+10,-10,-6,4,'red')
            b(-27-j,-j*5+11,4,4,'bone',-1,False)
        a.horns(-27,-17,13,'gold')
        b(-27,-14,13,12,'jade')
        b(-20,-7,11,6,'jade')
        for s in D:r([(-27+s*5,-19),(-27+s*15,-26),(-27+s*17,-31)],'gold',2)
        for s in D:
            a.eye(-27+s*7,-15,'gold',2)
            r([(-22+s*7,-7),(-15+s*10,-3),(-9+s*11,-7)],'gold',1)
        l([(-27,-5),(-16,-4),(-10,-6)],'ink',0,2)
    elif code=='H5':
        a.feet(18,30,'blue',4)
        b(0,10,28,21,'blue',-1)
        for i in range(17):
            t=i*math.tau/17
            x,y=round(28*math.cos(t)),round(23*math.sin(t))-3
            b(x,y,8,8,'red')
            a.flame(x,y,5)
        for s in D:
            b(s*24,22,10,9,'blue')
            for j in range(3):b(s*(18+j*6),27,3,4,'gold')
        b(0,-5,24,22,'blue')
        for s in D:
            a.ring(s*19,-20,9,9,'gold',4)
            a.eye(s*11,-8,'gold',3)
            r([(s*3,-10),(s*15,-16),(s*20,-14)],'blue',5)
        b(0,8,18,14,'gold');b(0,9,16,12,'ink',-3)
        for x in [-8,0,8]:a.flame(x,16,5 if x==0 else 4)
        for s in D:p([(s*14,3),(s*8,1),(s*11,10)],'bone',5)
        b(0,-1,7,4,'ash');g(0,-19,5,7,'red')
    elif code=='H6':
        a.ring(0,-5,35,35,'gold',2)
        for i in range(12):
            t=math.pi*i/6
            x,y=round(35*math.cos(t)),round(35*math.sin(t))-5
            p([(x-4,y-8),(x+4,y-6),(x+3,y+8),(x-5,y+6)],'bone',4)
            l([(x-2,y-4),(x+1,y-1),(x-2,y+2),(x+1,y+4)],'red',3,2)
        for s in D:
            p([(s*8,-5),(s*32,7),(s*37,32),(s*19,20),(s*8,30)],'purple',2)
            l([(s*30,8),(s*34,27),(s*20,18)],'gold',4,2)
            a.flame(s*27,1,5,'blue')
        a.cloak(0,-1,19,36,'purple')
        for i in range(4):
            p([(-16+i*2,8+i*5),(0,15+i*6),(16-i*2,8+i*5),(0,22+i*6)],'purple',4-i*.5)
        a.mask(0,-11,12,'white','purple')
        a.horns(0,-16,16,'gold')
        g(0,-25,4,8,'blue')
        g(0,8,5,8,'gold')
        for s in D:
            for i in range(7):b(s*(8+i),-4+i*4,2,2,'rose')


def roster():
    rows=[]
    for line in (ROOT/'ember_roster.txt').read_text(encoding='utf-8-sig').splitlines():
        if line.startswith('#'):
            group,role,description=line[1:].split('|')
        elif line:
            code,name,look,kit,counter=line.split('|')
            rows.append(dict(code=code,name=name,look=look,kit=kit,counter=counter,
                             group=group,role=role,description=description))
    assert [v['code'] for v in rows]==[x+str(i) for x in 'ABCDEFGH' for i in range(1,7)]
    return rows

def sheet(rows):
    # 300 dpi portrait contact sheet. Nearest-neighbor enlargement stays integer throughout.
    W,H=3000,4200
    im=Image.new('RGB',(W,H),'#141420')
    d=ImageDraw.Draw(im)
    def label(x,y,t,size,color='#f7e6bf',font='georgia',align='lm'):
        face=ImageFont.truetype(font+'.ttf',size)
        d.text((x,y),t,font=face,fill=color,anchor=align)
        return d.textlength(t,font=face)
    def mark(x,y,size,c):
        d.polygon([(x-size,y),(x,y-size),(x+size,y),(x,y+size)],c)
    label(88,80,'E M B E R B R O O K    /    F I E L D   G U I D E     •     0 1',30,'#f2ae64','consolab')
    label(80,191,'Creatures of the autumn pass',106)
    label(W-90,95,'48   /   ENEMY STUDIES',35,'#ebc893','consolab','rm')
    label(W-90,185,'Choose by letter and number',40,'#b3a5bd','georgiai','rm')
    label(W-90,237,'Sprites enlarged individually for inspection',30,'#aaa0b5','segoeui','rm')
    colors=['#edaf54','#fb8870','#d3ac88','#8ddda5','#ee90ad','#7ed5ec','#baabff','#ffd982']
    for i in range(8):
        y=310+i*476
        col=colors[i]
        item=rows[6*i]
        mark(99,y+29,15,col)
        w=label(134,y+30,item['group'],50,col,'georgiab')
        label(180+w,y+32,item['role'].upper(),29,'#c6bbc9','consolab')
        label(W-86,y+30,item['description'],31,'#b4a9bf','segoeui','rm')
        for j in range(6):
            row=rows[i*6+j]
            x=90+470*j
            cx=x+230
            d.rounded_rectangle((x,y+86,x+454,y+445),19,fill='#232236' if i%2==0 else '#212435')
            d.line((x+15,y+86,x+439,y+86),fill='#484257',width=2)
            label(x+20,y+122,row['code'],35,col,'consolab')
            sprite=Image.open(OUT/'spr'/(row['code']+'.png'))
            factor=min(9,265//sprite.height,342//sprite.width)
            spr=sprite.resize((sprite.width*factor,sprite.height*factor),0)
            d.ellipse((cx-87,y+322,cx+87,y+342),'#161526')
            im.paste(spr,(cx-spr.width//2,y+216-spr.height//2),spr)
            size=36 if len(row['name'])<19 else 32
            assert label(cx,y+395,row['name'],size,'#f9e9cf','georgia','mm')<440
    label(90,H-49,'HIBIT   /   EMBERBROOK',27,'#ecb975','consolab')
    label(W-90,H-49,'Open the companion picker for kits, counterplay and terrain previews.',29,'#b9aec5','segoeui','rm')
    im.save(OUT/'Emberbrook.png',dpi=(300,300))
    im.resize((1000,1400),Image.Resampling.LANCZOS).save(OUT/'Overview.png')

def build():
    import base64,io
    def uri(im):
        buf=io.BytesIO()
        im.save(buf,format='PNG')
        return 'data:image/png;base64,'+base64.b64encode(buf.getvalue()).decode()
    (OUT/'spr').mkdir(parents=True,exist_ok=True)
    rows=roster()
    for row in rows:
        code=row['code']
        canvas=draw(code)
        box=canvas.finish()[0].getbbox()
        assert min(box[:2])>0 and max(box[2:])<S
        row['sprite']=pix.save(str(OUT),code,canvas,(O,box[3]-1))
    (OUT/'roster.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2),encoding='utf8')
    sheet(rows)
    guide=['# Emberbrook • Enemy field guide',
           '48 static studies with proposed kits. Open [Pick.html](Pick.html) to select candidates or view the [full sheet](Emberbrook.png).']
    for row in rows:
        code=row['code']
        if code[1]=='1':
            guide.extend(['## '+row['group']+' — '+row['role'],row['description']])
        guide.extend(['### '+code+' · '+row['name'],'!['+row['name']+'](spr/'+code+'.png)',
                      row['look'],'**Kit**  '+row['kit'],'**Counterplay**  '+row['counter']])
    (OUT/'Field-guide.md').write_text('\n\n'.join(guide),encoding='utf8')
    for row in rows:
        row['img']=uri(Image.open(OUT/'spr'/(row['code']+'.png')))
    scene=Image.open(OUT.parent/'preview.png')
    terrains=[uri(scene.crop((x-135,y-54,x+135,y+54))) for x,y in [(552,250),(277,146),(288,370)]]
    template=(ROOT/'ember_picker.html').read_text(encoding='utf-8-sig')
    (OUT/'Pick.html').write_text(template.replace('__ROWS__',json.dumps(rows)).replace('__TERRAIN__',json.dumps(terrains)),encoding='utf8')
    print(OUT,len(rows))

if __name__=='__main__':
    build()
