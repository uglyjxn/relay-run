"""0.28 (ChatGPT concept, jan's go): An old slate excavation with one road down into its working pit."""

LANE = [(-16, 86), (466, 86), (548, 157), (502, 258), (212, 258),
        (178, 205), (281, 180)]

SPEC = dict(
    name='slate_quarry', title='Slate Quarry',
    lane=LANE, lane_round=29, core=(303, 180),
    ground='rock', base_level=1.1, seed=64, variation=0.11, saturation=0.63,
    layers=[
        dict(mat='gravel', shape=('poly', [(91, 135), (461, 129), (567, 171),
                                         (531, 302), (148, 302), (105, 235)]), level=0, warp=4),
        dict(mat='flag', shape=('rect', 376, 193, 471, 229), level=0.10, warp=0.7),
        dict(mat='mud', shape=('ellipse', (298, 26), (174, 27)), warp=8),
        dict(mat='mud', shape=('ellipse', (390, 345), (197, 36)), warp=8),
        dict(mat='gravel', shape=('path', LANE[:3], 59), warp=1.8),
        dict(mat='dirt', shape=('lane', 28), warp=0.8),
        dict(mat='flag', shape=('circle', (303, 180), 34), level=0, warp=0.2),
    ],
    ramps=[dict(rect=(505, 117, 567, 173), l0=1.1, l1=0)],
    props=[('minelamp', 74, 112), ('minelamp', 251, 111), ('minelamp', 462, 117),
           ('minelamp', 553, 229), ('minelamp', 375, 287), ('minelamp', 143, 226),
           ('minelamp', 322, 207), ('barrel', 441, 219), ('crate', 460, 226),
           ('boulder0', 87, 293), ('boulder1', 592, 193), ('boulder2', 401, 155),
           ('signpost', 52, 63), ('rock0', 145, 148), ('rock1', 208, 43), ('rock2', 390, 40)],
    sun=(-0.6, -0.75), night_tint=(0.28, 0.31, 0.44),
)

