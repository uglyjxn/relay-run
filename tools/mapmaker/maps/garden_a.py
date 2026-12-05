"""Royal Hedge Garden A: a formal garden. Foes come in through the garden gate in the west hedge wall.
The long reflecting pool blocks the way north and the fountain court is walled by a clipped hedge ring
with one gate on its east side, so the gravel path runs south, around the court and in by the east gate."""
HL = 0.65   # hedge height in levels (15.6 world units of face)


def hedge(x0, y0, x1, y1):
    return dict(mat='hedge', shape=('rect', x0, y0, x1, y1), warp=0.4, level=HL)


SPEC = dict(
    name='garden_a', title='Royal Hedge Garden A',
    lane=[(-16, 100), (118, 100), (118, 282), (452, 282), (452, 190), (342, 190)], lane_round=28,
    core=(320, 190),
    ground='lawn', saturation=0.82, variation=0.08, seed=5,
    layers=[
        # reflecting pool with a stone rim
        dict(mat='flag', shape=('rect', 168, 36, 548, 116), warp=0),
        dict(mat='water', shape=('rect', 176, 44, 540, 108), warp=0),
        # fountain court
        dict(mat='flag', shape=('circle', (320, 190), 42), warp=0),
        dict(mat='flowerbed', shape=('rect', 236, 140, 262, 166), warp=0.3),
        dict(mat='flowerbed', shape=('rect', 378, 140, 404, 166), warp=0.3),
        dict(mat='flowerbed', shape=('rect', 236, 214, 262, 222), warp=0.3),
        dict(mat='flowerbed', shape=('rect', 378, 214, 404, 222), warp=0.3),
        # flower beds on the lawns
        dict(mat='roses', shape=('ellipse', (176, 196), (22, 36)), warp=0.6),
        dict(mat='tulips', shape=('rect', 520, 150, 600, 164), warp=0.4),
        dict(mat='tulips', shape=('rect', 520, 214, 600, 228), warp=0.4),
        dict(mat='flowerbed', shape=('rect', 30, 300, 92, 314), warp=0.4),
        dict(mat='flowerbed', shape=('rect', 180, 304, 400, 314), warp=0.4),
        # the gravel path
        dict(mat='gravel', shape=('lane', 30), warp=0.5),
        dict(mat='gravel', shape=('path', [(452, 190), (520, 190), (604, 190)], 14), warp=0.5),
        # hedges: west wall with the gate, top wall, the court ring with its east gate, a low south border
        hedge(-4, 14, 10, 70), hedge(-4, 126, 10, 340),
        hedge(-4, 14, 644, 26),
        hedge(216, 122, 424, 134), hedge(216, 122, 228, 238), hedge(216, 226, 424, 238),
        hedge(412, 122, 424, 156), hedge(412, 214, 424, 238),
        hedge(630, 14, 644, 340),
    ],
    props=[('lamp', 96, 128), ('lamp', 150, 312), ('lamp', 300, 322), ('lamp', 476, 322), ('lamp', 486, 158), ('lamp', 486, 222),
           ('lamp', 150, 70), ('statue', 290, 168), ('statue', 350, 168),
           ('topiary_cone', 26, 78), ('topiary_cone', 26, 122), ('topiary_ball', 486, 250), ('topiary_ball', 600, 250),
           ('topiary_ball', 486, 130), ('topiary_ball', 600, 130), ('gazebo', 592, 92), ('bench', 560, 190), ('urn', 196, 140), ('urn', 196, 252),
           ('arbor', 60, 240), ('bloomtree', 60, 180), ('bloomtree', 560, 300), ('rosebush0', 250, 252), ('rosebush0', 390, 252),
           ('urn', 168, 40), ('urn', 548, 40)],
    scatter=[
        dict(keys=['rosebush0', 'rosebush1', 'rosebush2', 'bush0'], area=('rect', 20, 290, 620, 336), n=6, gap=40, lane_gap=24),
        dict(keys=['tree0', 'tree1', 'bloomtree'], area=('rect', 20, 120, 100, 330), n=3, gap=40, lane_gap=26),
    ],
    sun=(-0.55, -0.75), night_tint=(0.30, 0.32, 0.52),
)
