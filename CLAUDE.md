# Relay Run: project rules

Persistent rules for anyone (human or Claude) working in this folder.

## Game
- Original single-player, top-down tower-defense roguelite. Tower placement shapes the route
  the player runs during a wave: walking INTO a tower's activation zone fires its special.
  Preserve that relationship when adding or tuning mechanics.
- No copying of existing games' names, characters, art, music or levels. Ideas may be inspired
  by other games (upgrade paths, augment drafts), but never with recognisable names or looks.

## Tech
- Godot 4 (built and tested with 4.4.1), GL Compatibility renderer.
- Typed GDScript everywhere (`var x: float`, typed arrays, typed function signatures).
- All tunable numbers live in the `.tres` tables in `data/` (arena, towers + upgrade paths +
  economy, enemies + elites + boss, waves, augments + rarities + sets). They are the source of
  truth: edit them in the Godot inspector or a text editor. `scripts/balance.gd` only loads them.
  Combat logic must read from Balance, never hard-code balance values.
- Settings (volume, fullscreen, juice toggles, key bindings) live in `scripts/settings.gd` and
  `user://settings.cfg`. The run save is `user://run_save.json` (`scripts/save.gd`).
- Bolts, shells and enemies are pooled (`Game._acquire/_release`). Anything pooled must reset
  every field in `setup()`.
- Art style is "Warm & Soft" (jan's pick): 24 px towers, 16 px runner/small foes, 32 px boss,
  coloured outlines, 5 tones, no dither. World sprites are PNGs in `art/sprites/` (imported as
  Image), loaded by `scripts/art.gd`; HUD hearts stay text grids. The enemy sprites added in 0.3
  come from `tools/sprites.py`. Since 0.4 the sprites carry stronger depth shading (jan's option B:
  raised bases on towers, core, Heavy, Breaker), made by `tools/make_depth_sprites.sh` from the flat
  originals in `tools/sprites-0.3-flat/`. Show jan a preview before changing the art style.
  Sound is synthesised in `scripts/sfx.gd`. Keep lanes, build spots, activation zones,
  flyers, elites and cooldown states readable.

## Scope (alpha 0.4, agreed with jan on 2026-11-30)
- One arena with a single entrance and one long lane, a central core, 12 waves. The two-entrance
  layout is kept in data for later levels only (jan's call), not used in this run. Elites in every wave from 6, boss
  (The Breaker) on wave 12.
- Gold economy: start gold buys about 3 towers, kills and wave bonuses pay gold, gold also buys
  tower upgrades. A soft cap raises the price of every tower beyond the third. Selling refunds 50%.
- 14 fixed build spots (no free placement). Towers can be moved between waves.
- Four towers (Ballista, Bell, Mortar, Coil), each with 2 upgrade paths of 3 tiers that change
  behaviour, not only numbers. One path can reach tier 3 while the other stays at tier 1.
- Seven enemy types: Grunt, Heavy, Mender (lane), Hunter (chases), Darter and Harrier (fast
  flyers), The Breaker (boss). The Mortar cannot hit flyers without its Airburst upgrade.
- Augments: 52, 1 of 3 at the start and after every wave, 3 rarities, 5 synergy sets (incl. Wager =
  risky high-reward). One reroll per card in every draft, reset each draft, no carry-over.
- Towers (0.4): base damage +30% over 0.3, special cooldowns and special effects both x2. Wave
  difficulty unchanged.
  Towers must stay the main damage source (target: runner damage well under 10% of the total).
- Settings menu, pause menu, save and continue, controller support, debug DPS overlay (F3),
  hit-stop, damage numbers and optional screen shake.
- Not now (jan's call): combo bonuses between specials, events or shops between waves,
  shrinking the Windows build. Still out of scope: meta-progression, extra arenas, procedural
  levels, multiplayer/online.

## UI rules (0.7)
- HUD bars must never cover build spots: the build bar starts at `Hud.BUILD_BAR_Y` (336) and the
  bottom planters sit at y 320. Check a new spot or bar height against the `--test=qol` check.
- Anything that throws progress away needs a second press: selling an upgraded / older tower,
  *Restart run*, *New run* over a save. Esc first closes a panel before it opens the pause menu.
- The run is saved at build start, wave start and wave clear (with the open draft); closing the window
  saves like *Save and quit*.
- Run `--test=uishots --shots=DIR` under a display after HUD changes and look at the pictures.

## Working order
- Build and verify the core loop before adding content.
- Never delete project files. Move anything removed from piss1 into Desktop\piss1-removed\YYYY-MM-DD_short-reason\
  (relative paths kept) and add a line to its README.txt.

## Verification before calling something done
- Run the headless checks (see README "Automated checks"): every `--test=` suite and full
  autopilot runs for both layouts (victory or defeat, then restart).
- Check victory, defeat, activation cooldowns, restart and save/continue in Godot.
- Keep README.md current (controls, launch, known issues).
- If Windows export templates are installed, export to `builds/windows/` and launch the .exe once.
- Report which checks actually ran, and whether the export was built and launched.
