"""Emberbrook's sprite and terrain pass. All coordinates remain in HiBit art pixels."""
from functools import lru_cache
import random
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
import pix
import props2d as Q
import highland_props as P


def keep():
    c,(x,y) = Q.keep_tall(seed=1,lit=True)
    # Ivy rooted in a masonry seam, keeping the deck and banner clear.
    r=random.Random(277)
    for u,v,h in [(-17,-84,19),(-11,-81,11),(18,-28,13),(-21,-14,12)]:
        for i in range(h):
            a=x+u+r.randint(-2,2)
            b=y+v+i
            if c.a[b,a]:
                c.px([(a,b),(a+1,b)],r.choice(['#95342b','#be5826','#df822b','#e6ab41']))
                c.px([(a,b+1)],'#693330')
    return c,(x,y)


class SoftCanvas(pix.Canvas):
    def finish(self,**kw):
        # Keep contrast inside forms. Only a hint of edge ink around the silhouette.
        a,n,e=super().finish(ink_mix=.32,lit_soft=.83)
        rgba=np.array(a)
        rim=(rgba[:,:,3]>0)&~self.a
        rgba[rim,3]=76
        return Image.fromarray(rgba),n,e


def draw_prop(fn, params, key):
    c,(fx,fy)=fn(**params)
    out=SoftCanvas(c.W+16,c.H+16)
    dest=np.s_[8:-8,8:-8]
    for field in ('rgb','n','e','a','ink','pid'):
        getattr(out,field)[dest]=getattr(c,field)
    if hasattr(c,'sep_mask'):
        out.sep_mask=np.zeros_like(out.a)
        out.sep_mask[dest]=c.sep_mask
    fx,fy=int(fx)+8,int(fy)+8
    y,x=np.mgrid[:out.H,:out.W]
    # Bring shadow hues toward the same aubergine used under the canopy.
    a=out.rgb
    l=a.mean(2)
    a[:]=a*.87+l[:,:,None]*.13
    shade=np.clip((125-l)/110,0,1)
    a[:]=a*(1-.34*shade[:,:,None])+shade[:,:,None]*[18,12,22]
    if key=='core':
        a[:]*=1.16
    if key=='house':
        a[:]*=[.93,.89,.83]
        # Indirect light on walls and undersides of eaves, not just glowing glass.
        light=ndi.gaussian_filter(out.e,4)
        a[:]+=light[:,:,None]*[126,53,7]
        out.e[:]=0
    if key.startswith(('t','rock','b')):
        a[:]*=np.clip(1.05-.23*(x-fx)/out.W-.25*np.maximum(y-fy+23,0)/23,.68,1.12)[:,:,None]
    # Overlap the last few rows of each foundation with actual ground cover.
    r=random.Random(55+sum(map(ord,key)))
    width={'core':32,'house':55,'lamp':8,'post':7,'sign':8,'fence':19}.get(key,15)
    for _ in range(12 if key=='core' else width*2):
        u=r.randint(-width,width)
        if key in ('core','house') and abs(u)<17: continue
        v=fy+r.randint(-1,4)
        if key=='core': v-=int(abs(u)*.09)
        if key.startswith('b'): v-=3
        px=fx+u
        out.px([(px,v),(px+1,v)],r.choice(['#51412c','#47362e','#65442d']))
        h=r.randint(1,2 if key=='core' else 5)
        if r.random()<.54:
            out.px([(px+j//3,v-j) for j in range(1,h+1)],r.choice(['#878034','#626128','#a29039']))
        else:
            out.px([(px,v-1),(px+1,v-2)],r.choice(['#c66724','#a84522','#e4972d']))
    return out,(fx,fy)


def configure(kinds,items,env):
    kinds['core']=('pix',keep,{},None,None,dict(light=dict(color='#ffac55',energy=.51,radius=69,dy=-12)))
    kinds['post']=('pix',Q.lantern_post,{},None,None,dict(light=dict(color='#ffb15e',energy=.44,radius=61,dx=12,dy=-30)))
    kinds['lamp']=('pix',wayside,{},None,None,dict(light=dict(color='#ff983f',energy=.70,radius=57,dx=18,dy=-26)))
    kinds['house']=('pix',cottage,{},None,None,
                    dict(light=dict(color='#ffb65c',energy=.59,radius=87,dy=-12)))
    # Reuse the same crowns while varying the bark and root silhouette independently.
    for i,(name,x,y,*opts) in enumerate(items):
        if name.startswith('t'):
            variant=(x*13+y*7+i)%5
            new=name+'_'+str(variant)
            kinds[new]=('pix',rooted_maple,dict(kinds[name][2],variant=variant),None,None,{})
            items[i]=(new,x,y,*opts)
    for key in {entry[0] for entry in items}:
        if key.startswith(('t','b')): continue
        _,fn,params,_,_,extra=kinds[key]
        kinds[key]=('pix',draw_prop,dict(fn=fn,params=params,key=key),None,None,extra)
    for i,entry in enumerate(items):
        key,x,y,*opts=entry
        opt=opts[0] if opts else {}
        # Directional highlights are painted into the architecture.
        if key in ('house','core') or key.startswith('rock'): opt['flip']=False
        if key=='lamp': opt['flip']=x>435
        items[i]=(key,x,y,dict(opt,shadow=False))
    env['day'].update(ambient='#aa99c0',sun='#ffda91',sun_energy=.41,
                      grade_gain=[1.02,1,.97],grade_sat=1.02,vignette=.49)


def settle(im,items,kinds,labels,bank_distance):
    """Project actual silhouettes along one light vector. Soften distant edges
    more than the contact patch and combine overlapping shade by maximum."""
    w,h=im.size
    @lru_cache(None)
    def sprite(key):
        _,fn,kw=kinds[key][:3]
        c,(fx,fy)=fn(**kw)
        return c.a,fx,fy
    shadow=np.zeros((h,w))
    contact=shadow.copy()
    glow=shadow.copy()
    r=random.Random(394)
    d=ImageDraw.Draw(im)
    for key,x,y,opt in items:
        mask,fx,fy=sprite(key)
        yy,xx=np.nonzero(mask)
        u=(xx-fx)*(-1 if opt['flip'] else 1)
        height=np.maximum(0,fy-yy)
        dx=np.rint(x+u+height*.56).astype(int)
        dy=np.rint(y+height*.32).astype(int)
        ok=(dx>=0)&(dx<w)&(dy>=0)&(dy<h)
        shadow[dy[ok],dx[ok]]=1
        radius={'core':33,'house':55,'lamp':7,'post':6,'fence':19}.get(key,
                43 if key.startswith('rock') else 27 if key.startswith('t') else 16)
        xa,xb=max(x-93,0),min(x+94,w)
        ya,yb=max(y-60,0),min(y+55,h)
        u,v=np.meshgrid(np.arange(xa,xb)-x,np.arange(ya,yb)-y)
        region=np.s_[ya:yb,xa:xb]
        patch=np.exp(-((u/(radius*1.14))**2+(v/(radius*.29+2))**2))
        contact[region]=np.maximum(contact[region],patch)
        if key=='lamp':
            glow[region]+=np.exp(-(((u+(18 if opt['flip'] else -18))/21)**2+(v/13)**2))
        if key in ('core','house','post'):
            glow[region]+=np.exp(-((u/(radius+14))**2+((v-2)/18)**2))
        if key.startswith('t'):
            # Uneven banks of windblown leaves reach beyond the root tips.
            rng=random.Random(x*343+y)
            for _ in range(14):
                u=x+rng.randint(-36,36)
                v=y+rng.randint(-7,9)
                for j in range(rng.randint(3,10)):
                    a=u+rng.randint(-7,7)
                    b=v+rng.randint(-3,3)
                    if 0<=a<w and 0<=b<h and labels[b,a]==0 and bank_distance[b,a]>44:
                        d.line((a,b,a+3,b),'#623729')
                        d.line((a,b-1,a+2,b-2),rng.choice(['#cc5324','#a23724','#e98e28','#a56a2c']))
        if key=='core': continue
        for _ in range(radius*2):
            a=x+r.randint(-radius-9,radius+9)
            b=y+r.randint(-6,9)
            if 0<=a<w and 0<=b<h and labels[b,a]==0 and bank_distance[b,a]>44:
                d.line((a,b,a+r.randrange(2,6),b),r.choice(['#60542e','#806032','#89612c','#a87c34']))
                if r.random()<.4:
                    d.line((a,b-1,a+2,b-2),r.choice(['#ce6628','#b8542a','#df9128']))
    # The same broken sunlight crosses both roads and turf.
    field=pix.noise(h,w,76,45,3)
    shade=ndi.gaussian_filter(shadow,1.55)*.62+ndi.gaussian_filter(shadow,6)*.38
    shade=np.maximum(shade,contact*1.28)
    a=np.asarray(im).astype(float)
    a*=1-shade[:,:,None]*[.45,.38,.20]
    a+=shade[:,:,None]*[4,3,7]
    a+=glow[:,:,None]*[36,15,2]
    warmth=np.clip(.55+field*.8,.75,1.13)
    a*=warmth[:,:,None]
    return np.clip(a,0,255).astype('uint8')

def wayside():
    """Split cedar with a braced arm, a tied cord and a ribbed paper shade."""
    im=Image.new('RGBA',(47,56))
    d=ImageDraw.Draw(im)
    d.polygon([(7,51),(10,22),(8,6),(13,4),(14,26),(12,51)],'#402638')
    d.line([(9,49),(11,24),(10,6)],'#ac6239')
    d.line([(12,26),(22,13),(13,21)],'#653532',2)
    d.line([(5,13),(24,9),(34,6)],'#442635',4)
    d.line([(5,11),(24,7),(34,4)],'#cc8543')
    for y in [10,13,43,45]:
        d.line((8,y,14,y-1),'#d59958')
    d.line((28,8,28,21),'#452437')
    P.lantern(d,28,24)
    for y in [21,24,27]:
        d.line((25,y,30,y),'#ffb148')
    d.polygon([(20,18),(26,14),(30,14),(36,18)],'#4c2b35')
    d.line((21,17,34,17),'#bd7339')
    for u,v in [(6,49),(13,50),(16,47)]:
        d.ellipse((u-3,v-2,u+3,v+1),'#5c453f')
        d.line((u-2,v-2,u+1,v-2),'#b08256')
    return P.finish(im,(10,50))


def cottage():
    c,(x,y)=P.pavilion(house=True)
    # Retain the glazed roof and timber framing. Cut an opening in the railing.
    c.a[144:]=False
    c.e[144:]=0
    im=Image.new('RGBA',(c.W,c.H))
    d=ImageDraw.Draw(im)
    ink='#392336'
    d.rectangle((x-10,119,x+10,143),ink)
    for s in [-1,1]:
        u=x+s*5
        d.rectangle((u-4,120,u+4,141),'#87402b')
        d.rectangle((u-3,121,u+3,132),'#ffb153')
        for k in (-1,2):
            d.line((u+k,121,u+k,132),'#80342a')
        for k in [124,128,133,139]:
            d.line((u-4,k,u+4,k),'#622638')
        d.point((x+s*2,135),'#ffd27d')
    d.rectangle((x-38,144,x+38,154),'#41303c')
    for i in range(2):
        for u in range(x-38,x+37,10):
            a=u+i*4
            b=min(a+8,x+38)
            v=146+i*4
            d.rectangle((a,v,b,v+2),'#836052' if a<x else '#61434a')
            d.line((a,v,b-2,v),'#a37b5e' if i else '#66474a')
    for s in [-1,1]:
        d.polygon([(x+s*38,144),(x+s*47,136),(x+s*47,146),(x+s*38,154)],'#4b303a')
    for i in range(3):
        v=143+5*i
        w=11+2*i
        d.rectangle((x-w,v,x+w,v+4),'#593735')
        d.rectangle((x-w,v,x+w,v+2),'#ae7650')
        d.line((x-w,v+2,x+w-2,v+2),'#d19762')
        d.line((x-w+2,v+1,x-3,v+1),'#895139')
    for s in [-1,1]:
        u=x+s*17
        d.rectangle((u-2,143,u+2,155),'#562f30')
        d.line((u-1,144,u-1,154),'#b6713b')
        d.rectangle((u-3,142,u+3,144),'#da914b')
    # Low, uneven mounds cover the plinth corners without obscuring the steps.
    r=random.Random(310)
    for s in [-1,1]:
        for _ in range(38):
            u=x+s*r.randint(21,46)
            v=r.randint(149,155)-int((abs(u-x)-21)*.16)
            d.ellipse((u-3,v-2,u+3,v+2),r.choice(['#51412c','#674324','#7c5926']))
            d.line((u-2,v-2,u+1,v-3),r.choice(['#cf752b','#cf9b35','#86832e']))
    layer=np.asarray(im)
    m=layer[:,:,3]>0
    c.a[m]=True
    c.rgb[m]=layer[:,:,:3][m]
    c.e[m]=0
    c.n[m]=[0,.25,.968]
    return c,(x,y)


class MapleCanvas(pix.Canvas):
    def finish(self,**kw):
        a,n,e=super().finish(**kw)
        rgba=np.array(a)
        ground=(np.arange(self.H)[:,None]>=self.H-26)&~self.a
        rgba[ground,3]//=5
        return Image.fromarray(rgba),n,e



def rooted_maple(size,seed,sky=False,variant=0):
    c,(x,y)=P.maple(seed,size,sky)
    r=random.Random(seed*173+variant*531)
    h=y+14
    out=MapleCanvas(c.W,h)
    cut=y-round(21*size)
    for field in ('rgb','a','n','e'):
        getattr(out,field)[:cut]=getattr(c,field)[:cut]
    # Trace the actual bark at the join so the flare follows each trunk.
    lo,hi=np.flatnonzero(c.a[cut-1])[[0,-1]]
    center=(lo+hi)*.5
    radius=(hi-lo+1)*.5
    yy,xx=np.mgrid[:h,:c.W]
    u,v=(xx-x)/size,(yy-y)/size
    t=np.clip((yy-cut)/(y-cut),0,1)
    bend,spread,side=[(-4,7,-1),(4,5,1),(1,9,-1),(-1,5,1),(6,7,1)][variant]
    axis=(center-x)/size+(bend-(center-x)/size)*t+side*2*np.sin(t*np.pi)
    width=radius/size+spread*t**3
    # A single relief surface covers trunk, buttresses and short exposed roots.
    # The buried parts taper below the soil at different depths.
    relief=width**2-(u-axis)**2-(np.maximum(v+1,0)*3.2)**2
    for direction in [-1,1]:
        reach=r.randint(18,26) if direction==side else r.randint(11,17)
        run=np.clip((u-bend)*direction/reach,0,1)
        ridge=-8+run**.55*r.randint(8,13)
        depth=7*(1-run)**.8+1.1
        limb=depth**2-(v-ridge)**2-(u-bend-direction*reach*run)**2
        relief=np.logaddexp(relief/9,limb/9)*9
    for offset in r.sample([-9,-4,4,9],r.choice([1,2])):
        f=np.clip((v+13)/20,0,1)
        line=axis+offset*(.35+.85*f*f)
        limb=(5-3*f)**2-(u-line)**2-(np.maximum(v-r.randint(4,8),0)*1.6)**2
        relief=np.logaddexp(relief/7,limb/7)*7
    mask=(yy>=cut)&(relief>0)
    z=np.sqrt(np.maximum(relief,0))
    grain=np.sin((u-axis)/width*10+np.sin(v*.35+seed)*.52+variant)
    z+=grain*.85
    gy,gx=np.gradient(ndi.gaussian_filter(z,.72))
    normal=np.stack([-gx,gy,np.ones_like(z)],axis=-1)
    normal/=np.linalg.norm(normal,axis=2,keepdims=True)
    light=normal@pix.L3
    tone=np.clip(np.floor(light*3.4+1.05+grain*.57-np.clip((v+2)/6,0,1)),0,5).astype(int)
    palette=np.array([[39,22,45],[55,28,49],[74,36,53],[97,45,53],[133,62,49],[161,81,47]])
    bark=palette[tone]
    out.a[mask]=True
    # Carry the original bark stripes and light direction down the curved stem.
    source=np.clip(np.rint(center+(u-axis)*radius/width),lo,hi).astype(int)
    mix=np.clip((yy-cut)/max(1,round(10*size)),0,1)[:,:,None]
    blended=c.rgb[cut-1,source]*(1-mix)+bark*mix
    normals=c.n[cut-1,source]*(1-mix)+normal*mix
    normals/=np.maximum(np.linalg.norm(normals,axis=2,keepdims=True),.001)
    out.rgb[mask]=blended[mask]
    out.n[mask]=normals[mask]
    # Disappear beneath a few clumps of turf instead of outlining the root tips.
    for sign in (-1,1):
        for j in range(r.randint(2,4)):
            a=x+round((bend+sign*r.randint(8,22))*size)
            b=y+round(r.randint(0,5)*size)
            for k in range(r.randint(3,7)):
                p,q=a+r.randint(-3,3),b+r.randint(-1,2)
                out.px([(p,q),(p+1,q)],'#53352a')
                out.px([(p,q-1),(p+1,q-2)],r.choice(['#888131','#b67c29','#6c6429','#874522']))
    return out,(x,y)

