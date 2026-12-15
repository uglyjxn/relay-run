import sys, os; HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b')]
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from sdf import deg
from hibit import shade_hb, render_ss
import models_r3 as R, anim_r3 as A
UZ=1.35
OUT = os.environ.get('HB_OUT', 'out')
def job(a):
    k, i = a
    fn, mats = R.TOWERS[k]
    m = A.tower_frame(k, fn, i / (A.TNA - 1))
    S = int(90 * UZ) + 2
    b = render_ss(m, S, S, yaw=deg(0), anchor=(0.5, 0.88), scale=0.85 * UZ, ss=3)
    al, n, e = shade_hb(b, dict(mats, **A.FX_MATS), 'hades')
    return a, np.array(al)
if __name__ == '__main__':
    ks = sys.argv[1].split(',') if len(sys.argv) > 1 else list(R.TOWERS)
    jobs = [(k, i) for k in ks for i in range(A.TNA) if not os.path.exists(f'{OUT}/anim/t{k}_atk_{i:02d}.png')]
    with ProcessPoolExecutor(4) as ex:
        for (k, i), arr in ex.map(job, jobs, chunksize=1):
            Image.fromarray(arr).save(f'{OUT}/anim/t{k}_atk_{i:02d}.png')
    print('done')
