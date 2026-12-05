"""Two incoming roads. Between waves, a signal lever assigns a marked group."""


NORTH = [(-16,76),(263,76),(263,125),(172,125),(172,169),(298,169),(352,191),(549,191)]
SOUTH = [(-16,264),(122,264),(159,219),(298,219),(352,191),(549,191)]
CORE = (573,191)
CORNER = 22

def road(points, width):
    return ('path',points,width,CORNER)

def variant(signal_north):
    primary, secondary = (NORTH,SOUTH) if signal_north else (SOUTH,NORTH)
    active = (371,127) if signal_north else (370,222)
    idle = (370,222) if signal_north else (371,127)
    return dict(
        name='cinder_switchyard_'+('north' if signal_north else 'south'), title='Cinder Switchyard',
        lane=primary, lane_round=CORNER, preview_secondary=secondary, core=CORE,
        ground='mud', seed=104, saturation=.72, variation=.12,
        layers=[
            dict(mat='gravel',shape=('rect',15,22,619,307),warp=5),
            dict(mat='rock',shape=('rect',5,-20,643,24),level=.78,warp=3),
            dict(mat='mossrock',shape=('rect',179,136,283,187),warp=3),
            dict(mat='flag',shape=('rect',400,213,504,261),warp=1),
            dict(mat='flag',shape=('rect',36,111,97,197),warp=1),
            dict(mat='flag',shape=road(NORTH,46),warp=.7),
            dict(mat='flag',shape=road(SOUTH,46),warp=.7),
            dict(mat='dirt',shape=road(NORTH,26),warp=.6),
            dict(mat='dirt',shape=road(SOUTH,26),warp=.6),
            dict(mat='cobble',shape=('lane',26),warp=.6),
            dict(mat='tiles',shape=('circle',CORE,29),warp=.5),
        ],
        # The game applies its ordinary no-build lane clearance to both registered lanes.
        props=[
            ('barrel',52,134),('crate',77,141),('crate',48,151),('house1',62,185),
            ('boulder0',177,42),('boulder2',301,45),('rock0',313,282),
            ('barrel',445,240),('crate',469,237),('minelamp',505,224),
            ('minelamp',64,47),('minelamp',97,288),('minelamp',211,146),
            ('minelamp',256,190),('minelamp',537,161),('lamp',*active),('signpost',*idle),
        ],
        lights=[dict(x=active[0],y=active[1]-11,radius=62,energy=.65,height=26,color='#ffad67')],
        sun=(-.64,-.75), night_tint=(.29,.29,.43),
    )

