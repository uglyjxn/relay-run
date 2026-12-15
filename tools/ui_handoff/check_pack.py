#!/usr/bin/env python3
"""chud-run UI pack checker.  Needs only Python 3 + Pillow.

    python3 check_pack.py packs/<pack_name>                 check one pack
    python3 check_pack.py packs/<pack_name> --variant ember mock-ups prefer the variant "ember"
    python3 check_pack.py --all                             check every pack in packs/

What it does
  * ERRORS (exit code 1) for things the game cannot use: missing / unreadable files, bad manifest, 9-slice margins
    that do not fit, strips that do not divide into frames, empty pictures, masks that are not 16:9.
  * WARNINGS for style (the pack still passes): soft alpha, too many colours (blur / smoothing), pictures that look
    upscaled (deliver at 1 art px = 1 px!), live icons with a different size than the game piece, colour masks.
  * INFO: how much of each picture is off the Iron Vault palette (variation is welcome, this is only a hint).
  * Writes  <pack>/_check/  report.txt, sheet.png (every asset x4), stretch.png (9-slices / 3-slices / tiles /
    strips at real use sizes, x3), mock_shop.png and mock_hud.png (the pack in a 640x360 Last Stand layout, x2).
    Look at those pictures before you hand the pack over.
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT_PATH = os.path.join(HERE, "Preview", "fonts", "Jersey20-Regular.ttf")


# ------------------------------------------------------------------ helpers
def load_json(path):
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def font(px):
    try:
        f = ImageFont.truetype(FONT_PATH, px)
        return f
    except Exception:
        return ImageFont.load_default()


def hexrgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def pixels(im):
    f = getattr(im, "get_flattened_data", None)
    return list(f() if f else im.getdata())


class Report:
    def __init__(self):
        self.lines = []
        self.errors = 0
        self.warnings = 0

    def err(self, where, msg):
        self.errors += 1
        self.lines.append("ERROR   %-22s %s" % (where, msg))

    def warn(self, where, msg):
        self.warnings += 1
        self.lines.append("warning %-22s %s" % (where, msg))

    def info(self, where, msg):
        self.lines.append("info    %-22s %s" % (where, msg))


# ------------------------------------------------------------------ drawing a pack piece at a size (same rules as the game)
def tile_into(dst, src, box):
    x0, y0, x1, y1 = box
    w, h = src.size
    if w <= 0 or h <= 0:
        return
    y = y0
    while y < y1:
        x = x0
        while x < x1:
            cw, ch = min(w, x1 - x), min(h, y1 - y)
            piece = src.crop((0, 0, cw, ch))
            dst.alpha_composite(piece, (x, y))
            x += w
        y += h


def nine(dst, src, rect, m):
    """Draws a 9-slice like Godot's StyleBoxTexture with TILE_FIT (close enough: plain tile)."""
    x, y, w, h = [int(round(v)) for v in rect]
    sw, sh = src.size
    l, t, r, b = [max(0, int(v)) for v in m]
    if l + r >= sw or t + b >= sh:          # broken margins (reported as an error): draw with a 1/3 split
        l = r = sw // 3
        t = b = sh // 3
    if w < l + r or h < t + b:
        w, h = max(w, l + r), max(h, t + b)
    cm = src.crop((l, t, sw - r, sh - b))
    parts = [
        ((0, 0, l, t), (x, y)), ((sw - r, 0, sw, t), (x + w - r, y)),
        ((0, sh - b, l, sh), (x, y + h - b)), ((sw - r, sh - b, sw, sh), (x + w - r, y + h - b)),
    ]
    for crop, pos in parts:
        if crop[2] > crop[0] and crop[3] > crop[1]:
            dst.alpha_composite(src.crop(crop), pos)
    # edges
    if sw - l - r > 0:
        tile_into(dst, src.crop((l, 0, sw - r, t)), (x + l, y, x + w - r, y + t)) if t > 0 else None
        tile_into(dst, src.crop((l, sh - b, sw - r, sh)), (x + l, y + h - b, x + w - r, y + h)) if b > 0 else None
    if sh - t - b > 0:
        tile_into(dst, src.crop((0, t, l, sh - b)), (x, y + t, x + l, y + h - b)) if l > 0 else None
        tile_into(dst, src.crop((sw - r, t, sw, sh - b)), (x + w - r, y + t, x + w, y + h - b)) if r > 0 else None
    if cm.size[0] > 0 and cm.size[1] > 0:
        tile_into(dst, cm, (x + l, y + t, x + w - r, y + h - b))


def three_h(dst, src, cx, cy, w, cap):
    sw, sh = src.size
    x0 = int(round(cx - w / 2))
    y0 = int(round(cy - sh / 2))
    w = int(w)
    dst.alpha_composite(src.crop((0, 0, cap, sh)), (x0, y0))
    dst.alpha_composite(src.crop((sw - cap, 0, sw, sh)), (x0 + w - cap, y0))
    if sw - 2 * cap > 0:
        tile_into(dst, src.crop((cap, 0, sw - cap, sh)), (x0 + cap, y0, x0 + w - cap, y0 + sh))


def icon(dst, src, cx, cy, s=1):
    if s != 1:
        src = src.resize((src.size[0] * s, src.size[1] * s), Image.NEAREST)
    dst.alpha_composite(src, (int(round(cx - src.size[0] / 2)), int(round(cy - src.size[1] / 2))))


# ------------------------------------------------------------------ the checker
class Pack:
    def __init__(self, path, slots, palette, prefer=""):
        self.path = path
        self.slots = {s["slot"]: s for s in slots}
        self.palette = palette
        self.prefer = prefer
        self.rep = Report()
        self.assets = []          # [(entry, image)]
        self.by_slot = {}         # slot -> [(entry, image)]
        self.name = os.path.basename(os.path.normpath(path))

    # ---- load + check
    def run(self):
        r = self.rep
        mp = os.path.join(self.path, "manifest.json")
        if not os.path.isfile(mp):
            r.err("manifest.json", "missing (see README.md 'The pack format')")
            return
        try:
            man = load_json(mp)
        except Exception as e:
            r.err("manifest.json", "not valid JSON: %s" % e)
            return
        if not isinstance(man, dict) or not isinstance(man.get("assets"), list):
            r.err("manifest.json", "needs an object with an 'assets' list")
            return
        for k in ("pack", "author"):
            if not man.get(k):
                r.warn("manifest.json", "no '%s' field" % k)
        if man.get("pack") and man["pack"] != self.name:
            r.warn("manifest.json", "'pack' is %r but the folder is %r (use the same name)" % (man["pack"], self.name))
        seen = set()
        for i, a in enumerate(man["assets"]):
            where = "assets[%d]" % i
            if not isinstance(a, dict) or not a.get("slot") or not a.get("file"):
                r.err(where, "every asset needs 'slot' and 'file'")
                continue
            slot = a["slot"]
            key = (slot, a.get("variant", ""))
            where = slot + ("~" + a["variant"] if a.get("variant") else "")
            if key in seen:
                r.err(where, "listed twice (give each version its own 'variant' name)")
                continue
            seen.add(key)
            fp = os.path.join(self.path, a["file"])
            if not os.path.isfile(fp):
                r.err(where, "file %s not found" % a["file"])
                continue
            if not a["file"].lower().endswith(".png"):
                r.err(where, "must be a .png")
                continue
            try:
                im = Image.open(fp)
                im.load()
            except Exception as e:
                r.err(where, "cannot open: %s" % e)
                continue
            if im.mode != "RGBA":
                if im.mode in ("RGB", "P", "L", "LA") and a["slot"] != "wipe_mask":
                    r.info(where, "saved as %s; RGBA is preferred (converted here)" % im.mode)
                im = im.convert("RGBA")
            spec = self.slots.get(slot)
            if spec is None:
                if not a.get("kind") or not a.get("use"):
                    r.err(where, "unknown slot: new pieces are welcome, but then give 'kind' and 'use' in the manifest")
                    continue
                spec = {"slot": slot, "kind": a["kind"], "status": "new", "use": a["use"]}
                r.info(where, "new slot idea (%s): %s" % (a["kind"], a["use"]))
            self.check_one(where, a, spec, im)
            self.assets.append((a, im, spec))
            self.by_slot.setdefault(slot, []).append((a, im, spec))
        missing = [s for s, sp in self.slots.items() if sp["status"] == "live" and s not in self.by_slot]
        if missing:
            r.info("pack", "live slots not in this pack (the game keeps its own art for them): " + ", ".join(missing))

    def check_one(self, where, a, spec, im):
        r = self.rep
        kind = a.get("kind", spec["kind"])
        w, h = im.size
        px = pixels(im)
        alphas = [p[3] for p in px]
        if max(alphas) == 0:
            r.err(where, "the picture is fully transparent")
            return
        soft = sum(1 for v in alphas if 0 < v < 255)
        if soft and kind != "mask":
            r.warn(where, "%d soft-alpha pixels (pixel art: alpha 0 or 255; fine only for a deliberate glow)" % soft)
        cols = set(p[:3] for p in px if p[3] > 0)
        lim = 64 if kind == "tile" else 40
        if kind != "mask" and len(cols) > lim:
            r.warn(where, "%d colours: looks smoothed / blurred / painted, pixel art usually needs < %d" % (len(cols), lim))
        if w >= 4 and h >= 4 and w % 2 == 0 and h % 2 == 0 and self.upscaled(im):
            r.warn(where, "looks upscaled x2 (every 2x2 block is one colour): deliver at 1 art px = 1 px")
        if self.palette and kind != "mask":
            off = 0
            n = 0
            for p in px:
                if p[3] == 0:
                    continue
                n += 1
                d = min((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 + (p[2] - q[2]) ** 2 for q in self.palette)
                if d > 40 * 40:
                    off += 1
            if n and off * 10 >= n:
                r.info(where, "%d%% of pixels off the Iron Vault palette" % round(100.0 * off / n))
        ref = spec.get("ref_size")
        if kind == "nine":
            m = a.get("margins", spec.get("margins"))
            if not (isinstance(m, list) and len(m) == 4 and all(isinstance(v, int) and v >= 0 for v in m)):
                r.err(where, "9-slice needs 'margins': [left, top, right, bottom] (whole px)")
                return
            if m[0] + m[2] >= w or m[1] + m[3] >= h:
                r.err(where, "margins %s leave no middle in a %dx%d picture" % (m, w, h))
            if spec["status"] == "live" and m != spec.get("margins"):
                r.warn(where, "margins %s differ from the game's %s (needs a small code change)" % (m, spec.get("margins")))
        elif kind == "three_h":
            cap = a.get("cap", spec.get("cap"))
            if not isinstance(cap, int) or cap < 1:
                r.err(where, "3-slice needs 'cap' (px fixed at each end)")
            elif 2 * cap >= w:
                r.err(where, "cap %d leaves no middle in a %d px wide picture" % (cap, w))
            elif spec["status"] == "live" and cap != spec.get("cap"):
                r.warn(where, "cap %d differs from the game's %s (needs a small code change)" % (cap, spec.get("cap")))
        elif kind == "strip":
            fr = a.get("frames", spec.get("frames"))
            if not isinstance(fr, int) or fr < 1:
                r.err(where, "strip needs 'frames'")
            elif w % fr != 0:
                r.err(where, "width %d does not split into %d frames" % (w, fr))
            elif spec.get("frames") and fr != spec["frames"] and spec["status"] == "live":
                r.err(where, "the game uses %d frames here, not %d" % (spec["frames"], fr))
            elif ref and spec["status"] == "live" and [w, h] != ref:
                r.warn(where, "%dx%d, the game piece is %dx%d (frames drawn centred, so it works, but check the look)" % (w, h, ref[0], ref[1]))
        elif kind == "mask":
            if abs(w * 9 - h * 16) > 0:
                r.err(where, "mask must be 16:9 (160x90, 320x180 or 640x360), got %dx%d" % (w, h))
            if any(abs(p[0] - p[1]) > 8 or abs(p[1] - p[2]) > 8 for p in px[:: max(1, len(px) // 4000)]):
                r.warn(where, "mask has colour: only the brightness is used")
            vals = sorted(set(round((p[0] + p[1] + p[2]) / 3) for p in px))
            if len(vals) < 8:
                r.warn(where, "only %d grey levels: the wipe will move in %d jumps" % (len(vals), len(vals)))
        elif kind == "tile":
            pass
        elif kind == "icon":
            if ref and [w, h] != ref:
                r.warn(where, "%dx%d, the game piece is %dx%d (drawn centred at its own size: bigger icons may crowd the layout)" % (w, h, ref[0], ref[1]))
        else:
            r.err(where, "unknown kind %r" % kind)

    @staticmethod
    def upscaled(im):
        w, h = im.size
        small = im.resize((w // 2, h // 2), Image.NEAREST).resize((w, h), Image.NEAREST)
        return pixels(small) == pixels(im) and (w > 8 or h > 8)

    # ---- picking pieces for the mock-ups
    def get(self, slot):
        lst = self.by_slot.get(slot)
        if lst:
            for a, im, spec in lst:
                if self.prefer and a.get("variant") == self.prefer:
                    return a, im, spec
            return lst[0]
        spec = self.slots.get(slot)
        if spec and spec.get("ref"):
            p = os.path.join(HERE, spec["ref"])
            if spec["kind"] == "strip" and spec.get("files"):
                frames = []
                for i in range(spec["frames"]):
                    fp = os.path.join(HERE, "reference", "vault", (spec["files"] % i) + ".png")
                    if os.path.isfile(fp):
                        frames.append(Image.open(fp).convert("RGBA"))
                if frames:
                    fw, fh = frames[0].size
                    st = Image.new("RGBA", (fw * len(frames), fh))
                    for i, f in enumerate(frames):
                        st.paste(f, (i * fw, 0))
                    return {"slot": slot, "frames": len(frames)}, st, spec
            elif os.path.isfile(p):
                return {"slot": slot}, Image.open(p).convert("RGBA"), spec
        return None

    def margins(self, got):
        a, im, spec = got
        return a.get("margins", spec.get("margins", [4, 4, 4, 4]))

    def frame(self, got, i):
        a, im, spec = got
        n = a.get("frames", spec.get("frames", 1))
        fw = im.size[0] // n
        return im.crop((fw * i, 0, fw * i + fw, im.size[1]))

    # ---- pictures
    def write_pictures(self):
        out = os.path.join(self.path, "_check")
        os.makedirs(out, exist_ok=True)
        for fn in (self.sheet, self.stretch, self.mock_shop, self.mock_hud):
            try:
                fn(out)
            except Exception as e:  # pictures are a bonus; never hide the report because of them
                self.rep.warn("pictures", "could not draw %s: %s" % (fn.__name__, e))

    def sheet(self, out):
        S = 4
        f = font(16)
        cells = []
        for a, im, spec in self.assets:
            big = im.resize((im.size[0] * S, im.size[1] * S), Image.NEAREST) if im.size[0] * S <= 640 else im.resize((min(640, im.size[0] * 2), min(360, im.size[1] * 2)), Image.NEAREST)
            label = a["slot"] + ("~" + a["variant"] if a.get("variant") else "") + "  %dx%d" % im.size
            cells.append((label, big))
        if not cells:
            return
        width = 1280
        x = y = 8
        rowh = 0
        place = []
        for label, big in cells:
            cw = max(big.size[0], 150) + 16
            ch = big.size[1] + 26
            if x + cw > width:
                x = 8
                y += rowh
                rowh = 0
            place.append((x, y, label, big))
            x += cw
            rowh = max(rowh, ch)
        img = Image.new("RGBA", (width, y + rowh + 8), (40, 34, 38, 255))
        d = ImageDraw.Draw(img)
        d.fontmode = "1"
        for x, y, label, big in place:
            # checker under each piece so transparency shows
            for cy in range(0, big.size[1], 8):
                for cx in range(0, big.size[0], 8):
                    c = (58, 52, 57, 255) if (cx // 8 + cy // 8) % 2 else (48, 42, 47, 255)
                    d.rectangle((x + cx, y + 20 + cy, x + min(cx + 7, big.size[0] - 1), y + 20 + min(cy + 7, big.size[1] - 1)), fill=c)
            img.alpha_composite(big, (x, y + 20))
            d.text((x, y), label, font=f, fill=(240, 220, 200, 255))
        img.save(os.path.join(out, "sheet.png"))

    def stretch(self, out):
        base = Image.new("RGBA", (420, 10), (0, 0, 0, 0))
        items = []
        for a, im, spec in self.assets:
            kind = a.get("kind", spec["kind"])
            name = a["slot"] + ("~" + a["variant"] if a.get("variant") else "")
            if kind == "nine":
                m = a.get("margins", spec.get("margins"))
                if not m or m[0] + m[2] >= im.size[0] or m[1] + m[3] >= im.size[1]:
                    continue
                tile = Image.new("RGBA", (420, 70), (0, 0, 0, 0))
                for (x, y, w, h) in [(0, 0, 40, 24), (48, 0, 150, 20), (206, 0, 210, 64)]:
                    nine(tile, im, (x, y, w, h), m)
                items.append((name, tile))
            elif kind == "three_h":
                cap = a.get("cap", spec.get("cap", 4))
                if 2 * cap >= im.size[0]:
                    continue
                tile = Image.new("RGBA", (420, im.size[1] + 4), (0, 0, 0, 0))
                three_h(tile, im, 70, im.size[1] / 2 + 2, max(2 * cap + 4, 120), cap)
                three_h(tile, im, 290, im.size[1] / 2 + 2, 240, cap)
                items.append((name, tile))
            elif kind in ("tile", "mask"):
                tile = Image.new("RGBA", (420, 60), (0, 0, 0, 0))
                if kind == "mask":
                    m = im.resize((106, 60), Image.NEAREST)
                    tile.alpha_composite(m, (0, 0))
                    # three stages of the wipe
                    grey = im.convert("L").resize((106, 60), Image.NEAREST)
                    for k, th in enumerate((64, 128, 192)):
                        st = grey.point(lambda v, th=th: 255 if v < th else 0)
                        cov = Image.new("RGBA", (106, 60), (120, 30, 22, 255))
                        under = Image.new("RGBA", (106, 60), (30, 40, 30, 255))
                        under.paste(cov, (0, 0), st)
                        tile.alpha_composite(under, (110 + k * 104, 0))
                else:
                    tile_into(tile, im, (0, 0, 420, 60) if im.size[1] > 12 else (0, 0, 420, im.size[1]))
                items.append((name, tile))
            elif kind == "strip":
                n = a.get("frames", spec.get("frames", 1))
                if n < 1 or im.size[0] % n:
                    continue
                fw = im.size[0] // n
                tile = Image.new("RGBA", (420, im.size[1]), (0, 0, 0, 0))
                for i in range(n):
                    if i * (fw + 6) + fw <= 420:
                        tile.alpha_composite(im.crop((i * fw, 0, i * fw + fw, im.size[1])), (i * (fw + 6), 0))
                items.append((name, tile))
        if not items:
            return
        S = 3
        f = font(16)
        hgt = sum(t.size[1] * S + 30 for _, t in items) + 10
        img = Image.new("RGBA", (420 * S + 20, hgt), (36, 30, 34, 255))
        d = ImageDraw.Draw(img)
        d.fontmode = "1"
        y = 6
        for name, t in items:
            d.text((10, y), name, font=f, fill=(240, 220, 200, 255))
            img.alpha_composite(t.resize((t.size[0] * S, t.size[1] * S), Image.NEAREST), (10, y + 22))
            y += t.size[1] * S + 30
        img.save(os.path.join(out, "stretch.png"))

    def text(self, d, xy, s, size, col, anchor="la"):
        d.text((xy[0] * 2, xy[1] * 2), s, font=font(size * 2), fill=col, anchor=anchor)

    def mock_shop(self, out):
        """Roughly the 0.40 shop layout (StandShop), 640x360, drawn x2."""
        img = Image.new("RGBA", (640, 360), (20, 16, 18, 255))
        g = self.get
        bg = g("bg_plate")
        if bg:
            tile_into(img, bg[1], (0, 0, 640, 360))
        ch = g("chain_v")
        if ch:
            tile_into(img, ch[1], (4, 0, 4 + ch[1].size[0], 360))
            tile_into(img, ch[1], (631, 0, 631 + ch[1].size[0], 360))
        pl = g("plaque")
        if pl:
            three_h(img, pl[1], 320, 18, 220, pl[0].get("cap", pl[2].get("cap", 14)))
        br = g("brazier")
        if br:
            icon(img, self.frame(br, 1), 190, 18)
            icon(img, self.frame(br, 2), 450, 18)
        card, hot, slot, panel = g("card"), g("card_hot"), g("slot"), g("panel")
        btn, btn_hot, btn_red = g("button"), g("button_hot"), g("button_red")
        rows = [(16, 56), (16, 102), (16, 148)]
        for i, (x, y) in enumerate(rows):
            c = hot if (i == 1 and hot) else card
            if c:
                nine(img, c[1], (x, y, 297, 40), self.margins(c))
            c2 = card
            if c2:
                nine(img, c2[1], (328, y, 297, 40), self.margins(c2))
            pip_on, pip_off = g("pip_on"), g("pip_off")
            for k in range(3):
                p = pip_on if k == 0 else pip_off
                if p:
                    icon(img, p[1], x + 116 + k * 6, y + 10)
            for sid, sx in (("set_lens", 350), ):
                s = g(["set_lens", "set_wake", "set_hoard"][i])
                if s:
                    icon(img, s[1], sx, y + 20)
            gem = g(["gem_standard", "gem_rare", "gem_mythic"][i])
            if gem:
                icon(img, gem[1], 440, y + 10)
            coin = g("coin")
            if coin:
                icon(img, coin[1], x + 252, y + 20)
        for (bx, bw, piece, ic) in ((16, 145, btn, "dice"), (172, 148, btn_hot, "lock_open"), (476, 148, btn_red, "fight")):
            if piece:
                nine(img, piece[1], (bx, 199, bw, 20), self.margins(piece))
            i2 = g(ic)
            if i2:
                icon(img, i2[1], bx + 12, 209)
        for k, ic in enumerate(("sword", "ring", "hourglass", "crit", "hammer")):
            x = 66 + k * 110
            if panel:
                nine(img, panel[1], (x, 229, 102, 32), self.margins(panel))
            i2 = g(ic)
            if i2:
                icon(img, i2[1], x + 12, 239)
        if panel:
            nine(img, panel[1], (16, 271, 608, 84), self.margins(panel))
        if slot:
            for k in range(10):
                nine(img, slot[1], (24 + k * 58, 286, 54, 62), self.margins(slot))
        sk = g("skull")
        if sk:
            icon(img, sk[1], 530, 24)
        xp = g("xp")
        if xp:
            icon(img, xp[1], 20, 12)
        runes = g("rune")
        if runes:
            for k in range(min(6, runes[0].get("frames", 6))):
                icon(img, self.frame(runes, k), 150 + k * 70, 191)
        big = img.resize((1280, 720), Image.NEAREST)
        d = ImageDraw.Draw(big)
        d.fontmode = "1"
        T, D, G = (240, 220, 200, 255), (168, 148, 136, 255), (255, 214, 106, 255)
        self.text(d, (320, 18), "THE IRON VAULT", 12, T, "mm")
        self.text(d, (28, 12), "LEVEL 5", 10, G, "lm")
        for i, (x, y) in enumerate(rows):
            self.text(d, (x + 60, y + 10), ["Mortar", "Bell", "Ballista"][i], 10, T, "lm")
            self.text(d, (x + 260, y + 20), "60", 9, G, "lm")
            self.text(d, (364, y + 10), ["Chalk Wake", "Focus Lens", "Scavenger"][i], 10, (143, 228, 255, 255), "lm")
            self.text(d, (364, y + 26), "A fast sweep through a foe chips it.", 7, D, "lm")
        for (bx, s) in ((16, "Reroll"), (172, "Freeze"), (476, "To the field")):
            self.text(d, (bx + 26, 209), s, 9, T, "lm")
        for k, s in enumerate(("Damage", "Radius", "Tick rate", "Crit", "Mend")):
            self.text(d, (66 + k * 110 + 24, 239), s, 8, T, "lm")
        self.text(d, (22, 277), "BENCH", 8, T, "lm")
        big.save(os.path.join(out, "mock_shop.png"))

    def mock_hud(self, out):
        """The in-wave HUD pieces over a game screenshot (top bar, bars, chips, bottom bar)."""
        shot = os.path.join(HERE, "reference", "shots", "wave_30.png")
        if os.path.isfile(shot):
            img = Image.open(shot).convert("RGBA").resize((640, 360), Image.NEAREST)
        else:
            img = Image.new("RGBA", (640, 360), (30, 34, 28, 255))
        g = self.get
        tb, bb, chip, card, bf = g("hud_topbar"), g("hud_bottombar"), g("hud_chip"), g("hud_tower_card"), g("bar_frame")
        if tb:
            nine(img, tb[1], (0, 0, 640, 22), self.margins(tb))
        if bb:
            nine(img, bb[1], (0, 340, 640, 20), self.margins(bb))
        if bf:
            nine(img, bf[1], (96, 6, 84, 10), self.margins(bf))
            nine(img, bf[1], (12, 26, 184, 6), self.margins(bf))
        for piece, box in (("bar_fill_keep", (99, 8, 175, 14)), ("bar_fill_xp", (14, 28, 80, 30)), ("bar_fill_chapter", (0, 23, 480, 26))):
            p = g(piece)
            if p:
                tile_into(img, p[1], box)
        if chip:
            for x, w in ((184, 84), (402, 46), (452, 46)):
                nine(img, chip[1], (x, 5, w, 13), self.margins(chip))
        if card:
            for k in range(6):
                nine(img, card[1], (6 + k * 67, 342, 64, 17), self.margins(card))
        for piece, pos in (("keep_icon", (88, 11)), ("boss_mark", (480, 28)), ("coin", (314, 11))):
            p = g(piece)
            if p:
                icon(img, p[1], *pos)
        sp = g("speed_button")
        if sp:
            icon(img, self.frame(sp, 0), 614, 11)
        tip = g("tooltip")
        if tip:
            nine(img, tip[1], (360, 200, 150, 54), self.margins(tip))
        big = img.resize((1280, 720), Image.NEAREST)
        d = ImageDraw.Draw(big)
        d.fontmode = "1"
        T = (240, 220, 200, 255)
        if tb:
            self.text(d, (6, 11), "CH 1/3  2:59", 10, T, "lm")
            self.text(d, (190, 11), "LENS 24 r21 4.0/s", 8, T, "lm")
            self.text(d, (322, 11), "76", 10, (255, 214, 106, 255), "lm")
        if tip:
            self.text(d, (368, 210), "Ballista  L2", 9, T, "lm")
            self.text(d, (368, 224), "Fires bolts at the first foe.", 7, (168, 148, 136, 255), "lm")
        big.save(os.path.join(out, "mock_hud.png"))


def check(path, prefer=""):
    slots_meta = load_json(os.path.join(HERE, "slots.json"))
    pal = []
    pp = os.path.join(HERE, "palette", "palette.json")
    if os.path.isfile(pp):
        pal = [hexrgb(v) for v in load_json(pp).values()]
    pk = Pack(path, slots_meta["slots"], pal, prefer)
    pk.run()
    try:
        pk.write_pictures()
    except Exception as e:  # pictures are a bonus; never hide the report because of them
        pk.rep.warn("pictures", "could not draw the check pictures: %s" % e)
    r = pk.rep
    head = "chud-run UI pack check: %s  ->  %s  (%d errors, %d warnings, %d assets)" % (
        pk.name, "PASS" if r.errors == 0 else "FAIL", r.errors, r.warnings, len(pk.assets))
    text = head + "\n" + "\n".join(r.lines) + "\n"
    os.makedirs(os.path.join(path, "_check"), exist_ok=True)
    with open(os.path.join(path, "_check", "report.txt"), "w", encoding="utf-8") as f:
        f.write(text)
    print(text)
    return r.errors == 0


def main():
    args = sys.argv[1:]
    prefer = ""
    if "--variant" in args:
        i = args.index("--variant")
        prefer = args[i + 1] if i + 1 < len(args) else ""
        del args[i:i + 2]
    if args == ["--all"]:
        root = os.path.join(HERE, "packs")
        paths = [os.path.join(root, d) for d in sorted(os.listdir(root)) if os.path.isdir(os.path.join(root, d))]
    elif args:
        paths = args
    else:
        print(__doc__)
        sys.exit(2)
    ok = True
    for p in paths:
        ok = check(p, prefer) and ok
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
