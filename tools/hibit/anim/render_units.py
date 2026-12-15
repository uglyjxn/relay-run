import sys, os; HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b')]
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from sdf import deg
from hibit import shade_hb, render_ss
import models_r3 as R, anim_r3 as A, build_game as B
UZ=1.35
OUT = os.environ.get('HB_OUT', 'out')
import models_r3 as RR
U={'chuddy':(R.chuddy,R.CHUDDY,1,80),'grunt':(R.grunt_f,R.GRUNT_F,1,80),'heavy':(R.heavy_f,R.HEAVY_F,2,180),'breaker':(R.breaker_f,R.BREAKER_F,3,330)}
for _k,(_f,_m) in R.RUNNERS.items(): U.setdefault(_k,(_f,_m,1,80))
for _k,_v in R.FOES.items(): U.setdefault(_k,(_v[0],_v[1],1,110 if _k in ('harrier','darter') else 80))
NW, NA = 8, 16
NAU = {'breaker': 12}
YAW = 30
def job(a):
    k, kind, i = a
    fn, mats, sc, S = U[k]
    na = NAU.get(k, NA)
    P = A.walk_pose(k, i / NW) if kind == 'walk' else A.attack_pose(k, i / (na - 1))
    kw = A.model_kw(k, kind, i / NW if kind == 'walk' else i / (na - 1))
    m = A.pose(fn(**kw), k, P)
    S = int(S * UZ) + 2
    b = render_ss(m, S, S, yaw=deg(YAW), anchor=(0.5, 0.9) if k in ('harrier', 'darter') else (0.5, 0.82), scale=0.725 * sc * UZ, ss=3 if sc < 2 else 2)
    al, n, e = shade_hb(b, mats, 'hades')
    return a, np.array(al)
if __name__ == '__main__':
    units = sys.argv[1].split(',') if len(sys.argv) > 1 else list(U)
    jobs0 = [(k, 'walk', i) for k in units for i in range(NW)] + [(k, 'atk', i) for k in units for i in range(NAU.get(k, NA))]
    jobs = [j for j in jobs0 if not os.path.exists(f'{OUT}/anim/{j[0]}_{j[1]}_{j[2]:02d}.png')]
    os.makedirs(os.path.join(OUT, 'anim'), exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for (k, kind, i), arr in ex.map(job, jobs, chunksize=1):
            Image.fromarray(arr).save(f'{OUT}/anim/{k}_{kind}_{i:02d}.png')
    print('done')
