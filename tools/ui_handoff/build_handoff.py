"""Builds the UI-Kit handoff folder that ChatGPT (or anyone) uses to make Last Stand UI art for chud-run.

jan 2026-12-15: "i want a tool for chatgpt to use to make ui assets you can use, give me a folder to direct him to".
The folder goes to piss1\\Claude-Handoff\\UI-Kit and holds:
  README.md                 the brief: what to make, the pack format, the rules, how to check it
  slots.json                every UI piece the game knows (live = the game draws it today, new = needs a code hook)
  palette/                  the Iron Vault colours (iron_vault.gpl + palette.png); a guide, not a hard rule
  reference/                the current pieces (vault/, x4 previews) and in-game screenshots (shots/)
  check_pack.py             the checker: errors for broken files, warnings for style, writes a contact sheet + mock
  packs/example_vault/      the current shop art repackaged as a pack (a template to copy)
  packs/                    ChatGPT puts each delivery here as packs/<pack_name>/
  Preview/                  a standalone Godot 4.4 project that shows a pack in a mock Last Stand shop + HUD

Run:  python3 tools/ui_handoff/build_handoff.py OUT_DIR [SHOTS_DIR]
SHOTS_DIR: pictures from  --stand=shots / --stand=menushots  (optional; copied to reference/shots/).
"""
import json
import os
import shutil
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
VAULT = os.path.join(ROOT, "art", "ui", "vault")

# Iron Vault palette (tools/ui_art/make_vault.py PAL + Ornate "iron" + the Last Stand HUD colours)
PALETTE = [
    ("ink", "0c080a"), ("iron_1", "221d21"), ("iron_2", "3a3439"), ("iron_3", "5e565c"), ("iron_4", "8e868c"),
    ("iron_5", "c4bcc0"), ("blood_d", "3a0c0a"), ("blood", "8a1c14"), ("blood_hi", "c8301f"), ("ember", "ff7a3a"),
    ("ember_hi", "ffc060"), ("gold_d", "6a4208"), ("gold", "c88a1e"), ("gold_hi", "ffd66a"), ("gold_w", "fff2b8"),
    ("bone", "d8cdb8"), ("bone_d", "8e826e"), ("white", "f4ece4"), ("ice", "8fe4ff"), ("ice_d", "2e7ea8"),
    ("arcane", "b49aff"), ("arcane_d", "5a3aa8"), ("venom", "8cf06b"), ("venom_d", "2e7a22"), ("wood", "5a3a24"),
    ("wood_d", "2e1c12"), ("hud_fill", "1a1416"), ("hud_fill2", "231b1d"), ("hud_bar", "141012"), ("text", "f0dcc8"),
    ("text_dim", "a89488"), ("xp", "8c6aff"), ("xp_hi", "d8ccff"), ("keep", "3cc8e0"),
]

L, N = "live", "new"


def S(slot, group, kind, status, use, **kw):
    d = {"slot": slot, "group": group, "kind": kind, "status": status, "use": use}
    d.update(kw)
    return d


# Every piece. "ref" = file in reference/vault (size taken from it). "size" = suggested size when there is no ref.
SLOTS = [
    # ---------------------------------------------------------------- shop (live: art/ui/vault/<slot>.png)
    S("bg_plate", "shop", "tile", L, "Wall tile repeated over the whole shop screen (640x360). Must tile seamlessly both ways.", ref=True),
    S("panel", "shop", "nine", L, "Big frames: bench, lens row, side boxes.", ref=True, margins=8),
    S("card", "shop", "nine", L, "A shop offer (tower or augment card), about 300x40.", ref=True, margins=8),
    S("card_hot", "shop", "nine", L, "The card under the cursor / pad focus.", ref=True, margins=8),
    S("slot", "shop", "nine", L, "Empty bench / field slot, about 56x60.", ref=True, margins=4),
    S("button", "shop", "nine", L, "Reroll / Freeze / lens buttons, about 150x20.", ref=True, margins=4),
    S("button_hot", "shop", "nine", L, "Button under the cursor.", ref=True, margins=4),
    S("button_red", "shop", "nine", L, "The big 'To the field' button (fight).", ref=True, margins=4),
    S("plaque", "shop", "three_h", L, "Header plaque 'THE IRON VAULT', stretched sideways; the outer 14 px each side are end caps, the middle repeats.", ref=True, cap=14),
    S("chain_v", "shop", "tile", L, "Vertical chain repeated down the screen sides (tiles vertically).", ref=True),
    S("brazier", "shop", "strip", L, "Burning brazier next to the plaque. Horizontal strip of 4 frames (16x24 each), loops at ~8 fps.", size=[64, 24], frames=4, files="brazier_%d"),
    S("rune", "shop", "strip", L, "Faint red runes glowing on the wall plates. Strip of 6 different runes (5x7 each).", size=[30, 7], frames=6, files="rune_%d"),
    S("coin", "icons", "icon", L, "Gold amount (prices, purse). Tiny.", ref=True),
    S("xp", "icons", "icon", L, "XP / level marker next to the level bar. Tiny.", ref=True),
    S("dice", "icons", "icon", L, "Reroll.", ref=True),
    S("lock", "icons", "icon", L, "Freeze ON (shop is frozen).", ref=True),
    S("lock_open", "icons", "icon", L, "Freeze OFF.", ref=True),
    S("sword", "icons", "icon", L, "Lens damage upgrade.", ref=True),
    S("ring", "icons", "icon", L, "Lens radius upgrade.", ref=True),
    S("hourglass", "icons", "icon", L, "Lens tick-rate upgrade.", ref=True),
    S("crit", "icons", "icon", L, "Lens crit upgrade.", ref=True),
    S("hammer", "icons", "icon", L, "Mend the keep (repair).", ref=True),
    S("fight", "icons", "icon", L, "Crossed swords on 'To the field'.", ref=True),
    S("skull", "icons", "icon", L, "Keep health / boss mark.", ref=True),
    S("set_lens", "icons", "icon", L, "Augment set icon: Lens.", ref=True),
    S("set_wake", "icons", "icon", L, "Augment set icon: Wake (trails).", ref=True),
    S("set_rampart", "icons", "icon", L, "Augment set icon: Rampart (towers / walls).", ref=True),
    S("set_hoard", "icons", "icon", L, "Augment set icon: Hoard (gold).", ref=True),
    S("set_greentext", "icons", "icon", L, "Augment set icon: Greentext (joke cards).", ref=True),
    S("gem_standard", "icons", "icon", L, "Rarity gem: standard (cyan in the game).", ref=True),
    S("gem_rare", "icons", "icon", L, "Rarity gem: rare (violet).", ref=True),
    S("gem_mythic", "icons", "icon", L, "Rarity gem: mythic (orange).", ref=True),
    S("pip_on", "icons", "icon", L, "Tower merge level pip, filled.", ref=True),
    S("pip_off", "icons", "icon", L, "Tower merge level pip, empty.", ref=True),
    # ---------------------------------------------------------------- in-wave HUD (new: drawn in code today)
    S("hud_topbar", "hud", "nine", N, "Top bar behind chapter clock, keep bar, lens stats, gold and speed button. Full width 640 x ~22 px.", size=[48, 22], margins=[8, 4, 8, 6]),
    S("hud_bottombar", "hud", "nine", N, "Bottom bar behind the tower status cards. Full width 640 x ~20 px.", size=[48, 20], margins=[8, 6, 8, 4]),
    S("hud_chip", "hud", "nine", N, "Small inset box for a value (LENS 24 r21 4.0/s, Lens / Wake set counters), ~60x14.", size=[16, 14], margins=4),
    S("hud_tower_card", "hud", "nine", N, "Bottom-bar card per tower (icon, cooldown pie, number), ~64x18. Colour comes from the tower; keep it neutral so a tint works.", size=[20, 18], margins=5),
    S("bar_frame", "hud", "nine", N, "Frame around a long bar (keep health ~160x10, XP ~180x6).", size=[16, 10], margins=3),
    S("bar_fill_keep", "hud", "tile", N, "Keep health fill, repeated sideways inside bar_frame. 1 tile wide pattern, height = inner bar height (4-8 px).", size=[8, 6]),
    S("bar_fill_xp", "hud", "tile", N, "XP / level fill (violet), repeated sideways.", size=[8, 4]),
    S("bar_fill_chapter", "hud", "tile", N, "Chapter clock fill (blood red to ember), repeated sideways, 3 px high.", size=[8, 3]),
    S("boss_mark", "hud", "icon", N, "Marker on the chapter clock where the boss minute starts.", size=[7, 9]),
    S("speed_button", "hud", "strip", N, "Speed toggle top right: 3 frames x1 / x2 / paused.", size=[66, 16], frames=3),
    S("keep_icon", "hud", "icon", N, "Small keep tower in front of the keep health bar.", size=[12, 12]),
    # ---------------------------------------------------------------- panels and menus (new)
    S("tooltip", "panels", "nine", N, "Hover tooltip box for towers / cards (dark, readable, ~160x60).", size=[16, 16], margins=5),
    S("dialog", "panels", "nine", N, "Pause menu, run end, confirm boxes (~240x160). Heavier than panel.", size=[32, 32], margins=12),
    S("banner", "panels", "three_h", N, "Title ribbon over a dialog ('PAUSED', 'VICTORY', 'THE KEEP FALLS'), stretched sideways.", size=[64, 20], cap=16),
    S("divider", "panels", "three_h", N, "Thin ornamental line between sections (~200 px wide).", size=[48, 5], cap=12),
    S("menu_button", "panels", "nine", N, "Menu button, idle (~140x18).", size=[16, 16], margins=5),
    S("menu_button_hot", "panels", "nine", N, "Menu button, hovered / pad focus.", size=[16, 16], margins=5),
    S("menu_button_down", "panels", "nine", N, "Menu button, pressed.", size=[16, 16], margins=5),
    S("menu_button_off", "panels", "nine", N, "Menu button, disabled.", size=[16, 16], margins=5),
    S("keycap", "panels", "nine", N, "Key hint cap ('Space', 'R', 'W'), 12 px high, text drawn on top.", size=[12, 12], margins=4),
    S("cursor", "panels", "icon", N, "Mouse pointer for menus and the shop (hot spot = top-left pixel).", size=[12, 12]),
    # ---------------------------------------------------------------- transitions (new; jan asked for smooth menu transitions)
    S("wipe_mask", "transitions", "mask", N,
      "Transition mask between menus / shop / field. Greyscale: black pixels switch first, white last; the game sweeps a "
      "threshold 0 -> 1 over ~0.4 s. Make it 160x90 (scaled x4, stays pixelly) or 640x360. Ideas: iron shutters, ember burn, "
      "rune dissolve, chain curtain. Several variants welcome.", size=[160, 90]),
    S("wipe_edge", "transitions", "icon", N,
      "Optional glowing edge drawn where the mask is switching (e.g. embers / sparks), used as a tint ramp: a 1-row "
      "gradient strip read left = just switched, right = about to switch.", size=[16, 1]),
    S("wipe_tile", "transitions", "tile", N, "Optional fill shown while the screen is covered (mid-transition), tiles over 640x360.", size=[32, 32]),
]


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(2)
    out = sys.argv[1]
    shots = sys.argv[2] if len(sys.argv) > 2 else ""
    os.makedirs(out, exist_ok=True)
    # README + checker + preview project
    shutil.copy(os.path.join(HERE, "README.md"), os.path.join(out, "README.md"))
    shutil.copy(os.path.join(HERE, "check_pack.py"), os.path.join(out, "check_pack.py"))
    pv = os.path.join(out, "Preview")
    if os.path.isdir(pv):
        shutil.rmtree(pv)
    shutil.copytree(os.path.join(HERE, "Preview"), pv, ignore=shutil.ignore_patterns(".godot", "*.import", "shots"))
    # reference pieces
    rv = os.path.join(out, "reference", "vault")
    os.makedirs(rv, exist_ok=True)
    for f in sorted(os.listdir(VAULT)):
        if f.endswith(".png"):
            shutil.copy(os.path.join(VAULT, f), os.path.join(rv, f))
    # slots.json
    slots = []
    for s in SLOTS:
        s = dict(s)
        if s.pop("ref", False):
            w, h = Image.open(os.path.join(VAULT, s["slot"] + ".png")).size
            s["ref_size"] = [w, h]
            s["ref"] = "reference/vault/%s.png" % s["slot"]
        elif s.get("files"):
            s["ref"] = "reference/vault/" + (s["files"] % 0) + ".png"
            s["ref_size"] = s["size"]
        if isinstance(s.get("margins"), int):
            m = s["margins"]
            s["margins"] = [m, m, m, m]
        slots.append(s)
    meta = {
        "about": "chud-run Last Stand UI slots. 1 art px = 1 screen px of the 640x360 game screen (shown x2 or more, nearest).",
        "kinds": {
            "icon": "single picture drawn at its own size, centred",
            "nine": "9-slice: corners fixed, edges + middle tile to any size. margins = [left, top, right, bottom] in px",
            "three_h": "3-slice sideways: 'cap' px at each end fixed, the middle repeats",
            "tile": "repeats seamlessly (both ways for screen fills, sideways for bar fills, down for chain_v)",
            "strip": "horizontal strip of 'frames' equal frames (animation or states)",
            "mask": "greyscale transition mask, black switches first, white last",
        },
        "status": {
            "live": "the game draws this file today: a pack that passes can go into the game as soon as jan OKs it",
            "new": "the game draws this in code today: Claude wires it in after jan picks it",
        },
        "slots": slots,
    }
    with open(os.path.join(out, "slots.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=1)
    # palette
    pd = os.path.join(out, "palette")
    os.makedirs(pd, exist_ok=True)
    with open(os.path.join(pd, "iron_vault.gpl"), "w") as f:
        f.write("GIMP Palette\nName: chud-run Iron Vault\nColumns: 8\n#\n")
        for name, h in PALETTE:
            r, g, b = rgb(h)
            f.write("%3d %3d %3d\t%s #%s\n" % (r, g, b, name, h))
    cols = 8
    rows = (len(PALETTE) + cols - 1) // cols
    img = Image.new("RGB", (cols * 16, rows * 16), (0, 0, 0))
    for i, (_, h) in enumerate(PALETTE):
        img.paste(rgb(h), ((i % cols) * 16, (i // cols) * 16, (i % cols) * 16 + 16, (i // cols) * 16 + 16))
    img.resize((cols * 64, rows * 64), Image.NEAREST).save(os.path.join(pd, "palette.png"))
    with open(os.path.join(pd, "palette.json"), "w") as f:
        json.dump({n: "#" + h for n, h in PALETTE}, f, indent=1)
    # example pack = the current shop art, so the format is shown by a real, passing pack
    ex = os.path.join(out, "packs", "example_vault")
    os.makedirs(ex, exist_ok=True)
    assets = []
    for s in slots:
        if s["status"] != "live":
            continue
        name = s["slot"]
        if s["kind"] == "strip":
            fr = [Image.open(os.path.join(VAULT, (s["files"] % i) + ".png")).convert("RGBA") for i in range(s["frames"])]
            w, h = fr[0].size
            st = Image.new("RGBA", (w * len(fr), h), (0, 0, 0, 0))
            for i, im in enumerate(fr):
                st.paste(im, (i * w, 0))
            st.save(os.path.join(ex, name + ".png"))
            assets.append({"slot": name, "file": name + ".png", "frames": s["frames"]})
        else:
            shutil.copy(os.path.join(VAULT, name + ".png"), os.path.join(ex, name + ".png"))
            a = {"slot": name, "file": name + ".png"}
            if "margins" in s:
                a["margins"] = s["margins"]
            if "cap" in s:
                a["cap"] = s["cap"]
            assets.append(a)
    man = {"pack": "example_vault", "author": "Claude (current game art)", "version": 1,
           "notes": "The shop art the game uses today (tools/ui_art/make_vault.py), repackaged as a pack. Copy this layout.",
           "assets": assets}
    with open(os.path.join(ex, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(man, f, indent=1)
    # screenshots
    if shots:
        sd = os.path.join(out, "reference", "shots")
        os.makedirs(sd, exist_ok=True)
        for d in shots.split(os.pathsep):
            if not os.path.isdir(d):
                continue
            for f in sorted(os.listdir(d)):
                if f.endswith(".png"):
                    shutil.copy(os.path.join(d, f), os.path.join(sd, f))
    print("UI-Kit written to", out, "-", len(slots), "slots,", len(assets), "assets in the example pack")


if __name__ == "__main__":
    main()
