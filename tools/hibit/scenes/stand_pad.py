"""0.44 (jan 2026-12-15): Last Stand zooms out 25% ("it feels cramped", pixel size must stay the same for map and units),
so every floor is drawn bigger: the old 854 x 480 scene sits in the middle of a 1068 x 600 canvas (PX, PY art px of new
ground on each side = world view -80.25..720.75 x -45..405). pad(g) shifts the ground layers, roads and items, runs the
roads out to the new edges and scatters props of the map's own kinds into the new border (never on a road). It also
writes the road mask (HB_ROAD=path, white = road / plaza) and an all-ground water mask (HB_WALK=path) when asked."""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw

PX, PY = 107, 60


def _shift_shape(sh, W, H):
    k = sh[0]
    if k == 'rect':
        x, y, w, h = sh[1:5]
        if x <= 0 and y <= 0 and w >= W and h >= H:       # the full-canvas base layer grows with the canvas
            return ('rect', 0, 0, W + 2 * PX, H + 2 * PY)
        return ('rect', x + PX, y + PY, w, h)
    if k == 'ellipse':
        (cx, cy), r = sh[1], sh[2]
        return ('ellipse', (cx + PX, cy + PY), r)
    if k == 'path':
        pts = [(x + PX, y + PY) for x, y in sh[1]]
        # a road that ran off the old canvas runs on past the new edge
        for end in (0, -1):
            x, y = sh[1][end]
            if x < 0 or y < 0 or x > W or y > H:
                nb = sh[1][1] if end == 0 else sh[1][-2]
                dx, dy = x - nb[0], y - nb[1]
                d = math.hypot(dx, dy) or 1.0
                ext = max(PX, PY) * 1.8
                p = pts[end]
                pts[end] = (p[0] + dx / d * ext, p[1] + dy / d * ext)
        return ('path', pts, sh[2])
    return sh


def roads(g):
    """The road polylines (with half widths) of the padded ground spec."""
    out = []
    for L in g['GROUND2']['layers']:
        sh = L['shape']
        if sh[0] == 'path':
            out.append((sh[1], sh[2] * 0.5))
    return out


def _seg_dist(p, a, b):
    ax, ay = a; bx, by = b; px, py = p
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy or 1.0)))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


def pad(g, fill, seed=5, step=44, gap=40, road_gap=30, density=0.8):
    """g = the scene module's globals. fill = [(kind, weight, radius)] for the border scatter."""
    W, H = g['W'], g['H']
    G = dict(g['GROUND2'])
    G['size'] = (W + 2 * PX, H + 2 * PY)
    G['layers'] = [dict(L, shape=_shift_shape(L['shape'], W, H)) for L in G['layers']]
    for k in ('calm',):
        if k in G:
            G[k] = (G[k][0] + PX, G[k][1] + PY)
    if 'plaza' in G:
        G['plaza'] = (G['plaza'][0] + PX, G['plaza'][1] + PY) + tuple(G['plaza'][2:])
    g['GROUND2'] = G
    items = []
    for it in g['ITEMS']:
        items.append((it[0], it[1] + PX, it[2] + PY) + tuple(it[3:]))
    g['LIGHTS'] = [dict(L, x=L['x'] + PX, y=L['y'] + PY) for L in g.get('LIGHTS', [])]
    for k in ('KX', 'KY', 'CX', 'CY'):
        if k in g:
            g[k] = g[k] + (PX if k.endswith('X') else PY)
    rd = roads(g)
    rng = random.Random(seed)
    taken = [(it[1], it[2]) for it in items]
    kinds = [f[0] for f in fill]
    weights = [f[1] for f in fill]
    rad = {f[0]: f[2] for f in fill}
    NW, NH = G['size']
    for gy in range(-step // 2, NH + step, step):
        for gx in range(-step // 2, NW + step, step):
            x = gx + rng.uniform(-step * 0.45, step * 0.45)
            y = gy + rng.uniform(-step * 0.45, step * 0.45)
            inner = PX - 4 < x < PX + W + 4 and PY - 4 < y < PY + H + 4
            if inner or rng.random() > density:
                continue
            k = rng.choices(kinds, weights)[0]
            r = rad[k]
            if any(_seg_dist((x, y), a, b) < hw + road_gap + r for pts, hw in rd for a, b in zip(pts, pts[1:])):
                continue
            if any(math.hypot(x - tx, y - ty) < gap + r for tx, ty in taken):
                continue
            taken.append((x, y))
            items.append((k, int(x), int(y)) + ((dict(flip=True),) if rng.random() < 0.5 else ()))
    g['ITEMS'] = items
    g['W'], g['H'] = NW, NH
    _masks(g, rd)


def _masks(g, rd):
    NW, NH = g['GROUND2']['size']
    if os.environ.get('HB_ROAD'):
        m = Image.new('L', (NW, NH), 0)
        d = ImageDraw.Draw(m)
        for L in g['GROUND2']['layers']:
            sh = L['shape']
            if L['mat'] in ('dirt', 'road', 'plaza', 'cobble') and sh[0] == 'path':
                hw = sh[2] * 0.5
                for a, b in zip(sh[1], sh[1][1:]):
                    d.line([a, b], fill=255, width=int(hw * 2))
                for p in sh[1]:
                    d.ellipse([p[0] - hw, p[1] - hw, p[0] + hw, p[1] + hw], fill=255)
            elif L['mat'] in ('dirt', 'road', 'plaza', 'cobble') and sh[0] == 'ellipse':
                (cx, cy), (rx, ry) = sh[1], sh[2]
                d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=255)
        m.save(os.environ['HB_ROAD'])
    if os.environ.get('HB_WALK') and not g.get('HAS_WATER'):
        Image.new('L', (NW, NH), 255).save(os.environ['HB_WALK'])
