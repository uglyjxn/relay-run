"""0.33 mock-ups (jan 2026-12-06): the first four runners redesigned so each carries a visible part of its tower, and
all eight runners share one palette system (see PAL8). Three looks per runner (A/B/C), not in the game yet.

Shared palette (taken from the 0.32 runners in models7.COMMON so all eight sit together):
  void face #231C31 with glowing eyes, boots #484456, trousers #5C5969, gloves #B28A65, gold trim #D2A25C.
  Each runner then gets ONE main hue in two shades (main / light) plus one accent taken from its tower.
  Chuddy crimson (Ballista fletching) + wood, Kestrel copper (Coil winding) + cyan arcs, Lamplighter bell blue (Bell roof)
  + bronze, Warden iron (Mortar barrel) + brass. 0.32: Vesper violet, Bracken moss, Rook teal, Latch brick."""
import numpy as np
from sdf import Model, rot_x, rot_y, rot_z, deg
from models import spot, sph_dir, flat_feather
from models2 import glow, none_arr, legs_boots, human_face, WHITE
import anim

COMMON8 = {
    'void': dict(base='#231C31', spread=.52), 'skin': dict(base='#231C31', spread=.52), 'blush': dict(base='#231C31', spread=.52),
    'mouth': dict(base='#231C31', spread=.52), 'boot': dict(base='#484456'), 'sole': dict(base='#332f3e'),
    'pants': dict(base='#5C5969'), 'glove': dict(base='#B28A65'), 'trim': dict(base='#D2A25C', spec=True),
    'eyehi': dict(ramp=WHITE('#fffbe8'), emit=True),
}

# ----------------------------------------------------------------------------------------------------------- CHUDDY
CHUDDY8 = dict(COMMON8,
    hat=dict(base='#B4474A'), hatband=dict(base='#E9D3AE'), pom=dict(base='#F0E6D8', spread=.7),
    coat=dict(base='#8E3B45'), coattrim=dict(base='#D2A25C'), scarf=dict(base='#D2A25C'),
    hair=dict(base='#231C31', spread=.52),
    bag=dict(base='#A8703E'), strap=dict(base='#6E4428'), buckle=dict(base='#E0B65A', spec=True),
    wood=dict(base='#A8703E'), wooddk=dict(base='#6E4428'), string=dict(ramp=WHITE('#efe6cf')),
    bolt=dict(base='#C8A070'), tip=dict(base='#c8ccd6', spec=True), fletch=dict(base='#C8413E'), iron=dict(base='#59607a', spec=True),
    eye=dict(ramp=glow('#8a5a10', '#ffc94a', '#ffe07a', '#fff4c0'), emit=True),
)


def _chuddy_body(m, hat=True, pom=True):
    for s in (-1, 1):
        x = 3.6 * s
        m.add('ell', 'boot', c=(x, 2.4, 1.0), r=(3.3, 2.6, 4.2), k=0)
        m.add('ell', 'sole', c=(x, 0.6, 1.0), r=(3.4, 0.9, 4.3), k=0.6)
        m.add('cap', 'pants', a=(x, 4.5, 0.0), b=(x * 0.8, 10.5, 0.0), ra=2.5, rb=3.0, k=1.0)
    def coat_paint(lp, ln):
        out = none_arr(len(lp))
        out[(np.abs(lp[:, 0]) < 0.9) & (lp[:, 2] > 2) & (lp[:, 1] < 6)] = 'coattrim'
        out[(lp[:, 1] < -6.3)] = 'coattrim'
        band = lp[:, 1] - (-0.9 * lp[:, 0] + 1.0)
        out[(np.abs(band) < 1.3) & (lp[:, 2] > -1)] = 'strap'
        out[(np.abs(band) < 1.3) & (lp[:, 2] > 3) & (np.abs(lp[:, 0] - 1.2) < 1.2)] = 'buckle'
        return out
    m.add('ell', 'coat', c=(0, 15.5, 0), r=(7.6, 7.6, 6.2), k=2.0, paint=coat_paint)
    m.add('ell', 'coat', c=(0, 11.5, 0), r=(8.2, 3.2, 6.6), k=2.5)
    for s in (-1, 1):
        sh = np.array([7.0 * s, 19.0, 0.0]); hand = np.array([10.0 * s, 11.0, 2.4])
        m.add('cap', 'coat', a=sh, b=hand + np.array([-0.3 * s, 2.0, -0.5]), ra=2.8, rb=2.6, k=0.6)
        m.add('cyl', 'coattrim', c=hand + np.array([-0.3 * s, 2.0, -0.4]), R=rot_z(deg(-20 * s)), h=0.8, r=2.7, rr=0.5, k=0)
        m.add('sph', 'glove', c=hand, r=2.3, k=0)
    m.add('tor', 'scarf', c=(0, 21.8, 0.2), R=rot_x(deg(-8)), k=0, r=2.4); m.prims[-1].p['R'] = 5.4
    m.add('cap', 'scarf', a=(-2.5, 21.5, -5.2), b=(-4.5, 13.5, -7.5), ra=2.0, rb=1.6, k=1.2)
    def face(lp, ln):
        out = none_arr(len(lp))
        for s in (-1, 1):
            e = spot(lp, 22 * s, -1, 10, sx=0.95, sy=0.7)
            out[e] = 'eye'
            out[spot(lp, 22 * s - 2.0, 0, 3.2) & e] = 'eyehi'
        return out
    m.add('sph', 'void', c=(0, 29.5, 0.6), r=9.0, k=1.0, paint=face)
    m.add('ell', 'scarf', c=(0, 25.8, 3.4), R=rot_x(deg(-10)), r=(8.0, 3.6, 6.4), k=0.8)
    if hat:
        m.add('ell', 'hat', c=(0, 33.4, -0.6), R=rot_x(deg(-10)), r=(9.8, 8.0, 9.6), k=0)
        m.add('tor', 'hatband', c=(0, 31.4, 0.0), R=rot_x(deg(-10)), k=0, r=2.1); m.prims[-1].p['R'] = 8.4
        if pom:
            m.add('sph', 'pom', c=(0.0, 41.8, -3.0), r=3.3, k=0.3)
    return m


def _bolt(m, a, b, ra=0.8, fl=True):
    a = np.asarray(a, float); b = np.asarray(b, float); d = (b - a) / np.linalg.norm(b - a)
    m.add('cap', 'bolt', a=tuple(a), b=tuple(b), ra=ra)
    m.add('cap', 'tip', a=tuple(b - d * 1.0), b=tuple(b + d * 3.2), ra=ra * 1.9, rb=0.2)
    if fl:
        side = np.cross(d, (0, 0, 1.0)) if abs(d[2]) < .9 else np.array((1.0, 0, 0))
        side /= np.linalg.norm(side)
        for s in (-1, 1):
            m.add('cap', 'fletch', a=tuple(a + d * 0.6 + side * s * 0.4), b=tuple(a + d * 2.8 + side * s * 1.6), ra=0.55, rb=0.3)


def chuddy_a():
    """A 'Bolt beanie': a ballista bolt rammed through the beanie (tip out one side, red fletching the other)
    instead of the pompom, and a little quiver of bolts on the back"""
    m = Model(); _chuddy_body(m, pom=False)
    _bolt(m, (-14.0, 37.6, 1.0), (11.0, 39.0, 0.4), ra=1.0)
    m.add('cap', 'wooddk', a=(-2.0, 10.5, -6.6), b=(3.4, 21.0, -7.0), ra=2.4, rb=2.6)      # quiver
    m.add('tor', 'trim', c=(3.4, 20.8, -7.0), R=rot_z(deg(-27)), r=.5).p['R'] = 2.4
    for dx in (-1.0, 0.6, 2.0):
        m.add('cap', 'bolt', a=(3.4 + dx * .5, 20.0, -7.0), b=(4.6 + dx, 25.5, -7.4), ra=.45)
        m.add('box', 'fletch', c=(4.6 + dx, 25.6, -7.4), R=rot_z(deg(-27)), b=(.7, 1.3, .3), r=.15)
    return m


def chuddy_b():
    """B 'Bow pack': a small ballista bow on the back (wooden limbs over both shoulders, brass caps, string)
    with a loaded bolt pointing up past the head; beanie and pompom stay"""
    m = Model(); _chuddy_body(m)
    m.add('box', 'wooddk', c=(0, 16.0, -7.4), b=(2.2, 6.4, 1.6), r=.6)                       # stock on the back
    c = np.array((0, 22.0, -8.4))
    for s in (-1, 1):
        tipp = np.array((13.0 * s, 25.5, -6.0))
        m.add('cap', 'wood', a=tuple(c), b=tuple(tipp), ra=1.7, rb=1.0)
        m.add('sph', 'trim', c=tuple(tipp), r=1.2)
        m.add('cap', 'string', a=tuple(tipp), b=(0, 14.0, -9.2), ra=.35)
    m.add('cyl', 'trim', c=tuple(c), R=rot_x(deg(90)), h=1.0, r=2.2, rr=.3)
    _bolt(m, (0, 13.0, -9.6), (0, 36.5, -9.6), ra=.75)
    return m


def chuddy_c():
    """C 'Siege cap': the beanie becomes a crimson cap with the ballista's bow arms as a crest (curved limbs like horns,
    string between them) and a brass sight on the brow"""
    m = Model(); _chuddy_body(m, pom=False)
    m.add('cyl', 'iron', c=(0, 38.6, -1.2), R=rot_x(deg(-10)), h=1.2, r=4.2, rr=.4)          # turntable on the crown
    for s in (-1, 1):
        a = np.array((2.2 * s, 39.6, -1.0)); mid = np.array((8.5 * s, 42.0, -.4)); tipp = np.array((12.5 * s, 46.5, -2.5))
        m.add('cap', 'wood', a=tuple(a), b=tuple(mid), ra=1.7, rb=1.3)
        m.add('cap', 'wood', a=tuple(mid), b=tuple(tipp), ra=1.3, rb=.9)
        m.add('sph', 'trim', c=tuple(tipp), r=1.1)
    m.add('cap', 'string', a=(-12.5, 46.5, -2.5), b=(12.5, 46.5, -2.5), ra=.32)
    _bolt(m, (0, 41.0, -8.5), (0, 42.6, 5.0), ra=.7)
    return m


# ---------------------------------------------------------------------------------------------------------- KESTREL
KESTREL8 = dict(COMMON8,
    hair=dict(base='#A9582F'), cape=dict(base='#D68A4E'), capein=dict(base='#E8B07A'), shirt=dict(base='#E8DCC6'),
    belt=dict(base='#6E4428'), goggle=dict(base='#6E4428'), feather=dict(base='#E8B07A'),
    copper=dict(base='#D0753A', spec=True), copperdk=dict(base='#8a4a2a'), iron=dict(base='#4f566c', spec=True),
    lens=dict(ramp=glow('#2d6f8a', '#6fd6e8', '#9ff0f6', '#c8fbff'), spec=True),
    orb=dict(ramp=glow('#2a6a9a', '#3a9ad8', '#58c8f0', '#8ae0ff', '#b8f2ff'), emit=True),
    spark=dict(ramp=glow('#4ab0e0', '#c8f8ff'), emit=True),
    eye=dict(ramp=glow('#1a6a8a', '#6ff0ff', '#b8faff', '#e8ffff'), emit=True),
)


def _kestrel_body(m, tufts=True, goggles=True):
    legs_boots(m, x=3.0, hip=12.0, boot_r=(2.6, 2.4, 3.8), leg_r=(2.0, 2.4))
    def shirt_paint(lp, ln):
        out = none_arr(len(lp)); out[np.abs(lp[:, 1] + 3.6) < 1.0] = 'belt'; return out
    m.add('ell', 'shirt', c=(0, 16.5, 0), r=(5.2, 6.6, 4.4), k=1.5, paint=shirt_paint)
    def cape_paint(lp, ln):
        out = none_arr(len(lp))
        out[(ln[:, 2] > 0.6) & (np.abs(lp[:, 0]) < 2.6)] = 'shirt'
        hem = -2.2 + 1.2 * np.cos(np.arctan2(lp[:, 0], lp[:, 2]) * 7)
        out[lp[:, 1] < hem] = 'capein'
        return out
    m.add('ell', 'cape', c=(0, 18.6, -1.2), r=(7.8, 6.2, 5.6), k=0, paint=cape_paint)
    for s in (-1, 1):
        sh = np.array([6.0 * s, 19.0, 0.0]); hand = np.array([7.6 * s, 11.5, 2.0])
        m.add('cap', 'cape' if s < 0 else 'shirt', a=sh, b=hand + np.array([0, 1.5, -0.3]), ra=2.0, rb=1.7, k=0.5)
        m.add('sph', 'glove', c=hand, r=1.8, k=0)
    m.add('ell', 'cape', c=(0, 24.6, 2.4), R=rot_x(deg(-10)), r=(7.0, 3.4, 5.6), k=0.8)
    m.add('ell', 'hair', c=(0, 30.0, -0.6), r=(9.8, 9.6, 9.8), k=1.0)
    m.add('ell', 'hair', c=(0, 28.4, 9.6), r=(6.0, 6.2, 5.4), k=0.8, sub=True)
    human_face(m, (0, 29.0, -1.2), 7.6, eye_size=11, eye_pitch=0, eye_yaw=20, blush=False, mouth=False)
    m.prims[-1].mat = 'void'
    m.add('cap', 'hair', a=(0, 37.0, 5.0), b=(0, 34.6, 10.6), ra=2.6, rb=0.5, k=1.2)
    if tufts:
        for s_ in (-1, 1):
            m.add('cap', 'hair', a=(5.0 * s_, 37.0, -1.0), b=(7.5 * s_, 42.0, -4.0), ra=1.8, rb=0.4, k=1.0)
    m.add('cap', 'hair', a=(0, 31.0, -9.0), b=(0, 24.0, -10.5), ra=3.4, rb=2.2, k=1.5)
    if goggles:
        m.add('tor', 'goggle', c=(0, 34.4, -0.4), R=rot_x(deg(-14)), k=0, r=0.9); m.prims[-1].p['R'] = 9.6
        for s_ in (-1, 1):
            m.add('cyl', 'goggle', c=(5.6 * s_, 35.4, 7.4), R=rot_x(deg(65)) @ rot_z(deg(-30 * s_)), h=1.0, r=2.3, rr=0.5, k=0)
            m.add('sph', 'lens', c=(5.9 * s_, 35.9, 8.1), r=1.6, k=0)
    return m


def kestrel_a():
    """A 'Coil crown': copper windings round the hood instead of the goggle strap, and the feather tufts become
    the Coil's crown prongs holding a small glowing orb above her head, with sparks"""
    m = Model(); _kestrel_body(m, tufts=False, goggles=False)
    for i, y in enumerate((32.6, 35.0)):
        m.add('tor', 'copper', c=(0, y, -0.4), R=rot_x(deg(-14)), r=.85).p['R'] = 9.4 - i * 1.3
    for i in range(4):
        a = deg(45 + 90 * i)
        m.add('cap', 'copper', a=(np.sin(a) * 3.4, 38.5, np.cos(a) * 3.0 - 1.0), b=(np.sin(a) * 4.6, 43.0, np.cos(a) * 4.0 - 1.0), ra=.75, rb=.4)
    m.add('sph', 'orb', c=(0, 43.4, -1.0), r=3.3)
    m.add('cap', 'spark', a=(3.6, 44.6, -1.0), b=(6.0, 42.2, 0.0), ra=.35)
    m.add('cap', 'spark', a=(-3.2, 44.8, 0.0), b=(-6.2, 45.6, -1.0), ra=.35)
    return m


def kestrel_b():
    """B 'Coil pack': a copper-wound column on her back, taller than her hood, topped by the orb; arcs jump to the
    tufts. Goggles stay"""
    m = Model(); _kestrel_body(m)
    base = np.array((0, 14.0, -11.0))
    m.add('cap', 'iron', a=tuple(base), b=tuple(base + (0, 3.0, 0)), ra=3.4, rb=2.8)
    m.add('cyl', 'copperdk', c=tuple(base + (0, 16.0, -.4)), h=13.5, r=1.8)
    for i in range(11):
        m.add('tor', 'copper', c=tuple(base + (0, 4.4 + i * 2.5, -.4)), r=.85).p['R'] = 2.7 - i * .06
    m.add('cyl', 'iron', c=tuple(base + (0, 30.6, -.4)), h=.6, r=2.8, rr=.3)
    for i in range(4):
        a = deg(45 + 90 * i)
        m.add('cap', 'copper', a=tuple(base + (np.sin(a) * 2.0, 31.0, np.cos(a) * 2.0 - .4)), b=tuple(base + (np.sin(a) * 3.2, 34.5, np.cos(a) * 3.2 - .4)), ra=.6, rb=.35)
    m.add('sph', 'orb', c=tuple(base + (0, 34.6, -.4)), r=3.2)
    for s in (-1, 1):
        m.add('cap', 'iron', a=(4.2 * s, 18.5, -4.5), b=(1.8 * s, 15.0, -7.2), ra=.6)        # straps
    m.add('cap', 'spark', a=tuple(base + (2.8, 35.0, 0)), b=(7.0, 42.0, -4.0), ra=.32)
    m.add('cap', 'spark', a=tuple(base + (-2.8, 34.0, 0)), b=(-7.0, 40.5, -4.4), ra=.32)
    return m


def kestrel_c():
    """C 'Live wire': copper wire coiled round both forearms and the cape hem, and the two feather tufts end in
    small cyan orbs with an arc between them"""
    m = Model(); _kestrel_body(m, tufts=False)
    for s_ in (-1, 1):
        a = np.array((5.0 * s_, 37.0, -1.0)); b = np.array((8.0 * s_, 42.5, -4.0))
        m.add('cap', 'copper', a=tuple(a), b=tuple(b), ra=1.1, rb=.5)
        m.add('sph', 'orb', c=tuple(b + (0.4 * s_, 1.3, -.4)), r=1.8)
    m.add('cap', 'spark', a=(-7.4, 44.5, -4.6), b=(-2.0, 46.6, -4.0), ra=.3)
    m.add('cap', 'spark', a=(-2.0, 46.6, -4.0), b=(1.6, 45.4, -4.4), ra=.3)
    m.add('cap', 'spark', a=(1.6, 45.4, -4.4), b=(7.4, 44.5, -4.6), ra=.3)
    for s in (-1, 1):   # wire coils on the forearms
        a = np.array((6.6 * s, 16.0, 0.6)); b = np.array((7.5 * s, 12.6, 1.6))
        for t in np.linspace(0, 1, 4):
            p = a + (b - a) * t
            m.add('tor', 'copper', c=tuple(p), R=rot_z(deg(-12 * s)), r=.5).p['R'] = 2.0
    m.add('tor', 'copper', c=(0, 15.9, -1.2), r=.7).p['R'] = 7.0                          # band on the cape hem
    return m


# ------------------------------------------------------------------------------------------------------ LAMPLIGHTER
LAMP8 = dict(COMMON8,
    beard=dict(base='#E6E0D8'), coat=dict(base='#3F5F8A'), coattrim=dict(base='#D2A25C'), scarf=dict(base='#D2A25C'),
    hat=dict(base='#2F4766'), hatband=dict(base='#D09A3A'), pole=dict(base='#8a5a34'), iron=dict(base='#3e4458', spec=True),
    roof=dict(base='#4B78A0'), roofdk=dict(base='#2F4F6A'), wood=dict(base='#8a5a3a'),
    bronze=dict(base='#D09A3A', spec=True, spec_t=.85), clap=dict(base='#59607a'),
    flame=dict(ramp=glow('#c0601e', '#ffb347', '#ffd677', '#ffeeb2', '#fffbe6'), emit=True),
    eye=dict(ramp=glow('#7a4a10', '#ffb347', '#ffd677', '#fff0c0'), emit=True),
)


def _lamp_body(m, coat=True, hat=True, lantern=True):
    legs_boots(m, x=3.4, hip=9.0)
    if coat:
        def coat_paint(lp, ln):
            out = none_arr(len(lp))
            out[(np.abs(lp[:, 0]) < 0.9) & (lp[:, 2] > 2)] = 'coattrim'
            for y in (3.0, 0.0, -3.0):
                out[(np.abs(lp[:, 0] - 1.8) < 0.8) & (np.abs(lp[:, 1] - y) < 0.8) & (lp[:, 2] > 3)] = 'coattrim'
            return out
        m.add('ell', 'coat', c=(0, 16.0, 0), r=(7.4, 9.0, 6.0), k=2.0, paint=coat_paint)
        m.add('cap', 'coat', a=(0, 12.0, 0), b=(0, 5.5, -0.5), ra=6.6, rb=8.2, k=2.5)
    m.add('tor', 'scarf', c=(0, 22.6, 0.0), R=rot_x(deg(-8)), k=0, r=2.2); m.prims[-1].p['R'] = 4.8
    m.add('cap', 'scarf', a=(2.5, 22.0, 4.5), b=(3.4, 15.0, 6.0), ra=1.8, rb=1.6, k=0.8)
    hand_l = np.array([-8.8, 17.0, 4.0])
    m.add('cap', 'coat', a=(-6.6, 20.0, 0), b=hand_l + np.array([0.5, 1.5, -1.0]), ra=2.6, rb=2.3, k=0.6)
    m.add('sph', 'glove', c=hand_l, r=2.0, k=0)
    m.add('cap', 'coat', a=(6.6, 20.0, 0), b=(8.4, 11.5, 1.6), ra=2.6, rb=2.3, k=0.6)
    m.add('sph', 'glove', c=(8.6, 10.6, 2.0), r=2.0, k=0)
    m.add('cap', 'pole', a=(-9.0, 1.0, 4.2), b=(-9.0, 30.0, 4.2), ra=0.9, k=0)
    m.add('cap', 'iron', a=(-9.0, 30.0, 4.2), b=(-18.0, 31.0, 6.0), ra=0.7, k=0.4)
    m.add('cap', 'iron', a=(-18.0, 31.0, 6.0), b=(-18.0, 28.5, 6.0), ra=0.5, k=0.3)
    if lantern:
        m.add('box', 'flame', c=(-18.0, 24.2, 6.0), b=(2.4, 3.2, 2.4), r=0.8)
        m.add('cap', 'iron', a=(-18.0, 28.0, 6.0), b=(-18.0, 29.2, 6.0), ra=2.8, rb=0.8, k=0)
        m.add('cyl', 'iron', c=(-18.0, 20.8, 6.0), h=0.6, r=2.8, rr=0.3, k=0)
    human_face(m, (0, 29.5, 0.6), 7.8, eye_size=9, eye_pitch=-4, eye_yaw=22, mouth=False, blush=False)
    m.prims[-1].mat = 'void'
    m.add('ell', 'beard', c=(0, 24.6, 3.8), r=(6.4, 5.4, 4.6), k=1.2)
    m.add('ell', 'beard', c=(0, 21.0, 5.0), r=(3.6, 4.0, 3.0), k=1.5)
    for s in (-1, 1):
        m.add('ell', 'beard', c=(2.6 * s, 26.8, 7.4), R=rot_z(deg(-20 * s)), r=(2.8, 1.2, 1.4), k=0.6)
    if hat:
        m.add('ell', 'hat', c=(0, 34.2, 1.2), R=rot_x(deg(6)), r=(16.5, 1.3, 16.5), k=0)
        m.add('tor', 'hat', c=(0, 33.6, 1.2), R=rot_x(deg(6)), k=0.8, r=1.2); m.prims[-1].p['R'] = 15.5
    return m


def _small_bell(m, top, big=1.0, mat='bronze'):
    top = np.asarray(top, float)
    m.add('cap', mat, a=tuple(top), b=tuple(top - (0, 6.0 * big, 0)), ra=2.4 * big, rb=4.2 * big)
    m.add('tor', mat, c=tuple(top - (0, 5.9 * big, 0)), r=.75 * big).p['R'] = 3.9 * big
    m.add('sph', 'clap', c=tuple(top - (0, 7.1 * big, -.4)), r=1.1 * big)


def lamp_a():
    """A 'Bell hat': the hat's crown is the Bell's bronze bell (flared lip, clapper as the hat's knob on top),
    brim in the Bell roof's blue"""
    m = Model(); _lamp_body(m)
    m.add('cap', 'bronze', a=(0, 44.0, 0.6), b=(0, 35.0, 0.6), ra=4.4, rb=7.6)
    m.add('tor', 'bronze', c=(0, 35.4, 0.6), r=1.0).p['R'] = 7.6
    m.add('tor', 'hatband', c=(0, 37.4, 0.6), r=.7).p['R'] = 6.6
    m.add('cyl', 'bronze', c=(0, 45.0, 0.6), h=1.0, r=1.6, rr=.4)
    m.add('tor', 'iron', c=(0, 46.6, 0.6), R=rot_x(deg(90)), r=.5).p['R'] = 1.4
    return m


def lamp_b():
    """B 'Bell staff': the lantern on his hook is swapped for a little bronze bell under a blue gabled roof like the
    tower's, glowing from inside; the old hat stays"""
    m = Model(); _lamp_body(m, lantern=False)
    def hat_paint(lp, ln):
        out = none_arr(len(lp)); out[np.abs(lp[:, 1] + 1.6) < 1.3] = 'hatband'; return out
    m.add('cyl', 'hat', c=(0, 39.6, 0.6), R=rot_x(deg(-4)), h=5.2, r=7.6, rr=2.0, k=1.0, paint=hat_paint)
    hx, hz = -18.0, 6.0
    for s in (-1, 1):
        m.add('box', 'roof', c=(hx + 2.6 * s, 30.6, hz), R=rot_z(deg(-32 * s)), b=(3.4, .55, 3.4), r=.3)
    m.add('cap', 'roofdk', a=(hx, 32.3, hz - 3.4), b=(hx, 32.3, hz + 3.4), ra=.7)
    _small_bell(m, (hx, 28.8, hz), 1.0)
    m.add('sph', 'flame', c=(hx, 23.4, hz + .2), r=1.6)
    return m


def lamp_c():
    """C 'Bell coat': the long coat flares out like the bell (gold lip at the hem, his legs swing below like the
    clapper) and the hat is the Bell's blue pitched roof with a ridge"""
    m = Model(); _lamp_body(m, coat=False, hat=False)
    m.add('cap', 'coat', a=(0, 22.0, 0), b=(0, 6.0, -.2), ra=5.6, rb=9.4, k=1.5)
    m.add('tor', 'trim', c=(0, 6.2, -.2), r=1.1).p['R'] = 9.0
    m.add('tor', 'coattrim', c=(0, 10.5, -.2), r=.5).p['R'] = 8.0
    for y in (18.0, 15.0, 12.0):
        m.add('sph', 'trim', c=(1.8, y, 6.0 + (18 - y) * .25), r=.65)
    for s in (-1, 1):
        m.add('box', 'roof', c=(5.2 * s, 35.0, 0.8), R=rot_z(deg(-32 * s)), b=(6.4, .9, 8.0), r=.45)
    m.add('cap', 'roofdk', a=(0, 38.4, -7.4), b=(0, 38.4, 9.0), ra=1.2)
    m.add('cap', 'trim', a=(0, 39.2, .8), b=(0, 42.4, .8), ra=.9, rb=.3)
    return m


# ----------------------------------------------------------------------------------------------------------- WARDEN
WARDEN8 = dict(COMMON8,
    steel=dict(base='#7F889C', spec=True), dark=dict(base='#4A4F62'), tabard=dict(base='#4A5C80'),
    plume=dict(base='#C8413E'), shield=dict(base='#4F566C'), boss=dict(base='#E0B65A', spec=True),
    leather=dict(base='#6E4428'), slit=dict(ramp=['#120a18'] * 9),
    iron=dict(base='#4f566c', spec=True), irondk=dict(base='#2e3244'), brass=dict(base='#E0B65A', spec=True),
    shell=dict(base='#3a3e4e', spec=True), fuse=dict(base='#d8c49a'), smoke=dict(base='#C9C4CE', spread=.6),
    ember=dict(ramp=glow('#7a2400', '#ff7a30', '#ffc080'), emit=True),
    eye=dict(ramp=glow('#5a3a10', '#ffd060', '#fff0a8'), emit=True),
)


def _warden_body(m, torso=True, shield=True, helm=True):
    legs_boots(m, x=4.6, hip=10.0, boot_r=(3.8, 3.0, 4.6), leg_r=(3.0, 3.5))
    if torso:
        def tab_paint(lp, ln):
            out = none_arr(len(lp))
            out[(np.abs(lp[:, 0]) < 4.6) & (lp[:, 2] > 0) & (lp[:, 1] < 3.0)] = 'tabard'
            out[(np.abs(np.abs(lp[:, 0]) - 4.6) < 0.7) & (lp[:, 2] > 0) & (lp[:, 1] < 3.0)] = 'trim'
            out[(np.abs(lp[:, 1] + 1.0) < 1.0) & (lp[:, 2] > 0)] = 'leather'
            return out
        m.add('ell', 'steel', c=(0, 16.5, 0), r=(9.6, 8.6, 7.2), k=2.0, paint=tab_paint)
        m.add('ell', 'tabard', c=(0, 10.5, 0.5), r=(8.4, 3.4, 6.8), k=2.0)
    for s in (-1, 1):
        m.add('ell', 'steel', c=(9.0 * s, 21.0, 0), R=rot_z(deg(-25 * s)), r=(5.0, 3.6, 5.2), k=0)
        m.add('ell', 'trim', c=(9.6 * s, 19.0, 0), R=rot_z(deg(-25 * s)), r=(4.8, 1.0, 5.0), k=0.4)
    m.add('cap', 'dark', a=(10.0, 19.0, 0), b=(11.0, 11.0, 2.0), ra=2.8, rb=2.6, k=0.5)
    m.add('sph', 'steel', c=(11.2, 10.0, 2.4), r=3.0, k=0)
    m.add('cap', 'dark', a=(-10.0, 19.0, 0), b=(-10.0, 13.0, 5.0), ra=2.8, rb=2.6, k=0.5)
    if shield:
        def shield_paint(lp, ln):
            out = none_arr(len(lp)); r = np.hypot(lp[:, 0], lp[:, 1])
            out[(r > 6.2)] = 'trim'
            out[(np.abs(lp[:, 0]) < 1.0) & (r < 6.2)] = 'trim'
            out[(np.abs(lp[:, 1]) < 1.0) & (r < 6.2)] = 'trim'
            return out
        Rs = rot_y(deg(-30)) @ rot_x(deg(8))
        m.add('cyl', 'shield', c=(-11.5, 14.0, 6.0), R=Rs @ rot_x(deg(90)), h=1.2, r=7.6, rr=1.0, k=0,
              paint=lambda lp, ln: shield_paint(lp[:, [0, 2, 1]], ln))
        m.add('sph', 'boss', c=(-11.5, 14.0, 6.0) + Rs @ np.array([0, 0, 1.6]), r=2.0, k=0)
    if helm:
        _great_helm(m)
        m.add('cap', 'plume', a=(0, 37.0, 0.0), b=(0, 38.0, -6.0), ra=2.6, rb=1.8, k=0)
        m.add('cap', 'plume', a=(0, 38.0, -6.0), b=(0, 33.0, -11.0), ra=1.8, rb=1.0, k=0.8)
        m.add('cyl', 'trim', c=(0, 36.6, 0.0), h=1.2, r=1.4, k=0.4)
    return m


def _great_helm(m):
    def helm_paint(lp, ln):
        out = none_arr(len(lp))
        slit = (np.abs(lp[:, 1] + 0.2) < 0.9) & (lp[:, 2] > 3.5) & (np.abs(lp[:, 0]) < 5.0)
        out[slit] = 'slit'
        for s in (-1, 1):
            out[slit & (np.abs(lp[:, 0] - 2.4 * s) < 0.9)] = 'eye'
        out[(np.abs(lp[:, 0]) < 0.8) & (lp[:, 2] > 2) & (lp[:, 1] > 1.2)] = 'trim'
        return out
    m.add('cap', 'steel', c=(0, 28.0, 0.4), a=(0, -2.0, 0.0), b=(0, 3.0, -0.4), ra=7.0, rb=6.6, k=1.5, paint=helm_paint)
    m.add('cyl', 'trim', c=(0, 25.4, 0.4), h=0.8, r=7.4, rr=0.4, k=0)


def warden_a():
    """A 'Mortar helm': the great helm is a squat mortar barrel, open on top (dark muzzle), brass bands, eye slit,
    tipped a little back; a puff of smoke replaces the plume"""
    m = Model(); _warden_body(m, helm=False)
    Rb = rot_x(deg(-12))
    def bp(lp, ln):
        out = none_arr(len(lp))
        slit = (np.abs(lp[:, 1] + 1.2) < 0.9) & (lp[:, 2] > 3.5) & (np.abs(lp[:, 0]) < 5.0)
        out[slit] = 'slit'
        for s in (-1, 1):
            out[slit & (np.abs(lp[:, 0] - 2.4 * s) < 0.9)] = 'eye'
        out[np.abs(lp[:, 1] - 3.4) < 0.9] = 'brass'
        out[np.abs(lp[:, 1] + 4.4) < 0.8] = 'brass'
        return out
    c = np.array((0, 29.6, 0.0))
    m.add('cyl', 'iron', c=tuple(c), R=Rb, h=6.4, r=7.4, rr=1.6, k=0, paint=bp)
    m.add('cyl', 'irondk', c=tuple(c + Rb @ np.array((0, 6.6, 0))), R=Rb, h=3.0, r=5.2, rr=.3, sub=True, k=.4)
    m.add('cyl', 'trim', c=(0, 23.6, 0.2), h=0.8, r=7.6, rr=0.4, k=0)
    for (x, y, z, r) in ((0.5, 38.4, -2.0, 2.4), (-2.0, 40.8, -3.0, 1.9), (1.4, 42.6, -3.6, 1.4)):
        m.add('sph', 'smoke', c=(x, y, z), r=r)
    return m


def warden_b():
    """B 'Back mortar': a short mortar tube on his back, aimed up over the right shoulder (brass bands, red fins),
    the round shield turned iron with a brass boss; spare shells on the belt"""
    m = Model(); _warden_body(m)
    Rb = rot_x(deg(-28)) @ rot_z(deg(-22))
    def bp(lp, ln):
        out = none_arr(len(lp))
        out[np.abs(lp[:, 1] - 3.0) < 0.9] = 'brass'
        out[np.abs(lp[:, 1] + 3.4) < 0.9] = 'brass'
        return out
    c = np.array((3.0, 26.0, -9.0))
    m.add('cyl', 'iron', c=tuple(c), R=Rb, h=7.0, r=4.6, rr=1.2, paint=bp)
    m.add('cyl', 'irondk', c=tuple(c + Rb @ np.array((0, 7.2, 0))), R=Rb, h=3.0, r=3.1, rr=.3, sub=True, k=.3)
    for s in (-1, 1):
        m.add('cap', 'leather', a=(6.5 * s, 22.0, -2.0), b=(2.0 * s, 13.0, -7.0), ra=.8)
    for x in (-4.2, -1.4, 1.4):
        m.add('sph', 'shell', c=(x, 9.4, 6.7 - abs(x) * .25), r=1.6)
    m.add('cap', 'fuse', a=(1.4, 10.8, 6.4), b=(1.9, 12.0, 6.6), ra=.35)
    m.add('sph', 'ember', c=(1.95, 12.3, 6.65), r=.6)
    return m


def warden_c():
    """C 'Shell armour': his breastplate is a round black mortar shell with brass bands and a lit fuse at the collar,
    and the shield is the mortar's muzzle (iron ring with a dark bore); helm + plume stay"""
    m = Model(); _warden_body(m, torso=False, shield=False)
    def sp(lp, ln):
        out = none_arr(len(lp))
        out[np.abs(lp[:, 1] - 1.5) < 0.9] = 'brass'
        out[(np.abs(lp[:, 0]) < .9) & (lp[:, 2] > 2)] = 'brass'
        return out
    m.add('sph', 'shell', c=(0, 15.5, 0), r=9.4, paint=sp)
    m.add('ell', 'dark', c=(0, 9.4, 0.3), r=(7.6, 3.0, 6.2), k=1.5)
    m.add('cap', 'fuse', a=(4.2, 23.0, 4.6), b=(5.6, 25.8, 5.8), ra=.45)
    m.add('sph', 'ember', c=(5.8, 26.3, 6.0), r=.9)
    Rs = rot_y(deg(-30)) @ rot_x(deg(8)) @ rot_x(deg(90))
    cS = np.array((-11.5, 14.0, 6.0))
    m.add('cyl', 'iron', c=tuple(cS), R=Rs, h=1.8, r=7.6, rr=1.2)
    m.add('cyl', 'irondk', c=tuple(cS + Rs @ np.array((0, 1.8, 0))), R=Rs, h=1.6, r=5.0, rr=.3, sub=True, k=.2)
    m.add('tor', 'brass', c=tuple(cS + Rs @ np.array((0, .6, 0))), R=Rs, r=.6).p['R'] = 7.4
    return m


LOOKS8 = {
    'chuddy': [('A', 'Bolt beanie', chuddy_a), ('B', 'Bow pack', chuddy_b), ('C', 'Siege cap', chuddy_c)],
    'kestrel': [('A', 'Coil crown', kestrel_a), ('B', 'Coil pack', kestrel_b), ('C', 'Live wire', kestrel_c)],
    'lamplighter': [('A', 'Bell hat', lamp_a), ('B', 'Bell staff', lamp_b), ('C', 'Bell coat', lamp_c)],
    'warden': [('A', 'Mortar helm', warden_a), ('B', 'Back mortar', warden_b), ('C', 'Shell armour', warden_c)],
}
MATS8 = {'chuddy': CHUDDY8, 'kestrel': KESTREL8, 'lamplighter': LAMP8, 'warden': WARDEN8}
RIG8 = {'chuddy': 'chuddy', 'kestrel': 'kestrel', 'lamplighter': 'lamplighter', 'warden': 'warden'}
