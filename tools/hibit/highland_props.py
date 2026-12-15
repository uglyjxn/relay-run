"""Native-resolution sprite drawings. Relief from luminance and silhouette feeds HiBit lights."""
import random
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
import pix

INK = '#231936'
GOLD = '#f1a04e'
LIGHT = '#ffe69a'


def finish(im,foot):
    a = np.array(im)
    c = pix.Canvas(*im.size)
    c.a = a[:,:,3]>0
    c.rgb = a[:,:,:3].astype(float)
    c.e = np.all(c.rgb==[255,230,154],axis=2).astype(float)
    relief = ndi.gaussian_filter(np.minimum(5,ndi.distance_transform_edt(c.a))*.45+c.rgb.mean(2)/155,1)
    y,x = np.gradient(relief)
    c.n = np.stack([-x,y,np.ones_like(x)],axis=-1)
    c.n /= np.linalg.norm(c.n,axis=-1,keepdims=True)
    return c,foot


def maple(seed,size,sky=False,small=False):
    r = random.Random(seed)
    palettes = [
        '391e38 66213b 992939 cf4032 ea6534 ff9b42 ffd571',
        '46203c 752738 a94428 d96c24 ed952e ffc64e ffe694',
        '301d38 521935 85203f b62c46 dd4148 f16c50 ffa264',
        '302039 532443 8c3136 b94c26 d47224 f3a137 ffda63']
    if sky:
        palettes = ['292253 482269 783775 a44885 d86795 fc99ae ffd4ce',
                    '152148 183755 145766 198477 32b88a 7adc96 d7f89d']*2
    p = ['#'+v for v in palettes[seed%4].split()]
    im = Image.new('RGBA',(180,174))
    d = ImageDraw.Draw(im)
    x,y = 90,165
    def branch(a,b,w):
        for offset,col,width in [(0,INK,w),(1,'#563045',w*.63),(-w*.26,'#9b4c39',w*.19)]:
            d.line((a[0]+offset,a[1],b[0]+offset,b[1]),col,max(1,int(width)))
    if not small:
        stem = [(x,y),(x-7,y-23),(x+3,y-53),(x-2,y-87)]
        for i in range(3):
            branch(stem[i],stem[i+1],18-i*4)
        for u in [-21,-13,8,19]:
            branch((x-5,y-14),(x+u,y+r.randint(-2,3)),5)
        for s in [-1,1]:
            branch((x-3,y-36),(x+s*29,y-54),8)
            branch((x+s*29,y-54),(x+s*38,y-80),5)
            branch((x+s*21,y-50),(x+s*46,y-59),4)
    def crown(u,v,b,t):
        # Lay overlapping scalloped leaf sprays, then pick out their sunward tips.
        for j in range(5):
            for k in range(16):
                dx = r.uniform(-1,1)
                xx = u+int(dx*b)-j
                yy = v+int((1-dx**2)*b*.31)-j*max(2,b//5)+r.randint(-3,3)
                rad = r.randint(3,7)
                idx = min(6,max(0,t+j-int(dx>.53)))
                d.ellipse((xx-rad,yy-rad,xx+rad,yy+rad//2),p[idx])
                for _ in range(6):
                    a,h = xx+r.randint(-rad,rad),yy+r.randint(-rad,rad//2)
                    d.polygon([(a-2,h),(a+2,h-2),(a+1,h+1),(a-1,h+2)],p[min(6,idx+r.choice([0,0,1]))])
        for _ in range(16):
            a,h = u+r.randint(-b,b),v-b+r.randint(-2,4)
            d.line((a,h,a+2,h-1),p[min(6,t+5)])
    if small:
        for i in range(6):
            crown(68+i*8,155-r.randint(0,7),10,r.randint(0,1))
    else:
        for u,v,b,t in [(-27,93,26,0),(22,94,32,0),(0,75,37,0),(-48,84,17,1),
                        (44,76,19,0),(-21,62,28,1),(24,55,26,1),(0,43,23,2),
                        (12,80,20,1),(-23,87,17,1),(-46,104,15,0),(37,103,16,0)]:
            crown(x+u+r.randint(-7,7),v+r.randint(-6,6),b,t)
    w,h = int(180*size),int(174*size)
    return finish(im.resize((w,h),Image.Resampling.NEAREST),(w//2,int(165*size)))


def lantern(d,x,y):
    d.line((x,y-8,x,y+12),INK)
    d.ellipse((x-5,y-6,x+5,y+6),'#a73330',INK)
    d.ellipse((x-3,y-5,x+3,y+4),'#ff8434')
    d.rectangle((x-2,y-4,x+1,y+2),LIGHT)
    for v in [y-6,y+5]:
        d.line((x-3,v,x+3,v),INK,2)
        d.line((x-2,v,x+1,v),GOLD)
    d.line((x,y+9,x,y+13),'#dc3f36',2)


def roof(d,x,y,w,h,snow=False):
    # Curved hip roof, raised ridge caps, alternating glazed tile courses.
    pal = ['#251c39','#343158','#355276','#488699','#87c9b5']
    if snow: pal = ['#252242','#403057','#67426a','#947295','#ffd2bc']
    for i in range(h+1):
        t=i/h
        b=int(w*(.23+.77*t**1.5))
        for j in range(-b,b+1):
            v = y+i-round((abs(j)/b)**4*6*t)
            tone = 1+int(j<b*.61)+int(j<-b*.48)+int(i%5==1)-int(j%6==0)
            if abs(j)>b*.62:
                tone = min(4,tone+1) if j<0 else max(0,tone-1)
            if abs(abs(j)-b*.62)<1: tone = 4 if j<0 else 3
            if snow and i<h-3 and (i<h-6 or j%13<9):
                col = ['#96acce','#b6d2e7','#f6f1e4'][int(j<.58*b)+int(j<-.17*b)]
            else: col = pal[tone]
            d.point((x+j,v),col)
    for s in [-1,1]:
        pts=[(x+s*int(w*(.23+.77*(i/h)**1.5)),y+i-round(6*i/h)) for i in range(h+1)]
        d.line(pts,'#4e2c47',3)
        d.line(pts,GOLD)
    for off,col in [(4,INK),(3,'#783544'),(2,'#ac5032'),(1,INK),(0,GOLD)]:
        d.line([(x+j,y+h+off-round((abs(j)/w)**4*6)) for j in range(-w,w+1)],col)
    d.rectangle((x-w//4,y-2,x+w//4,y+1),INK)
    d.line((x-w//4,y-2,x+w//4,y-2),GOLD,2)
    for s in [-1,1]:
        u=x+s*w
        d.polygon([(u-s*5,y+h-5),(u+s*3,y+h-11),(u,y+h-2)],GOLD)
        d.point((u+s*2,y+h-10),LIGHT)


def pavilion(snow=False,house=False):
    im = Image.new('RGBA',(150,164))
    d = ImageDraw.Draw(im)
    x=75
    for i in range(4):
        b=47-i*3
        v=154-i*4
        d.rectangle((x-b,v,x+b,v+3),'#55445f',INK)
        d.line((x-b,v,x+b,v),'#bd9b89')
        for j in range(x-b+7*i%13,x+b,14):
            d.line((j,v+1,j,v+3),INK)
    for i in range(1 if house else 2):
        v=142-51*i
        w=35-i*11
        d.polygon([(x-w,v),(x-w-13,v-9),(x-w-13,v-38),(x+w+13,v-38),(x+w+13,v-9),(x+w,v)],'#3b1d39',INK)
        d.rectangle((x-w,v-35,x+w,v),'#713342',INK)
        for j in range(-w+3,w,5):
            d.line((x+j,v-30,x+j,v-1),'#ae5638')
        for j in [-w+8,0,w-8]:
            u=x+j
            d.rectangle((u-7,v-26,u+7,v-7),'#ff9137',INK,2)
            d.rectangle((u-4,v-23,u+4,v-13),LIGHT)
            for k in [-2,2]:
                d.line((u+k,v-25,u+k,v-8),'#642c3c')
            for k in [-20,-12]:
                d.line((u-6,v+k,u+6,v+k),'#642c3c')
        for s in [-1,1]:
            u=x+s*w
            d.rectangle((u-3,v-32,u+3,v+1),'#a84131',INK)
            d.line((u-1,v-29,u-1,v),'#ee8140')
            for k in [-30,-27,-5,-2]:
                d.line((u-3,v+k,u+3,v+k),GOLD)
            lantern(d,u+10*s,v-19)
        for k in [0,-9]:
            d.rectangle((x-w-5,v+k-1,x+w+5,v+k+1),'#aa4a36',INK)
            d.line((x-w-5,v+k-2,x+w+5,v+k-2),GOLD)
        for j in range(x-w-4,x+w+6,7):
            d.line((j,v-10,j,v),INK,2)
            d.point((j,v-10),LIGHT)
        for j in range(10):
            d.line((x-w+j,v-27,x+w-j,v-27+j),'#411c34')
        for s in [-1,1]:
            for j in range(3):
                u=x+s*(w+3+j*4)
                d.line((u,v-j*3,u,v-25-j*2),'#52223c' if s>0 else '#b85232',2)
            d.line((x+s*w,v,x+s*(w+13),v-10),GOLD)
        roof(d,x,v-61,w+19,27,snow)
    for i in range(4):
        b=15+i*2
        d.rectangle((x-b,140+i*5,x+b,144+i*5),'#563b52',INK)
        d.line((x-b,140+i*5,x+b,140+i*5),'#c3a099')
    if not house:
        d.line((x,5,x,28),INK,3)
        for i in range(4):
            d.ellipse((x-i-1,8+i*5,x+i+1,11+i*5),GOLD)
        d.polygon([(x,4),(x+22,8),(x+15,11),(x+19,15),(x,11)],'#d53937')
        d.line((x,4,x+22,8),GOLD)
    a=np.array(im)
    y,u=np.mgrid[:164,:150]
    shade=np.clip(1.05-.33*(u-75)/50,.57,1.12)
    shade*=np.where((y>111)&(y<120)|(y>60)&(y<68),.66,1)
    shade[np.all(a[:,:,:3]==[255,230,154],axis=2)]=1
    a[:,:,:3]=np.clip(a[:,:,:3]*shade[:,:,None],0,255)
    return finish(Image.fromarray(a),(75,155))


def lightpost(snow=False):
    im=Image.new('RGBA',(42,60))
    d=ImageDraw.Draw(im)
    for y,b,h in [(52,10,5),(47,7,5),(32,4,15),(27,9,6)]:
        d.rectangle((21-b,y,21+b,y+h),'#5a4860',INK)
        d.line((22-b,y+1,21+b,y+1),'#baa692')
        d.line((23-b,y+2,23-b,y+h-1),'#93818a')
    lantern(d,21,21)
    roof(d,21,4,15,10,snow)
    return finish(im,(21,56))


def crag(seed=1,snow=False,sky=False):
    r=random.Random(seed)
    im=Image.new('RGBA',(112,79))
    d=ImageDraw.Draw(im)
    p=['#302039','#4e3041','#724551','#ae7159','#dd9356','#ffc163']
    if snow: p=['#232444','#343456','#51517a','#726f9a','#a7bce0','#f4f6fb']
    if sky: p=['#292047','#44315e','#6e4a77','#936383','#48ae86','#93df8a']
    for x,y,b,h in [(55,56,28,47),(29,64,20,28),(80,63,22,32),(49,72,16,19),(92,71,12,17),(14,72,9,10)]:
        h=int(h*r.uniform(.65,1.1))
        v=y-h
        a=x+r.randint(-6,4)
        d.polygon([(x-b,y-6),(a-b*.66,v),(a+b*.6,v-3),(x+b,y-7),(x+3,y)],p[1])
        d.polygon([(x-b,y-6),(a-b*.66,v),(a+4,v),(x-4,y-2)],p[3])
        d.polygon([(a+4,v),(x-4,y-2),(x+b*.48,y-3),(a+b*.56,v+3)],p[2])
        for i in range(7):
            u=r.randint(x-b//2,x+b//2)
            j=r.randint(v+1,y-6)
            d.polygon([(u,j),(u+3,j-2),(u-1,j+r.randint(2,7))],p[r.randint(1,3)])
        d.polygon([(a-b*.71,v),(a-2,v-5),(a+b*.6,v-3),(a+b*.74,v+3),(a+4,v+9),(a-b*.7,v+5)],p[4])
        d.polygon([(a-b*.71,v),(a-2,v-5),(a+b*.6,v-3),(a+b*.54,v+1),(a,v+5),(a-b*.72,v+3)],p[5])
        for i in range(9):
            u = a+r.randint(-b//2,b//2)
            d.line((u,v+3,u-1,v+r.randint(4,10)),p[4])
    return finish(im,(56,70))


def observatory():
    im=Image.new('RGBA',(148,171))
    d=ImageDraw.Draw(im)
    x=74
    # Tapered cylinder with curved masonry courses and a copper equatorial band.
    def drum(y,b,h,palette):
        for j in range(-b,b+1):
            v=y+round(10*np.sqrt(1-(j/b)**2))
            idx=int(np.interp(j/b,[-1,-.76,-.28,.26,.61,1],[2,4,3,2,1,0]))
            d.line((x+j,v-h,x+j,v),palette[idx])
            for k in range(0,h,6):
                d.point((x+j,v-k),palette[max(0,idx-1)])
                if (j+k)%13==0: d.line((x+j,v-k,x+j,v-max(k+5,0)),palette[max(0,idx-1)])
        d.ellipse((x-b,y-h-10,x+b,y-h+10),palette[3],palette[4])
    stone=['#22213e','#383555','#58527a','#837da3','#b2b6ce']
    brass=['#512a42','#884333','#c56a32','#faa748','#ffdf81']
    drum(148,52,10,stone)
    drum(137,43,9,brass)
    drum(128,36,54,stone)
    for j in [-30,-19,0,19,30]:
        v=122+round(10*np.sqrt(1-(j/36)**2))
        u=x+j
        b=9 if j==0 else 4 if abs(j)==19 else 2
        d.rounded_rectangle((u-b-2,v-32,u+b+2,v),b+2,INK,'#c38b63')
        d.rounded_rectangle((u-b,v-30,u+b,v-4),b,'#ff9344')
        d.rounded_rectangle((u-b+1,v-28,u+b-1,v-11),b,LIGHT)
        d.line((u,v-30,u,v-3),INK)
        d.line((u-b,v-20,u+b,v-20),INK)
    for i in range(6):
        w=11+i*2
        d.rectangle((x-w,133+i*5,x+w,137+i*5),stone[1],INK)
        d.line((x-w,133+i*5,x+w,133+i*5),stone[4])
    drum(81,40,9,brass)
    drum(72,45,7,stone)
    for j in range(-44,45,8):
        v=63+round(10*np.sqrt(1-(j/45)**2))
        d.line((x+j,v,x+j,v+9),INK,2)
        d.point((x+j,v+4),LIGHT)
    # Ribbed enamel dome with a lit meridian and snow on its shoulder.
    for j in range(-40,41):
        for k in range(-40,11):
            if k>0 and (j/40)**2+(k/10)**2>1: continue
            z2=1600-j*j-k*k
            if z2<0: continue
            z=np.sqrt(z2)
            tone=(-.6*j-.68*k+.42*z)/40
            col=['#181d42','#26305b','#31487b','#356a92','#49a3b1','#86ddd2'][int(np.clip(1+tone*5,0,5))]
            if k<-26+np.sin(j*.32)*3: col='#e0edff' if j<9 else '#95abcd'
            if abs(np.sin(7*np.arctan2(j,z)))<.17: col=brass[3 if j<0 else 2]
            d.point((x+j,60+k),col)
    for i in range(3):
        d.ellipse((x-8+i,18-i*3,x+8-i,23-i*3),brass[3],INK)
    d.line((x,3,x,15),GOLD,3)
    d.polygon([(x,2),(x+5,8),(x,14),(x-5,8)],LIGHT)
    for j in [-31,31]:
        lantern(d,x+j,88)
    return finish(im,(74,157))


def spruce(seed,size):
    r=random.Random(seed)
    im=Image.new('RGBA',(120,172))
    d=ImageDraw.Draw(im)
    d.polygon([(49,165),(57,50),(66,50),(68,165)],'#29223b')
    d.line((54,163,58,115),'#825064',3)
    for i in reversed(range(8)):
        v=9+i*15
        w=9+5*i
        for side in [-1,1,0]:
            u=60+side*r.randint(3,8)
            b=w if side else w*.54
            y=v+(11 if not side else 0)
            s=side or r.choice([-1,1])
            tip=u+s*b
            h=y+r.randint(19,31)
            d.polygon([(u,y-6),(tip,h),(u,h+9),(u-s*b*.45,h+1)],'#172341')
            for j,col in enumerate(['#1c3550','#22516a','#4977a2','#83a7d2','#bdd9eb','#f2f4f3']):
                if s==1 and j==5 and side: continue
                pts=[(u,y-7)]
                for k in reversed(range(12)):
                    t=k/11
                    a=u+(s*t*b-s*b*(1-t)*.43)*(1-.065*j)
                    z=h-4*j+r.randint(-3,4)+int(6*np.sin(t*np.pi))-int(7*(1-t))
                    pts.extend([(a,z),(a-2,z-r.randint(2,6))])
                d.polygon(pts,col)
    return finish(im.resize((int(120*size),int(172*size)),Image.Resampling.NEAREST),(int(60*size),int(165*size)))


def column(broken=False):
    im=Image.new('RGBA',(44,88))
    d=ImageDraw.Draw(im)
    r=random.Random(314)
    t=46 if broken else 8
    for v,b,h in [(80,17,6),(73,14,5),(67,11,4),(62,9,62-t),(t+5,12,4),(t+1,15,4)]:
        for j in range(-b,b+1):
            y=v+int(4*np.sqrt(1-(j/b)**2))
            p=['#403056','#654975','#92749a','#c8adc0','#f1dfca']
            i=int(np.interp(j/b,[-1,-.6,.4,.7,1],[2,4,2,1,0]))
            d.line((22+j,y-h,22+j,y),p[i])
            if h>9 and j%4==0: d.line((22+j,y-h,22+j,y),p[max(0,i-1)])
        d.ellipse((22-b,v-h-4,22+b,v-h+4),p[3],p[4])
    for y in [t+10,63]:
        d.arc((12,y-4,32,y+4),0,180,GOLD,2)
    for u in [11,14,18,29,33]:
        for y in range(t,t+r.randint(5,25),2):
            x=u+r.randint(-2,2)
            d.line((u,t,u,y),'#1e4851')
            d.ellipse((x-2,y-2,x+2,y+1),r.choice(['#207269','#43b678','#96dc75']))
    return finish(im,(22,82))

