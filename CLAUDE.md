# Relay Run: project rules

Persistent rules for anyone (human or Claude) working in this folder.

## Game
- Original single-player, top-down tower-defense roguelite. Tower placement shapes the route
  the player runs during a wave: walking INTO a tower's activation zone fires its special.
- No copying of existing games' names, characters, art, music or levels.

## Tech
- Godot 4 (built and tested with 4.4.1), GL Compatibility renderer.
- Typed GDScript everywhere (`var x: float`, typed arrays, typed function signatures).
- All tunable numbers (tower stats, enemy stats, waves, upgrades, build spots, lanes) live in
  `scripts/balance.gd`. Combat logic must read from it, never hard-code balance values.
- Art style is "Warm & Soft" (jan's pick): 24 px towers, 16 px runner/small foes, coloured outlines,
  5 tones, no dither. World sprites are PNGs in `art/sprites/` (imported as Image), loaded by
  `scripts/art.gd`; HUD hearts stay text grids. Show jan a preview before changing the art style.
  Sound is synthesised in `scripts/sfx.gd`. Keep lanes, build spots, activation zones and cooldown states readable.

## Alpha scope (do not expand without asking jan)
- One arena, two fixed lanes, a central core, six waves.
- Four towers: Ballista, Bell, Mortar, Coil. Max three placed; rearrangeable between waves.
- Three enemy types: Grunt (lane), Hunter (chases player), Heavy (armoured lane enemy).
- Eight upgrades, one picked from three after each wave.
- Seven starting augments (pick 1 of 3 at run start): small movement-based player damage.
  Towers must stay the main damage source (target: player damage well under 10% of the total).
- Mortar special = Lane Bombardment (3 near-instant shells on the biggest groups).
- Out of scope: meta-progression, extra arenas, procedural levels, multiplayer/online.

## Working order
- Core loop first (one wave, Bell -> Ballista mark + volley), then content.

## Verification before calling something done
- Run the headless checks (see README "Automated checks"): combo, cooldown, defeat+restart,
  bombard, augments, and full autopilot runs for both layouts (victory + restart).
- Check victory, defeat, activation cooldowns and restart in Godot.
- Keep README.md current (controls, launch, known issues).
- If Windows export templates are installed, export to `builds/windows/` and launch the .exe once.
- Report which checks actually ran, and whether the export was built and launched.
