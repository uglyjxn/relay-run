"""Round 3 sheets: every runner, tower and foe as in the game today (style B painted) next to its round 3 redesign
(models_r3, hi-bit 'hades' shading), same screen size. Usage: python3 sheet3.py OUTDIR"""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art_b')]
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from sdf import render, deg
from shade import shade
from hibit import shade_hb, crop, render_ss
import build_game as B, models3 as T, models_r3 as R

OLD = {
    'runners': [(B.WALKERS[k][1], B.WALKERS[k][2], B.SC * B.R7_SCALE.get(k, 1.0)) for k in B.RUNNERS],
    'towers': [(lambda: T.ballista(aim=deg(-35)), T.BALLISTA_MATS, B.TSC), (T.bell, T.BELL_MATS, B.TSC),
               (lambda: T.mortar(aim=deg(30)), T.MORTAR_MATS, B.TSC), (T.coil, T.COIL_MATS, B.TSC), (T.cds, T.CDS_MATS, B.TSC)] +
              [(v[0], v[1], B.TSC) for v in B.T6_TOWERS.values()],
    'foes': [(B.WALKERS[k][1], B.WALKERS[k][2], B.SC) for k in ('grunt', 'heavy', 'mender', 'hunter', 'sapper')] +
            [(B.FLYERS[k][0], B.FLYERS[k][1], B.SC) for k in ('harrier', 'darter')] + [(B.WALKERS['breaker'][1], B.WALKERS['breaker'][2], B.SC)],
}
NEW = {'runners': R.RUNNERS, 'towers': R.TOWERS, 'foes': R.FOES}
SC = {'runners': B.SC, 'towers': B.TSC, 'foes': B.SC}
SIZE = {'runners': 150, 'towers': 160, 'foes': 210}


def job(a):
    grp, i, new, yaw = a
    S = SIZE[grp]
    if grp == 'foes' and new:
        S = int(S * {6: 1.0}.get(i, 1.0))
        v0 = list(NEW[grp].values())[i]
        S = int(S * max(1.0, (v0[2] if len(v0) > 2 else 1.0) * 0.75))
    if not new:
        fn, mats, sc = OLD[grp][i]
        b = render(fn(), S, S, yaw=deg(yaw), anchor=(0.5, 0.85), scale=sc * 1.35)
        im = shade(b, mats, 'painted')
        (im,), _ = crop(im)
        return im
    v = list(NEW[grp].values())[i]
    fn, mats = v[:2]
    sc = SC[grp] * (v[2] if len(v) > 2 else 1.0)
    b = render_ss(fn(), S // 2, S // 2, yaw=deg(yaw), anchor=(0.5, 0.85), scale=sc / 2 * 1.35, ss=3)
    im, n, e = shade_hb(b, mats, 'hades')
    (im,), _ = crop(im)
    return im.resize((im.width * 2, im.height * 2), Image.NEAREST)


def main(out):
    os.makedirs(out, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for grp in ('runners', 'towers', 'foes'):
            n = len(NEW[grp])
            yaw = 0 if grp == 'towers' else 30
            rows = [list(ex.map(job, [(grp, i, new, yaw) for i in range(n)])) for new in (False, True)]
            rows.append(list(ex.map(job, [(grp, i, True, -150 if grp != 'towers' else 140) for i in range(n)])))
            cw = [max(r[i].width for r in rows) + 16 for i in range(n)]
            rh = [max(im.height for im in r) + 16 for r in rows]
            sheet = Image.new('RGBA', (sum(cw) + 12, sum(rh) + 12), (0, 0, 0, 0))
            y = 6
            for r, row in enumerate(rows):
                x = 6
                for i, im in enumerate(row):
                    sheet.paste(im, (x + (cw[i] - im.width) // 2, y + rh[r] - 8 - im.height), im)
                    x += cw[i]
                y += rh[r]
            sheet.save(f'{out}/r3_sheet_{grp}.png')
            print(grp, sheet.size, list(NEW[grp]))


if __name__ == '__main__':
    main(sys.argv[1])
