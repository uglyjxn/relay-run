"""0.44 (jan 2026-12-15): Hollow Hill for the zoomed-out Last Stand view. The same hill (hollow_hill.py) moved by
(DX, DY) = (80.25, 45) into the middle of an 801 x 450 world canvas, with more dead trees, graves, stones and stakes
in the new border. Build with MM_ARENA=801,450 (see tools/hibit/stand/hollow_ls.sh)."""
import os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hollow_hill import SPEC as _S

DX, DY = 80.25, 45.0


def _p(x, y):
    return (x + DX, y + DY)


def _shape(sh):
    if sh[0] == 'ellipse':
        return ('ellipse', _p(*sh[1]), sh[2])
    if sh[0] == 'rect':
        return ('rect', sh[1] + DX, sh[2] + DY, sh[3], sh[4])
    return sh


_props = [(k, x + DX, y + DY) for k, x, y in _S['props']]
_r = random.Random(44)
_keys = ['deadtree0', 'deadtree1', 'deadtree2', 'deadtree0', 'grave0', 'grave1', 'grave2', 'grave3', 'stakes0', 'stakes1']
for _ in range(400):
    x, y = _r.uniform(4, 797), _r.uniform(6, 446)
    if DX - 10 < x < DX + 650 and DY - 10 < y < DY + 370:
        continue
    if any((x - px) ** 2 + (y - py) ** 2 < 34 ** 2 for _, px, py in _props):
        continue
    _props.append((_r.choice(_keys), round(x), round(y)))
    if len(_props) > len(_S['props']) + 34:
        break

SPEC = dict(_S)
SPEC.update(
    name='hollow_hill_ls', title='Hollow Hill',
    lane=[(-60, -60), (-50, -60)],
    core=_p(*_S['core']),
    layers=[dict(L, shape=_shape(L['shape'])) for L in _S['layers']],
    props=_props,
    scatter=[dict(r, area=('rect', 0, 0, 801, 450), n=int(r['n'] * 1.6)) for r in _S['scatter']],
)
