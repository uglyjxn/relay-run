"""Lush Cliffside B: a farmed mountainside. Stone retaining walls hold up three terraces of fields and
orchards; the cobbled farm road enters from the top right and can only drop a terrace where the wall
is cut for a ramp, so it switches back west, east, west to the shrine with the core. A stream runs
down a stone channel, under two stone bridges, and fills a pond beside the core."""
E1 = [(650, 110), (590, 113), (520, 109), (440, 113), (360, 110), (280, 114), (200, 109), (120, 112), (40, 110), (-10, 112)]
E2 = [(650, 212), (560, 208), (480, 213), (400, 209), (320, 213), (240, 209), (160, 213), (80, 208), (-10, 211)]
LEDGE1 = [(-10, -10), (650, -10)] + E1
LEDGE2 = [(-10, -10), (650, -10)] + E2
STREAM = [(252, -10), (248, 60), (256, 112), (250, 166), (256, 214), (232, 262)]
up = lambda pts, d: [(x, y - d) for x, y in pts]
SPEC = dict(
    name='cliff_b', title='Lush Cliffside B',
    lane=[(656, 64), (124, 64), (124, 166), (530, 166), (530, 270), (340, 270)], lane_round=34,
    core=(320, 270),
    ground='grass', vines=0.35, variation=0.10, seed=11,
    layers=[
        dict(mat='crops', shape=('rect', 290, 88, 640, 104), warp=0.3),
        dict(mat='crops', shape=('rect', 570, 120, 640, 204), warp=0.3),
        dict(mat='crops', shape=('rect', 570, 300, 640, 336), warp=0.3),
        dict(mat='crops', shape=('rect', 0, 120, 70, 204), warp=0.3),
        # stone caps on the retaining walls (their faces become dressed stone)
        dict(mat='flag', shape=('path', up(E1, 3), 6), warp=0),
        dict(mat='flag', shape=('path', up(E2, 3), 6), warp=0),
        dict(mat='flag', shape=('path', STREAM[:-1], 30), warp=0),
        dict(mat='water', shape=('path', STREAM, 20), warp=0),
        dict(mat='water', shape=('ellipse', (176, 292), (66, 34)), warp=3),
        dict(mat='cobble', shape=('lane', 30), warp=0.6),
        dict(mat='flag', shape=('rect', 232, 46, 270, 82), warp=0),
        dict(mat='flag', shape=('rect', 230, 148, 272, 184), warp=0),
        dict(mat='tiles', shape=('circle', (320, 272), 30), warp=0),
    ],
    levels=[
        dict(shape=('poly', LEDGE2), level=1, warp=0.25),
        dict(shape=('poly', LEDGE1), level=2, warp=0.25),
    ],
    ramps=[dict(rect=(106, 92, 142, 140), l0=2, l1=1), dict(rect=(512, 192, 548, 240), l0=1, l1=0)],
    props=[('rail', 251, 44), ('rail', 251, 84), ('rail', 251, 146), ('rail', 251, 186),
           ('lamp', 80, 90), ('lamp', 600, 40), ('lamp', 340, 192), ('lamp', 470, 140), ('lamp', 400, 300), ('lamp', 60, 250),
           ('signpost', 620, 90), ('barrel', 560, 40), ('crate', 576, 44)],
    scatter=[
        dict(keys=['bigtree0', 'bigtree1', 'bigtree2', 'pine0'], area=('rect', 0, 0, 640, 30), n=14, gap=28, lane_gap=26),
        dict(keys=['bloomtree', 'tree1'], area=('rect', 0, 230, 110, 340), n=3, gap=34, lane_gap=24),
        dict(keys=['bush0', 'bush1', 'fern0', 'rosebush1', 'rosebush2'], area=('all',), n=20, gap=26, lane_gap=24),
        dict(keys=['boulder0', 'rock0', 'rock1', 'stump'], area=('all',), n=6, gap=36, lane_gap=22),
    ],
    sun=(-0.55, -0.75), night_tint=(0.28, 0.32, 0.50),
)
