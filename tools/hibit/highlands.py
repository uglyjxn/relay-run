"""Shared HiBit scenery for the three highland arenas. Coordinates are native art pixels."""
import random
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
import props2d as Q
import highland_props as P
import pix
from scenes.hamlet4 import ENV as BASE

W, H = 854, 480
Y, X = np.mgrid[:H, :W]


def gate():
    c = pix.Canvas(134,148)
    y,x = np.mgrid[:148,:134]
    d = np.hypot(x-67,y-59)
    a = np.arctan2(y-59,x-67)
    stone, gold = pix.ramp('#9889b4'),pix.ramp('#f9ad55')
    for s in [-1,1]:
        u = 67+s*34
        for top,b in [(137,17),(129,14),(74,10),(70,13),(65,15)]:
            c.part(c.m('rect',u-b,top,u+b, top+9 if top!=74 else 130),stone,
                   3+np.cos((x-u+4)/b*2)*1.6+(y==top)*1.5,sep=True)
        for v in [76,122]:
            c.part(c.m('rect',u-11,v,u+12,v+4),gold,3+(y==v)*2)
        c.px((abs(x-u)<=1)&(y>83)&(y<116),'#6bfff9',1)
    for shift in range(9,0,-1):
        radius=np.hypot(x-67-shift,y-59+shift//2)
        c.part((radius<49)&(radius>34),stone,1+np.cos(a*18)*.5+(shift%4==0))
    c.part((d<49)&(d>34),stone,3-1.6*np.cos(a)+np.sin(d*.8),sep=True)
    c.darken((d<49)&(d>34)&(np.cos(a*18)>.98),.45)
    c.part((abs(d-49)<2)|(abs(d-34)<2),gold,3-np.cos(a))
    c.px(abs(d-28)<.85,'#a4ffff',1)
    for i in range(12):
        t = i*np.pi/6
        m = abs(x-round(67+42*np.cos(t)))+abs(y-round(59+42*np.sin(t)))
        c.px(m<5,'#493663')
        c.px(m<3,'#ffec91',1)
    c.part(abs(x-67)*2+abs(y-59)<24,pix.ramp('#30daca'),np.where(x<67,5,2),emit=.9)
    crystal=abs(x-67)*2+abs(y-59)<24
    c.px(crystal&(x>=67)&(y>=59),'#196b99',1)
    c.px(crystal&(x<67)&(y<59),'#c4fff9',1)
    c.px(crystal&(x>=67)&(y<59),'#56e7eb',1)
    c.px((abs(x-67)*2+abs(y-59)<8),'#efffff',1)
    return c,(67,144)


def arena(index, routes, center):
    cx,cy = center
    turf, road, plaza = [
        ('#717536','#c28a54','#b69579'),('#bbcde3','#768caf','#9194b2'),
        ('#45ae86','#e5c28a','#ac99bf')][index]
    layers = [dict(mat='road',shape=('path',route,35),warp=3) for route in routes]
    layers.append(dict(mat='plaza',shape=('ellipse',center,(86,49)),ragged=False))
    ground = dict(size=(W,H),seed=43+index,mats=dict(grass=turf,road=road,plaza=plaza),
        kinds=dict(grass='grass',road='dirt',plaza='rings'),layers=layers,height=dict(grass=1),
        calm=center,calm_r=(200,113),plaza=(cx,cy,86/49),
        tufts=[.024,0,.026][index],flowers=[.002,0,.006][index])
    env = dict(BASE)
    env['day'] = dict(BASE['dusk'],ambient=['#9e8db7','#8993ca','#a1b0e4'][index],
        sun=['#ffda82','#ffcfba','#fff4c2'][index],sun_energy=.36,height=.72,
        dapple=index==0,rays=index!=1,shadow_skew=[.64,.35],shadow_alpha=.43,
        grade_lift=[.034,.024,.092],grade_gain=[1,1,1],grade_sat=1.01,vignette=.44,
        windows=False,motes=['#ffcf64','#ffffff','#b0ffff'][index])
    kinds = {}
    def add(key, fn, light=None, **kw):
        kinds[key] = ('pix',fn,kw,None,None,dict(light=light))
    def glow(y, radius, color='#ff982e'):
        return dict(color=color,energy=.44,radius=radius,dy=y)
    add('core',[P.pavilion,P.observatory,gate][index],glow(-45,115,'#50fff9' if index==2 else '#ffba54'))
    add('lamp',P.lightpost,glow(-34,66))
    add('fire',P.lightpost,glow(-34,60),snow=True)
    add('fence',Q.fence,n=4)
    add('sign',Q.signpost)
    add('pumpkins',Q.pumpkins)
    add('house',P.pavilion,house=True)
    add('wall',Q.ruin_wall,w=88,h=48)
    add('statue',Q.statue)
    add('pillar',P.column)
    add('stub',P.column,broken=True)
    add('flag',Q.banner,cloth=['#91323c','#d24035','#2970be'][index])
    for i in range(4):
        add('rock'+str(i),P.crag,seed=i+4,snow=index==1,sky=index==2)
        size = [1,.79,1.14,.65][i]
        if index==1:
            add('t'+str(i),P.spruce,size=size*.83,seed=i+4)
        else:
            add('t'+str(i),P.maple,sky=index==2,size=size*.84,seed=12+i)
        add('b'+str(i),P.maple,sky=index==2,size=.55,seed=32+i,small=True)
    return ground,env,kinds,[('core',cx,cy+6)]


def scatter(items,coords,seed=17):
    r = random.Random(seed)
    for key,points in coords.items():
        for x,y in points:
            k = key+str(r.randrange(4)) if key in ['t','b','rock'] else key
            items.append((k,x,y,dict(flip=r.random()<.5)))


def medallion(im,center):
    d = ImageDraw.Draw(im)
    x,y = center
    for radius,col in [(68,'#664768'),(67,'#ffda83'),(64,'#70557a'),(63,'#f9cd79')]:
        h = round(radius*.57)
        d.ellipse((x-radius,y-h,x+radius,y+h),outline=col)
    for i in range(12):
        t = i*np.pi/6
        u,v = round(x+66*np.cos(t)),round(y+37*np.sin(t))
        for a,b,col in [(8,5,'#593e63'),(6,4,'#ffdd8a'),(3,2,'#2cb4be')]:
            d.polygon([(u-a,v),(u,v-b),(u+a,v),(u,v+b)],col)


def bridge(d,x,y,w,stone=False):
    a,b = x-w//2,x+w//2
    if stone:
        for u in range(a,b+1):
            depth=round(47-34*np.sqrt(max(0,1-((u-x)/(w/2))**2)))
            d.line((u,y+16,u,y+18+depth),'#503965')
            d.line((u,y+19,u,y+14+depth),'#78557c' if u%12 else '#382753')
            d.point((u,y+16+depth),'#e9b46b')
    d.rectangle((a,y-21,b,y+28),'#452b49')
    for u in range(a,b,8):
        v = y-round(5*(1-((u-x)/(w/2))**2))
        d.rectangle((u,v-20,u+6,v+21),['#c98451','#ae6445','#eea968'][u%3] if not stone else ['#c19dac','#cfb0ad','#ae899c'][u%3])
        d.line((u,v-20,u,v+20),'#ffdf95')
        for j in range(6):
            k = v-18+(j*7+u*5)%37
            if stone:
                d.line((u,k,u+6,k),'#967592')
                d.line((u,k+1,u+6,k+1),'#e0c2ae')
            else:
                d.line((u+2+j%4,k,u+2+j%4,k+4),'#945045')
        for h in [-16,16]:
            d.point((u+3,v+h),'#583449')
    for h in [y-24,y+18]:
        d.rectangle((a-3,h,b+3,h+4),'#63374a')
        d.line((a-3,h,b+3,h),'#ffcc7b')
        for u in range(a,b+1,w//4):
            d.rectangle((u-3,h-6,u+3,h+6),'#523151')
            d.rectangle((u-3,h-6,u+2,h-3),'#ffcd81')
            d.line((u-2,h-2,u-2,h+4),'#ae6351')


def contact_light(im, items, sky=False):
    """Cool occlusion at the foot of a prop and reflected light around lanterns."""
    a=np.asarray(im).astype(float)
    for key,x,y,*_ in items:
        radius = 46 if key in ['core','house','wall'] else 33 if key.startswith(('rock','t')) else 16
        xa,xb=max(x-72,0),min(x+73,W)
        ya,yb=max(y-60,0),min(y+42,H)
        u,v=np.meshgrid(np.arange(xa,xb)-x,np.arange(ya,yb)-y)
        target=a[ya:yb,xa:xb]
        dark=np.exp(-((u/radius)**2+(v/(radius*.37))**2)*1.3)
        target*=1-dark[:,:,None]*[.48,.46,.24]
        if key in ['fire','lamp','house','core']:
            color=[12,59,80] if key=='core' and sky else [70,33,8]
            target+=np.exp(-(u*u+(v+7)**2)/850)[:,:,None]*color
    return np.clip(a,0,255).astype('uint8')

