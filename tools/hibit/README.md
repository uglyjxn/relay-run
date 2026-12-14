# hibit: dark-fantasy pixel art mock-up tool (2026-12-14)

A Python + Godot tool for making pixel-art units, towers, props and whole lit map scenes in the
"cozy dark fantasy" look jan picked (Eastward-like pixel art with a touch of Hades tone).
Mock-ups only: nothing in the game reads these files yet. All art made with it must stay
original (no copied characters, maps or logos from other games).

## What you need

- Python 3.10+ with `numpy`, `scipy` and `pillow` (on jan's PC: `py -m pip install numpy scipy pillow`; use `py` for every command).
- The folders `tools/art_b/` and `tools/mapmaker/` next to this one (they are in the game repo;
  `build_scene.py` adds them to the import path by itself).
- Godot 4.4 or newer for the lit view (the same `godot` you use for the game).

## Quick start (Windows PowerShell, run inside `tools\hibit`)

```powershell
# 1. Build a scene: ground, every sprite (albedo + normal map + glow mask) and scene.json
py build_scene.py scenes\hamlet4.py out\hamlet hades
py build_scene.py scenes\ashen4.py  out\ashen  hades

# 2. Light it in Godot. The scene path must be absolute.
#    --mode=dusk or --mode=night. Without --write-movie a window opens.
godot --path godot -- --scene=$PWD\out\hamlet --mode=night

#    Save frames instead (frame 39 is the settled picture, 854x480):
godot --path godot --write-movie $PWD\out\hamlet_night\f.png --fixed-fps 20 --quit-after 40 -- --scene=$PWD\out\hamlet --mode=night

# 3. Sheet of every runner, tower and foe (today's art vs the new designs)
py sheet3.py out\sheet
```

On Linux without a screen put `xvfb-run -a` in front of `godot` and add `--rendering-driver opengl3`.

## The files

| File | What it does |
|---|---|
| `pix.py` | The hand-pixel painter. `Canvas.part(mask, ramp, tone, normal, emit)` paints a shape with a colour ramp, writes a normal map and a glow mask at the same time; `ramp(hex)` makes a 7-tone hue-shifted ramp (base = index 3); `finish()` adds the coloured outline; `save(out_dir, key, canvas, foot)` writes `spr/<key>.png`, `_n.png`, `_g.png`. Shape helpers: `ellipse`, `poly`, `rect`, `line`, normal fields `sphere`, `cyl_v`, `flat`. |
| `props2d.py` | Every 2D prop, each a function returning a Canvas: `old_house`, `cottage`, `keep_tall` (the slim dark tower in the middle), `tree`, `dead_tree`, `bush`, `graves`, `ruin_wall`, `pillar`, `statue`, `tent`, `campfire`, `lantern_post`, `lamppost`, `well`, `fence`, `cart`, `stall`, `barrel`, `crate`, `sacks`, `pumpkins`, `banner`. Most take a `seed` so copies differ. |
| `ground2.py` | Paints the ground at art size: grass with tufts and flowers, dirt roads with pebbles, flagstones, a ring plaza with a curb. |
| `models_r3.py` | The new unit / tower / foe designs. These are 3D SDF models (parts like spheres, capsules, boxes from `tools/art_b/sdf.py`) that `hibit.py` renders straight to pixel art. `RUNNERS`, `TOWERS`, `FOES` dicts: `key -> (build function, materials, scale)`. |
| `hibit.py` | `render_ss` renders an SDF model to pixels (supersampled, self-shadow), `shade_hb(..., 'hades')` turns it into pixel art: ink outline, cool deep shadows, warm 1-px rim, plus normal and glow maps. |
| `build_scene.py` | Reads a scene file and builds everything into an output folder for the Godot viewer. |
| `scenes/*.py` | Scene files. `hamlet4.py` = Hearthwick (tower in the centre, 4 roads), `ashen4.py` = Ashen Court. Older rounds: `hamlet3.py`, `ashen.py`, `hamlet.py`, `skyhold.py`. |
| `sheet3.py` | Contact sheet of all models. |
| `anim_r3.py` | Smooth animation: sorts each model's parts into a rig (legs, arms, head, cape, body), `walk_pose(name, phase)` (8 frames, head and cape lag behind) and `attack_pose(name, t)` (eased keyframes with wind-up, hold, strike and follow-through). Add a unit with an entry in `RIGS` and `ATTACKS`. |
| `godot/` | The viewer: normal-mapped lighting, dusk / night, lamp and window lights, shadows, fog, embers. |

## Making a new scene

Copy `scenes/hamlet4.py`. A scene file defines:

- `W, H`: art size (854 x 480 = one game screen), and a ground spec `GROUND2` (colours, layers of
  rect / path / ellipse shapes for grass, roads and the plaza, seed).
- `ITEMS`: a list of `(kind, x, y)` or `(kind, x, y, options)`. `kind` is a key from `KINDS`. `x, y` is the item's feet
  on the ground; draw order follows `y` (add `'z'` in options to push something in front).
- `KINDS`: how each kind is made. Hand-pixel props: `('pix', props2d.function, {kwargs}, None, None, extra)`.
  SDF models: `(build function, materials, scale, yaw, canvas size, extra)`. Use scale 0.725 for
  units and 0.85 for towers (the same pixel size as every other foe: make a foe bigger by giving its
  model more and bigger parts, never by stretching the picture).
- Lights ride on the kinds: `P2(fn, dict(light=dict(color, energy, radius, dx, dy)), ...)`. `ENV` holds the
  dusk / night settings (ambient, sun, fog, grade, vignette).

Rules of the look: keep the middle of the map calm and readable (roads + the tower), put
detail and light at the edges, dark ground, warm lights against cold shadows, no pure black.

## Making a new unit or prop

- Prop: write a function in `props2d.py` that makes `c = pix.Canvas(w, h)`, paints parts with
  `c.part(mask, ramp('#hex'), tone, normal)` from back to front, then `return c, (foot_x, foot_y)`.
  Use it in a scene with `P2(Q.my_prop, seed=1)` and build the scene to see it.
- Unit: add a build function to `models_r3.py` that returns an SDF `Model` and add it to the right dict.
  Units have no human faces (hoods, helmets, glowing eyes).
