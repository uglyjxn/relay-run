"""Lush Cliffside A: a green mountainside in three terraces. The road can only go down where the ledges
are broken, so it switches back: east along the top terrace, down the east ramp, west along the middle
terrace, down the west ramp, east to the core on the valley floor. A mountain stream crosses both upper
roads under little bridges, falls over both ledges and ends in a pond beside the core."""
LEDGE1 = [(-10, -10), (650, -10), (650, 110), (590, 114), (520, 108), (440, 113), (360, 110), (280, 114), (200, 109), (120, 113), (40, 110), (-10, 112)]
LEDGE2 = [(-10, -10), (650, -10), (650, 212), (560, 208), (480, 213), (400, 209), (320, 214), (240, 209), (160, 213), (80, 208), (-10, 211)]
STREAM = [(398, -10), (402, 40), (392, 90), (396, 140), (388, 190), (392, 236), (420, 268)]
SPEC = dict(
    name='cliff_a', title='Lush Cliffside A',
    lane=[(-16, 64), (516, 64), (516, 166), (110, 166), (110, 270), (300, 270)], lane_round=34,
    core=(320, 270),
    ground='grass', vines=0.55, variation=0.12, seed=3,
    layers=[
        dict(mat='meadow', shape=('ellipse', (560, 300), (90, 50)), warp=6),
        dict(mat='meadow', shape=('ellipse', (60, 150), (70, 40)), warp=6),
        dict(mat='meadow', shape=('ellipse', (250, 34), (90, 22)), warp=6),
        dict(mat='water', shape=('path', STREAM, 22, 30), warp=1.5),
        dict(mat='water', shape=('ellipse', (440, 290), (62, 38)), warp=3),
        dict(mat='dirt', shape=('lane', 30), warp=1.2),
        dict(mat='planks_v', shape=('rect', 378, 48, 414, 80), warp=0),
        dict(mat='planks_v', shape=('rect', 372, 150, 410, 182), warp=0),
        dict(mat='mossrock', shape=('circle', (320, 268), 24), warp=0.8, level=0.35),
    ],
    levels=[
        dict(shape=('poly', LEDGE2), level=1, warp=1.2),
        dict(shape=('poly', LEDGE1), level=2, warp=1.2),
    ],
    ramps=[dict(rect=(498, 92, 534, 140), l0=2, l1=1), dict(rect=(92, 192, 128, 240), l0=1, l1=0)],
    props=[('rail', 396, 46), ('rail', 396, 84), ('rail', 391, 148), ('rail', 391, 186),
           ('minelamp', 60, 92), ('minelamp', 560, 92), ('minelamp', 250, 196), ('minelamp', 480, 196), ('minelamp', 200, 300),
           ('signpost', 20, 90), ('bigtree0', 600, 330), ('bigtree1', 30, 330)],
    scatter=[
        dict(keys=['bigtree0', 'bigtree1', 'bigtree2', 'pine0'], area=('rect', 0, 0, 640, 30), n=16, gap=26, lane_gap=26),
        dict(keys=['tree0', 'tree1', 'tree2', 'bush0', 'bush1', 'fern0'], area=('rect', 560, 120, 640, 210), n=5, gap=22),
        dict(keys=['bush0', 'bush1', 'bush2', 'fern0', 'fern1', 'rosebush1'], area=('all',), n=26, gap=24, lane_gap=24),
        dict(keys=['boulder0', 'boulder1', 'rock0', 'rock1', 'rock2', 'stump'], area=('all',), n=10, gap=30, lane_gap=22),
        dict(keys=['tree1', 'tree2', 'bloomtree'], area=('rect', 0, 300, 640, 360), n=6, gap=40, lane_gap=24),
    ],
    sun=(-0.55, -0.75), night_tint=(0.28, 0.32, 0.50),
)
