"""Side-by-side sheets for the 2026-12-14 hi-bit mock-ups: every runner, tower and foe as today (style B painted)
and in the two hi-bit looks (A 'east' Eastward-like, B 'owl' Owlboy-like), all shown at the same screen size.
Usage: python3 sheet.py OUTDIR"""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b')]
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from sdf import render, deg
from shade import shade
from hibit import shade_hb, crop, render_ss
import build_game as B, models5 as F5, models3 as T, dark_stand as D
import props_hb as PH
import models_hb as MH


class F5Pose:
    def __init__(self, k):
        self.k = k
    def __call__(self):
        return F5.ENEMIES[self.k][0](0.0, 0)


def groups():
    W = B.WALKERS; F = B.FLYERS
    run = [(k, W[k][1], W[k][2], B.SC * (B.R7_SCALE.get(k, 1.0)), 30, 120) for k in B.RUNNERS]
    tw = [('ballista', lambda: T.ballista(aim=deg(-35)), T.BALLISTA_MATS), ('bell', T.bell, T.BELL_MATS),
          ('mortar', lambda: T.mortar(aim=deg(30)), T.MORTAR_MATS), ('coil', T.coil, T.COIL_MATS), ('cds', T.cds, T.CDS_MATS)]
    tw = [(k, f, m, B.TSC, 0, 130) for k, f, m in tw] + [(k, v[0], v[1], B.TSC, v[2], 150) for k, v in B.T6_TOWERS.items()]
    foes = [(k, W[k][1], W[k][2], B.SC, 30, W[k][3]) for k in ('grunt', 'heavy', 'mender', 'hunter', 'sapper', 'broodsack', 'bulwark')]
    foes += [(k, F[k][0], F[k][1], B.SC, 30, F[k][2]) for k in F]
    foes += [(k, F5Pose(k), v[1], B.SC * B.F5_SCALE.get(k, 1.0), 30, 130) for k, v in F5.ENEMIES.items()]
    boss = [('breaker', W['breaker'][1], W['breaker'][2], B.SC, 30, 200), ('keep', D.keep_model, PH.keep_mats(), D.KEEP_SC, 0, 420)]
    return dict(runners=run, towers=tw, foes=foes, boss=boss)


def job(args):
    grp, i, look = args
    key, fn, mats, sc, yaw, S = groups()[grp][i]
    anchor = (0.5, 0.72) if key == 'keep' else (0.5, 0.85)
    if look == 'today':
        b = render(fn(), S, S, yaw=deg(yaw), anchor=anchor, scale=sc)
        a = shade(b, mats, 'painted')
        (a,), _ = crop(a)
        return a
    Z = 1.35 if look == 'hades' else 1.0          # round 2 is shown at the closer camera
    if key == 'keep' and look == 'hades':
        fn = MH.keep_hb; mats = MH.keep_mats(PH.keep_mats()); Z = 1.35 * 0.95
    s2 = int(S * Z) // 2 + 2
    b = render_ss(fn(), s2, s2, yaw=deg(yaw), anchor=anchor, scale=sc / 2 * Z, ss=3)
    a, n, e = shade_hb(b, mats, look)
    (a,), _ = crop(a)
    return a.resize((a.width * 2, a.height * 2), Image.NEAREST)


def main(out):
    os.makedirs(out, exist_ok=True)
    G = groups()
    looks = ('today', 'east', 'hades')
    with ProcessPoolExecutor(4) as ex, ProcessPoolExecutor(4, initializer=MH.patch) as ex2:
        for grp, items in G.items():
            jobs = [(grp, i, lk) for lk in looks[:2] for i in range(len(items))]
            res = list(ex.map(job, jobs)) + list(ex2.map(job, [(grp, i, 'hades') for i in range(len(items))]))
            n = len(items)
            rows = [res[j * n:(j + 1) * n] for j in range(3)]
            cw = [max(rows[r][i].width for r in range(3)) + 14 for i in range(n)]
            rh = [max(im.height for im in rows[r]) + 14 for r in range(3)]
            sheet = Image.new('RGBA', (sum(cw) + 10, sum(rh) + 10), (0, 0, 0, 0))
            y = 6
            for r in range(3):
                x = 6
                for i, im in enumerate(rows[r]):
                    sheet.paste(im, (x + (cw[i] - im.width) // 2, y + rh[r] - 8 - im.height), im)
                    x += cw[i]
                y += rh[r]
            sheet.save(f'{out}/sheet_{grp}.png')
            print(grp, sheet.size, [it[0] for it in items])


if __name__ == '__main__':
    main(sys.argv[1])
