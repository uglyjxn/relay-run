"""The gates flood one low shelf at a time. The raised causeway stays open."""

LANE = [(-16,76),(193,76),(246,120),(246,171),(454,171),(520,226),(520,279),(418,279)]
CORE = (404,279)
WEST = ('poly',[(42,123),(175,118),(205,141),(204,214),(170,229),(49,220),(33,180)])
EAST = ('poly',[(281,204),(438,207),(484,233),(469,252),(427,247),(352,250),(307,286),(264,271)])
STREAM = [(327,-20),(331,77),(326,129),(327,177),(321,227),(312,281),(299,381)]
SIDE = [(41,215),(94,227),(185,229),(247,233),(320,243)]

def variant(west_flooded):
    flood, dry = (WEST,EAST) if west_flooded else (EAST,WEST)
    return dict(
        name='tidemill_floodway_'+('west' if west_flooded else 'east'), title='Tidemill Floodway',
        lane=LANE, lane_round=22, core=CORE, ground='grass',
        seed=166, saturation=.6, variation=.1, water_deep='#294c69', water_shallow='#568b99',
        layers=[
            dict(mat='meadow',shape=('ellipse',(91,287),(94,55)),warp=5),
            dict(mat='rock',shape=('poly',[(461,-15),(659,-15),(658,123),(550,127),(487,102)]),level=.7,warp=5),
            dict(mat='mud',shape=dry,warp=2),
            dict(mat='water',shape=flood,warp=2),
            dict(mat='flag',shape=('path',SIDE,23,14),warp=0),
            dict(mat='water',shape=('path',SIDE,13,14),warp=0),
            dict(mat='water',shape=('path',STREAM,25,11),warp=1),
            dict(mat='dirt',shape=('lane',28),warp=.6),
            dict(mat='planks',shape=('rect',304,157,349,185),warp=0),
            dict(mat='flag',shape=('circle',CORE,26),warp=.4),
        ],
        props=[
            ('windmill',537,91),('house0',76,274),('rail',327,153),
            ('rail',324,189),('lamp',124,50),('lamp',276,147),
            ('lamp',381,146),('lamp',558,233),('lamp',448,300),('lamp',187,102),
            ('reeds0',51,122),('reeds1',207,216),('reeds0',464,207),('boulder1',553,284),
            ('pine0',88,29),('tree1',558,161),('crate',213,275),
        ],
        sun=(-.65,-.74),night_tint=(.28,.34,.49),
    )

