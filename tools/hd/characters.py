"""Mock-ups of the four playable characters (character select proposal, 2026-12-01).
  python3 characters.py <out_dir> [k]     k = 4/3 is the game's 32 px tier (16-unit chars -> 21 px)
Same Warm & Soft canvas as hd_sprites.py: 5-tone ramps, lit top-left, coloured outline."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from hdkit import Sprite
import hd_sprites


def courier(c):
    hd_sprites.player(c)


def kestrel(c):
    # slim sprinter: pointed feather cap with a visor, long orange scarf streaming back, light legs
    c.ramp("suit", ["d8ecff", "a8c8e8", "7898c0", "56709a", "38486a"])
    c.ramp("cap", ["ffe0b8", "ffb060", "f08a3c", "b8581e", "6e3010"])
    c.ramp("shade", ["3a4862", "263044", "1a2234", "141a2a", "0e121c"])
    c.rect("hide", 5.4, 12.4, 7.2, 16)
    c.rect("hide", 8.8, 12.4, 10.6, 16)
    c.poly("suit", [(5.0, 7.6), (11.0, 7.6), (11.8, 13.4), (4.2, 13.4)])
    c.ellipse("cap", 8, 5.0, 4.2, 4.4)
    c.poly("cap", [(6.0, 1.6), (10.0, 0.8), (15.4, 2.6), (11.8, 4.6)])      # swept-back crest
    c.ellipse("shade", 8, 6.2, 3.2, 1.7)                                   # face under the visor
    c.poly("ember", [(4.0, 8.0), (12.0, 8.0), (12.2, 9.8), (4.0, 9.8)])   # scarf wrap
    c.poly("ember", [(4.4, 8.2), (0.2, 7.8), (0.0, 10.8), (2.2, 9.8), (4.4, 10.0)])  # scarf tail
    c.dot(6.4, 6.0, "ffe066"); c.dot(9.0, 6.0, "ffe066")
    if c.hd():
        c.line((9.6, 1.4), (14.4, 2.6), "fff0d8")                          # crest highlight
        c.rect("tan", 5.4, 15.0, 7.2, 16); c.rect("tan", 8.8, 15.0, 10.6, 16)  # light shoes
        c.line((5.6, 11.4), (10.4, 11.4), "a8c8e8")
        c.dot(6.4, 5.8, "ffffff", 1); c.dot(9.0, 5.8, "ffffff", 1)


def lamplighter(c):
    # broad brimmed hat, long plum coat, a glowing lantern held out front-right
    c.ramp("coat", ["ecc4e0", "c492b8", "a26e9c", "80507e", "5e3860"])
    c.ramp("hat", ["9a8a70", "6a5a48", "4e4034", "3a2e24", "251c16"])
    c.ramp("face", ["fff2dc", "f2d0a8", "d8a87c", "b07c58", "7a5038"])
    c.rect("hide", 5.0, 13.6, 7.2, 16)
    c.rect("hide", 8.6, 13.6, 10.8, 16)
    c.poly("coat", [(4.8, 7.2), (11.2, 7.2), (12.6, 14.2), (3.4, 14.2)])
    c.ellipse("face", 8, 6.6, 2.8, 2.2)
    c.ellipse("hat", 8, 4.2, 6.6, 1.6)                                      # brim
    c.rrect("hat", 5.0, 0.6, 11.0, 4.4, 1.2)                               # crown
    c.rect("gold", 12.0, 9.2, 15.6, 13.4)                                  # lantern body
    c.rect("hat", 12.6, 8.2, 15.0, 9.2)                                    # lantern cap
    if c.hd():
        c.rect("yellow", 12.8, 10.0, 14.8, 12.6)                           # flame window
        c.dot(13.6, 10.8, "ffffff", 2)
        c.line((13.8, 7.0), (13.8, 8.2), "3a2e24")                         # handle
        c.line((5.0, 3.6), (11.0, 3.6), "c8962a")                          # hat band
        c.dot(6.8, 6.4, "3a2e24", 1); c.dot(9.2, 6.4, "3a2e24", 1)         # eyes
        c.line((8.0, 8.0), (8.0, 13.6), "5e3860")                          # coat seam
        c.dot(7.0, 9.6, "f4c840", 1); c.dot(7.0, 11.4, "f4c840", 1)        # buttons


def warden(c):
    # stocky guard: rounded steel helm with a slit, wide body, big wooden round shield on the left
    c.ramp("body", ["c8dcf0", "94acc8", "7088ac", "52648a", "3a4862"])
    c.ramp("helm", ["f0ecf2", "d4cad6", "ada2b0", "857a88", "5c5060"])
    c.rect("hide", 4.4, 13.2, 7.4, 16)
    c.rect("hide", 8.8, 13.2, 11.8, 16)
    c.rrect("body", 3.0, 6.8, 13.4, 14.0, 1.6)
    c.ellipse("helm", 8.4, 4.6, 4.4, 4.2)
    c.rect("hide", 5.6, 4.4, 11.2, 5.6)                                    # eye slit
    c.ellipse("wood", 3.4, 10.4, 3.4, 3.8)                                 # shield
    c.ellipse("steel", 3.4, 10.4, 1.3, 1.4)                                # boss
    if c.hd():
        c.dot(7.0, 4.8, "ffe066", 1); c.dot(9.8, 4.8, "ffe066", 1)         # eyes in the slit
        c.line((8.4, 0.6), (8.4, 3.0), "f0ecf2")                           # crest ridge
        c.rect("gold", 9.0, 10.8, 12.6, 11.8)                              # belt
        c.dot(5.8, 2.4, "ffffff", 1)


CHARS = {"courier": (courier, "141822"), "kestrel": (kestrel, "1c1a2a"),
         "lamplighter": (lamplighter, "221420"), "warden": (warden, "161c2a")}


def render(name, k):
    fn, ol = CHARS[name]
    c = Sprite(16, 16, k, ol)
    fn(c)
    return c.render()




def build_game_sprites(out, k=4.0 / 3.0):
    """Game sprites for the 0.13 character select: <id>.png, <id>@0..3 (run), <id>_dash@0..1,
    relit like hd_sprites.py. Chuddy (the courier) keeps the existing player sprites."""
    import hd_animate
    from hd_sprites import relight
    hd_animate.K = k
    for n in ("kestrel", "lamplighter", "warden"):
        flat = render(n, k)
        jobs = {n: [flat], n + "@": hd_animate.walker(flat, 11), n + "_dash@": hd_animate.player_dash(flat)}
        for key, frames in jobs.items():
            for i, im in enumerate(frames):
                name = key + (str(i) if key.endswith("@") else "")
                relight("player", im, k).save(os.path.join(out, name + ".png"))


if __name__ == "__main__":
    out = sys.argv[1]
    k = float(sys.argv[2]) if len(sys.argv) > 2 else 4.0 / 3.0
    os.makedirs(out, exist_ok=True)
    if len(sys.argv) > 3 and sys.argv[3] == "game":
        build_game_sprites(out, k)
    else:
        for n in CHARS:
            render(n, k).save(os.path.join(out, n + ".png"))
