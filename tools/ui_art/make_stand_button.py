#!/usr/bin/env python3
"""Last Stand title button: three pixel-art looks for jan to pick from (2026-12-13). jan picked C "Blood Seal".

    python3 tools/ui_art/make_stand_button.py OUTDIR [TITLE_SHOT_2X.png]
    python3 tools/ui_art/make_stand_button.py --install      # frames for the game (art/ui/stand_btn/)

Writes, per look (iron / gate / seal), the button art at 1 art px = 1 base px for the idle and
selected states and 4 animation frames, plus (with a 1280x720 title screenshot) mock-ups of the
title screen and 4x close-ups. Nothing here is installed into the game yet.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
from make_vault import PAL, hx, canvas, put, rect, grid, rivet  # noqa: E402

BW, BH = 176, 23          # the title button (Hud.menu_item_rect)
M = 14                    # margin around it for decorations
CW, CH = BW + 2 * M, BH + M + 32   # room below for chains / banner
FONT = os.path.join(REPO, "art", "fonts", "Jersey20-Regular.ttf")


def load(path):
    return np.array(Image.open(os.path.join(REPO, path)).convert("RGBA"))


def blit(dst, src, x, y):
    h, w = src.shape[:2]
    for yy in range(h):
        for xx in range(w):
            if src[yy, xx, 3] > 0:
                put(dst, x + xx, y + yy, src[yy, xx])


def glow(dst, cx, cy, r, col, strength):
    """Soft additive light (only where something is already drawn or on empty pixels, as faint alpha)."""
    H, W = dst.shape[:2]
    ys, xs = np.mgrid[0:H, 0:W]
    d = np.sqrt((xs - cx) ** 2 + ((ys - cy) * 1.3) ** 2) / r
    k = np.clip(1.0 - d, 0, 1) ** 2 * strength
    # dither to 3 steps so it stays pixel art
    k = np.floor(k * 3.0 + ((xs + ys) % 2) * 0.5) / 3.0
    a = dst[..., 3].astype(np.float32)
    rgb = dst[..., :3].astype(np.float32)
    add = np.array(col[:3], np.float32)
    lit = np.where(a[..., None] > 0, np.clip(rgb + add * k[..., None] * 0.55, 0, 255), rgb)
    dst[..., :3] = lit.astype(np.uint8)   # light only what is drawn (no halo box on the menu scene)


def nine(src, w, h, m):
    sh, sw = src.shape[:2]
    out = canvas(w, h)
    im = Image.fromarray(src)
    def part(sx0, sy0, sx1, sy1, dx0, dy0, dx1, dy1):
        if dx1 <= dx0 or dy1 <= dy0:
            return
        p = im.crop((sx0, sy0, sx1, sy1)).resize((dx1 - dx0, dy1 - dy0), Image.NEAREST)
        out[dy0:dy1, dx0:dx1] = np.array(p)
    xs = [(0, m, 0, m), (m, sw - m, m, w - m), (sw - m, sw, w - m, w)]
    ys = [(0, m, 0, m), (m, sh - m, m, h - m), (sh - m, sh, h - m, h)]
    for (sx0, sx1, dx0, dx1) in xs:
        for (sy0, sy1, dy0, dy1) in ys:
            part(sx0, sy0, sx1, sy1, dx0, dy0, dx1, dy1)
    return out


KEEP = grid([          # 13x15 keep emblem
    "k.kk.kkk.kk.k",
    "k5k45k5k45k4k",
    "k44444444444k",
    ".k333333333k.",
    ".k332333233k.",
    ".k333333333k.",
    ".k332kkk233k.",
    ".k33k.o.k33k.",
    ".k32kOOOk23k.",
    ".k33kooOk33k.",
    ".k22koook22k.",
    "k22222222222k",
    "k3333333333kk",
    "k22222222222k",
    ".kkkkkkkkkkk.",
])

SKULL = load("art/ui/vault/skull.png")
BRAZ = [load("art/ui/vault/brazier_%d.png" % i) for i in range(4)]
CHAIN = load("art/ui/vault/chain_v.png")


# ------------------------------------------------------------------ A: Iron Gate
def look_iron(sel, f):
    img = canvas(CW, CH)
    x0, y0 = M, M
    edge_hi, edge, edge_lo = (PAL["4"], PAL["3"], PAL["2"])
    if sel:
        edge_hi, edge = hx("d89070"), hx("a85a40")
    rect(img, x0, y0, BW, BH, PAL["k"])
    rect(img, x0 + 1, y0 + 1, BW - 2, BH - 2, edge)
    rect(img, x0 + 1, y0 + 1, BW - 2, 1, edge_hi)
    rect(img, x0 + 1, y0 + 1, 1, BH - 2, edge_hi)
    rect(img, x0 + 1, y0 + BH - 2, BW - 2, 1, edge_lo)
    rect(img, x0 + BW - 2, y0 + 1, 1, BH - 2, edge_lo)
    rect(img, x0 + 3, y0 + 3, BW - 6, BH - 6, PAL["k"])
    fill = hx("1e1418") if not sel else hx("2a1414")
    rect(img, x0 + 4, y0 + 4, BW - 8, BH - 8, fill)
    # dark-red inner line, brushed rows
    line = PAL["d"] if not sel else PAL["r"]
    rect(img, x0 + 4, y0 + 4, BW - 8, 1, line)
    rect(img, x0 + 4, y0 + BH - 5, BW - 8, 1, line)
    for yy in range(y0 + 6, y0 + BH - 6, 3):
        for xx in range(x0 + 5, x0 + BW - 5):
            if (xx * 7 + yy * 3) % 11 == 0:
                put(img, xx, yy, hx("2a2026") if not sel else hx("3a1c1c"))
    # corner rivets + bolt strips
    for rx in (x0 + 2, x0 + BW - 5):
        for ry in (y0 + 2, y0 + BH - 5):
            rivet(img, rx, ry)
    # emblem plates left / right
    for px in (x0 + 4, x0 + BW - 24):
        rect(img, px, y0 + 3, 20, BH - 6, PAL["k"])
        rect(img, px + 1, y0 + 4, 18, BH - 8, hx("2a2428"))
        rect(img, px + 1, y0 + 4, 18, 1, PAL["3"])
    keep = KEEP.copy()
    if sel and f % 2:
        keep[keep[..., 0] == PAL["o"][0]] = PAL["O"]
    blit(img, keep, x0 + 7, y0 + 4)
    blit(img, SKULL, x0 + BW - 22, y0 + 4)
    if sel:
        # red-hot outline and rising embers
        for xx in range(x0 - 1, x0 + BW + 1):
            put(img, xx, y0 - 1, (*PAL["R"][:3], 150))
            put(img, xx, y0 + BH, (*PAL["R"][:3], 150))
        for yy in range(y0, y0 + BH):
            put(img, x0 - 1, yy, (*PAL["R"][:3], 150))
            put(img, x0 + BW, yy, (*PAL["R"][:3], 150))
        rs = np.random.default_rng(3)
        for i in range(10):
            ex = x0 + 10 + int(rs.integers(0, BW - 20))
            ph = int(rs.integers(0, 12))
            ey = y0 - 2 - ((f * 3 + ph) % 12)
            put(img, ex + (f + i) % 2, ey, PAL["o"] if (i + f) % 3 else PAL["O"])
        glow(img, x0 + 13, y0 + 12, 22, PAL["o"], 0.6)
    return img, (hx("e8c8b0") if not sel else hx("fff2b8"))


# ------------------------------------------------------------------ B: Keep Gate
def look_gate(sel, f):
    img = canvas(CW, CH)
    x0, y0 = M, M
    stone, stone_hi, stone_lo, mortar = hx("3e3842"), hx("5e5664"), hx("2a252e"), hx("1c181f")
    # merlons on the top edge
    mx = x0 + 6
    while mx + 10 <= x0 + BW - 4:
        rect(img, mx, y0 - 5, 10, 6, PAL["k"])
        rect(img, mx + 1, y0 - 4, 8, 5, stone)
        rect(img, mx + 1, y0 - 4, 8, 1, stone_hi)
        rect(img, mx + 8, y0 - 4, 1, 5, stone_lo)
        if sel:
            rect(img, mx + 1, y0 - 4, 8, 1, hx("e0a070"))
        mx += 17
    # body: bricks
    rect(img, x0, y0, BW, BH, PAL["k"])
    rect(img, x0 + 1, y0 + 1, BW - 2, BH - 2, stone)
    for row, yy in enumerate(range(y0 + 1, y0 + BH - 1, 5)):
        rect(img, x0 + 1, yy, BW - 2, 1, stone_hi if row == 0 else mortar)
        off = 0 if row % 2 else 7
        for xx in range(x0 + 1 + off, x0 + BW - 1, 14):
            rect(img, xx, yy, 1, 5, mortar)
            put(img, xx + 1, yy + 1, stone_hi)
    rect(img, x0 + 1, y0 + BH - 2, BW - 2, 1, stone_lo)
    # dark arched recess for the label
    rect(img, x0 + 34, y0 + 4, BW - 68, BH - 6, PAL["k"])
    rect(img, x0 + 35, y0 + 5, BW - 70, BH - 7, hx("140f12") if not sel else hx("2a1410"))
    rect(img, x0 + 35, y0 + 5, BW - 70, 1, hx("3a1c18") if not sel else hx("8a3a20"))
    # braziers outside the corners
    b = BRAZ[f % 4] if sel else BRAZ[(f // 2) % 4]
    for bx in (x0 - 12, x0 + BW - 4):
        blit(img, b, bx, y0 + BH - 22)
    # banner hanging under the centre
    cx = x0 + BW // 2
    ban = grid([
        "kggggggggggggggk",
        "kRRRRRRRRRRRRRRk",
        "kRRrRRRRRRRRrRRk",
        "kRRRRRRkkRRRRRRk",
        "kRRRRRkOOkRRRRRk",
        "kRRRRRRkkRRRRRRk",
        "kRrRRRRRRRRRRrRk",
        "kRRRRRRRRRRRRRRk",
        "kRRRRRRk.kRRRRRk",
        "kRRRRRk...kRRRRk",
        ".kRRRk.....kRRk.",
        "..kkk.......kk..",
    ])
    blit(img, ban, cx - 8, y0 + BH - 1)
    if sel:
        glow(img, x0 - 4, y0 + 6, 20, PAL["o"], 0.8)
        glow(img, x0 + BW + 4, y0 + 6, 20, PAL["o"], 0.8)
    else:
        glow(img, x0 - 4, y0 + 6, 12, PAL["o"], 0.4)
        glow(img, x0 + BW + 4, y0 + 6, 12, PAL["o"], 0.4)
    return img, (hx("d8ccd8") if not sel else hx("ffe0b0"))


# ------------------------------------------------------------------ C: Blood Seal (on the menu's own wood)
def look_seal(sel, f):
    img = canvas(CW, CH)
    x0, y0 = M, M
    wood = nine(load("art/ui/trail/button_sel.png" if sel else "art/ui/trail/button.png"), BW, BH, 8)
    # a dark-red cloth band across the board
    blit(img, wood, x0, y0)
    for i in range(BH - 2):
        for k in range(6):
            xx = x0 + 22 + k + i // 3
            c = PAL["r"] if k not in (0, 5) else PAL["d"]
            if k == 1:
                c = PAL["R"]
            put(img, xx, y0 + 1 + i, c)
    # chains from the bottom edge with a skull charm
    for i, cxx in enumerate((x0 + BW - 40, x0 + BW - 22)):
        blit(img, CHAIN, cxx, y0 + BH - 1)
        # a small iron bead at the end of each chain (the next button sits 14 px below)
        for dx, dy, c in [(1, 7, "k"), (2, 7, "4"), (3, 7, "k"), (1, 8, "3"), (2, 8, "2"), (3, 8, "k"), (2, 9, "k")]:
            put(img, cxx + dx, y0 + BH - 1 + dy, PAL[c])
    # wax seal with the keep, over the left edge
    sx, sy, r = x0 + 3, y0 + 11, 10
    pulse = (1 if f % 4 in (1, 2) else 0) if sel else 0
    for yy in range(-r - 1, r + 2):
        for xx in range(-r - 1, r + 2):
            d = (xx * xx + yy * yy) ** 0.5
            wob = 0.6 * np.sin(np.arctan2(yy, xx) * 7)
            if d <= r + wob:
                c = PAL["r"]
                if d > r - 1.5 + wob:
                    c = PAL["d"]
                elif xx + yy < -6 and d > r - 4:
                    c = PAL["R"] if not pulse else PAL["o"]
                put(img, sx + xx, sy + yy, c)
            elif d <= r + 1.2 + wob:
                put(img, sx + xx, sy + yy, PAL["k"])
    emb = KEEP.copy()
    for c0, c1 in (("5", "R"), ("4", "R"), ("3", "r"), ("2", "d"), ("o", "O" if sel else "o"), ("O", "Y" if sel else "O")):
        m = np.all(emb == np.array(PAL[c0]), axis=-1)
        emb[m] = PAL[c1]
    m = np.all(emb == np.array(PAL["k"]), axis=-1)
    emb[m] = PAL["d"]
    blit(img, emb, sx - 6, sy - 7)
    # ribbon tails under the seal
    for i in range(9):
        for k in range(3):
            put(img, sx - 4 - i // 2 + k, sy + 9 + i, PAL["r"] if k else PAL["d"])
            put(img, sx + 2 + i // 3 + k, sy + 9 + i, PAL["R"] if k == 1 else PAL["r"])
    if sel:
        glow(img, sx, sy, 18, PAL["o"], 0.5 + 0.2 * pulse)
    return img, None   # text colour = the menu's own button colours


LOOKS = [("iron", "A  Iron Gate", look_iron), ("gate", "B  Keep Gate", look_gate), ("seal", "C  Blood Seal", look_seal)]


def label(im2x, cx, cy, txt, col, size=20):
    d = ImageDraw.Draw(im2x)
    font = ImageFont.truetype(FONT, size)
    w = d.textlength(txt, font=font)
    d.text((cx - w / 2 + 2, cy + 2), txt, font=font, fill=(0, 0, 0, 160), anchor="lm")
    d.text((cx - w / 2, cy), txt, font=font, fill=col, anchor="lm")


def install():
    """Write the frames the game draws: art/ui/stand_btn/<look>_<idle|sel>_<0-3>.png."""
    d = os.path.join(REPO, "art", "ui", "stand_btn")
    os.makedirs(d, exist_ok=True)
    for key, _name, fn in LOOKS:
        if key != "seal":   # jan picked C "Blood Seal"; only it ships
            continue
        for sel in (False, True):
            for f in range(4):
                art, _col = fn(sel, f)
                Image.fromarray(art).save(os.path.join(d, "%s_%s_%d.png" % (key, "sel" if sel else "idle", f)))


def main():
    if sys.argv[1] == "--install":
        install()
        return
    out = sys.argv[1]
    shot = sys.argv[2] if len(sys.argv) > 2 else None
    os.makedirs(out, exist_ok=True)
    TRAIL_BTN, TRAIL_SEL = (210, 188, 154, 255), (255, 242, 214, 255)
    for key, name, fn in LOOKS:
        for sel in (False, True):
            frames = []
            for f in range(4):
                art, col = fn(sel, f)
                if col is None:
                    col = TRAIL_SEL if sel else TRAIL_BTN
                frames.append((art, col))
            Image.fromarray(frames[0][0]).save(os.path.join(out, "%s_%s.png" % (key, "sel" if sel else "idle")))
            # 4x close-up (art at 4x, label rendered at 4x)
            zs = []
            for art, col in frames:
                z = Image.fromarray(art).resize((CW * 4, CH * 4), Image.NEAREST)
                bg = Image.new("RGBA", z.size, (24, 18, 22, 255))
                bg.alpha_composite(z)
                label(bg, CW * 2, (M + BH / 2) * 4 + 1, "Last Stand", col, 40)
                zs.append(bg.convert("RGB"))
            zs[0].save(os.path.join(out, "%s_%s_zoom.png" % (key, "sel" if sel else "idle")))
            zs[0].save(os.path.join(out, "%s_%s_zoom.gif" % (key, "sel" if sel else "idle")), save_all=True,
                       append_images=zs[1:], duration=160, loop=0)
        if shot:
            for sel in (False, True):
                base = Image.open(shot).convert("RGBA")
                art, col = fn(sel, 1)
                if col is None:
                    col = TRAIL_SEL if sel else TRAIL_BTN
                bx, by = 232, 184   # Last Stand is the 3rd title button when a save exists
                z = Image.fromarray(art).resize((CW * 2, CH * 2), Image.NEAREST)
                base.alpha_composite(z, ((bx - M) * 2, (by - M) * 2))
                label(base, (bx + BW / 2) * 2, (by + 16) * 2 - 11, "Last Stand", col, 20)
                base.convert("RGB").save(os.path.join(out, "%s_title%s.png" % (key, "_sel" if sel else "")))


if __name__ == "__main__":
    main()
