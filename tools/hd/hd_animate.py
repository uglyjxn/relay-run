"""4-frame animations for the HD sprites: the same motions as tools/animate.py (alpha 0.6),
with every row/column and offset scaled by k so the cycles read the same at 32 px.
  python3 hd_animate.py <flat_in_dir> <out_dir> <k>
Writes flat frames to <out_dir>/flat and relit frames (shade.py, like the game) to <out_dir>."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from PIL import Image
import shade
from animate_src import load, blank, paste_region, bbox_x

K = 4 / 3
def S(v): return max(1, round(v * K)) if v > 0 else (-max(1, round(-v * K)) if v < 0 else 0)
HIP = {"player": 11, "hunter": 12, "heavy": 17, "breaker": 24}


def walker(img, hip):
    w, h = img.size; hip = S(hip)
    lx0, lx1 = bbox_x(img, hip, h); mid = (lx0 + lx1) // 2
    frames = []
    for f in range(4):
        out = blank(img)
        body_dy = S(1) if f in (0, 2) else 0
        for side, (a, b) in enumerate(((lx0, mid), (mid, lx1))):
            lifted = (f == 1 and side == 0) or (f == 3 and side == 1)
            back = (f == 1 and side == 1) or (f == 3 and side == 0)
            dx = S(1) if lifted else (S(-1) if back else 0)
            dy = S(-1) if lifted else 0
            paste_region(out, img, (a, hip, b, h), dx, dy)
        paste_region(out, img, (0, 0, w, hip), 0, body_dy)
        frames.append(out)
    return frames


def grunt(img):
    w, h = img.size; feet = h - S(2); frames = []
    for f in range(4):
        out = blank(img)
        lx0, lx1 = bbox_x(img, feet, h); mid = (lx0 + lx1) // 2
        paste_region(out, img, (lx0, feet, mid, h), 0, S(-1) if f == 1 else 0)
        paste_region(out, img, (mid, feet, lx1, h), 0, S(-1) if f == 3 else 0)
        body = img.crop((0, 0, w, feet)); d = S(1)
        if f in (1, 3):
            out.alpha_composite(body.resize((w - 2 * d, feet + d), Image.NEAREST), (d, -d))
        elif f == 2:
            out.alpha_composite(body.resize((w, feet - d), Image.NEAREST), (0, d))
        else:
            out.alpha_composite(body, (0, 0))
        frames.append(out)
    return frames


def mender(img):
    w, h = img.size; frames = []; cut = S(11)
    for f, sway in enumerate((0, 1, 0, -1)):
        out = blank(img); sw = S(sway)
        paste_region(out, img, (0, cut, cut, h), sw, 0)
        paste_region(out, img, (0, 0, cut, cut), 0, 0)
        paste_region(out, img, (cut, 0, w, h), -sw, S(1) if sway else 0)
        frames.append(out)
    return frames


def darter(img):
    w, h = img.size; band0, band1 = S(5), S(9); frames = []
    for f, k in enumerate((0, 1, 2, 1)):
        out = blank(img)
        top = img.crop((0, 0, w, band0)); bot = img.crop((0, band1 + 1, w, h))
        if k:
            th = max(1, band0 - S(2 * k))
            top = top.resize((w, th), Image.NEAREST)
            bot = bot.resize((w, max(1, (h - band1 - 1) - S(2 * k))), Image.NEAREST)
            out.alpha_composite(top, (0, band0 - th)); out.alpha_composite(bot, (0, band1 + 1))
        else:
            out.alpha_composite(top, (0, 0)); out.alpha_composite(bot, (0, band1 + 1))
        paste_region(out, img, (0, band0, w, band1 + 1), 0, 0)
        frames.append(out)
    return frames


def harrier(img):
    w, h = img.size; frames = []
    for f, dy in enumerate((-2, 0, 2, 0)):
        out = blank(img); d = S(dy); half = S(dy / 2) if dy else 0
        for (a, b) in ((0, S(6)), (S(12), w)): paste_region(out, img, (a, 0, b, h), 0, d)
        for (a, b) in ((S(6), S(7)), (S(11), S(12))): paste_region(out, img, (a, 0, b, h), 0, half)
        paste_region(out, img, (S(7), 0, S(11), h), 0, -half)
        frames.append(out)
    return frames


def player_dash(img):
    w, h = img.size; hip = S(HIP["player"]); out = []
    for f, lean in enumerate((2, 1)):
        o = blank(img); L = S(lean)
        paste_region(o, img, (0, hip, w, h), S(-1), S(-1))
        for y in range(hip):
            paste_region(o, img, (0, y, w, y + 1), int(round(L * (hip - y) / hip)), 0)
        out.append(o)
    return out


def pad(img, n):
    """Room around the sprite so moving parts are not clipped."""
    o = Image.new("RGBA", (img.width + 2 * n, img.height + 2 * n), (0, 0, 0, 0)); o.paste(img, (n, n)); return o


if __name__ == "__main__":
    src, dst, K = sys.argv[1], sys.argv[2], float(sys.argv[3])
    os.makedirs(os.path.join(dst, "flat"), exist_ok=True)
    jobs = {}
    for n, hip in HIP.items(): jobs[n] = walker(load(src, n), hip)
    jobs["grunt"] = grunt(load(src, "grunt")); jobs["mender"] = mender(load(src, "mender"))
    jobs["darter"] = darter(load(src, "darter")); jobs["harrier"] = harrier(load(src, "harrier"))
    jobs["player_dash"] = player_dash(load(src, "player"))
    # alpha 0.12 foes
    jobs["broodsack"] = grunt(load(src, "broodsack")); jobs["mite"] = grunt(load(src, "mite"))
    jobs["sapper"] = walker(load(src, "sapper"), 12); jobs["glimmer"] = harrier(load(src, "glimmer"))
    total = 0
    for n, frames in jobs.items():
        big = n in ("heavy", "breaker")
        for i, im in enumerate(frames):
            im.save(os.path.join(dst, "flat", f"{n}@{i}.png"))
            ext = round(1.5 * K) if big else 0
            if ext:
                p = Image.new("RGBA", (im.width, im.height + ext), (0, 0, 0, 0)); p.paste(im, (0, 0)); im = p
            shade.STRENGTH = 1.0 if big else 0.8; shade.STEPS = [0.72, 0.98, 1.12]; shade.RIM_ON = False; shade.EXTRUDE = ext
            shade.shade(im).save(os.path.join(dst, f"{n}@{i}.png")); total += 1
    print("ok", total, "frames at k =", K)
