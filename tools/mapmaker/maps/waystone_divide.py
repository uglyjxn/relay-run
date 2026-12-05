"""Opposite entrances and a runner-only shortcut between lonely gatehouses."""

WEST = [(-16,93),(90,93),(146,123),(146,205),(222,251),(298,226),(313,205)]
EAST = [(656,267),(561,267),(505,227),(505,142),(422,97),(347,128),(327,173)]
CORE = (321,187)
WAYSTONES = [(96,156),(552,202)]
RADIUS = 25

SPEC = dict(
    name='waystone_divide',title='Waystone Divide',
    lane=WEST,lane_round=RADIUS,preview_secondary=EAST,core=CORE,
    ground='meadow',seed=196,saturation=.68,variation=.11,
    layers=[
        dict(mat='rock',shape=('poly',[(0,344),(-10,380),(647,380),(650,327),
                                       (512,303),(391,318),(271,295),(193,321),(98,298)]),level=.87,warp=4),
        dict(mat='rock',shape=('poly',[(-8,-15),(646,-15),(651,54),(549,55),(471,28),
                                       (367,49),(260,33),(167,49),(87,26),(-8,43)]),level=.72,warp=3),
        dict(mat='lawn',shape=('ellipse',CORE,(184,116)),warp=6),
        dict(mat='gravel',shape=('path',EAST,45,RADIUS),warp=.8),
        dict(mat='gravel',shape=('path',WEST,45,RADIUS),warp=.8),
        dict(mat='cobble',shape=('path',EAST,26,RADIUS),warp=.5),
        dict(mat='cobble',shape=('path',WEST,26,RADIUS),warp=.5),
        *[dict(mat='flag',shape=('circle',p,20),warp=.5) for p in WAYSTONES],
        dict(mat='mossrock',shape=('circle',CORE,30),warp=.5),
    ],
    no_build=[('circle',p,17) for p in WAYSTONES],
    props=[
        ('column',79,148),('column',107,144),('column',537,195),('column',564,189),
        ('lamp',202,213),('lamp',285,266),('lamp',422,123),('lamp',486,187),
        ('pillar1',266,177),('pillar0',382,203),('statue',327,75),
        ('pine0',61,245),('tree1',118,280),('pine0',586,75),('boulder1',185,149),
        ('boulder2',462,253),('pine0',596,153),('pillar2',241,105),
    ],
    lights=[dict(x=x,y=y-7,radius=58,energy=1.08,height=27,color='#80e1d7') for x,y in WAYSTONES],
    sun=(-.57,-.8),night_tint=(.28,.32,.49),
)


