"""0.42 (jan 2026-12-15): rigs, walks and attacks for the 15 Emberbrook foes (ChatGPT's models, ember_models.py).

ChatGPT's figures have no limbs to speak of: feet (Figure.feet), wings, a few arms. Feet are tagged when the model
is built (`pr.tag`, read first by anim_r3.group_of), so legs swing about their own hip; everything else rides the
body (bob, roll, lean, sway). Hoppers, gliders and flyers get their own motion through anim_r3.WALK_EXTRA.
Game keys (Last Stand only): <key>_dk, e.g. burrling_dk. The two bosses render at x2 model scale (jan: Breaker size)."""
import functools
import numpy as np
import anim_r3 as A
import ember_models as E

# game key -> (ChatGPT code, size k, canvas)
FOES = {
    'burrling': ('A1', 1.0, 80), 'pilgrim': ('A5', 1.0, 80), 'bellhare': ('B4', 1.0, 80), 'stag': ('B6', 1.0, 96),
    'sentinel': ('C4', 1.0, 96), 'ox': ('C6', 1.0, 96), 'raincaller': ('D4', 1.0, 96), 'gourdmonk': ('D6', 1.0, 80),
    'pastepot': ('E1', 1.0, 80), 'needlewing': ('F4', 1.0, 110), 'cloudcarp': ('F5', 1.0, 110),
    'mirroradept': ('G3', 1.0, 96), 'shrine': ('G5', 1.0, 96), 'bellbelow': ('H2', 2.0, 200), 'abbess': ('H6', 2.0, 200),
}
FLY = ('needlewing', 'cloudcarp')


# ---------------------------------------------------------------- tag the feet while the model is built
def _feet(self, w, h, k='wood', depth=0):
    for s in E.D:
        for z in ([-depth, depth] if depth else [0]):
            n0 = len(self.prims)
            self.rod((s * w * .8, h, z * .8), (s * w, 2, z), 1.6, k, 2)
            self.ell((s * w, 2, z + 1), (2.6, 2, 3.8), k)
            self.ell((s * w, 3.6, z), (2.15, .57, 2.1), 'brass')
            # four feet: front-left with back-right (a trot), so two groups still do
            left = s < 0 if z >= 0 else s > 0
            for pr in self.prims[n0:]:
                pr.tag = 'legL' if left else 'legR'


E.Figure.feet = _feet


def mats_of(m):
    return {k: dict(base='#' + E.COL[k], spec=k in ('gold', 'brass', 'jade', 'ash'), emit=k in E.LIGHT)
            for k in {p.mat for p in m.prims}}


def make(code):
    """model function for build_stand (picklable for the render pool)"""
    return functools.partial(E.model, code)


def _sin(ph, k=1.0):
    return np.sin(2 * np.pi * ph * k)


R = A._rig


def _r(hip, legx, walk, sh=(0, 0, 0), neck=(0, 99, 0), rules=(), arm_x=99.0, arm_y=(0, 0)):
    # untagged parts that no rule claims ride the body (no guessing legs / heads from positions)
    return R(hip, legx, sh, neck, arm_x, arm_y, 999.0, rules=list(rules) + [('body', lambda c, m: True)], walk=walk, cape=())


A.RIGS.update({
    # feet(w, h): hip = h, legs swing about (s * w * .9, h)
    'A1': _r(8.0, 3.6, dict(A=26, B=0, bob=1.4, roll=4.0, lift=1.2, lean=3)),
    'A5': _r(9.0, 3.6, dict(A=22, B=0, bob=0.8, roll=2.5, lift=1.0, lean=4)),
    'B4': _r(-99.0, 0.0, dict(A=0, B=0, bob=0.0, roll=0.0, lift=0, lean=0),
             sh=(5.0, 22.0, 1.0), rules=[('armR', lambda c, m: m in ('purple', 'rose') and c[0] > 3 and c[1] > 20),
                                         ('armL', lambda c, m: m in ('purple', 'rose') and c[0] < -3 and c[1] > 20)]),
    'B6': _r(12.0, 5.4, dict(A=20, B=0, bob=1.0, roll=2.0, lift=1.4, lean=3)),
    'C4': _r(9.0, 9.0, dict(A=16, B=0, bob=0.8, roll=3.0, lift=1.0, lean=0)),
    'C6': _r(13.0, 7.2, dict(A=16, B=0, bob=1.0, roll=2.0, lift=1.4, lean=0)),
    'D4': _r(-99.0, 0.0, dict(A=0, B=0, bob=0.0, roll=0.0, lift=0, lean=2)),
    'D6': _r(9.0, 5.4, dict(A=20, B=0, bob=1.0, roll=2.5, lift=1.2, lean=3)),
    'E1': _r(10.0, 4.5, dict(A=22, B=0, bob=1.6, roll=4.0, lift=1.2, lean=0)),
    'F4': _r(-99.0, 0.0, dict(A=0, B=0, bob=0.0, roll=0.0, lift=0, lean=0), sh=(2.0, 15.0, 0.0),
             rules=[('armR', lambda c, m: m in ('blue', 'ice') and c[0] > 4 and c[1] > 9),
                    ('armL', lambda c, m: m in ('blue', 'ice') and c[0] < -4 and c[1] > 9)]),
    'F5': _r(-99.0, 0.0, dict(A=0, B=0, bob=0.0, roll=0.0, lift=0, lean=0), sh=(6.0, 11.0, 0.0),
             rules=[('armR', lambda c, m: m == 'red' and c[0] > 7 and c[2] < 0 and c[2] > -12),
                    ('armL', lambda c, m: m == 'red' and c[0] < -7 and c[2] < 0 and c[2] > -12)]),
    'G3': _r(-99.0, 0.0, dict(A=0, B=0, bob=0.0, roll=0.0, lift=0, lean=2), sh=(15.0, 15.0, 5.0),
             rules=[('armR', lambda c, m: m in ('mint', 'blue') and c[0] > 12),
                    ('armL', lambda c, m: m in ('mint', 'blue') and c[0] < -12)]),
    'G5': _r(12.0, 9.0, dict(A=14, B=0, bob=0.8, roll=2.0, lift=1.2, lean=0)),
    'H2': _r(-99.0, 0.0, dict(A=0, B=0, bob=0.0, roll=0.0, lift=0, lean=0), sh=(30.0, 34.0, 3.0),
             rules=[('armR', lambda c, m: m in ('ash', 'gold', 'mint') and c[0] > 28),
                    ('armL', lambda c, m: m in ('ash', 'gold', 'mint') and c[0] < -28)]),
    'H6': _r(-99.0, 0.0, dict(A=0, B=0, bob=0.0, roll=0.0, lift=0, lean=1), sh=(12.0, 38.0, 2.0),
             rules=[('armR', lambda c, m: c[0] > 11 and c[2] > -5 and 8 < c[1] < 44 and m != 'rose'),
                    ('armL', lambda c, m: c[0] < -11 and c[2] > -5 and 8 < c[1] < 44 and m != 'rose')]),
})


# ---------------------------------------------------------------- extra walk motion (merged into anim_r3.walk_pose)
def _hop(ph):          # Bell Hare: two short hops and a long one per cycle
    seg = [(0.0, 0.25, 3.0), (0.25, 0.5, 3.0), (0.5, 1.0, 9.0)]
    for a, b, hgt in seg:
        if a <= ph < b:
            u = (ph - a) / (b - a)
            up = hgt * np.sin(np.pi * u)
            return dict(dy=up, lean=-6 + 12 * u, armL=-30 * np.sin(np.pi * u), armR=-30 * np.sin(np.pi * u))
    return {}


def _glide(bob, roll):
    return lambda ph: dict(dy=bob * _sin(ph), roll=roll * _sin(ph), twist=3 * _sin(ph))


def _flap(amp, bob):
    return lambda ph: dict(armLz=amp * _sin(ph, 2), armRz=amp * _sin(ph, 2), dy=bob * _sin(ph, 2 + 0.25))


def _swim(ph):          # Cloud Carp: fins paddle, the body sways like a fish
    return dict(armLz=20 * _sin(ph), armRz=-20 * _sin(ph), twist=8 * _sin(ph), roll=3 * _sin(ph), dy=1.2 * _sin(ph, 2))


A.WALK_EXTRA.update({
    'B4': _hop, 'D4': _glide(1.2, 4.0), 'G3': _glide(1.4, 3.0), 'H6': _glide(2.4, 2.0),
    'H2': lambda ph: dict(dy=2.5 * _sin(ph), roll=4 * _sin(ph), armL=12 * _sin(ph), armR=-12 * _sin(ph)),
    'F4': _flap(32, 1.4), 'F5': _swim,
})


# ---------------------------------------------------------------- attacks (eased keyframes, t 0..1)
def _lunge(back=-12, fwd=16, up=1.6, down=-1.4, arms=0, legs=8):
    return [(0.00, dict(), 'io'),
            (0.36, dict(lean=back, dy=up, nod=-6, armL=arms, armR=arms, legL=legs, legR=-legs * 0.7), 'out'),
            (0.46, dict(lean=back - 2, dy=up * 1.1, nod=-7, armL=arms * 1.05, armR=arms * 1.05, legL=legs, legR=-legs * 0.7), 'io'),
            (0.56, dict(lean=fwd, dy=down, nod=8, armL=-arms * 0.3, armR=-arms * 0.3, legL=legs * 1.2, legR=-legs, flash=1.0), 'in'),
            (0.68, dict(lean=fwd * 1.1, dy=down * 1.2, nod=9, armL=-arms * 0.35, armR=-arms * 0.35, legL=legs * 1.2, legR=-legs, flash=0.6), 'out'),
            (0.86, dict(lean=fwd * 0.3, dy=down * 0.3, nod=2), 'io'),
            (1.00, dict(), 'io')]


def _slam(arm=80, lean=16, dy=3.0):       # both arms up, then down hard (bosses, Bell Hare ears)
    return [(0.00, dict(), 'io'),
            (0.34, dict(armL=arm, armR=arm, lean=-8, dy=dy, nod=-6), 'out'),
            (0.46, dict(armL=arm * 1.1, armR=arm * 1.1, lean=-10, dy=dy * 1.1, nod=-7), 'io'),
            (0.56, dict(armL=-arm * 0.3, armR=-arm * 0.3, lean=lean, dy=-dy * 0.6, nod=8, flash=1.0), 'in'),
            (0.70, dict(armL=-arm * 0.35, armR=-arm * 0.35, lean=lean * 1.1, dy=-dy * 0.7, nod=9, flash=0.6), 'out'),
            (0.88, dict(lean=lean * 0.25, nod=2), 'io'),
            (1.00, dict(), 'io')]


def _peck():                              # Needlewing: wings up, dive the needle beak in
    return [(0.00, dict(), 'io'),
            (0.34, dict(armLz=-40, armRz=-40, lean=-14, dy=3.0), 'out'),
            (0.46, dict(armLz=-44, armRz=-44, lean=-16, dy=3.2), 'io'),
            (0.56, dict(armLz=30, armRz=30, lean=30, dy=-1.5, flash=1.0), 'in'),
            (0.70, dict(armLz=24, armRz=24, lean=28, dy=-1.2), 'out'),
            (0.88, dict(armLz=6, armRz=6, lean=6), 'io'),
            (1.00, dict(), 'io')]


A.ATTACKS.update({
    'A1': _lunge(-10, 18, 2.0, -1.0), 'A5': _lunge(-8, 12, 1.0, -0.8), 'B4': _slam(60, 14, 4.0),
    'B6': _lunge(-14, 24, 1.4, -1.6, legs=10), 'C4': _lunge(-8, 10, 1.2, -1.0, legs=6), 'C6': _lunge(-10, 14, 1.2, -1.4, legs=8),
    'D4': _lunge(-8, 10, 2.0, -0.6, legs=0), 'D6': _lunge(-8, 12, 1.2, -1.0), 'E1': _lunge(-12, 18, 2.4, -1.6),
    'F4': _peck(), 'F5': _lunge(-12, 18, 2.0, -1.0, legs=0),
    'G3': _slam(50, 8, 1.6), 'G5': _lunge(-6, 8, 0.8, -0.8, legs=5), 'H2': _slam(70, 10, 4.0), 'H6': _slam(55, 8, 3.0),
})
