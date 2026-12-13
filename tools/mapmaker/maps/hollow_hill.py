"""0.39 Last Stand: Hollow Hill, a cursed barrow hill at dusk. Ash and dead grass, a ring of broken standing stones,
graves, dead trees and braziers; the bastion (Black Keep, its own platform) stands on worn cobbles in the middle.
No lane: foes come from every edge (the lane here is a dummy off screen, the game makes radial lanes)."""
import math
RING = [(320 + 152 * math.cos(a / 8 * 2 * math.pi + 0.2), 182 + 112 * math.sin(a / 8 * 2 * math.pi + 0.2)) for a in range(8)]
SPEC = dict(
    name='hollow_hill', title='Hollow Hill',
    lane=[(-60, -60), (-50, -60)],
    core=(320, 182),
    ground='meadow', variation=0.16, seed=21, saturation=0.26,
    layers=[
        dict(mat='dirt', shape=('ellipse', (320, 186), (240, 160)), warp=12),
        dict(mat='meadow', shape=('ellipse', (180, 120), (60, 36)), warp=8),
        dict(mat='meadow', shape=('ellipse', (470, 260), (70, 34)), warp=8),
        dict(mat='cobble', shape=('ellipse', (320, 190), (96, 52)), warp=6),
            ],
    props=[('dpillar%d' % (i % 3), int(x), int(y)) for i, (x, y) in enumerate(RING)]
          + [('brazier', 250, 128), ('brazier', 390, 128), ('brazier', 250, 240), ('brazier', 390, 240),
             ('deadtree1', 24, 26), ('deadtree0', 612, 30), ('deadtree1', 22, 330), ('deadtree0', 616, 338), ('deadtree2', 80, 16),
             ('deadtree2', 566, 18), ('deadtree2', 596, 296), ('deadtree0', 48, 270),
             ('grave0', 84, 120), ('grave1', 100, 128), ('grave2', 70, 136), ('grave3', 560, 240), ('grave1', 578, 252),
             ('grave2', 470, 334), ('grave0', 180, 30), ('grave3', 440, 24),
             ('stakes0', 196, 300), ('stakes1', 452, 70), ('banner', 140, 60), ('banner', 520, 310)],
    scatter=[dict(keys=['dbush0', 'dbush1', 'rock0', 'rock1'], area=('rect', 0, 0, 640, 360), n=14, gap=60, lane_gap=0)],
    sun=(-0.55, -0.75), night_tint=(0.74, 0.68, 0.82),
)
