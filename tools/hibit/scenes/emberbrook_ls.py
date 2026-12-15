"""0.42 Last Stand map Emberbrook (jan 2026-12-15: "the map you made is fine as is"): ChatGPT's Emberbrook scene
(scenes/emberbrook.py) with the keep moved onto the game's keep spot (art px 431,304 = world 323.25,228) and the 14 trees
that blocked every radial lane cut, so foes can come from most sides. Also writes the walk map (HB_WALK=path): water is
blocked, the bridge is walkable. Build: HB_WALK=OUT/walk.png python3 build_scene.py scenes/ember_floor.py OUT hades"""
import os, re
from highlands import *
import ember_light

CENTER = (431,298)
ROUTES = [
    [(-20,218),(110,218),(245,218),(298,257),CENTER],
    [(238,-18),(244,53),(300,93),(350,105),(374,178),CENTER],
    [(875,140),(743,150),(671,206),(642,257),(571,283),CENTER],
    [(555,505),(567,431),(535,380),(467,347),CENTER]]
GROUND2, ENV, KINDS, ITEMS = arena(0, ROUTES, CENTER)
scatter(ITEMS,dict(
    rock=[(57,134),(202,418),(815,417),(637,44),(55,450)],
    house=[(567,135),(761,347)],pumpkins=[(616,138),(715,352),(276,379)],
    fence=[(492,137),(638,138),(698,360),(317,379),(808,365)],
    lamp=[(307,204),(622,331)],post=[(242,192),(681,140),(511,415),(360,93)],
    sign=[(98,253),(704,226)],flag=[(380,227),(490,227)],
    t=[(6,68),(88,69),(183,43),(350,35),(401,44),(483,47),(560,21),(653,68),
       (732,69),(816,61),(19,151),(82,163),(441,85),(702,81),(832,100),
       (56,393),(14,444),(248,392),(223,466),(334,485),(652,489),(859,270),
       (780,525),(861,445),(34,535),(125,562),(404,554),(704,554),(846,536)],
    b=[(4,177),(60,177),(92,185),(193,61),(319,43),(500,115),(508,128),
       (666,123),(754,96),(790,98),(823,245),(804,268),(731,386),(812,411),
       (303,365),(245,353),(216,436),(267,454),(342,461),(78,390),(29,327),
       (53,351),(620,458),(651,465),(400,91),(421,96),(463,91)]))
    
ember_light.configure(KINDS,ITEMS,ENV)
# trees and the rock that closed the lanes (picked by a greedy lane test, review 2026-12-15)
CUT = {('rock',202,418),('t',183,43),('t',350,35),('t',401,44),('t',82,163),('t',441,85),('t',56,393),('t',248,392),
       ('t',223,466),('t',334,485),('t',652,489),('t',780,525),('t',404,554),('t',704,554)}
ITEMS[:] = [it for it in ITEMS if (re.match(r'[a-z]+',it[0]).group(),it[1],it[2]) not in CUT]
for _i,_it in enumerate(ITEMS):
    if _it[0]=='core': ITEMS[_i]=('core',431,304,_it[3])

def ground_post(g):
    r = random.Random(72)
    a = g['albedo']
    mid = np.interp(Y,[0,88,157,191,249,324,388,480],[130,145,185,173,173,112,102,172])
    dist = abs(X-mid)+pix.noise(H,W,17,84,3)*18
    for limit,col in [(50,'#683347'),(46,'#354064'),(41,'#89e0c3'),(38,'#39aba4'),(30,'#207994'),(18,'#275884')]:
        a[dist<limit] = Image.new('RGB',(1,1),col).getpixel((0,0))
    g['height'][dist<46]=0
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    for _ in range(550):
        y = r.randrange(H)
        x = int(mid[y,0])+r.randint(-30,30)
        d.line((x,y,x+r.randint(1,9),y),r.choice(['#62eada','#abeecd','#225a87']))
    for _ in range(340):
        x,y = r.randrange(W),r.randrange(H)
        if g['lab'][y,x]==2: continue
        for j in range(r.randrange(2,12)):
            u,v = x+r.randint(-14,14),y+r.randint(-7,7)
            d.line((u,v+1,u+2,v+1),'#954237')
            d.line((u,v,u+2,v-1),r.choice(['#ffe069','#ed6c30','#d13830','#ffb22b']))
    for _ in range(195):
        y = r.randrange(H)
        x=int(mid[y,0])+r.choice([-1,1])*r.randint(34,46)
        b=r.randint(2,7)
        d.ellipse((x-b,y-2,x+b,y+3),'#392437')
        d.ellipse((x-b,y-4,x+b-1,y),'#78504c')
        d.line((x-b+2,y-4,x,y-4),'#e1a65f')
        for j in range(4):
            u=x+r.randrange(-5,5)
            d.line((u,y,u+r.randint(-3,3),y-r.randrange(3,10)),r.choice(['#776029','#b0af39','#f2bf40']))
    bridge(d,173,218,112)
    if os.environ.get('HB_WALK'):
        walk = np.where(dist<41,0,255).astype(np.uint8)
        walk[197:247,117:230] = 255          # the bridge deck
        Image.fromarray(walk).save(os.environ['HB_WALK'])
    # Worn thresholds and discontinuous stepping stones lead into the grass.
    for path in [[(567,141),(589,158),(634,174),(681,199)],
                 [(761,353),(732,370),(677,359),(652,315),(645,258)]]:
        for i in range(33):
            t=i*(len(path)-1)/32
            u,v=(round(np.interp(t,range(len(path)),axis)) for axis in zip(*path))
            if g['lab'][v,u]: break
            for j in range(18):
                p,q=u+r.randint(-18,18),v+r.randint(-4,4)
                d.line((p,q,p+r.randint(1,6),q),r.choice(['#95703d','#a47742','#8f6c37']))
            if i>7 or i%2: continue
            b=r.randint(5,9)
            d.ellipse((u-b,v-2,u+b,v+3),'#614636')
            d.ellipse((u-b,v-3,u+b,v+1),r.choice(['#ab8a68','#ac7751','#968064']))
            d.line((u-b+3,v-3,u+1,v-3),'#d0a978')
    medallion(im,CENTER)
    g['albedo'] = ember_light.settle(im,ITEMS,KINDS,g['lab'],dist)
