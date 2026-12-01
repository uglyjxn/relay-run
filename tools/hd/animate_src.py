"""Frame animations for Relay Run (alpha 0.6).
Builds simple frame-by-frame cycles from the flat Warm & Soft sprites by moving whole
pixel groups (legs, wings, body) on the pixel grid, so every frame stays crisp pixel art.
The frames are then relit with shade.py like the still sprites.

  walkers  (player, hunter, heavy, breaker): 4-frame walk, legs lift and stride, body bobs
  grunt    : 4-frame waddle (feet alternate, body squash and stretch)
  mender   : 4-frame robe sway with a swinging lamp
  darter   : 4-frame wing beat (wings fold toward the body and open again)
  harrier  : 4-frame bat flap (wing tips up, level, down, level)
  player   : + 2-frame dash (lean forward, legs tucked)

Usage: python3 tools/animate.py <flat_in_dir> <flat_out_dir>
Writes <name>@<frame>.png (frame 0..3) and player_dash@0/1.png."""
import sys, os
from PIL import Image

HIP = {"player": 11, "hunter": 12, "heavy": 17, "breaker": 24}


def load(src, name):
    return Image.open(os.path.join(src, name + ".png")).convert("RGBA")


def blank(img):
    return Image.new("RGBA", img.size, (0, 0, 0, 0))


def paste_region(dst, src, box, dx, dy):
    """Copy the opaque pixels of src inside box (x0,y0,x1,y1) to dst, shifted by dx,dy."""
    sp = src.load(); dp = dst.load(); w, h = src.size
    x0, y0, x1, y1 = box
    for y in range(y0, y1):
        for x in range(x0, x1):
            c = sp[x, y]
            if c[3] == 0: continue
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h:
                dp[nx, ny] = c


def bbox_x(img, y0, y1):
    p = img.load(); xs = [x for y in range(y0, y1) for x in range(img.width) if p[x, y][3]]
    return (min(xs), max(xs) + 1) if xs else (0, img.width)


def walker(img, hip):
    """4 frames: contact / left leg up / contact / right leg up. The body bobs 1 px down on
    contact frames; a lifted leg rises 1 px and strides 1 px forward (to the right)."""
    w, h = img.size
    lx0, lx1 = bbox_x(img, hip, h)
    mid = (lx0 + lx1) // 2
    frames = []
    for f in range(4):
        out = blank(img)
        body_dy = 1 if f in (0, 2) else 0
        # legs first (drawn under the body's lower edge)
        for side, (a, b) in enumerate(((lx0, mid), (mid, lx1))):
            lifted = (f == 1 and side == 0) or (f == 3 and side == 1)
            back = (f == 1 and side == 1) or (f == 3 and side == 0)
            dx = 1 if lifted else (-1 if back else 0)
            dy = -1 if lifted else 0
            paste_region(out, img, (a, hip, b, h), dx, dy)
        paste_region(out, img, (0, 0, w, hip), 0, body_dy)
        frames.append(out)
    return frames


def grunt(img):
    w, h = img.size
    feet = h - 2
    frames = []
    for f in range(4):
        out = blank(img)
        # feet alternate: front pair / back pair lift
        lx0, lx1 = bbox_x(img, feet, h)
        mid = (lx0 + lx1) // 2
        paste_region(out, img, (lx0, feet, mid, h), 0, -1 if f == 1 else 0)
        paste_region(out, img, (mid, feet, lx1, h), 0, -1 if f == 3 else 0)
        body = img.crop((0, 0, w, feet))
        if f in (1, 3):   # stretch: 1 px taller, 1 px narrower (bottom-anchored)
            body2 = body.resize((w - 2, feet + 1), Image.NEAREST)
            out.alpha_composite(body2, (1, -1))
        elif f == 2:      # squash: 1 px shorter, wider
            body2 = body.resize((w, feet - 1), Image.NEAREST)
            out.alpha_composite(body2, (0, 1))
        else:
            out.alpha_composite(body, (0, 0))
        frames.append(out)
    return frames


def mender(img):
    w, h = img.size
    frames = []
    for f, sway in enumerate((0, 1, 0, -1)):
        out = blank(img)
        # robe hem sways, hood stays, lamp (right side) swings opposite
        paste_region(out, img, (0, 11, 11, h), sway, 0)
        paste_region(out, img, (0, 0, 11, 11), 0, 0)
        paste_region(out, img, (11, 0, w, h), -sway, 1 if sway != 0 else 0)
        frames.append(out)
    return frames


def darter(img):
    """Wings: rows above / below the body band fold toward it and open again."""
    w, h = img.size
    band0, band1 = 5, 9      # body rows
    frames = []
    for f, k in enumerate((0, 1, 2, 1)):   # 0 open, 1 half, 2 folded
        out = blank(img)
        top = img.crop((0, 0, w, band0))
        bot = img.crop((0, band1 + 1, w, h))
        if k:
            th = max(1, band0 - 2 * k)
            top = top.resize((w, th), Image.NEAREST)
            bot = bot.resize((w, max(1, (h - band1 - 1) - 2 * k)), Image.NEAREST)
            out.alpha_composite(top, (0, band0 - th))
            out.alpha_composite(bot, (0, band1 + 1))
        else:
            out.alpha_composite(top, (0, 0))
            out.alpha_composite(bot, (0, band1 + 1))
        paste_region(out, img, (0, band0, w, band1 + 1), 0, 0)
        frames.append(out)
    return frames


def harrier(img):
    """Bat flap: wing columns (outside the body) move up / level / down / level."""
    w, h = img.size
    frames = []
    for f, dy in enumerate((-2, 0, 2, 0)):
        out = blank(img)
        for (a, b) in ((0, 6), (12, w)):
            paste_region(out, img, (a, 0, b, h), 0, dy)
        for (a, b, d) in ((6, 7, dy // 2), (11, 12, dy // 2)):
            paste_region(out, img, (a, 0, b, h), 0, d)
        paste_region(out, img, (7, 0, 11, h), 0, -dy // 2)
        frames.append(out)
    return frames


def player_dash(img):
    """Lean forward: rows shift right more toward the top; legs tucked up 1 px."""
    w, h = img.size
    hip = HIP["player"]
    out = []
    for f, lean in enumerate((2, 1)):
        o = blank(img)
        paste_region(o, img, (0, hip, w, h), -1, -1)
        for y in range(hip):
            dx = int(round(lean * (hip - y) / hip))
            paste_region(o, img, (0, y, w, y + 1), dx, 0)
        out.append(o)
    return out


if __name__ == "__main__":
    src, dst = sys.argv[1], sys.argv[2]
    os.makedirs(dst, exist_ok=True)
    jobs = {}
    for n, hip in HIP.items():
        jobs[n] = walker(load(src, n), hip)
    jobs["grunt"] = grunt(load(src, "grunt"))
    jobs["mender"] = mender(load(src, "mender"))
    jobs["darter"] = darter(load(src, "darter"))
    jobs["harrier"] = harrier(load(src, "harrier"))
    for n, frames in jobs.items():
        for i, im in enumerate(frames):
            im.save(os.path.join(dst, f"{n}@{i}.png"))
    for i, im in enumerate(player_dash(load(src, "player"))):
        im.save(os.path.join(dst, f"player_dash@{i}.png"))
    print("ok", sum(len(f) for f in jobs.values()) + 2, "frames")
