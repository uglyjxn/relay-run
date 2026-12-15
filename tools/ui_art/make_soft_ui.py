"""Soft Arcade panels for the Last Stand shop and HUD (jan 2026-12-15: ChatGPT's Mossbound "Soft Arcade" theme,
round 2 of https://claude.ai/artifact/9Raz6LBWrE8qfqMCrP51LF: bigger panels than ChatGPT's layout).

Source: tools/ui_art/soft_arcade/illustrated/ (ChatGPT's painted 2x panels + their face masks, copied from
piss1\\Claude-Handoff\\Mossbound-UI\\soft_arcade). Each panel is 9-sliced to its game size (keeping the painted corners
and the portrait inset of the offer card), the face (inside) gets the translucency ChatGPT set, and the result is
written at 2x into art/ui/soft/<name>.png. The game draws them into a rect of half that size (StandShop.soft), so on a
2x window one art pixel is one screen pixel.

  python3 tools/ui_art/make_soft_ui.py          (then: godot --headless --import)
Never hand-edit art/ui/soft/*.png.
"""
from pathlib import Path
from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[2]
SRC = Path(__file__).resolve().parent / "soft_arcade"
OUT = ROOT / "art/ui/soft"

# name: (source panel, game width, game height, face opacity)   (game px; written at 2x)
PANELS = {
    "title": ("title_240x24", 264, 26, .91),
    "chip": ("control_104x17", 116, 18, .90),
    "offer": ("offer_157x42", 172, 48, .90),
    "offer_hot": ("offer_157x42_hot", 172, 48, .90),
    "row": ("control_157x19", 172, 21, .90),
    "bench": ("bench_205x97", 222, 104, .90),
    "tray": ("tray_34x30", 37, 34, .90),
    "leave": ("control_167x29", 180, 30, .90),
    "wave": ("control_122x23", 144, 26, .86),
    "keep": ("control_132x31", 150, 36, .86),
    "lens": ("control_108x29", 124, 34, .86),
    "tcard": ("control_44x20", 50, 23, .86),
    # placement view (jan 22:19: "make the ui for placing towers match")
    "button": ("control_75x20", 92, 22, .90),         # Shop / Fight
    "button_w": ("control_76x20", 110, 22, .90),      # Walls
    "dock": ("control_132x31", 624, 58, .88),         # the bench strip
    "slot": ("tray_34x30", 44, 50, .90),              # a bench tray in the strip
}
# 9-slice margins in source (2x) pixels: left, top, right, bottom. The offer keeps its portrait inset whole.
MARG = {"offer": (74, 16, 72, 18), "title": (70, 10, 70, 10), "bench": (40, 40, 40, 30), "tray": (24, 14, 24, 14)}


def slice9(im: Image.Image, W: int, H: int, l: int, t: int, r: int, b: int) -> Image.Image:
    w, h = im.size
    xs = [(0, l, 0, l), (l, w - r, l, W - r), (w - r, w, W - r, W)]
    ys = [(0, t, 0, t), (t, h - b, t, H - b), (h - b, h, H - b, H)]
    out = Image.new("RGBA", (W, H))
    for sx0, sx1, dx0, dx1 in xs:
        for sy0, sy1, dy0, dy1 in ys:
            if dx1 > dx0 and dy1 > dy0:
                out.paste(im.crop((sx0, sy0, sx1, sy1)).resize((dx1 - dx0, dy1 - dy0), Image.NEAREST), (dx0, dy0))
    return out


def build(name: str) -> Image.Image:
    src, gw, gh, op = PANELS[name]
    art = Image.open(SRC / "illustrated" / f"{src}.png").convert("RGBA")
    face = Image.open(SRC / "illustrated" / f"{src}_face.png").convert("L")
    k = face.point(lambda v: int(op * 255) if v == 255 else 255)
    art.putalpha(ImageChops.multiply(art.getchannel("A"), k))
    W, H = gw * 2, gh * 2
    if (W, H) != art.size:
        art = slice9(art, W, H, *MARG.get(src.split("_")[0], (44, 10, 44, 10)))
    return art


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name in PANELS:
        build(name).save(OUT / f"{name}.png")
    Image.open(SRC / "keep_icon.png").save(OUT / "keep_icon.png")
    print("wrote", len(PANELS) + 1, "files to", OUT)


if __name__ == "__main__":
    main()
