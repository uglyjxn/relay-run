"""Last Stand (0.39, jan 2026-12-13): dark-fantasy looks for the survival mode only.
Same models and rigs as the game art, new palettes (ash, bruise, bone, rust iron, ember / void / blight eyes) and a few
added parts (horns, spines, back spikes) for the foes; dimmer iron / slate / old wood with an iron spike ring for the
towers; and the bastion "Black Keep" (jan's pick A, its round stepped platform part of the model so the perspective
matches). Approved on https://claude.ai/artifact/VNag5WQiQHspjULWqrTv1j.
Usage: python3 dark_stand.py OUTDIR [keys]   -> <key>_dk atlases + keep, then install_game.py OUTDIR REPO."""
import sys, os, json, shutil, colorsys
import numpy as np
from PIL import Image
import build_game as B
import models3 as T, models5 as F5
from sdf import Model, render, deg, rot_x, rot_y, ELEV
from shade import shade
from models2 import glow, none_arr

E = lambda *c: dict(ramp=glow(*c), emit=True)
EMBER = E('#4a0a06', '#b02a12', '#f0642a', '#ffb070')
VOID = E('#1e0a3a', '#6a2ab8', '#b878ff', '#efd8ff')
BLIGHT = E('#0e2a10', '#3a8a2a', '#9ae05a', '#e8ffc0')
DARKM = E('#1a0606', '#3a0c0c', '#5a1410')
BONE = dict(base='#cfc3a6'); IRON = dict(base='#3a3e4c', spec=True)
DARK = {
 'grunt': dict(skin='#5d5a6a', belly='#827a8a', ear='#5d5a6a', earin='#5a2e3a', tusk=BONE, helm=IRON, rust='#5a2620', wrap='#38262c',
               rope='#4a3a30', club='#3a2a24', nail='#8a8e9a', eye=EMBER, pupil=EMBER, mouth=DARKM, toe='#423e52', brow='#34303e', horn=BONE),
 'heavy': dict(hide='#3c4250', belly='#5a5e6c', rock='#2e2c34', moss=EMBER, horn=BONE, band='#3a2420', eye=EMBER, mouth=DARKM, tooth=EMBER, nail='#1e1a24'),
 'mender': dict(robe='#3a3046', robedk='#211a2a', skin='#8a968c', leaf='#4a4a34', staff='#3a2a24', orb=VOID, eye=VOID, sash='#6a1a22', blush='#8a968c', horn=BONE),
 'hunter': dict(skin='#56604a', skinlt='#7e8a66', skindk='#363e32', eye=EMBER, eyehi=EMBER, blush='#363e32', mouth=DARKM, tooth=BONE, foot='#26282a', claw=BONE, spine=BONE),
 'sapper': dict(fur='#4a3a32', muzzle='#7a6656', nose='#2e2222', band='#5a1a1a', keg='#3a2a22', hoop=IRON, fuse='#8a7a5a', spark=EMBER,
                goggle='#221a1a', lens=EMBER, claw=BONE, vest='#2a302c'),
 'broodsack': dict(sack='#563a4c', vein='#2a1a28', spot=BLIGHT, egg=BLIGHT, leg='#241a24', mouth=DARKM, eye=BLIGHT, skin='#3e2a3a'),
 'mite': dict(sack='#563a4c', vein='#2a1a28', spot=BLIGHT, egg=BLIGHT, leg='#241a24', mouth=DARKM, eye=BLIGHT, skin='#3e2a3a'),
 'breaker': dict(eye=EMBER, pupil=EMBER, rune=EMBER, mouth=DARKM, wrap='#3a1418', earin='#5a1e24'),
 'bulwark': dict(skin='#4a5460', belly='#6a7480', toe='#2e3640', shell='#36303e', shelldk='#201c28', rim=BONE, eye=EMBER, claw=BONE),
 'harrier': dict(feather='#26222c', wing='#38303e', tip='#6a1a22', belly='#5e5866', beak=BONE, claw='#1e1a1e', crest='#6a1a22', eye=EMBER, pupil=EMBER, eyehi=EMBER),
 'darter': dict(shell='#282c38', stripe='#8a2a1a', glowtail=EMBER, wing='#7e7e94', eye=EMBER, leg='#16141e', sting=BONE),
 'glimmer': dict(bell='#382c56', core=VOID, frill='#5a2a6a', tendril='#46386a', eye=VOID),
 'kilnback': dict(coal='#2a232c', stone='#4a3a3c', glaze='#6a3e3a', bands='#3a1c22', nose='#221a22', hot=EMBER, eye=EMBER, dust='#8a4a30'),
 'standardbearer': dict(cloth='#561822', hem='#7a6040', stripe='#a88a50', mask=BONE, hide='#3c443e', void='#16101c', wrap='#2a2432',
                        bronze='#6a5434', wood='#382824', eye=EMBER, active=EMBER),
 'threadkeeper': dict(leg='#2c2634', joint='#1c1822', body='#262c32', mask=BONE, rim='#6a5a3a', eye=VOID, thread=E('#2a2a3a', '#8a8ab0', '#e0e0ff')),
 'tollwing': dict(body='#2c2436', wing='#46304a', wing_tip='#281c2c', wing_edge='#6a3446', mask=BONE, beak='#26181a', brass='#7a5e34', bag='#38281e', eye=EMBER, gold=E('#6a4a10', '#d0a030', '#ffe080')),
}
def lighten(h, k=1.28):
    h = h.lstrip('#'); r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    return '#%02x%02x%02x' % tuple(min(255, int(c * k + 6)) for c in (r, g, b))
def _base_mats(key):
    if key in B.WALKERS: return B.WALKERS[key][2]
    if key in B.FLYERS: return B.FLYERS[key][1]
    return F5.ENEMIES[key][1]
def mats(key):
    m = dict(_base_mats(key))
    for k, v in DARK[key].items():
        m[k] = v if isinstance(v, dict) else dict(base=lighten(v))
    return m
def extras(key, m):
    """added dark parts, in model space before posing (so the rig moves them with the body)"""
    if key == 'grunt':
        for s in (-1, 1):
            m.add('cap', 'horn', a=(6.5 * s, 35.0, 0.5), b=(11.5 * s, 41.5, -1.5), ra=1.7, rb=0.3, k=0.3)
    if key == 'heavy':
        for i, (x, z) in enumerate(((-4.0, -6.0), (4.0, -6.0), (0.0, -8.5))):
            m.add('cap', 'horn', a=(x, 30.0 - i, z), b=(x * 1.4, 39.0 - i, z - 4.0), ra=1.8, rb=0.25, k=0.3)
    if key == 'mender':
        for s in (-1, 1):
            m.add('cap', 'horn', a=(3.5 * s, 30.0, -0.5), b=(6.5 * s, 37.5, -3.0), ra=1.1, rb=0.2, k=0.3)
    if key == 'hunter':
        for i, z in enumerate((-2.0, -5.0, -7.5)):
            m.add('cap', 'spine', a=(0, 17.0 - i * 2.2, z), b=(0, 23.0 - i * 2.6, z - 3.5), ra=1.3, rb=0.2, k=0.3)
    return m


# ---------------------------------------------------------------- towers
def dim(h, l=0.78, s=0.62):
    h = h.lstrip('#'); r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    r, g, b = colorsys.hls_to_rgb(hh, ll * l, ss * s)
    return '#%02x%02x%02x' % tuple(int(c * 255) for c in (r, g, b))
SLATE = {'stone': dict(base='#4a4652'), 'stonedk': dict(base='#2e2a36'), 'stonetop': dict(base='#5a5662'), 'trimwood': dict(base='#4a3428'),
         'spike': dict(base='#4a4e5e', spec=True)}
def dark_mats(m, accent=None):
    out = {}
    for k, v in m.items():
        if v.get('emit') or 'ramp' in v:
            out[k] = v; continue
        out[k] = dict(v, base=dim(v['base']))
    out.update(SLATE)
    if accent: out.update(accent)
    return out
def spikes(m, n=6, r=11.0, y=6.0):
    for i in range(n):
        a = i / n * 2 * np.pi + 0.3
        c = np.array([np.sin(a) * r, y, np.cos(a) * r])
        o = np.array([np.sin(a), 0.0, np.cos(a)])
        m.add('cap', 'spike', a=tuple(c), b=tuple(c + o * 3.0 + [0, 4.5, 0]), ra=0.9, rb=0.1)
    return m


# ---------------------------------------------------------------- bastion: A "Black Keep"
def seam_paint(H0, rowh=4.2, colw=15, extra=None):
    def wall(lp, ln):
        out = none_arr(len(lp))
        y = lp[:, 1] + H0
        a = np.degrees(np.arctan2(lp[:, 0], lp[:, 2]))
        row = np.floor(y / rowh).astype(int)
        off = (row % 2) * colw / 2
        side = np.abs(ln[:, 1]) < 0.5
        out[(((y % rowh) < 0.55) | (((a + 360 + off) % colw) < 0.9)) & side] = 'stonedk'
        if extra: extra(out, lp, ln, y, a, side)
        return out
    return wall
def top_paint(lp, ln):
    out = none_arr(len(lp)); out[ln[:, 1] > 0.8] = 'stonetop'; return out
def planks(lp, ln):
    out = none_arr(len(lp)); out[(lp[:, 0] % 4.0) < 0.5] = 'wooddk'; return out

# ---------------------------------------------------------------- A: Black Keep
A_MATS = {'stone': dict(base='#4c4856'), 'stonedk': dict(base='#2e2a36'), 'stonetop': dict(base='#625c6a'),
          'wood': dict(base='#5a4030'), 'wooddk': dict(base='#3a281e'), 'iron': dict(base='#3a3e4e', spec=True),
          'spike': dict(base='#5a6072', spec=True), 'ember': EMBER, 'banner': dict(base='#7a1e24'), 'bannerdk': dict(base='#4a1418')}
def keep():
    m = Model(); R = 27.0; TOP = 50.0
    def flags(lp, ln):
        out = none_arr(len(lp))
        rr = np.hypot(lp[:, 0], lp[:, 2]); a = np.degrees(np.arctan2(lp[:, 0], lp[:, 2]))
        top = ln[:, 1] > 0.8
        ring = (np.abs(((rr) % 7.0)) < 0.5) | (np.abs(((a + 360 + np.floor(rr / 7.0) * 9) % 18)) < 0.6 * 18 / np.maximum(rr, 6) * 3)
        out[top] = 'stonetop'; out[top & ring] = 'stonedk'
        out[~top & (np.abs(((a + 360) % 12) - 6) > 5.4)] = 'stonedk'
        return out
    m.add('cyl', 'stone', c=(0, 1.6, 0), h=1.6, r=R + 34, rr=1.0, paint=flags)
    m.add('cyl', 'stone', c=(0, 4.0, 0), h=1.4, r=R + 16, rr=0.8, paint=flags)
    for i in range(8):
        a = i / 8 * 2 * np.pi + np.pi / 8
        c = np.array([np.sin(a) * (R + 28), 3.2, np.cos(a) * (R + 28)])
        m.add('cap', 'spike', a=tuple(c), b=tuple(c + [np.sin(a) * 2.0, 7.0, np.cos(a) * 2.0]), ra=1.1, rb=0.15)
    m.add('cyl', 'stone', c=(0, 6.2, 0), h=1.2, r=R + 6, rr=0.8, paint=top_paint)
    def ex(out, lp, ln, y, a, side):
        win = side & (np.abs(y - 30) < 3.2) & (np.abs(((a + 360) % 60) - 30) < 2.2)
        out[win] = 'ember'
    m.add('cyl', 'stone', c=(0, 29, 0), h=22.0, r=R, rr=1.0, k=1.0, paint=seam_paint(22.0, extra=ex))
    for y in (12.0, 41.0):
        m.add('tor', 'iron', c=(0, y, 0)); m.prims[-1].p.update(R=R + 0.2, r=0.9)
    m.add('cyl', 'stone', c=(0, TOP - 1.0, 0), h=2.2, r=R + 3.0, rr=0.8, paint=top_paint)
    for i in range(12):
        a = i / 12 * 2 * np.pi
        c = np.array([np.sin(a) * (R + 1.6), TOP + 3.0, np.cos(a) * (R + 1.6)])
        m.add('box', 'stone', c=tuple(c), R=rot_y(a), b=(4.0, 2.6, 1.6), r=0.6, paint=top_paint)
        m.add('cap', 'spike', a=tuple(c + [0, 2.4, 0]), b=tuple(c + [0, 8.0, 0]), ra=0.9, rb=0.1)
    m.add('cyl', 'wood', c=(0, TOP + 1.0, 0), h=0.6, r=R + 0.5, rr=0.2, paint=planks)
    m.add('box', 'wooddk', c=(0, 12.0, R - 0.6), b=(6.0, 7.0, 1.4), r=1.0)
    m.add('box', 'iron', c=(0, 12.0, R + 0.3), b=(5.0, 6.2, 0.8), r=0.6)
    for x in (-3, 0, 3):
        m.add('box', 'stonedk', c=(x, 12.0, R + 1.1), b=(0.4, 6.0, 0.3))
    m.add('ell', 'ember', c=(0, 21.0, R + 0.4), r=(2.4, 2.8, 0.8))
    for s in (-1, 1):
        a = deg(30 * s); cx, cz = np.sin(a) * (R + 0.9), np.cos(a) * (R + 0.9)
        def rag(lp, ln):
            out = none_arr(len(lp)); out[(lp[:, 1] < -6) & ((lp[:, 0] * 1.4).astype(int) % 2 == 0)] = 'bannerdk'; return out
        m.add('box', 'banner', c=(cx, 38.0, cz), R=rot_y(a), b=(3.4, 9.0, 0.4), r=0.2, paint=rag)
        m.add('box', 'iron', c=(cx, 46.5, cz), R=rot_y(a), b=(3.8, 0.6, 0.7), r=0.2)
    return m, TOP + 1.6


KEEP_SC = 2.2


class Dark:
    """picklable wrapper: the foe model with its added dark parts (walkers)"""
    def __init__(self, key, fn):
        self.key, self.fn = key, fn
        self.__name__ = getattr(fn, '__name__', 'dark')

    def __call__(self, *a, **kw):
        return extras(self.key, self.fn(*a, **kw))


_ORIG = {}


class Spiked:
    """picklable wrapper: a tower model with the iron spike ring round its plinth (pickled by name: the original
    function is kept in _ORIG, which the forked render workers inherit)"""
    def __init__(self, name, fn):
        self.name = name
        _ORIG[name] = fn

    def __getstate__(self):
        return {'name': self.name}

    def __call__(self, *a, **kw):
        return spikes(_ORIG[self.name](*a, **kw))


def keep_model():
    return keep()[0]


FOES = list(DARK)
TOWER_ACCENT = {'ballista': {'iron': dict(base='#3a3e4c', spec=True)}, 'bell': {'roof': dict(base='#3a2a3a'), 'roofdk': dict(base='#241a26')},
                'mortar': {'brass': dict(base='#8a6a3a', spec=True)}, 'cds': {'cab': dict(base='#4a1e22'), 'cabdk': dict(base='#2e1418')}}


def patch():
    """swap the game models / palettes in build_game for the dark ones (only in this process and its workers)"""
    for k in FOES:
        if k in B.WALKERS:
            rig, fn, m, S = B.WALKERS[k]
            B.WALKERS[k] = (rig, Dark(k, fn), mats(k), S)
        elif k in B.FLYERS:
            fn, m, S, par = B.FLYERS[k]
            B.FLYERS[k] = (fn, mats(k), S, par)
        elif k in F5.ENEMIES:
            fn, m, air = F5.ENEMIES[k]
            F5.ENEMIES[k] = (fn, mats(k), air)
    for nm, attr in (('ballista', 'BALLISTA_MATS'), ('bell', 'BELL_MATS'), ('mortar', 'MORTAR_MATS'), ('coil', 'COIL_MATS'), ('cds', 'CDS_MATS')):
        setattr(T, attr, dark_mats(getattr(T, attr), TOWER_ACCENT.get(nm)))
        setattr(T, nm, Spiked(nm, getattr(T, nm)))
    for tk, (fn, m, yaw, top) in list(B.T6_TOWERS.items()):
        B.T6_TOWERS[tk] = (Spiked(tk, fn), dark_mats(m), yaw, top)


def keys_all():
    ks = []
    for k in FOES:
        ks.append(k)
        if k in F5.ENEMIES:
            ks.append(k + '_tell')
            if k == 'kilnback':
                ks.append('kilnback_open')
            if k == 'tollwing':
                ks.append('tollwing_loaded')
    for tw in ('ballista', 'bell', 'mortar', 'coil', 'cds', 'prism', 'spore', 'winch'):
        ks += [tw + s for s in B.LOOKS]
    return ks


def build_keep(OUT):
    S = 420; anchor = (0.5, 0.72)
    b = render(keep_model(), S, S, yaw=0.0, anchor=anchor, scale=KEEP_SC)
    arr = np.array(shade(b, A_MATS, 'painted'))
    im, w, h, (x0, y0) = B.sheet([[arr]], 1, 1)
    im.save(f'{OUT}/keep.png')
    deck = (50.0 + 1.6) * np.cos(ELEV) * KEEP_SC
    return dict(w=w, h=h, rows=1, cols=1, kind='still', foot=[S * anchor[0] - x0, S * anchor[1] - y0],
                pivot=[S * anchor[0] - x0, S * anchor[1] - y0 - deck])


if __name__ == '__main__':
    OUT = sys.argv[1]
    only = set(sys.argv[2].split(',')) if len(sys.argv) > 2 else None
    tmp = OUT + '/_src'
    os.makedirs(tmp, exist_ok=True)
    patch()
    keys = [k for k in keys_all() if only is None or k in only]
    meta = {}
    if keys:
        B.build(tmp, set(keys))
        src = json.load(open(f'{tmp}/meta.json'))
        for k in keys:
            shutil.copy(f'{tmp}/{k}.png', f'{OUT}/{k}_dk.png')
            meta[k + '_dk'] = src[k]
    if only is None or 'keep' in only:
        meta['keep'] = build_keep(OUT)
    old = f'{OUT}/meta.json'
    if os.path.exists(old):
        m0 = json.load(open(old)); m0.update(meta); meta = m0
    json.dump(meta, open(old, 'w'), indent=0, sort_keys=True, default=lambda o: o.item() if hasattr(o, 'item') else float(o))
    shutil.rmtree(tmp)
    print('dark atlases', len(meta))
