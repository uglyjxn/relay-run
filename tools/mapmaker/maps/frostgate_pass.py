"""0.28 (ChatGPT concept, jan's go): a milder working road cuts diagonally across a snowbound mountain pass."""

LANE = [(656, 75), (506, 75), (426, 139), (333, 143), (245, 215),
        (155, 224), (84, 267), (143, 291), (226, 288)]
NORTH_ROCK = [(-20,-20), (466,-20), (462,32), (417,83), (265,113),
              (186,170), (109,168), (-20,228)]
SOUTH_ROCK = [(664,110), (578,118), (539,157), (460,206), (376,214),
              (320,269), (321,380), (664,380)]

SPEC = dict(
    name='frostgate_pass', title='Frostgate Pass',
    lane=LANE, lane_round=24, core=(248, 288),
    ground='drift', seed=84, variation=0.10, saturation=0.67,
    layers=[
        dict(mat='rock', shape=('poly', NORTH_ROCK), warp=4, level=0.75),
        dict(mat='rock', shape=('poly', SOUTH_ROCK), warp=4, level=1.05),
        dict(mat='drift', shape=('poly', [(-18,-18), (449,-18), (444,28), (405,67), (263,94), (177,151), (106,150), (-18,207)]), warp=6),
        dict(mat='drift', shape=('poly', [(659,129), (588,133), (555,169), (468,227), (388,235), (340,280), (345,379), (660,379)]), warp=6),
        dict(mat='gravel', shape=('lane', 35), warp=2.2),
        dict(mat='dirt', shape=('lane', 23), warp=0.8),
        dict(mat='flag', shape=('circle', (248, 288), 27), warp=0.7),
    ],
    props=[('pine0', 33, 79), ('pine0', 130, 113), ('pine0', 359, 54),
           ('pine0', 598, 253), ('pine0', 529, 292), ('pine0', 414, 282),
           ('pine0', 38, 315), ('boulder0', 48, 225), ('boulder1', 367, 206),
           ('boulder2', 450, 41), ('rock1', 311, 205),
           ('lamp', 578, 102), ('lamp', 476, 130), ('lamp', 318, 113),
           ('lamp', 179, 196), ('lamp', 49, 268), ('lamp', 264, 260),
           ('barrel', 266, 318), ('signpost', 608, 52)],
    sun=(-0.48, -0.8), night_tint=(0.25, 0.32, 0.50),
)


