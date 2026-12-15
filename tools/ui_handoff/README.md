# chud-run UI-Kit: make UI art for Last Stand

This folder is a workshop for making UI art for **chud-run**, a dark-fantasy pixel-art tower-defense game made in
Godot 4. Only the **Last Stand** mode matters. The player stands on a black keep, foes come from every side, and
between fights there is a full-screen shop called **"The Iron Vault"**.

You deliver **packs**: a folder of PNGs plus a `manifest.json`. Claude checks each pack, shows it to jan on a pick
page, and puts what jan picks into the game. Nothing goes into the game before jan says OK, so you are free to try
bold ideas.

## What is in here

| Path | What it is |
|---|---|
| `slots.json` | Every UI piece the game knows: its name ("slot"), kind, size, 9-slice margins, and where it is used. **Read this first.** |
| `reference/shots/` | Real game pictures (shown at x2): `shop_*.png` is the shop, `wave_*.png` is the in-wave HUD, `menu_*.png` are the menus. |
| `reference/vault/` | The current shop pieces at their real size (1 px = 1 screen px). |
| `palette/` | The current "Iron Vault" colours (`iron_vault.gpl`, `palette.png`, `palette.json`). |
| `packs/example_vault/` | The current shop art as a pack. Copy its layout. |
| `packs/` | Put each delivery here as `packs/<pack_name>/`. |
| `check_pack.py` | The checker. Run it on every pack before you hand it over. |
| `Preview/` | A standalone Godot 4.4 project that shows a pack in a mock shop and HUD. jan and Claude use it, and you can too if you have Godot. |

## The look

* **Pixel art at 1:1.** The game screen is **640 x 360** and is shown scaled up x2 / x3 with nearest-neighbour.
  One pixel in your PNG is one screen pixel. **Never upscale your art.** A 16 x 16 icon is 16 x 16 pixels in the file.
* **Dark fantasy.** The current look is black riveted iron, chains, dried-blood red, ember orange, and gold for money.
  Dark, heavy and readable. The style around it is "Eastward"-like hi-bit pixel art with a touch of Hades tone.
* **Variation is welcome.** jan wants variety, so the palette is a guide, not a rule. Try other metals, bone, carved
  stone, cursed wood, rune glow, and so on. Make **several variants** of the same slot (see `variant` below), so jan can pick.
* **Readability first.** Text in Jersey 20 (font in `Preview/fonts/`) is drawn on top of panels, cards and buttons
  at 7 to 12 px. Keep the middle of a 9-slice calm and dark enough for light text. Keep edges crisp.
* **No soft alpha.** Pixels are fully opaque or fully transparent. Use real pixels for glows (dither, bright cores).
  Do not blur, smooth, anti-alias, or downscale a painting.
* **States must read at a glance**: hot (hover) brighter, or with a lit trim. Pressed sits lower or darker.
  Disabled is dull and flat.
* Original art only. Do not copy UI from other games.

## Kinds of pieces

| kind | How the game draws it | What you must give |
|---|---|---|
| `icon` | at its own size, centred | a small PNG; keep the reference size unless you have a reason |
| `nine` | 9-slice: the 4 corners stay fixed, the edges and the middle **repeat** (tile) to any size | `margins: [left, top, right, bottom]` in px. Corners hold the ornaments; edges and the middle must tile seamlessly. |
| `three_h` | sideways 3-slice: `cap` px at each end stay fixed, the middle repeats | `cap` |
| `tile` | repeated seamlessly (screen fills both ways, bar fills sideways, `chain_v` downwards) | a seamless tile |
| `strip` | a horizontal strip of equal frames (an animation or states) | `frames` |
| `mask` | a transition mask, see below | a greyscale 16:9 PNG |

Because 9-slice edges **repeat** and are not stretched, a 9-slice can be small (for example 24 x 24 with margins of 8).
The middle repeats too, so give it a texture that tiles, or keep it flat.

## What to make (priority order)

1. **Shop pieces (`group: shop` / `icons`, status `live`).** The game draws these files right now. A new look for them
   is the quickest win: `bg_plate`, `panel`, `card`, `card_hot`, `slot`, `button`, `button_hot`, `button_red`,
   `plaque`, `chain_v`, `brazier`, `rune`, and the 16 px icons. Keep the names, kinds and margins from `slots.json`
   if you can. If you change margins or sizes, that is fine, but the checker will say a small code change is needed.
2. **In-wave HUD (`group: hud`, status `new`).** The HUD is drawn with plain rectangles today (see `reference/shots/wave_*.png`):
   the top bar, bottom bar, value chips, tower cards, bar frames and fills, boss marker, speed button and keep icon.
   **It must stay small and thin.** It covers the battlefield, so the top bar is about 22 px high and the bottom bar about 20 px.
3. **Panels and menus (`group: panels`).** Tooltip, dialog, banner, divider, menu buttons in 4 states, keycap, and cursor.
4. **Transitions (`group: transitions`).** jan wants smooth transitions between the shop, the field and the menus.
   * `wipe_mask`: a greyscale picture, 160 x 90 (the game scales it x4) or 640 x 360. **Black pixels switch first,
     white pixels switch last.** The game sweeps a threshold from 0 to 1 in about 0.4 s to cover the screen, swaps the
     screen, then sweeps back. Use many grey levels (a smooth gradient plus pixel noise or dither), or the wipe will jump.
     Ideas: iron shutters slamming, an ember burn from the edges, runes dissolving, a chain curtain, a closing keep gate.
     Make several.
   * `wipe_edge` (optional): a 1-pixel-high colour ramp (for example 16 x 1). It tints the pixels that are switching
     right now. Left = just covered, right = about to be covered. Use it for glowing ember or rune edges.
   * `wipe_tile` (optional): a seamless tile that shows while the screen is covered.

You can also propose **new slots** that are not in `slots.json`. Give them `kind` and `use` in the manifest, and they
show up as ideas.

## The pack format

```
packs/
  ember_iron/                <- pack name: lowercase, letters / digits / _
    manifest.json
    panel.png
    card.png
    card~bone.png            <- file names are free; this is one way to name variants
    hud_topbar.png
    wipe_mask~shutters.png
    wipe_mask~embers.png
```

`manifest.json`:

```json
{
  "pack": "ember_iron",
  "author": "ChatGPT",
  "version": 1,
  "notes": "Ember-lit iron. Two card variants: iron and bone.",
  "assets": [
    {"slot": "panel", "file": "panel.png", "margins": [8, 8, 8, 8]},
    {"slot": "card", "file": "card.png", "margins": [8, 8, 8, 8]},
    {"slot": "card", "variant": "bone", "file": "card~bone.png", "margins": [8, 8, 8, 8]},
    {"slot": "brazier", "file": "brazier.png", "frames": 4},
    {"slot": "plaque", "file": "plaque.png", "cap": 14},
    {"slot": "hud_topbar", "file": "hud_topbar.png", "margins": [8, 4, 8, 6]},
    {"slot": "wipe_mask", "variant": "shutters", "file": "wipe_mask~shutters.png"},
    {"slot": "wipe_mask", "variant": "embers", "file": "wipe_mask~embers.png"},
    {"slot": "lantern_frame", "kind": "nine", "margins": [6, 6, 6, 6], "file": "lantern_frame.png",
     "use": "New idea: a lantern-lit frame for the boss warning"}
  ]
}
```

* `slot` and `file` are required. `margins` (for `nine`), `cap` (for `three_h`) and `frames` (for `strip`) default to the
  values in `slots.json`.
* `variant` is optional. Use it for alternative versions of the same slot. Variants with the same name across slots
  form a set: the preview's **V** key switches the whole set, so name matching pieces the same, such as "bone".
* A pack does not need every slot. Missing `live` slots keep the game's current art.

## Check your pack (do this every time)

```
python3 check_pack.py packs/<pack_name>
python3 check_pack.py packs/<pack_name> --variant bone     # mock-ups use the "bone" variants
python3 check_pack.py --all
```

The checker needs only Python 3 and Pillow. It prints a report and writes `packs/<pack_name>/_check/`:

* `report.txt`: **ERRORS** mean the game cannot use the pack, so fix them. **warnings** are style hints. Some can be fine,
  such as a deliberate glow, but most mean "this is not clean pixel art". **info** lines are only hints.
* `sheet.png`: every asset at x4.
* `stretch.png`: 9-slices, 3-slices, tiles and strips at real use sizes. Look for seams and broken corners.
* `mock_shop.png` / `mock_hud.png`: your pack in the 640 x 360 Last Stand layout at x2. Compare them with `reference/shots/`.

**Look at the pictures yourself before you hand the pack over.** Is the text readable? Do the hot states stand out?
Do the 9-slices tile without seams? Does the HUD stay thin?

## Preview in Godot (optional)

Open `Preview/project.godot` in Godot 4.4 or later, or run `godot --path Preview`. It reads the packs straight from
`packs/`, newest first, with no import step. Keys: **1-4** switch screens (Shop, HUD, Kit, Transitions), **P** next pack,
**V** next variant set, **Space** plays the transition, **M** next mask, **S** saves a picture. Move the mouse over cards
and buttons to see hot states. `godot --path Preview -- --pack=<name> --shots` writes every screen to `_check/` and quits.

## Hand-off checklist

1. The pack is in `packs/<pack_name>/` with `manifest.json`.
2. `python3 check_pack.py packs/<pack_name>` shows **PASS** (0 errors).
3. You looked at `_check/mock_shop.png`, `_check/mock_hud.png` and `_check/stretch.png`.
4. `notes` in the manifest says what the pack is going for and which variants it has.
5. Optional: if a piece needs special drawing, such as an animation speed or a glow that pulses, say so in `notes`.
   Claude wires it in.
