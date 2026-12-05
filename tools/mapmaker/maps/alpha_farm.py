"""Alpha concept: Mill Valley Farm. The cart track comes in from the east and keeps to the field edges: up
beside the fenced east field, west along the mill stream, down past the windmill and in through the farmyard gate."""
LANE = [(656, 300), (500, 300), (500, 96), (180, 96), (180, 188), (298, 188)]
STREAM = [(-10, 46), (120, 52), (260, 44), (400, 52), (540, 44), (650, 50)]
SPEC = dict(
    name='alpha_farm', title='Mill Valley Farm',
    lane=LANE, lane_round=28, core=(320, 188),
    ground='grass', variation=0.12, seed=31,
    layers=[
        dict(mat='meadow', shape=('ellipse', (90, 280), (70, 40)), warp=6),
        dict(mat='wheat', shape=('rect', 212, 236, 476, 330), warp=0.6),
        dict(mat='crops', shape=('rect', 532, 120, 636, 270), warp=0.6),
        dict(mat='wheat', shape=('rect', 532, 70, 636, 104), warp=0.6),
        dict(mat='water', shape=('path', STREAM, 20), warp=1.5),
        dict(mat='dirt', shape=('lane', 30), warp=1.4),
        dict(mat='planks_v', shape=('rect', 120, 30, 160, 70), warp=0) if False else dict(mat='dirt', shape=('circle', (320, 188), 1), warp=0),
        dict(mat='dirt', shape=('ellipse', (330, 188), (70, 44)), warp=3),
        dict(mat='mossrock', shape=('circle', (320, 188), 20), warp=0.6, level=0.3),
    ],
    props=[('fence', 226, 232), ('fence', 256, 232), ('fence', 286, 232), ('fence', 316, 232), ('fence', 346, 232), ('fence', 376, 232), ('fence', 406, 232), ('fence', 436, 232), ('fence', 462, 232),
           ('fence_v', 528, 130), ('fence_v', 528, 160), ('fence_v', 528, 190), ('fence_v', 528, 220), ('fence_v', 528, 250),
           ('windmill', 80, 190), ('haystack', 400, 150), ('haystack', 252, 150), ('barrel', 380, 222), ('crate', 270, 222), ('haystack', 600, 300),
           ('lamp', 150, 120), ('lamp', 470, 120), ('lamp', 470, 270), ('lamp', 210, 220), ('lamp', 560, 330), ('lamp', 330, 70),
           ('signpost', 610, 280), ('reeds0', 300, 30), ('reeds1', 470, 60)],
    scatter=[
        dict(keys=['tree0', 'tree1', 'bloomtree', 'tree2'], area=('rect', 0, 60, 140, 340), n=5, gap=40, lane_gap=26),
        dict(keys=['bush0', 'bush1', 'rosebush1', 'fern0', 'stump'], area=('all',), n=14, gap=30, lane_gap=24),
        dict(keys=['bigtree0', 'bigtree1'], area=('rect', 0, 0, 640, 26), n=8, gap=40),
    ],
)
