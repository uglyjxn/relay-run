"""Royal Hedge Garden B: a hedge maze. Foes come in through the south-west gate; the maze walls let
the path go only north along the west alley, east along the north alley past the long rose beds,
then south and in through the east gate of the fountain court. The rooms between the walls are lawns
(build ground), a rose room and a lily pond."""
HL = 0.65


def hedge(x0, y0, x1, y1):
    return dict(mat='hedge', shape=('rect', x0, y0, x1, y1), warp=0.4, level=HL)


SPEC = dict(
    name='garden_b', title='Royal Hedge Garden B',
    lane=[(-16, 292), (150, 292), (150, 90), (462, 90), (462, 190), (342, 190)], lane_round=28,
    core=(320, 190),
    ground='lawn', saturation=0.82, variation=0.08, seed=7,
    layers=[
        dict(mat='flag', shape=('circle', (320, 190), 40), warp=0),
        dict(mat='roses', shape=('rect', 236, 142, 262, 160), warp=0.3),
        dict(mat='roses', shape=('rect', 378, 142, 404, 160), warp=0.3),
        dict(mat='tulips', shape=('rect', 236, 220, 262, 230), warp=0.3),
        dict(mat='tulips', shape=('rect', 378, 220, 404, 230), warp=0.3),
        # the rose room (east) and the lily pond room (south-west of the court)
        dict(mat='roses', shape=('ellipse', (572, 150), (40, 16)), warp=0.6),
        dict(mat='roses', shape=('ellipse', (572, 250), (40, 16)), warp=0.6),
        dict(mat='flag', shape=('ellipse', (300, 300), (58, 26)), warp=0),
        dict(mat='water', shape=('ellipse', (300, 300), (52, 21)), warp=0),
        dict(mat='flowerbed', shape=('rect', 196, 40, 420, 52), warp=0.4),
        dict(mat='gravel', shape=('lane', 30), warp=0.5),
        # maze walls
        hedge(-4, 14, 644, 26), hedge(-4, 14, 10, 262), hedge(-4, 318, 10, 340), hedge(630, 14, 644, 340),
        hedge(184, 126, 196, 340),
        hedge(216, 124, 424, 136), hedge(216, 124, 228, 252), hedge(216, 240, 424, 252),
        hedge(412, 124, 424, 156), hedge(412, 212, 424, 252),
        hedge(496, 60, 508, 330),
        hedge(40, 40, 116, 52), hedge(40, 40, 52, 200),
    ],
    props=[('lamp', 120, 316), ('lamp', 120, 130), ('lamp', 300, 120), ('lamp', 430, 62), ('lamp', 486, 160), ('lamp', 486, 230),
           ('lamp', 180, 62), ('statue', 290, 168), ('statue', 350, 168), ('gazebo', 572, 70),
           ('topiary_cone', 26, 274), ('topiary_cone', 26, 310), ('topiary_ball', 530, 200), ('topiary_ball', 612, 200),
           ('bench', 572, 300), ('urn', 520, 110), ('urn', 620, 110), ('arbor', 90, 170), ('bloomtree', 80, 90), ('bloomtree', 350, 320),
           ('rosebush0', 250, 268), ('rosebush2', 390, 268), ('urn', 230, 310), ('urn', 370, 310)],
    scatter=[
        dict(keys=['topiary_ball', 'rosebush0', 'rosebush1', 'bush0'], area=('rect', 60, 200, 176, 260), n=3, gap=40, lane_gap=24),
    ],
    sun=(-0.55, -0.75), night_tint=(0.30, 0.32, 0.52),
)
