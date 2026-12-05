"""Alpha concept: Lakeside Isle. The core stands on a little island in a lake. The north shore is a cliff,
so the old road follows the west and south shores and crosses to the island on the only bridge, from the east."""
LANE = [(-16, 96), (120, 96), (120, 282), (452, 282), (452, 190), (342, 190)]
CLIFF = [(150, -10), (650, -10), (650, 102), (600, 98), (540, 104), (480, 99), (420, 103), (360, 98), (300, 102), (240, 97), (186, 103), (150, 100)]
SPEC = dict(
    name='alpha_lake', title='Lakeside Isle',
    lane=LANE, lane_round=28, core=(320, 190),
    ground='grass', vines=0.5, variation=0.12, seed=21,
    water_deep='#2a5470', water_shallow='#6aa6a8',
    layers=[
        dict(mat='meadow', shape=('ellipse', (60, 220), (60, 60)), warp=6),
        dict(mat='meadow', shape=('ellipse', (560, 320), (90, 30)), warp=6),
        dict(mat='water', shape=('ellipse', (300, 186), (130, 70)), warp=3),
        dict(mat='water', shape=('poly', [(160, 120), (440, 120), (440, 140), (160, 140)]), warp=3),
        dict(mat='grass', shape=('circle', (322, 190), 38), warp=2),
        dict(mat='dirt', shape=('lane', 30), warp=1.2),
        dict(mat='planks_v', shape=('rect', 352, 175, 436, 205), warp=0),
        dict(mat='mossrock', shape=('circle', (320, 188), 22), warp=0.8, level=0.35),
    ],
    levels=[dict(shape=('poly', CLIFF), level=1, warp=1.0)],
    props=[('rail', 370, 172), ('rail', 404, 172), ('rail', 370, 208), ('rail', 404, 208),
           ('lamp', 92, 126), ('lamp', 150, 300), ('lamp', 300, 308), ('lamp', 476, 310), ('lamp', 478, 168), ('lamp', 220, 70), ('lamp', 520, 70),
           ('pillar0', 296, 166), ('column', 346, 166), ('pillar1', 292, 214),
           ('lily', 210, 160), ('lily', 400, 236), ('lily', 250, 238), ('reeds0', 178, 200), ('reeds1', 420, 150), ('reeds0', 240, 254), ('reeds1', 380, 252),
           ('signpost', 30, 124)],
    scatter=[
        dict(keys=['bigtree0', 'bigtree1', 'pine0', 'bigtree2'], area=('rect', 160, 0, 640, 40), n=12, gap=30),
        dict(keys=['tree0', 'tree1', 'tree2'], area=('rect', 0, 0, 120, 70), n=3, gap=30),
        dict(keys=['bush0', 'bush1', 'fern0', 'rosebush1', 'boulder0', 'rock0'], area=('all',), n=18, gap=28, lane_gap=24),
        dict(keys=['tree1', 'bloomtree', 'tree0'], area=('rect', 0, 300, 640, 360), n=6, gap=46, lane_gap=24),
    ],
)
