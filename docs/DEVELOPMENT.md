# chud-run: development guide

Everything needed to build, test and change the game. Player info is in the [README](../README.md); rules for working
on the project (for people and Claude) are in [CLAUDE.md](../CLAUDE.md); version notes in [CHANGELOG.md](../CHANGELOG.md).

## Run and export

- **From source:** open this folder in Godot 4.4 or newer (the standard build, not .NET), then press F5. Built and
  tested with Godot 4.4.1 (GL Compatibility renderer).
- **Re-export:** in Godot use *Project → Export → Windows Desktop*. The preset already writes to
  `builds/windows/chud-run.exe`. You need the matching export templates installed. The game data is embedded in the exe.
- **Exe icon:** the cute 16 px Hunter (jan's pick from the icon page), in `art/icon/hunter.ico` (16 to 256 px) and
  `art/icon/hunter_256.png` (project icon). The designs live in `tools/icon/icons.js`; rebuild the icon with
  `node tools/icon/make_ico.js cutepix art/icon/hunter.ico art/icon/hunter_256.png` (any pixel design id works).
  Windows caches icons: if Explorer still shows the old one after a rebuild, rename or move the exe once.
- **Releases:** the README download button points at `releases/latest/download/chud-run.exe`, so every release needs
  an asset named exactly `chud-run.exe` and must not be marked as a prerelease.
- **Saves and settings:** `user://settings.cfg` and `user://run_save.json` (on Windows:
  `%APPDATA%\Godot\app_userdata\chud-run\`).

## Sound and music

All sound and music is original and made procedurally by the scripts in `tools/audio/`
(no samples, no third-party assets). `python3 tools/audio/sfx.py audio/sfx` and
`python3 tools/audio/music.py audio/music` rebuild them (music renders WAV; encode with
`ffmpeg -i x.wav -c:a libvorbis -q:a 5 x.ogg`).

- Each day-to-night step has its own loop: noon, golden hour, dusk, night, night market, deepest night
  (step key `music` in `arena.tres` overrides the file name). The boss has its own theme, the title a menu theme.
- Outside a wave (augment pick, build, draft) the music is low-passed and a little quieter; it opens up when the
  wave starts. Victory and defeat duck it under their stingers.
- Hits, kills, shots, zaps and coins have 3 variants and random pitch. Coins picked up in quick
  succession climb in pitch. Every menu button clicks.
- Mix trims per sound are in `scripts/sfx.gd` (`TRIM`).

### Last Stand sound bank (0.44b)

jan (2026-12-15): the old sounds "don't fit the vibe", wanted grounded and physical (wood, iron, stone, flesh), CC0
recordings cut and layered, readable and never harsh, crunchy kills with variation, parchment and leather UI, smart mixing,
music kept. Sound board he approved in full: https://claude.ai/artifact/NDE37u3bHKZPwons7v85fY

- `audio/sfx_ls/` (58 sounds, 112 WAVs) is built by `python3 tools/audio/cc0/build_ls.py SRC audio/sfx_ls [names]` from the
  13 CC0 packs listed in `tools/audio/cc0/SOURCES.md` (kept in `piss1\_sound_src\`, which has a `.gdignore`). Recipes layer
  2-4 recordings plus own synth layers (sub thumps, crackle, blast noise); every sound is darkened, tail-shortened and
  levelled to a K-weighted loudness tier (`TIER`), peaks limited. Levels are baked in: no `TRIM` for this bank.
- While `Balance.MODE == "stand"`, `Sfx` plays a name from this bank when it has it, otherwise the old one. Normal is unchanged.
  Names only in this bank (`Sfx.LS_ONLY`): `shot_<kind>` (every tower's attack, played by `Tower`; the old shoot / pulse /
  lob / zap calls step aside when the bank has the tower's shot), `lens_tick`, `tower_hit`, `tower_wreck`.
- Smart mixing (both modes): a copy of the same sound inside 120 ms plays 2.5 dB quieter per copy (down to -9), each
  name has a voice cap (`MAX_SAME`, the oldest copy is cut), `BIG` cues play on "SFX" and duck the "SFXSmall" bus by
  5 dB (0.18 s hold, 0.35 s release), a hard limiter (-1 dB) sits on "SFX". 32 voices.
- `python3 tools/audio/cc0/wave_mix.py audio/sfx_ls OUT.wav [--old]` renders a 30 s busy wave with these rules
  (`--old` with `audio/sfx` for the 0.43 sounds). `--stand=bot --sound` runs a bot with sound on (every hook fires).

## Map maker (0.26)

A dev tool for Claude (and anyone with Python 3 + numpy + Pillow + scipy, and Godot for the lit render). A map is a
Python spec in `tools/mapmaker/maps/<name>.py`: lane points (corners rounded by `lane_round`), the core, a ground
material, terrain layers (`rect`, `circle`, `ellipse`, `poly`, `path`, `lane` shapes with a material, border wobble
and optional height), height levels (ledges, walls, mesas), ramps, placed props and scatter rules.

```
cd tools/mapmaker
python3 mapmaker.py build maps/alpha_canyon.py OUT        # floor, normals, cliff shadows, props, build mask, check.png
python3 mapmaker.py all maps/alpha_canyon.py OUT UNITDIR  # + lit day / night renders (Godot, mapview/) and game layers
python3 mapmaker.py install OUT/alpha_canyon REPO data/arena.tres canyon   # copy layers, update the arena table
```

- Height: one level = 24 world units of face. Painted cells are where a surface's top is drawn; a raised area hangs its
  face below its south edge. Water sits 0.3 levels lower, so its banks show. Faces of water are waterfalls.
- Materials (tileable, style B) come from `tools/art_b/materials.py`; props from `tools/mapmaker/props_lush.py`
  (SDF models like the units). Each prop has a no-build radius and optionally a lamp light for the night render.
- `check.png`: red = no towers, orange = within 22 of the lane centre, blue dots = the 14 suggested spots (bots, old saves).
- `install` writes lanes, core, build spots, floor, `build_mask`, ambience lamps / props into the table. Balance loads
  `art/floors/<floor>_build.png` (2 world units per texel) and `Game.placement_block` refuses "not build ground".
- 0.27: `build` also writes `cliff.png`, the runner's climb map (2 world units per texel: r = on a face of at least 12
  world units, g = height above its foot, b = face height x 4); `install` copies it to `art/floors/<floor>_cliff.png` and
  sets `cliff_mask`. `python3 mapmaker.py cliff <spec> OUT.png` writes only that map (no render).
- After installing, run `godot --headless --import`, the `maps`, `placement`, `ambience` and `cliff` suites and the smart bots.

## Editing balance

Every number lives in the `.tres` tables in `data/`. Open one in the Godot inspector (the `data`
dictionary) or in a text editor:

- `maps.tres`: the maps on the title's map selector (name, description, arena table, wave table)
- `arena_switchback.tres`, `waves_switchback.tres`: the Switchback map (same keys as below)
- `arena_quarry.tres` / `arena_frost.tres` / `arena_cloister.tres` and their `waves_*.tres`: the 0.28 maps (Slate Quarry
  and Frostgate Pass use the Alpha waves, Ashen Cloister the Switchback waves; hp scaled for the lane length)
- `arena_cinder.tres` / `waves_cinder.tres` (0.30 Cinder Switchyard): two lanes (0 NORTH, 1 SOUTH) and `switchyard`
  (lever positions and radius, label offsets, floor per signal `cinder_n` / `cinder_s`, reserve bonus = bonus_base +
  bonus_per_wave x wave index). In the waves, `reserve: true` groups take the signalled road; other groups keep `lane`.
- `arena_tide.tres` / `waves_tide.tres` (0.31 Tidemill Floodway): `floodway` (the two shelf polygons, floor per flooded
  side `tide_w` / `tide_e`, swap_at = share of the wave when the gates swap, warn_time = seconds of warning).
- `arena_waystone.tres` / `waves_waystone.tres` (0.31 Waystone Divide): two lanes (0 WEST, 1 EAST) and `waystones`
  (points, trigger radius, shared cooldown, warp_time = the blink).
- `arena.tres`: floor art and the day-to-night steps, core HP, lanes (plus the stored two-entrance layout), build spots, spawn points, the runner, hit-stop and shake amounts
- `towers.tres`: tower stats, costs, both upgrade paths with every tier, the gold economy
- `enemies.tres`: enemy stats, elite multipliers, crown types, counter-crown and the boss
- `contracts.tres`: contract offers, reinforcement groups, reward and unlock wave
- `waves.tres`: the 15 wave scripts (time, type, lane, count, gap, elite, exact, hp_mult, threat) and the `endless` settings
- `augments.tres`: every augment, rarity weights, synergy sets, choices and rerolls per card
- `characters.tres`: the eight runners (hearts, speed, action, kit numbers, card text, augments left out)

Game logic reads them through `scripts/balance.gd` and holds no balance numbers.

## Project layout

```
project.godot          Godot project (main scene: scenes/Main.tscn)
data/*.tres            all tunable data (see above)
scripts/balance.gd     loads the data tables (autoload Balance)
scripts/settings.gd    settings, key bindings and the input map (autoload Settings)
scripts/save.gd        save and continue
scripts/game.gd        run state machine, economy, waves, combat, specials, upgrades, menus
scripts/player.gd      movement, dash, hurt / knock-out
scripts/kit.gd         the runner's character kit (chalk, static, lanterns, wall / bash / spotting)
scripts/enemy.gd       lane foes, hunters, flyers, elites, the boss (pooled)
scripts/tower.gd       towers, upgrade tiers, activation zones, cooldown display
scripts/augments.gd    augments, rarities, synergy sets, runner-movement effects
scripts/bolt.gd, shell.gd, fx.gd    projectiles (pooled) and effects
scripts/arena.gd, hud.gd            backdrop, HUD, menus and all screens
scripts/ui_kit.gd      0.35 pixel-art menu kit (UiKit): 9-slice frames, buttons, ribbon, key caps, logo, the painted menu scene
art/ui/trail/          0.35 menu art (never hand-edit): made by tools/ui_art/make_ui.py (kit + logo) and make_bg.py (scene)
scripts/art.gd                      sprite loading
scripts/sfx.gd         sound bank (autoload Sfx): variants, random pitch, coin pitch chain, button clicks
scripts/music.gd       music director (autoload Music): day-step loops, boss theme, muffled build phase
audio/sfx/*.wav        38 sound effects (+ variants), audio/music/*.ogg 8 seamless loops (0.8)
tools/audio/           synth.py, sfx.py, music.py regenerate all audio from scratch (Python + numpy + scipy)
art/hd2/*.png          0.24 style-B atlases (units, towers, core, keg) + white flash atlases; scripts/hd2_meta.gd lays them out
tools/art_b/           0.24 style-B generators (3D models, rig, maps, Godot floor renderer), see tools/art_b/README.md
art/sprites/*.png      "Warm & Soft" pixel art, 32 px HD since 0.9 (hearts and anything without a style-B atlas)
tools/hd/              0.9 HD art generators: hd_sprites.py, hd_animate.py, hd_floor.py, make_hd_art.sh
tools/sprites.py       generator for the Darter, Harrier, Mender and Breaker sprites (ignored by Godot)
tools/shade.py, tools/make_depth_sprites.sh   relight tools/sprites-0.3-flat/ into art/sprites/ (0.4 look)
tools/animate.py       builds the 0.6 animation frames from tools/sprites-0.3-flat/
scripts/coins.gd       dropped gold: pickup radius, fade-out, collect on wave clear
tools/tower_stages.py  draws the 16 tower upgrade-stage looks (<tower>_<path>_<stage>.png, 28 px; 0.5)
art/floors/<floor>_*   0.26 floors from the map maker: _base (lit day), _lamps (additive night light), _build (build mask),
                       _cliff (0.27 climb map for the runner's cliff moves)
                       canyon = Red Canyon Oasis (Alpha Map), cliff = Wild Cliffside (Switchback), quarry / frost / cloister = the 0.28 maps
tools/mapmaker/        0.26 map maker: map specs, terrain painter, props, Godot lit renderer (see "Map maker" below)
tools/floors/          make_floor_layers.py redraws art/floors/ (Python + Pillow; the other two are the mockup scripts)
scripts/autopilot.gd   headless tests and the playtest bot (left out of the export)
```

## Automated checks

Run from this folder with Godot 4.4 on the PATH (`godot` / `Godot_v4.4.1-stable_win64_console.exe`).
On a fresh copy, run `godot --headless --import` once first (or open the project in the editor).
Without the `.godot` import cache the class names are unknown and the tests fail to parse.

```
godot --headless --fixed-fps 60 -- --test=combo      # Bell mark + Ballista piercing volley
godot --headless --fixed-fps 60 -- --test=cooldown   # zone entry, stay-inside, re-entry, cooldown refusal
godot --headless --fixed-fps 60 -- --test=defeat     # core dies -> defeat screen -> R -> fresh run
godot --headless --fixed-fps 60 -- --test=bombard    # Lane Bombardment hits 3 separate groups
godot --headless --fixed-fps 60 -- --test=augments   # the 7 runner-movement augments deal their damage
godot --headless --fixed-fps 60 -- --test=augments2  # the 23 augments added in 0.4 and the Wager set
godot --headless --fixed-fps 60 -- --test=augments3  # 0.14: the 28 new augments, Greentext set, save keeps their run state
godot --headless --fixed-fps 60 -- --test=economy    # start gold, soft cap, refusal, sell refunds, kill/elite/wave gold
godot --headless --fixed-fps 60 -- --test=upgrades   # crosspath rules and 9 tier behaviours (twin, airburst, carpet, harpoon...)
godot --headless --fixed-fps 60 -- --test=enemies    # darter, mender, harrier, elites, 15 waves with elites from 6
godot --headless --fixed-fps 60 -- --test=boss       # Breaker slam jams towers, lane switch + escorts, no stun
godot --headless --fixed-fps 60 -- --test=sets       # rarities, draft rolls, set bonuses, per-card rerolls, chain reaction
godot --headless --fixed-fps 60 -- --test=save       # snapshot, restore, mid-wave save keeps the wave start
godot --headless --fixed-fps 60 -- --test=menus      # title, settings, rebinding, pause, save and quit, continue
godot --headless --fixed-fps 60 -- --test=pool       # enemies and bolts are reused
godot --headless --fixed-fps 60 -- --test=juice      # hit-stop, damage numbers and screen shake toggles
godot --headless --fixed-fps 60 -- --test=coins      # kill gold drops, pickup radius, fade-out, wave-clear collect, 3x waves
godot --headless --fixed-fps 60 -- --test=speed      # x1/x2 game speed button
godot --headless --fixed-fps 60 -- --test=anim       # animation frames load and cycle
godot --headless --fixed-fps 60 -- --test=looks      # tower sprite follows the upgrade stage (tiers 1-2 / tier 3, per path)
godot --headless --fixed-fps 60 -- --test=daynight   # floor layers load, step every 2 waves, fade vs snap
godot --headless --fixed-fps 60 -- --test=qol        # 0.7 fixes: bottom planters clear of the bar, sell/restart/new-run confirmation,
                                                     #   draft saved on wave clear + continue, Esc in draft, rebinding conflicts, speed setting
godot --fixed-fps 60 -- --test=uishots --shots=DIR   # needs a window: screenshots of every HUD state for a UI check
godot --headless --fixed-fps 60 -- --test=audio      # sounds and loops load, buses, coin pitch chain, music follows the run, sliders, LS bank + smart mixing
godot --headless --fixed-fps 60 -- --test=foes28     # 0.28: Kilnback shell / sprint, Standardbearer rally + break, Threadkeeper lines (trip, dash cut, owner dies), Tollwing loot
godot --headless --fixed-fps 60 -- --test=newfoes    # Broodsack -> Mites, Sapper keg (jams / stamped), Glimmer fade + runner hold
godot --headless --fixed-fps 60 -- --test=characters # 0.13: eight runners (0.32), every kit part of the first four, save keeps the runner, select screen
godot --headless --fixed-fps 60 -- --test=runners32  # 0.32: Vesper, Bracken, Rook, Latch: all 12 kit parts and their 16 own cards
godot --headless --fixed-fps 60 -- --test=polish     # 0.15: 22 new augments, runner-only drafts, new sounds, merged numbers, corpses, coins to purse, warnings
godot --headless --fixed-fps 60 -- --test=floodway     # 0.31: shelves flood / drain mid-wave, flooded towers stop, no building there, save
godot --headless --fixed-fps 60 -- --test=waystone     # 0.31: two lanes, dash warp between the stones, cooldown, arrival stone blocked, no zones on the way
godot --headless --fixed-fps 60 -- --test=switchyard   # 0.30: two roads, levers, floor swap, reserve packet on the signalled road, bonus, leak, save
godot --headless --fixed-fps 60 -- --test=maps       # map list, both maps' geometry, selector, flyers on Switchback's lane, save/continue keep the map
godot --headless --fixed-fps 60 -- --test=placement  # 0.16: free placement rules, refusals, near core / lane side, move + swap, runner build, saves
godot --headless --fixed-fps 60 -- --test=motion     # 0.16: every look splits and turns, heads track, recoil, swing, blasts; no firing delay
godot --fixed-fps 60 -- --test=titleshots --shots=DIR   # needs a window: title, map select (0.32), runner select (0.24), title settings / controls; 0.35 menu art loads and fits
godot --fixed-fps 60 -- --test=motionshots --shots=DIR  # needs a window: pictures of all 12 tower looks turning, firing, recharging
godot --headless --fixed-fps 60 -- --test=augments4  # 0.17: 18 new augments, no caps, reworks, fresh cards first, save keeps their state
godot --headless --fixed-fps 60 -- --test=towers28   # 0.29: Prism Relay charge / Split Lens / Refraction, Spore clouds / Full Bloom / regrow / Rot Bloom, Kite Winch tethers / Reel In / Crash Landing, cap (add --shots=DIR under a window for pictures)
godot --headless --fixed-fps 60 -- --test=cds        # 0.17: C.D.S. traps, re-arm, max traps, flyers, Tripwire, all 6 tiers, dispense frames
godot --fixed-fps 60 -- --test=cdsshots --shots=DIR  # needs a window: placement markers, C.D.S. panel, traps / wires in a wave
godot --headless --fixed-fps 60 -- --test=ambience  # 0.18: planters paved over, pigeons scatter / land / freeze on pause, leaves, day and night bugs, Switchback ground
godot --fixed-fps 60 -- --test=ambienceshots --shots=DIR  # needs a window: both maps by day and night, zoomed, pigeons scattering
godot --headless --fixed-fps 60 -- --test=endless   # 0.19: 15 waves, Endless offer, Endless waves past the cap, saves in both modes, old saves, alive cap, defeat
godot --fixed-fps 60 -- --test=endlessshots --shots=DIR  # needs a window: victory offer, Endless build / wave, Endless defeat screen
godot --headless --fixed-fps 60 -- --test=reflect   # 0.33b: foes at the core take back the core damage they deal (armour ignored), Core row, kills
godot --headless --fixed-fps 60 -- --test=damage    # 0.19: damage breakdown (tower special, direct-damage augment, buff augment, DoT, no overkill, save)
godot --headless --fixed-fps 60 -- --test=augments5 # 0.20: the 23 Workshop 2 augments each do what the card says
godot --headless --fixed-fps 60 -- --test=gating     # 0.34: tower cards wait for their tower, runner's tower counts, save keeps the list
godot --headless --fixed-fps 60 -- --test=augments34 # 0.34: the 24 Prism / Spore / Winch / C.D.S. augments each do their thing
godot --headless --fixed-fps 60 -- --test=paths36   # 0.36: third paths (2-of-3 rule, save, all 24 tiers), +20% tower damage, counter-crown 0.8
godot --headless --fixed-fps 60 -- --test=drafts    # 0.20: 2 rerolls, drafts after waves 1, 3, 5..., Freeze (carry, one at a time, reroll / pick end it, save)
godot --headless --fixed-fps 60 -- --test=bulwark   # 0.25: Bulwark shield (front blocked, side / back / shattered not), waves of both maps, atlas
godot --headless --fixed-fps 60 -- --test=cliff     # 0.27: climb (time, 6 mantle frames), scree slide (time, skid), ledge-dash vault at dash speed, blocked vault ends, sideways, both maps' masks
godot --headless --fixed-fps 60 -- --test=hop       # hop timing, caps, dash carry, air steering, cliffs, kegs, activation zones, runner views, hops over towers (0.37)
godot --headless --fixed-fps 60 -- --test=move360   # 0.38: smooth steering (no speed dip on turns, reversal plants), analog angle + strength, 16 runner views
godot --headless --fixed-fps 60 -- --test=targeting # 0.37: target modes per tower (First / Strongest / Grouped), picks of all six targeting towers, button, save
godot --headless --fixed-fps 60 -- --test=towercap  # 0.20: max 5 per type, refused 6th costs nothing, Layaway, swap, sell frees a slot, save (windowed: preview label + pictures)
godot --headless --fixed-fps 60 -- --bench --bench-quit --bench-log   # 0.23: the Benchmark; prints a state line every second
                                                                     #   and a checksum (same build + same flags = same checksum)
godot --headless --fixed-fps 60 -- --autopilot=A --seed=1   # full run with the bot, layout "Core Ring"
godot --headless --fixed-fps 60 -- --autopilot=B --seed=1   # full run with the bot, layout "Lane Split"
godot --headless --fixed-fps 60 -- --autopilot=C --seed=1 --map=switchback   # bot on Switchback, towers round the core
godot --headless --fixed-fps 60 -- --autopilot=D --seed=1 --map=switchback   # bot on Switchback, towers along the zigzag
godot --headless --fixed-fps 60 -- --autopilot=E --seed=1   # 0.17: Lane Split with a C.D.S. instead of the Bell
godot --headless --fixed-fps 60 -- --autopilot=F --seed=1 --smart --kinds=ballista,prism,spore,winch,mortar   # 0.29: the new towers (--kinds = what the smart bot buys)
```

Tests and bots always start on the Alpha Map unless you add `--map=<id>` (ids in data/maps.tres).
Bots play Chuddy unless you add `--char=<id>` (chuddy, kestrel, lamplighter, warden); the older
`--test=` suites run without a kit so their numbers stay the same.

0.19 bot flags: `--spend` makes the bot spend its leftover gold once its plan is done (cheapest upgrade, else
another tower, up to 10), so late waves are tested against a strong build; `--endless=N` continues into Endless
after the victory and stops once N Endless waves are cleared. The bot's end log lists the damage breakdown.

0.25: `--smart` replaces the fixed shopping list after the start layout: before every wave the bot spends all its
gold like a player (more towers as the run goes on, a mix of types, upgrades weighted by each tower's damage,
Overcharge once a tower is finished) and walks over spent C.D.S. traps to re-arm them when nothing else is up.
`tools/bot_report.py` runs many bot games at once and sums them up (wins, where runs were lost, core damage per
wave, damage share, longest waves):

```
python3 tools/bot_report.py --godot <path to godot> --seeds 1-10 --layouts A,B,C,D,E --jobs 4 --extra "--smart"
```

Logs go to `bot_report_logs/` (not committed). On jan's PC keep `--jobs` at 6 or less.

Add `--augment=<id>` to start a bot run with that augment. Each prints PASS/FAIL lines and exits with
code 0 on success. The `menus` and `save` tests write and then delete `run_save.json`, and restore your settings,
so run those (and `qol`) one at a time (not in parallel with other runs).
The autopilot buys towers and upgrades from a fixed plan, prints per-wave results, then presses R on
the end screen and checks that the restart is clean.

## Last Stand (0.39)

The tower-survival mode lives in `scripts/stand.gd` (class `Stand`, one node made by `Game._ready`). It is on while a map
with `mode: "stand"` (maps.tres) is loaded: `Balance.MODE == "stand"`, `Game.stand_on()`. Hooks in game.gd / enemy.gd /
tower.gd / hud.gd all check that, so Normal runs never touch it.

- **Numbers:** `data/arena_stand.tres` -> `stand` (keep, shop, tower health, foe vs tower rules, lens and its levels,
  runner passives) and `data/waves_stand.tres` -> `stand` (hp_ramp, budget, costs, formations, encircle, bosses).
  They were first written by `tools/stand/make_tables.py`; `python3 tools/stand/make_tables.py --numbers` rewrites only
  those numbers (keeps the map maker's floor data in arena_stand.tres). Edit the script or the .tres, not both.
- **Lanes:** `Balance.stand_lanes()` makes `stand.lanes` straight lanes from just off every screen edge to the keep's
  foot ellipse (`bastion_rx` x `bastion_ry`), so the lane code (progress, place_on_lane, flyers) works unchanged.
  `Game.distance_to_lanes` is INF here, so towers may stand anywhere on build ground.
- **Chapters** are the waves: `Stand.chapter_queue(i)` fills the spawn queue for a whole chapter (seeded by
  `endless_seed`, cached so a reload replays it). Entries may carry `chief` (the boss group), `hp` and `opp` (Ambush:
  the lane opposite the lens at spawn time).
- **Art:** `python3 tools/art_b/dark_stand.py OUT [keys]` renders the dark atlases (`<key>_dk`) and the `keep` still,
  then `install_game.py OUT .` as usual. `Enemy.look()` and `Tower.look_key()` add `_dk` only in this mode.
  Hollow Hill: `tools/mapmaker/maps/hollow_hill.py` (props in `tools/mapmaker/props_dark.py`).
- **Music:** `python3 tools/audio/music.py OUT stand stand_boss`, then ogg as above. `Music` plays them in this mode.
- **Levels and the shop (0.40):** `Stand.gain_xp` (from `Game._kill`) fills `xp`; `level_up` sets `phase` "push"
  (foes slide to their lane start), then "shop" (full screen, `StandShop.draw_shop`), then "place" (`draw_place`, drag
  between bench and field), then "" (fighting). While `phase` is set `Game._process` calls `update_intermission`
  instead of `_update_wave` (no clock, no spawns) and input goes to `stand.shop.input`. `StandShop` holds offers,
  rerolls, freeze, bench and merging; it saves inside the stand snapshot. Numbers: `stand.levels`, `stand.shop`,
  `stand.merge` in arena_stand.tres.
- **Merging:** `Tower.mlv` is the merge level (saved as `ml`). `StandShop.apply_level` sets `Tower.levels` from
  `merge.recipes[kind][lv-2]` ((path, tier) pairs), so the normal tier effects and looks (`<kind>_<p>_<t>_dk`) work.
  `Stand.merge_mult(t, "dmg"|"hp"|"special")` scales damage, health and special power. A new tower needs a recipe.
- **Removed towers:** a merged or sold tower is hidden and kept in `StandShop.removed` until the next chapter starts
  (`free_removed`), because C.D.S. traps and augment lines may still point at it.
- **Shop art:** `python3 tools/ui_art/make_vault.py .` writes `art/ui/vault/` (panels, slots, buttons, plaque,
  braziers, runes, chains, icons, gems, pips). Never hand-edit those PNGs. The title button art comes from
  `python3 tools/ui_art/make_stand_button.py --install` (`art/ui/stand_btn/`, look C "Blood Seal"; `OUTDIR TITLE.png` makes
  mock-ups of all three looks; `-- --ls-button=none` shows the plain button).
- **Checks:**

```
godot --fixed-fps 60 -- --test=standonly                             # 0.41: Last Stand-only title (maps.tres stand_only)
godot --headless --fixed-fps 60 -- --stand=test                       # lanes, queue, shop, reroll, freeze, merges, bench, levels, push, lens, zones, wrecks, rout, save
godot --headless --fixed-fps 60 -- --stand=bot --seed=N [--char=id] [--skill=0..1] [--endless=N]
xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 -- --stand=shots --shots=DIR      # in-game pictures
xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 -- --stand=menushots --shots=DIR  # its menus
```

The bot (`scripts/stand_bot.gd`, left out of the export) moves the lens at a capped speed after a reaction delay
(`--skill` scales both), sweeps through READY zones with foes near them, buys in each shop (merges first, then filling the
field, cards, a free reroll, then lens levels) and arranges the field (best towers out). With `--shots=DIR` it saves
shop_l1/5/9 and place_l5/9. Run several in parallel; a full 12-minute run takes ~4 minutes headless.

### Zoom, packs, roads and transitions (0.44)

- Camera: an arena table with `view` [x, y, w, h] zooms the camera to show that world rect (`Balance.VIEW`,
  `VIEW_ZOOM` = 640 / w); `floor_rect` says where the floor art and the build / walk / road / cliff masks lie. World
  positions drawn on the HUD go through `Game.w2h` (coin flights, edge warnings, placement chevrons) or
  `Game.world_xform` (placement view ghosts, pips, wall grid); HUD mouse positions used on the field go through
  `Game.h2w`. `Game.play_rect()` is the world rect towers may stand in.
- Floors: `HB_BASE=hamlet4|ashen4 HB_ROAD=road.png HB_WALK=walk.png python3 build_scene.py scenes/stand_floor.py OUT hades`
  (Emberbrook: `scenes/ember_floor.py`), then `godot --path godot --write-movie OUT_M/f.png --fixed-fps 20 --quit-after 40 --
  --scene=OUT --mode=bake --full`, then with `OFF=-80.25,-45 VIEW=-80,-45,800,450 CORE=323.25,228`:
  `stand/make_floor.py OUT OUT_M/f00000039.png FLOOR REPO` and `stand/make_walk.py OUT walk.png FLOOR REPO road.png`
  (prints `lane_ok`). Hollow Hill: `MM_ARENA=801,450` + `maps/hollow_hill_ls.py` in the map maker (build, the two
  `_nounits` renders, `game_layers`), base and lamps boxed to half size and scaled back up (unit pixel size).
- Waves: `stand.packs` (see its notes in `waves_stand.tres`); `--stand=queues --map=ID` prints each wave's queue.
- Pathing: `stand.pathfind.offroad` / `loose`; `Enemy.path_off` must stay reset in `setup()`.

### Waves mode and tower fun (0.43)

- `stand.waves` in an arena table switches Last Stand to waves mode (`Stand.waves_mode()`): `level` is the wave number,
  `chapters()` = waves.count, `chapter_time()` / `boss_at()` from waves, `minute_at(i, t)` maps a wave to the old
  difficulty clock (`minute_per_wave`), `chapter_k()` replaces the chapter index for per-chapter scaling (tower hp, walls,
  Emberbrook rules). `lose_wave()` ends a wave when the keep falls (Game calls it instead of the defeat); `results` /
  `trophies` are saved. Without the section the 0.40 level / XP flow still works.
- Shop (`StandShop`): `shop.reroll_flat`, `shop.freeze_one` (per-card `frz`), tower offers carry a trait `tr`; bench and
  field towers carry `tr` and veteran kills `vk` (saved, merged).
- `scripts/tower_fun.gd` (`Game.tf`, only when `Game.tf_on`) holds all tower-fun hooks: rate / damage / cooldown mults,
  `hit_mult` + `after_hit` in `Game.damage_enemy`, heavy shots around `tower_basic_attack`, `on_special` (impact +
  ultimates), ranks, traits (`Tower.trait_id`: `trait` is a reserved word), tower fixes, lens feel. Numbers in
  `towers.tres` -> `last_stand`. New pooled fields on Enemy (`tf_stag_t`, `toll_t`, `tf_squash`) reset in `setup()`.

### Emberbrook: pathfinding, walls and its own foes (0.42)

- **Pathfinding** (`scripts/stand_path.gd`, class `StandPath`): only maps whose arena `stand` dict has `pathfind`
  (cell, pad). `Balance.WALK_MASK` = `art/floors/<floor>_walk.png` (white = walkable; made by
  `tools/hibit/stand/make_walk.py` from the scene's water mask + big prop footprints, which also writes `lane_ok`).
  `Enemy._advance` hands ground foes to `Stand.path_advance`; flyers keep their radial lanes. The field is rebuilt
  (Dijkstra, ~8k cells) when walls change; `Prof` section "stand path".
- **Walls** (`scripts/stand_walls.gd`, class `StandWalls`, numbers `stand.walls`): posts on a grid round the keep,
  `can_build` (edge, keep ellipse, walk mask, towers / wrecks), `build` / `remove` / `on_shop_open`, `hit` / `damage`,
  `snapshot` / `apply`. Placement view input in `StandShop._wall_input` (W / button, drag, right-drag).
  Art from `art/walls/manifest.json` (ChatGPT's placeholder; a reworked set drops in with the same keys).
- **Emberbrook foes:** `ls_rule` in `enemies.tres` -> `scripts/ember_foes.gd` (`update` from `Stand.foe_update`,
  `on_hit` from `Game.damage_enemy`, `on_death` from `Game._kill`, `zone_block` from `Game._on_zone_enter`,
  `rate_mult` from `Game.attack_interval_mult`). Per-foe state in `Enemy.ls` (reset in `setup`). `big: true` makes
  `Enemy.is_boss()` true for the two Emberbrook bosses (they walk like lane foes). Art: `tools/hibit/ember_anim.py`
  (rigs, tagged feet, hops / glides / flaps, attacks) through `build_stand.py OUT <key>_dk,...`.
- Tests: `--stand=test --map=ember` adds the river, bridge, wall cost / cap / refund / save and sealed-keep checks.

### UI-Kit handoff for outside artists (2026-12-15)
jan points ChatGPT at `piss1\Claude-Handoff\UI-Kit` to make Last Stand UI art. The folder is built from
`tools/ui_handoff/` (brief `README.md`, checker `check_pack.py`, standalone Godot `Preview/`) by
`python3 tools/ui_handoff/build_handoff.py OUT "SHOTS1:SHOTS2"` (shots from `--stand=shots` / `--stand=menushots`).
- `slots.json` lists every UI piece: `live` = the shop pieces the game draws from `art/ui/vault/` today, `new` = HUD,
  panels, menu buttons and transition masks that are drawn in code today (they need a hook before they can go in).
- A delivery is `packs/<name>/manifest.json` + PNGs (1 art px = 1 screen px, `variant` for alternatives). The checker
  gives errors only for unusable files; style rules are warnings (jan wants variation).
- Packs go into the game only after jan OKs them: `python3 tools/ui_art/import_ui_pack.py PACK [--variant V]` is a dry
  run; `--install --backup Desktop\piss1-removed\<date>_pre-ui-<pack>` writes the live slots into `art/ui/vault/`.
- 0.45: jan picked ChatGPT's Mossbound "Soft Arcade" (delivered as `piss1\Claude-Handoff\Mossbound-UI\soft_arcade`: its own
  layout, painted 2x panels in `illustrated/` + face masks). Its icons went into `art/ui/vault/` with the import tool; the
  panels live in `tools/ui_art/soft_arcade/` and `python3 tools/ui_art/make_soft_ui.py` sizes them into `art/ui/soft/`
  (9-slice, face translucency baked in, stored at 2x). The shop / HUD code places them (`StandShop.soft`,
  `Hud._draw_soft_hud`); a new panel size is a new entry in `PANELS`. Small text goes through `StandShop.ft` (2x raster).

## Combat performance

- 0.23: F9 / F10 and the Benchmark (see the 0.23 notes in CHANGELOG.md). Code times a system with
  `Prof.begin(&"name")` / `Prof.end(&"name")` (scripts/prof.gd); every `_draw` of the world nodes is timed as "draw ...".
  To check a performance change keeps gameplay identical, compare `--bench --bench-quit --bench-log` checksums
  (headless, `--fixed-fps 60`) before and after. `--bench-log` mutes the sound: the sound variants draw from the
  global random generator at wall-clock-throttled times, which would make two runs differ.
- Chalk Line: `Kit.chalk_crossed` keeps the chalk points in a 16 px grid (rebuilt when the trail changes).

- Bolt and C.D.S. collision checks use a spatial grid. Endless pauses its spawn clock at the live cap and defers overflow summons until slots open.
- Tower rotations use baked atlases with the same pixel-art rotation algorithm. Regenerate them with the muted headless command documented in tools/bake_tower_heads.gd.
- Run the grid, DPS window, and Endless cap regressions with godot --headless --audio-driver Dummy --fixed-fps 60 -- --test=performance.
- During a wave the HUD and the arena floor/lane layer redraw at 30 fps. Coins flying to the purse are drawn on
  their own layer every frame (they looked choppy at 30 fps), and the arena goes back to full rate while a C.D.S.
  cage is in the air or the Ghost Runner is out.
- After changing a tower's art or `Art.HEAD_CUT`, re-run `tools/bake_tower_heads.gd`: the game uses the baked
  atlases in `art/tower_heads/` when they exist, so stale atlases would show the old heads.


## Known issues and test notes

The player-facing known issues are in the README. These are the older and development-side notes.

- 0.31 Tidemill Floodway and Waystone Divide: each checked with one smart-bot seed (see CHANGELOG). The bots never use
  the waystones.

- 0.30 Cinder Switchyard: checked with one smart-bot seed after the spot fix (no core damage until the Breaker on
  wave 15), so it may be on the easy side; the bot never changes the lever on its own (`--signal=` sets it).
  Controller: stand on the lever and press Place.

- 0.29: the new towers are checked by `--test=towers28` and the smart bot (layout F, Ballista + Prism + Spore, buying
  Kite Winches too): seeds 1-4 lost on waves 14, 7, 13, 10 (Alpha A seed 2 for comparison: wave 10). Seed 2 loses
  on wave 7 with only 4 towers. The bot rates towers by damage, so it under-buys the Kite Winch (support: tethers,
  Reel In) and never times Reel In for flyers. Not yet played by hand.

- A 0.23 save already on wave 10 or later starts tracking the previous wave damage leader after its first clear in 0.24. A rewarded rarity can fall back if it runs out of eligible cards.

- Balance comes from bot runs. The bot follows a fixed shopping list and keeps unspent gold late in
  the run, so a human who spends everything should find the later waves easier than the numbers suggest.
- The older 24 px art tools (tools/sprites.py, shade.py, animate.py, tower_stages.py) still describe the
  0.3-0.6 art; tools/hd/ is what builds the current art.
- At the 1280x720 fallback window and at 1080p fullscreen the HD pixels are not an exact multiple.
- The UI uses Jersey 20 (since 0.15 the floating combat numbers too, with an outline; since 0.25 the title screen too).
- 0.16 tower motion was checked in screenshots, not by playing on the target PC; with many towers firing at
  once (Copium Tank, Grand Tour) the screen gets very busy.
- 0.15 polish (dust, recoil, corpses, coin flights, stingers) was tuned from screenshots and headless runs;
  tell Claude if anything feels too busy or too quiet in play. "Desaturate" on a knock-out is a grey-blue wash,
  not a true colour filter.
- With many sets owned, the top-bar set badges fall back to 3-letter names to fit.
- Controller buttons cannot be rebound (keyboard keys can). With a controller you build where the runner stands.
- Save and quit during a wave restarts that wave on Continue.
- 0.17 bot runs (seed 1): Alpha Map A and B lost at wave 4 (Heavies + Menders) after weak early augment picks;
  0.16 loses the same way with seed 2, so this is draft luck, not a 0.17 change (A seed 2 wins on 0.17). Layout E
  (with a C.D.S. at 3-1, Killing Floor) won with the C.D.S. second in damage; it may need a nerf once played by hand.
- 0.17: the bot never re-arms C.D.S. traps on purpose (it only crosses them on its way between zones), so
  bot numbers undersell the tower. The C.D.S. was checked in headless tests and screenshots, not by hand.
- 0.17: Ghost Runner, Lure and Twin Towers stack with every other special bonus; with Twin Towers a
  pair fires at 70% each, so two of the same tower side by side is now a real build. Balance is untested by hand.
- Since 0.26 both maps come from the map maker (0.24 Old Town Square / Mountain Pass floors were moved out); the 0.18
  baked ground stays in the code for maps without art.
- 0.26: cliff faces and hedges hang south of their top edge (3/4 view). The ground you fight on is flat; the runner
  still walks anywhere, over water and ledges.
- 0.27 cliff moves: climbing takes 0.30 s for a 24-unit ledge (walking it took 0.19 s), sliding down 0.15 s; numbers in
  the arena tables under `player` (`cliff_climb_mult`, `cliff_hop_mult`, `cliff_skid_time`). Walking along a face (sideways)
  is not changed and shows the walk cycle. Water falls taller than 12 units count as faces. Checked with headless tests,
  screenshots and the smart bots, not by hand on the target PC. `--test=countercrown` already failed 3 checks on 0.26.
- 0.24: the new sprites are about twice as tall on screen as the 0.9 ones for the small foes (jan approved them at this size
  on the map previews); hit sizes did not change. Since 0.26 the build mask (`art/floors/<floor>_build.png`) keeps towers off lamp posts, props, water and cliff faces (`ambience.lamp_clear` is 0).
- 0.24 art was checked in screenshots and headless runs, not by playing on the target PC.
- 0.18 ground life was checked in headless tests and screenshots. Flying pigeons draw under towers, like the rest of
  the ambience, so a flock that takes off behind a tower disappears behind it for a moment.
- Hunters ignore lane geometry and walk straight at you. They slide around towers and the core.
- The single entrance means groups that used to arrive from both sides now arrive on one lane, half a gap apart.
- Audio (0.8) was checked in headless tests only (files load, buses, music switching). Mix levels were
  set by measurement, not by ear on the target PC; tell Claude what is too loud or too quiet.
- 0.19 balance comes from bots only. Weaker builds now die on waves 12-13, but a build with 10 fully upgraded towers
  still beats Normal without much core damage, and late gold piles up with nothing to buy. Endless grows slowly
  for such builds. Knobs: `hp_mult` per wave and `endless` -> `hp_base` / `hp_growth` in the wave tables.
- 0.19: the windowed screenshot tests (uishots, endlessshots) can be thrown off if another run shares the same
  test project name at the same time; run them alone.
- `--test=economy` can rarely fail its sell-refund check when the random augment pick changes refunds (test flake, not a game bug).
- Built and tested in the cloud with Godot 4.4.1 (headless checks, screenshots under Xvfb). Fullscreen,
  controller input, alt-tab pausing and closing the window still need a check on a real Windows PC.
