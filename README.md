# Relay Run (alpha 0.2.1)

An original top-down tower-defense roguelite made in Godot 4 with typed GDScript.
Between waves you place up to three towers on marked spots, which plans the route you will run.
During a wave the towers attack on their own, and walking **into** a tower's activation zone fires its
special attack if it is ready. Hunters chase you, so the route you planned may stop being safe.

## Launch

- **Windows build:** run `builds/windows/RelayRun.exe`. It is a single file with the game data embedded.
  Windows SmartScreen may warn because the exe is unsigned: choose *More info → Run anyway*.
- **From source:** open this folder in Godot 4.4 or newer (the standard build, not .NET), then press F5.
- **Re-export:** in Godot use *Project → Export → Windows Desktop*. The preset already writes to
  `builds/windows/RelayRun.exe`. You need the 4.4.1 export templates installed.

## Controls

| Input | Action |
| --- | --- |
| WASD / arrow keys | Move |
| Space / Shift | Dash (short, invulnerable, 0.8 s cooldown) |
| Walk into a zone | Fire that tower's special (only when it shows READY) |
| Stay inside a zone | Nothing happens. Step out and back in to fire again ("STEP OUT") |
| Build: 1–4 or click a card | Choose a tower type |
| Build: left-click a spot | Place the tower (max 3). Clicking an existing tower swaps its type |
| Build: drag a tower | Move it to another spot (swaps if that spot is taken) |
| Build: right-click | Remove a tower |
| Build: stand on a spot + 1–4 / X | Place or remove with the keyboard |
| Enter | Start the next wave |
| Augment / draft: 1 / 2 / 3 or click | Pick a starting augment or an upgrade |
| Esc | Pause and show controls. Press R while paused to restart |
| R / Enter on the end screen | Restart immediately (the title is skipped, you pick a new augment) |
| M | Mute |

## How a run works

- **Six waves** defend a central core (120 HP). Lane enemies walk two fixed lanes (WEST and EAST)
  and attack the core. Hunters chase you and lunge after a short "!" warning. Heavies are slow and
  armoured: armour removes 6 damage from **every** hit, so basic attacks barely hurt them (grey numbers),
  and specials are the way to kill them.
- If you run out of hearts you are knocked out for 3 s, respawn at the core, and the core loses 12 HP.
  Hearts refill after each wave. The run is lost only when the core falls.
- At the start of every run you pick **1 of 3 random starting augments** (pool of 7). It lasts the whole run.
- After each wave you pick 1 of 3 upgrades (from a pool of 8), then you can rearrange all towers.

### Towers

| Tower | Basic attack | Special (on zone entry) |
| --- | --- | --- |
| Ballista | Shoots the lane enemy that is furthest along | Piercing volley of 5 bolts, aimed where it hits the most foes (marked foes count triple) |
| Bell | Pulses to slow nearby foes | Marks every foe in a wide ring: the next special hit on each deals ×2.5 |
| Mortar | Lobs shells at the biggest group | **Lane Bombardment**: 3 shells drop almost instantly (0.25 s) on the 3 biggest enemy groups anywhere on the map |
| Coil | Shocks the nearest foe | Chain lightning that starts at you and jumps through nearby foes |

Combo: trigger the Bell, then run to the Ballista. The volley cashes every mark at once (pink numbers).

### Starting augments

Augments give the runner a little damage of their own, tied to how you move. Augment damage shows
in cyan, counts as basic damage (armour applies, marks are not cashed), and stays small so the
towers remain the main damage source.

| Augment | Effect (default values) |
| --- | --- |
| Dash Strike | Your dash deals 10 to every foe you pass through |
| Wake Trail | Running at full speed outside all zones leaves a sparking trail: 4 damage per touch, 1.4 s life |
| Static Step | Every 10 steps (120 px) stores a charge, max 3. Your next dash releases a 10-per-charge shock |
| Shoulder Check | Running into a Hunter knocks it back, stuns it 1 s and deals 6, and you take no damage. 3 s cooldown |
| Afterimage | Each dash leaves a ghost that explodes after 0.5 s for 14 damage |
| Ricochet Dash | A dash that hits a wall, tower or the core bounces back, dealing 14 to foes on the rebound |
| Drag Line | A lightning cord links you to the last tower whose special you fired (max 220 px). Foes crossing it take 3 per 0.4 s |

### Upgrades

Return Trip, Close Quarters, Dead Run, Long Haul (rewards long runs), Tight Circuit (rewards clustered
towers), Slipstream (rewards dashing into zones), Hot Pursuit (rewards pulling hunters through
specials), Lane Watch (rewards lane-side placement). Build spots marked **C** count as near the core
and **L** as lane side.

## Art

Alpha 0.2.1 uses the "Warm & Soft" style: 24 px towers, 16 px runner and small enemies,
coloured outlines and 5-tone shading, on a warm plum-grey floor with brown lanes.
The sprites are PNGs in `art/sprites/`, drawn at 1x in the 640x360 world. They are imported as
plain Images (see the `.import` files), and `scripts/art.gd` builds the textures and white hit-flash
silhouettes from them. Sprites face right; the game mirrors them when they move left.

## Editing balance

Every number lives in `scripts/balance.gd`: the arena, lanes and build spots, the player, tower stats
and cooldowns, enemy stats, the six wave scripts (time, type, lane, count, gap, hp_mult), the
upgrade values and the starting augments (`AUGMENTS`, `AUGMENT_CHOICES`). Game logic reads from it and holds no balance numbers.

## Project layout

```
project.godot          Godot project (main scene: scenes/Main.tscn)
scripts/balance.gd     all tunable data
scripts/game.gd        run state machine, waves, combat, specials, upgrades
scripts/player.gd      movement, dash, hurt / knock-out
scripts/enemy.gd       lane enemies, hunters (chase + lunge), heavies
scripts/tower.gd       towers, activation zones, cooldown display
scripts/augments.gd    starting augments (movement damage) and their visuals
scripts/bolt.gd, shell.gd, fx.gd    projectiles and effects
scripts/arena.gd, hud.gd            backdrop, HUD and all screens
scripts/art.gd, sfx.gd              sprite loading and synthesised sound
art/sprites/*.png      "Warm & Soft" pixel art for towers, core, runner and enemies
scripts/autopilot.gd   headless tests and the playtest bot (left out of the export)
```

## Automated checks

Run from this folder with Godot 4.4 on the PATH (`godot` / `Godot_v4.4.1-stable_win64_console.exe`):

On a fresh copy, run `godot --headless --import` once first (or open the project in the editor).
Without the `.godot` import cache the class names are unknown and the tests fail to parse.

```
godot --headless --fixed-fps 60 -- --test=combo      # Bell mark + Ballista piercing volley
godot --headless --fixed-fps 60 -- --test=cooldown   # zone entry, stay-inside, re-entry, cooldown refusal
godot --headless --fixed-fps 60 -- --test=defeat     # core dies -> defeat screen -> R -> fresh run
godot --headless --fixed-fps 60 -- --test=bombard    # Lane Bombardment hits 3 separate groups
godot --headless --fixed-fps 60 -- --test=augments   # each of the 7 augments deals its damage / effect
godot --headless --fixed-fps 60 -- --autopilot=A --seed=1   # full run with the bot, layout "Core Ring"
godot --headless --fixed-fps 60 -- --autopilot=B --seed=1   # full run with the bot, layout "Lane Split"
```

Add `--augment=<id>` (for example `--augment=wake_trail`) to force an augment in a bot run.
Each prints PASS/FAIL lines and exits with code 0 on success. The autopilot prints per-wave results,
then presses R on the end screen and checks that the restart is clean.

## Playtest notes (bot, alpha 0.2)

Two layouts, four seeds each, with Lane Bombardment and a random starting augment:

- **Core Ring** (Ballista NW of core, Coil SE of core, Mortar bottom): 3 of 4 wins, core 86–113 of 120 left.
- **Lane Split** (Ballista in the west pocket, Mortar in the east pocket, Bell at the top): 4 of 4 wins, core 77–103 left.

Tuning in this version: Lane Bombardment is 3 × 20 damage on a 12 s cooldown. At 45 damage it made
every run trivial. Waves 5 and 6 now have hp ×1.4 and ×1.5 (was ×1.3 and ×1.4). The run is a bit
easier than alpha 0.1 (core 48–89 left then).

Player damage share per augment (Lane Split, seed 1, one run each): Shoulder Check 0.5%,
Ricochet Dash 1.5%, Drag Line 2.6%, Dash Strike 4.1%, Wake Trail 4.7%, Afterimage 6.8%,
Static Step 7.9%. All bot runs with augments were wins. A human who dashes aggressively will
deal more than the bot.

## Known issues / alpha limits

- Balance comes from bot runs. The bot uses its dash only when an enemy is very close. The bot is good at dodging but poor at Bell → Ballista timing, so a
  human may find the Bell stronger and the Hunters harder than the numbers suggest.
- Marks are cashed only by **special** hits (basic attacks ignore them) so the combo stays reliable.
- The sprites have no walk or attack animation frames yet (they bob and flash only).
- Text uses Godot's default font, and there is no settings menu (volume is only on or off with M).
- Hunters ignore lane geometry and walk straight at you. They slide around towers and the core.
- No gamepad support yet.
- Tested in the cloud with Godot 4.4.1 and on Windows with Godot 4.7.2 (headless checks). The Windows
  exe was launched once to the title screen. A full manual playthrough with keyboard and mouse is still open.
