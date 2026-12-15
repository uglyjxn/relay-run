# animated webps: each unit walks (2 loops) then attacks, on a dark ground patch with a soft shadow; 3x zoom
import sys, os, glob
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
OUT = os.environ.get('HB_OUT', 'out')
P = OUT + '/'
def frames(k, kind):
    return [Image.open(f) for f in sorted(glob.glob(f'{OUT}/anim/{k}_{kind}_*.png'))]
def make(k, z, walk_ms=90, atk_ms=(70,)):
    w, a = frames(k,'walk'), frames(k,'atk')
    al=np.zeros(w[0].size[::-1],bool)
    for f in w+a: al|=np.array(f)[...,3]>0
    ys,xs=np.nonzero(al); x0,y0,x1,y1=xs.min()-6,ys.min()-6,xs.max()+7,ys.max()+5
    gr=Image.open('ground.png').convert('RGBA') if False else None
    W,H=x1-x0,y1-y0
    bg=Image.new('RGBA',(W,H),(46,44,40,255))
    # foot shadow
    feet=np.nonzero(np.array(w[0])[...,3][y0:y1, x0:x1].any(1))[0].max()
    sh=Image.new('L',(W,H),0); d=ImageDraw.Draw(sh)
    cx=W//2; d.ellipse((cx-W*0.28,feet-3,cx+W*0.28,feet+3),fill=110)
    bg.paste((20,18,22,255),(0,0),sh.filter(ImageFilter.GaussianBlur(1)))
    seq=[(f,walk_ms) for f in w*2]+[(f,70) for f in a]+[(a[-1],250)]
    out=[]; dur=[]
    for f,ms in seq:
        im=bg.copy(); im.alpha_composite(f.crop((x0,y0,x1,y1)))
        out.append(im.convert('RGB').resize((W*z,H*z),Image.NEAREST)); dur.append(ms)
    out[0].save(P+f'r5_anim_{k}.webp',save_all=True,append_images=out[1:],duration=dur,loop=0,lossless=True)
    return W*z,H*z
for k,z in [(a.split(':')[0],int(a.split(':')[1])) for a in sys.argv[1:]]:
    print(k, make(k,z))

def tower(k, z):
    a = [Image.open(f) for f in sorted(glob.glob(f'{OUT}/anim/t{k}_atk_*.png'))]
    al=np.zeros(a[0].size[::-1],bool)
    for f in a: al|=np.array(f)[...,3]>0
    ys,xs=np.nonzero(al); x0,y0,x1,y1=xs.min()-6,ys.min()-6,xs.max()+7,ys.max()+5
    W,H=x1-x0,y1-y0
    bg=Image.new('RGBA',(W,H),(46,44,40,255))
    seq=[(a[0],500)]+[(f,70) for f in a[1:]]
    out=[];dur=[]
    for f,ms in seq:
        im=bg.copy(); im.alpha_composite(f.crop((x0,y0,x1,y1)))
        out.append(im.convert('RGB').resize((W*z,H*z),Image.NEAREST)); dur.append(ms)
    out[0].save(P+f'r5_tanim_{k}.webp',save_all=True,append_images=out[1:],duration=dur,loop=0,lossless=True)
