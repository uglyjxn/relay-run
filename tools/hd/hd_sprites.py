"""HD redraws of every Relay Run sprite, from one vector description per sprite.
  python3 hd_sprites.py <out_dir> <k>      k = 1 (current size), 1.3333 (32 px tier), 2 (48 px tier)
Writes flat/<name>.png (Warm & Soft, unlit) and <name>.png (relit with shade.py like the game:
raised base for grounded things). Tower stage looks reuse tower_stages.py's layer recipes,
drawn by the scale-aware canvas so they gain the same resolution."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from PIL import Image
import hdkit
from hdkit import Sprite, hexc
import shade

K = 2.0


class Shift:
    """Draw on a sprite with all unit coordinates moved by (ox, oy)."""
    def __init__(s, c, ox, oy): s.c, s.ox, s.oy = c, ox, oy
    def __getattr__(s, n): return getattr(s.c, n)
    def ellipse(s, n, cx, cy, rx, ry): s.c.ellipse(n, cx + s.ox, cy + s.oy, rx, ry)
    def poly(s, n, pts): s.c.poly(n, [(x + s.ox, y + s.oy) for x, y in pts])
    def rect(s, n, x0, y0, x1, y1): s.c.rect(n, x0 + s.ox, y0 + s.oy, x1 + s.ox, y1 + s.oy)
    def rrect(s, n, x0, y0, x1, y1, r): s.c.rrect(n, x0 + s.ox, y0 + s.oy, x1 + s.ox, y1 + s.oy, r)
    def dot(s, x, y, col, size=None): s.c.dot(x + s.ox, y + s.oy, col, size)
    def line(s, a, b, col, width=1): s.c.line((a[0] + s.ox, a[1] + s.oy), (b[0] + s.ox, b[1] + s.oy), col, width)


# ------------------------------------------------------------------ shared parts
def stone_base(c, x0=2, x1=22, y0=18.6, y1=24):
    # shape pass: a smaller, lower slab so the base doesn't dominate the tower
    c.rrect("stone", x0 + 1.6, y0 + 1.2, x1 - 1.6, y1, 1.4)
    if c.hd():
        # dressed stone blocks: joints + chipped corners + bolt heads
        pass  # readability pass: plain slab
    else:
        for x in (x0 + 2.4, (x0 + x1) / 2, x1 - 2.6): c.dot(x, y0 + 1.3, "e0d8d2")


def rivet(c, x, y):
    if False:  # readability pass: rivets removed
        c.dot(x, y, "f0ecf2", 1); c.dot(x + 1 / c.k, y + 1 / c.k, "5c5060", 1)


# ------------------------------------------------------------------ towers (24 unit art)
def ballista(c):
    stone_base(c)
    c.poly("steel", [(8.4, 12), (15.6, 12), (17, 19), (7, 19)])
    c.poly("wood", [(0.6, 9.0), (6, 6.4), (11, 5.8), (13, 5.8), (18, 6.4), (23.4, 9.0),
                    (23.4, 11.8), (18, 9.6), (13, 9.0), (11, 9.0), (6, 9.6), (0.6, 11.8)])
    c.ellipse("steel", 1.3, 10.2, 1.5, 1.8)
    c.ellipse("steel", 22.7, 10.2, 1.5, 1.8)
    c.rect("wood", 9.8, 8.6, 14.2, 15.6)
    c.rect("tan", 11, 1.6, 13, 15)
    c.poly("dark", [(9.8, 3.4), (12, -0.4), (14.2, 3.4), (12, 2.6)])
    c.line((2.4, 12.0), (10, 12.8), "e2d4b6"); c.line((14, 12.8), (21.6, 12.0), "e2d4b6")
    if c.hd():
        rivet(c, 10.6, 11.4); rivet(c, 13, 11.4); rivet(c, 1.0, 9.4); rivet(c, 22.4, 9.4)
        c.rect("pink", 10.4, 13.2, 11, 15.2); c.rect("pink", 13, 13.2, 13.6, 15.2)  # fletching
        for x in (6, 18): rivet(c, x, 16.6)


def bell(c):
    stone_base(c)
    c.rect("steel", 3, 3.4, 6.6, 18.8)
    c.rect("steel", 17.4, 3.4, 21, 18.8)
    c.rrect("steel", 1.8, 0.8, 22.2, 4.4, 0.8)
    c.rect("steel", 3, 16.4, 21, 18.8)
    c.rect("dark", 11.4, 4.2, 12.6, 6.4)
    c.ellipse("gold", 12, 9.4, 4.0, 3.6)
    c.poly("gold", [(8, 9.4), (16, 9.4), (17.4, 14.6), (6.6, 14.6)])
    c.rrect("gold", 5.2, 13.8, 18.8, 16, 0.9)
    c.ellipse("gold", 12, 17, 1.3, 1.1)
    if c.hd():
        c.line((7.6, 12.2), (16.4, 12.2), "9a6a1a")
        c.line((8.2, 7.6), (9, 13.2), "fff8c8")
        for x, y in ((4, 2), (20, 2), (4.6, 17.4), (19.4, 17.4)): rivet(c, x, y)



def mortar(c):
    stone_base(c, 1.6, 22.4, 18.4, 24)
    c.ellipse("steel", 4.8, 19, 3.2, 2.6)
    c.ellipse("steel", 19.2, 19, 3.2, 2.6)
    c.ellipse("steel", 12, 12.6, 6.4, 6.2)
    c.rect("steel", 5.8, 7.6, 18.2, 18)
    c.ellipse("orange", 12, 5.6, 5.4, 2.4)
    c.ellipse("dark", 12, 5.6, 3.6, 1.3)
    c.rect("dark", 5.8, 10.2, 18.2, 11.4)
    if c.hd():
        for x in (7.4, 10, 12.6, 15.2): rivet(c, x, 10.6)
        c.dot(12, 5.4, "ff8a3a", max(1, round(c.k))); c.dot(11.2, 5.6, "ffd070", 1)
        rivet(c, 4.4, 18.4); rivet(c, 19.6, 18.4)
        c.ellipse("dark", 4.8, 19.4, 1.2, 1.0); c.ellipse("dark", 19.2, 19.4, 1.2, 1.0)


def coil(c):
    stone_base(c)
    c.poly("steel", [(9.4, 15.6), (14.6, 15.6), (16, 19), (8, 19)])
    c.rect("steel", 10, 6.4, 14, 16)
    c.rect("dark", 9.6, 6.4, 14.4, 7.8)
    c.rect("copper", 8.6, 12.8, 15.4, 14.2)
    c.rect("copper", 8.6, 14.8, 15.4, 16.2)
    c.ellipse("cyan", 12, 3.8, 3.8, 3.6)
    if c.hd():
        for i in range(3):  # copper wire windings up the pole
            y = 8.6 + i * 1.3
            c.line((10, y), (14, y + 0.4), "d68a3a")
        c.dot(10.6, 2.2, "ffffff", max(1, round(c.k))); c.dot(13.6, 5.2, "a8f0f8", 1)
        rivet(c, 5.4, 17.2); rivet(c, 19, 17.2)


def core(c):
    c.ramp("crystalD", ["a8f0f8", "5cc8e0", "3aa8d0", "2f8fb0", "1e5c7a"])
    c.tex["crystalD"] = "facet"
    stone_base(c, 2.4, 24.6, 19.6, 25.6)
    c.poly("steel", [(2.6, 17.4), (5, 16.2), (7.4, 20.6), (4.2, 21.6)])
    c.poly("steel", [(24.4, 17.4), (22, 16.2), (19.6, 20.6), (22.8, 21.6)])
    c.poly("crystal", [(13.5, 0.8), (13.5, 22.4), (12.8, 22.4), (4.8, 11.6)])
    c.poly("crystalD", [(13.5, 0.8), (22.2, 11.6), (14.2, 22.4), (13.5, 22.4)])
    c.rect("crystal", 13, 21.6, 14.4, 24)
    if c.hd():
        c.line((13.5, 1.6), (8.6, 11.6), "f0ffff")
        c.line((8.6, 11.6), (18.6, 11.6), "c8f8ff")
        c.dot(10.4, 6.8, "ffffff", max(1, round(c.k)))
        rivet(c, 4.6, 18.4); rivet(c, 22.2, 18.4)


# ------------------------------------------------------------------ characters (16 unit art)
def player(c):
    # polish pass: darker cloak, bigger shadowed face, brighter eyes, longer scarf tail (closer to the 24 px read)
    c.ramp("cloak", ["a8bcd8", "7a90b4", "5a6e96", "41507a", "2c3756"])
    c.ramp("shade", ["3a4862", "263044", "1a2234", "141a2a", "0e121c"])
    c.ramp("leg", ["52648a", "3a4862", "2c3850", "222b40", "171d2c"])
    c.rect("leg", 4.8, 12.4, 7.4, 16)
    c.rect("leg", 8.6, 12.4, 11.2, 16)
    c.poly("cloak", [(4.2, 7.4), (11.8, 7.4), (13, 14.2), (3, 14.2)])
    c.ellipse("cloak", 8, 5.0, 4.6, 4.8)
    c.poly("cloak", [(6.6, 0.6), (8, -0.6), (9.4, 0.8)])            # hood tip
    c.ellipse("shade", 8, 6.4, 3.2, 2.5)
    c.poly("teal", [(3.2, 8.0), (12.8, 8.0), (13.4, 10.4), (5.4, 10.4), (2.2, 12.6), (0.2, 14.6), (0.4, 11.4), (2.8, 9.8)])
    c.dot(6.2, 6.0, "c8fff0"); c.dot(9.2, 6.0, "c8fff0")
    c.dot(6.2 + 0.75, 6.0, "76e4cc"); c.dot(9.2 + 0.75, 6.0, "76e4cc")
    if c.hd():
        c.rect("tan", 7.2, 10.8, 8.8, 12.0)                # clasp
        c.line((4.4, 3.6), (6.8, 1.2), "c8dcf0")           # hood rim light
        c.dot(6.2, 5.8, "ffffff", 1); c.dot(9.2, 5.8, "ffffff", 1)
        c.rect("hide", 4.8, 15, 7.4, 16); c.rect("hide", 8.6, 15, 11.2, 16)  # boots


def grunt(c):
    # polish pass: deeper ember shell with clear plate seams, a pale crest, claws and a face
    c.ramp("shell", ["ffc89a", "f08a52", "c8582e", "963a22", "5a1e1a"])
    c.tex["shell"] = "pits"
    c.ellipse("tan", 2.0, 12.0, 1.9, 1.3)
    c.ellipse("tan", 14.0, 12.0, 1.9, 1.3)
    c.ellipse("shell", 8, 8.4, 7.0, 5.6)
    c.rect("shell", 1.4, 8.4, 14.6, 12.8)
    c.clear(lambda x, y: y > 13.0 and 3 < x < 13)
    if c.hd():
        for a, b in (((8.2, 3.2), (8.2, 9.2)),):
            c.line(a, b, "7a2418")
        c.rect("hide", 3.4, 9.6, 7.6, 11.6)                # face slit under the shell
        c.dot(4.4, 10.2, "ffe066", 1); c.dot(6.2, 10.2, "ffe066", 1)
        c.dot(4.4 + 1 / c.k, 10.2, "ffe066", 1); c.dot(6.2 + 1 / c.k, 10.2, "ffe066", 1)


def heavy(c):
    c.rect("plum", 3.6, 17, 10, 22)
    c.rect("plum", 14, 17, 20.4, 22)
    c.rrect("plum", 3, 4.6, 21, 19, 2)
    c.ellipse("steel", 3.6, 6.4, 3.6, 2.6)
    c.ellipse("steel", 20.4, 6.4, 3.6, 2.6)
    c.rrect("steel", 7.6, 0.4, 16.4, 6, 1)
    c.rect("pink", 8.6, 2.6, 15.4, 3.6)
    c.rect("tan", 5, 9.6, 18.4, 11)
    c.rect("tan", 5, 13, 19, 15)
    c.ellipse("pink", 12, 12, 1.4, 0.9)
    if c.hd():
        for x in (2, 4.2, 19.6, 21.8): rivet(c, x, 5.4)
        c.rect("gold", 11, 12.8, 13.2, 15.2)            # belt buckle
        c.line((9.6, 0.8), (9.6, 2.4), "f0ecf2")
        c.line((4.2, 21.4), (9.4, 21.4), "3e2440"); c.line((14.6, 21.4), (19.8, 21.4), "3e2440")
        c.dot(10.4, 3, "ffffff", 1)


def hunter(c):
    c.rect("olive", 3.6, 2.6, 13.4, 13)
    c.poly("olive", [(1.6, 0.6), (5.4, 2.8), (3.6, 6)])
    c.poly("olive", [(15.4, 0.6), (11.6, 2.8), (13.4, 6)])
    c.rect("olive", 3.6, 12, 7, 16)
    c.rect("olive", 10, 12, 13.4, 16)
    c.rect("hide", 4.6, 4.6, 7.4, 6.4); c.rect("hide", 9.6, 4.6, 12.4, 6.4)
    c.dot(5, 5, "e0f870"); c.dot(6, 5, "e0f870"); c.dot(10, 5, "e0f870"); c.dot(11, 5, "e0f870")
    c.dot(6, 8, "f8eed6"); c.dot(10, 8, "f8eed6")
    if c.hd():
        c.dot(6.4, 5.2, "191d10", 1); c.dot(10.4, 5.2, "191d10", 1)  # pupils
        c.line((3.8, 9.4), (13.2, 12.4), "4a3a2c", 2)    # leather strap
        c.dot(8.4, 10.6, "c0aa98", 1)
        c.line((7, 8.6), (9.6, 8.6), "2e3a20")
        c.rect("hide", 3.6, 15, 7, 16); c.rect("hide", 10, 15, 13.4, 16)


BASES = {"ballista": (24, 24, ballista, "1f1511"), "bell": (24, 24, bell, "1f1820"),
         "mortar": (24, 24, mortar, "1f1511"), "coil": (24, 24, coil, "1f1820"),
         "core": (27, 27, core, "102e3d")}
CHARS = {"player": (16, 16, player, "141822"), "grunt": (16, 14, grunt, "1f1511"),
         "heavy": (24, 22, heavy, "221220"), "hunter": (16, 16, hunter, "191d10")}
from foes_012 import FOES  # alpha 0.12: Broodsack, Mite, Sapper (+ keg), Glimmer
CHARS.update(FOES)


def draw_base(name, k, frame=None):
    w, h, fn, ol = BASES[name]
    if frame:
        c = Sprite(frame[0], frame[1], k, ol)
        fn(Shift(c, frame[2], frame[3]))
    else:
        c = Sprite(w, h, k, ol); fn(c)
    return c.render()


# ------------------------------------------------------------------ sprites.py enemies (+ HD extras)
def enemies_from_sprites_py(k):
    src = open(os.path.join(HERE, "sprites.py")).read().split("out = sys.argv[1]")[0]
    ns = {}
    exec(compile(src, "sprites.py", "exec"), ns)
    extras = {
        "darter": lambda c: (c.line((3, 7.2), (12, 7.2), "fff4d0"), c.line((4, 2.4), (8.6, 6.2), "a8601e"),
                             c.line((4, 12), (8.6, 8.4), "a8601e"), c.dot(12.2, 6.2, "ffffff", 1)),
        "harrier": lambda c: (c.line((3, 6.6), (4.6, 10.2), "5e3888"), c.line((15, 6.6), (13.4, 10.2), "5e3888"),
                              c.dot(7.4, 7.6, "ffffff", 1), c.dot(10.4, 7.6, "ffffff", 1)),
        "mender": lambda c: (c.line((5.4, 9), (4, 15), "3c7c58"), c.line((10.6, 9), (12, 15), "3c7c58"),
                             c.dot(12.4, 9.4, "ffffff", 1), c.line((12, 7.6), (14, 7.6), "a06a28"),
                             c.dot(7.2, 6.2, "ffffff", 1), c.dot(9.2, 6.2, "ffffff", 1)),
        "breaker": lambda c: (c.dot(14.6, 16.4, "ffffff", max(1, round(c.k))),
                              c.line((12.6, 9.6), (19.6, 9.6), "ff6a2a")),
    }
    out = {}
    for name in ("darter", "harrier", "mender", "breaker"):
        holder = {}

        class C(Sprite):
            def __init__(s, w, h, outline): super().__init__(w, h, k, outline); holder["c"] = s

            def render(s, outline=True):
                if s.hd(): extras[name](s)
                return Sprite.render(s, outline)
        ns["Canvas"] = C
        out[name] = ns[name]()
    return out


# ------------------------------------------------------------------ tower stage looks via tower_stages.py
def stage_looks(k):
    src = open(os.path.join(HERE, "tower_stages.py")).read().split('if __name__ == "__main__":')[0]
    ns = {"__file__": os.path.join(HERE, "tower_stages.py")}
    exec(compile(src, "tower_stages.py", "exec"), ns)

    class L(Sprite):
        def __init__(s): super().__init__(28, 28, k, "1f1820")

        def line(s, pts, col):   # shape pass: legacy 1-cell strings/specks dropped
            pass

        def px(s, x, y, col):
            pass

        def clear(s, x0, y0, x1, y1): Sprite.clear(s, x0, y0, x1, y1)

    def stack(name, *layers, erase=None):
        img = draw_base(name, k, frame=(28, 28, 2, 4))
        for l in layers:
            img.alpha_composite(l.render() if isinstance(l, Sprite) else l)
        return img
    ns["Layer"] = L; ns["stack"] = stack

    def ballista_siege_2():
        # readability pass: Storm Volley as one wide double bow + three iron-headed bolts,
        # without the magazine, armour plates and string lines of the 24 px recipe
        l = L()
        l.poly("wood", [(1, 11), (12, 8.8), (16, 8.8), (27, 11), (27, 13.4), (16, 11.2), (12, 11.2), (1, 13.4)])
        for x0 in (8, 13, 18):
            l.rect("tan", x0 + 0.8, 3.6, x0 + 2.2, 17)
            l.poly("orange", [(x0 - 0.4, 4.4), (x0 + 1.5, 0.2), (x0 + 3.4, 4.4)])
        l.rect("orange", 0, 10.4, 2.6, 14.2)
        l.rect("orange", 25.4, 10.4, 28, 14.2)
        return stack("ballista", l)
    ns["ballista_siege_2"] = ballista_siege_2
    ns["LOOKS"]["ballista"][0] = (ns["ballista_siege_1"], ballista_siege_2)
    out = {}
    for t, paths in ns["LOOKS"].items():
        for p, (s1, s2) in enumerate(paths):
            out[f"{t}_{p}_1"] = s1(); out[f"{t}_{p}_2"] = s2()
    return out


def calm_light():
    """Readability pass: 3 broad light steps instead of 6, no cool rim pixels."""
    shade.STEPS = [0.72, 0.98, 1.12]
    shade.RIM_ON = False


GROUNDED = {"ballista", "bell", "mortar", "coil", "core", "heavy", "breaker"}


def relight(name, img, k):
    grounded = name.split("_")[0] in GROUNDED
    ext = round(1.5 * k) if grounded else 0  # shape pass: 2 px side face at 32 px
    if ext:
        pad = Image.new("RGBA", (img.width, img.height + ext), (0, 0, 0, 0)); pad.paste(img, (0, 0)); img = pad
    shade.STRENGTH = 1.0 if grounded else 0.8  # readability pass (was 1.7 / 1.4)
    calm_light()
    shade.EXTRUDE = ext
    return shade.shade(img)


def build(k):
    flat = {}
    for n in BASES: flat[n] = draw_base(n, k)
    for n, (w, h, fn, ol) in CHARS.items():
        c = Sprite(w, h, k, ol); fn(c); flat[n] = c.render()
    flat.update(enemies_from_sprites_py(k))
    flat.update(stage_looks(k))
    lit = {n: relight(n, im, k) for n, im in flat.items()}
    return flat, lit


if __name__ == "__main__":
    out, k = sys.argv[1], float(sys.argv[2])
    flat, lit = build(k)
    os.makedirs(os.path.join(out, "flat"), exist_ok=True)
    for n in flat:
        flat[n].save(os.path.join(out, "flat", n + ".png"))
        lit[n].save(os.path.join(out, n + ".png"))
    print("ok", len(lit), "sprites at k =", k)
