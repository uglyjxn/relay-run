"""0.28 (ChatGPT concept, jan's go): A ruined monastery where surviving foundations define two firing courts."""

LANE = [(-16, 185), (130, 185), (130, 83), (435, 83), (435, 208),
        (547, 208), (546, 272), (336, 272)]
WALLS = [
    ('rect', -5, 116, 87, 131), ('rect', 0, 248, 101, 260),
    ('rect', 200, 125, 379, 137), ('rect', 200, 137, 212, 236),
    ('rect', 320, 201, 396, 212), ('rect', 383, 158, 396, 201),
    ('rect', 482, 34, 495, 149), ('rect', 495, 123, 615, 136),
    ('rect', 552, 319, 641, 332),
]

SPEC = dict(
    name='ashen_cloister', title='Ashen Cloister',
    lane=LANE, lane_round=21, core=(322, 272),
    ground='grass', seed=38, variation=0.10, saturation=0.57,
    layers=[
        dict(mat='gravel', shape=('rect', 11, 12, 627, 325), warp=6),
        dict(mat='grass', shape=('rect', 219, 148, 370, 222), warp=4),
        dict(mat='mossrock', shape=('rect', 486, 22, 621, 146), warp=3),
        dict(mat='mossrock', shape=('rect', 11, 18, 110, 108), warp=3),
        dict(mat='flag', shape=('rect', 232, 155, 366, 212), warp=0.5),
        dict(mat='flag', shape=('rect', 500, 33, 615, 112), warp=1),
        dict(mat='flag', shape=('rect', 16, 23, 106, 103), warp=1),
        dict(mat='gravel', shape=('lane', 52), warp=1.2),
        dict(mat='cobble', shape=('lane', 27), warp=0.7),
        dict(mat='tiles', shape=('circle', (322, 272), 37), warp=0.4),
    ] + [dict(mat='wall', shape=wall, warp=0.45, level=0.62) for wall in WALLS],
    props=[('pillar0', 107, 160), ('pillar1', 155, 165), ('pillar1', 180, 122),
           ('column', 216, 112), ('column', 363, 112), ('pillar2', 300, 225),
           ('pillar0', 362, 232), ('statue', 575, 78), ('pillar1', 595, 105),
           ('pillar2', 505, 110), ('pillar0', 448, 250), ('pillar1', 490, 247),
           ('lamp', 55, 215), ('lamp', 167, 61), ('lamp', 411, 116),
           ('lamp', 465, 195), ('lamp', 581, 248), ('lamp', 292, 290),
           ('bush0', 56, 57), ('bush1', 396, 43), ('bush0', 618, 278),
           ('rock1', 170, 272), ('boulder1', 241, 297)],
    sun=(-0.45, -0.8), night_tint=(0.30, 0.29, 0.44),
)

