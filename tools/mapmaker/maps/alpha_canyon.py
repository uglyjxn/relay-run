"""Alpha concept: Red Canyon Oasis. The road is the floor of a winding canyon cut into red mesas: the walls
leave it no other way. It opens into a basin with a spring, palms and the core. Towers stand on the mesa tops."""
LANE = [(-16, 80), (140, 80), (140, 280), (470, 280), (470, 188), (342, 188)]
SPEC = dict(
    name='alpha_canyon', title='Red Canyon Oasis',
    lane=LANE, lane_round=34, core=(320, 188),
    ground='redrock', base_level=1, variation=0.10, seed=51, saturation=0.85,
    water_deep='#2a6a78', water_shallow='#6ab4b0',
    layers=[
        dict(mat='sand', shape=('lane', 84), warp=3, level=0),
        dict(mat='sand', shape=('ellipse', (320, 200), (78, 62)), warp=4, level=0),
        dict(mat='grass', shape=('ellipse', (286, 220), (44, 26)), warp=4, level=0),
        dict(mat='water', shape=('ellipse', (278, 224), (30, 14)), warp=2),
        dict(mat='dirt', shape=('lane', 30), warp=1.5),
        dict(mat='mossrock', shape=('circle', (320, 188), 20), warp=0.6, level=0.35),
    ],
    props=[('palm0', 250, 210), ('palm1', 312, 236), ('palm0', 256, 246), ('reeds0', 300, 214), ('cactus', 380, 236),
           ('lamp', 186, 120), ('lamp', 186, 250), ('lamp', 300, 304), ('lamp', 500, 300), ('lamp', 430, 220), ('lamp', 60, 110)],
    scatter=[
        dict(keys=['cactus', 'rock0', 'rock1', 'rock2', 'boulder0'], area=('all',), n=22, gap=32, lane_gap=30),
    ],
    night_tint=(0.30, 0.28, 0.50),
)
