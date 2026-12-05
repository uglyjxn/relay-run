"""Alpha concept: Forest Ruins. An overgrown old road through a mossy forest. The ruined town wall still
rings the shrine; its only open breach is on the east side, so the road runs north along the west alley,
east along the wall and in through the breach. Rubble blocks the other gaps."""
LANE = [(-16, 290), (150, 290), (150, 92), (462, 92), (462, 190), (342, 190)]
WL = 0.9


def wall(x0, y0, x1, y1):
    return dict(mat='wall', shape=('rect', x0, y0, x1, y1), warp=0.5, level=WL)


SPEC = dict(
    name='alpha_ruins', title='Forest Ruins',
    lane=LANE, lane_round=28, core=(320, 190),
    ground='grass', vines=0.6, variation=0.14, seed=41,
    layers=[
        dict(mat='meadow', shape=('ellipse', (560, 280), (80, 50)), warp=8),
        dict(mat='dirt', shape=('ellipse', (60, 160), (60, 70)), warp=10),
        dict(mat='flag', shape=('rect', 226, 142, 414, 236), warp=2),
        dict(mat='grass', shape=('ellipse', (250, 222), (30, 14)), warp=4, keep=['flag']),
        dict(mat='grass', shape=('ellipse', (390, 156), (24, 10)), warp=4, keep=['flag']),
        dict(mat='cobble', shape=('lane', 30), warp=1.0),
        dict(mat='grass', shape=('ellipse', (150, 200), (18, 30)), warp=6, keep=['cobble']),
        dict(mat='grass', shape=('ellipse', (300, 92), (40, 10)), warp=6, keep=['cobble']),
        wall(210, 128, 430, 140), wall(210, 128, 222, 252), wall(210, 240, 430, 252),
        wall(418, 128, 430, 150), wall(418, 214, 430, 252),
        dict(mat='grass', shape=('rect', 280, 120, 302, 145), warp=0, level=0),
        dict(mat='mossrock', shape=('circle', (320, 190), 22), warp=0.6, level=0.35),
    ],
    props=[('pillar0', 268, 164), ('pillar1', 372, 164), ('column', 268, 220), ('pillar2', 372, 220),
           ('boulder0', 290, 136), ('rock1', 300, 142), ('boulder1', 216, 196),
           ('lamp', 120, 130), ('lamp', 120, 250), ('lamp', 300, 66), ('lamp', 490, 130), ('lamp', 490, 240), ('lamp', 230, 300),
           ('stump', 560, 200), ('signpost', 30, 318)],
    scatter=[
        dict(keys=['bigtree0', 'bigtree1', 'bigtree2', 'pine0'], area=('union', [('rect', 0, 0, 640, 40), ('rect', 0, 0, 100, 250), ('rect', 520, 0, 640, 360)]), n=22, gap=30, lane_gap=26),
        dict(keys=['fern0', 'fern1', 'bush0', 'bush1', 'boulder2', 'rock0', 'stump'], area=('all',), n=26, gap=24, lane_gap=24),
        dict(keys=['tree0', 'tree1', 'bigtree0'], area=('rect', 180, 270, 520, 360), n=5, gap=40, lane_gap=24),
    ],
)
