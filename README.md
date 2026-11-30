# Relay Run (alpha 0.3)

An original top-down tower-defense roguelite made in Godot 4 with typed GDScript.
Between waves you buy, upgrade and arrange towers on marked spots, which plans the route you will run.
During a wave the towers attack on their own, and walking **into** a tower's activation zone fires its
special attack if it is ready. Hunters and Harriers chase you, so the route you planned may stop being safe.

## Launch

- **Windows build:** run `builds/windows/RelayRun.exe`. It is a single file with the game data embedded.
  Windows SmartScreen may warn because the exe is unsigned: choose *More info → Run anyway*.
- **From source:** open this folder in Godot 4.4 or newer (the standard build, not .NET), then press F5.
- **Re-export:** in Godot use *Project → Export → Windows Desktop*. The preset already writes to
  `builds/windows/RelayRun.exe`. You need the matching export templates installed.

## Controls

Keyboard keys can be rebound in *Settings → Controls*. Controller buttons are fixed.

| Keyboard / mouse | Controller | Action |
| --- | --- | --- |
| WASD / arrow keys | Left stick / d-pad | Move |
| Space / Shift | A / right trigger | Dash (short, invulnerable) |
| Walk into a zone | Walk into a zone | Fire that tower's special (only when it shows READY) |
| Stay inside a zone | | Nothing happens. Step out and back in to fire again ("STEP OUT") |
| Build: left-click an empty spot | Stand on a spot + A | Buy the selected tower type there |
| Build: 1–4, Z / C, Tab, mouse wheel | LB / RB | Choose the tower type (1–4 also buys if you stand on a spot) |
| Build: left-click a tower | Stand next to it | Select it: the bottom panel shows its upgrades |
| Build: Q / E or click the card | X / Y | Buy the next tier of upgrade path 1 / 2 |
| Build: X, right-click a tower | B | Sell the tower |
| Build: drag a tower | | Move it to another spot (swaps if that spot is taken) |
| Enter | Back | Start the next wave |
| Augment pick: 1 / 2 / 3, arrows + Enter, click | D-pad + A | Pick an augment |
| Augment pick: R | Y | Reroll the offer (2 per run) |
| Esc / P | Start | Pause menu (resume, settings, restart, save and quit, quit) |
| F3 | | Debug overlay: DPS per tower, runner DPS, pool counters |
| M | | Mute |

## How a run works

- **Twelve waves** defend a central core (150 HP). Lane enemies walk two fixed lanes (WEST and EAST)
  and attack the core. Flyers ignore the lanes. If you run out of hearts you are knocked out for 3 s,
  respawn at the core, and the core loses 12 HP. Hearts refill after each wave. The run is lost only when the core falls.
- **Gold.** You start with 330 gold, enough for about three towers. Every kill pays gold (elites ×5),
  and each cleared wave pays a bonus (40 + 10 per wave). Gold buys towers and tower upgrades between waves.
  The first three towers cost their base price; every tower after that costs +50% more each (soft cap).
  Selling refunds 50% of everything spent on the tower, or 100% if you bought it in the same build phase.
- **Build spots.** 14 marked spots. **C** = near the core, **L** = lane side (some augments care).
  The top-right card shows which foes the next wave brings and how many elites.
- **Elites** (every wave from 6 on) are bigger, have ×3 HP and +2 armour, glow gold and wear a crown.
- **Wave 12** brings **The Breaker**: it slams the ground every 7 s and *jams* nearby towers
  (no basic attacks for 3 s), and at 66% and 33% HP it leaps to the other lane with three escorts,
  so the route you planned has to change mid-wave. It cannot be stunned.
- **Saving.** The run saves itself at the start of every build phase and every wave. *Save and quit*
  during a wave keeps the state from the start of that wave, so *Continue* replays the wave.
  The save is deleted when a run ends.

### Enemies

| Enemy | Role |
| --- | --- |
| Grunt | Walks a lane, attacks the core |
| Heavy | Slow, armour 6: basic hits barely hurt it (grey numbers), specials do |
| Mender | Walks a lane and heals foes around it every 2.2 s. Kill it first |
| Hunter | Chases you and lunges after a "!" warning |
| Darter | Fast flyer that dives straight at the core and bursts on it (5 damage) |
| Harrier | Fast flying bat that circles you and swoops through you |
| The Breaker | Wave 12 boss (see above) |

Flyers: the Mortar cannot hit them until it has **Airburst**. The other towers can.

### Towers and upgrade paths

Each tower has two paths of three tiers. One path can go to tier 3 while the other stays at tier 1
(3-1 or 1-3). Bought tiers show as coloured pips beside the tower; a tier 3 adds a coloured halo.

| Tower (cost) | Basic attack / special | Path 1 | Path 2 |
| --- | --- | --- | --- |
| Ballista (100) | Shoots the lane foe furthest along / piercing volley of 5 bolts | **Siege Rack**: Heavy Bolts (pierce +1, +4 dmg), Twin Rack (2 bolts per shot), Storm Volley (special fires 3 volleys) | **Hawkeye**: Long Sight (+35% range, flyers first), Barbed Tips (bleed through armour), Harpoon (special becomes a map-crossing harpoon that drags lane foes back) |
| Bell (90) | Pulse slows nearby foes / marks foes in a ring: next special hit ×2.5 | **Toll**: Echo Peal (pulses mark lightly), Resonance (marks jump on when a marked foe dies), Grand Toll (special stuns 1.5 s, marks ×3.5) | **Ward**: Quickening (towers within 100 px attack 20% faster), Shatter Pulse (pulses strip armour), Sanctuary (special readies the nearest tower and heals the core 2) |
| Mortar (120) | Shells on ground groups / Lane Bombardment: 3 near-instant shells on the biggest groups | **Barrage**: Cluster Shells (3 bomblets), Firebed (burning ground), Carpet Bombing (special walks 8 shells up the busiest lane) | **Flak**: Airburst (hits flyers), Concussion (stun + knock back), Skyfall (special ×2 vs elites and boss, craters slow) |
| Coil (110) | Shocks the nearest foe / chain lightning that starts at you | **Arc**: Fork (shock jumps once more), Overload (every 4th shock chains 4), Storm Cloak (special wraps you in static for 4 s) | **Capacitor**: Conductor (chain starts farther, +2 jumps), Ground Rod (special makes every tower fire at once), Relay Coil (any other special also fires a ready Coil) |

Combo: trigger the Bell, then run to the Ballista. The volley cashes every mark at once (pink numbers).

### Augments

You pick **1 of 3** at the start of the run (Standard only) and after every wave. Later waves roll
**Rare** and **Mythic** augments more often. Each augment carries one of four tags; owning 2 or 4 of
a tag unlocks its set bonus. You get 2 rerolls per run.

| Set | 2 augments | 4 augments |
| --- | --- | --- |
| Stride | Dash cooldown −25% | Move speed +12% |
| Circuit | Special cooldowns −10% | Specials +20% power |
| Salvage | Kill gold +25% | Wave bonus +50% |
| Bastion | Tower basic damage +15% | Towers attack 15% faster |

29 augments in total. Standard: Dash Strike, Wake Trail, Shoulder Check, Ricochet Dash, Slipstream (Stride);
Tight Circuit (Circuit); Hot Pursuit, Lane Watch, Kindling, Skyhook (Bastion); Scrap Collector, Contractor,
Salvage Rights (Salvage). Rare: Static Step, Afterimage, Second Wind (Stride); Drag Line, Dead Run, Long Haul,
Overclock (Circuit); Close Quarters, Bulwark Core, Giant Slayer (Bastion); Savings Vault (Salvage).
Mythic: Live Wire (Stride); Return Trip, Chain Reaction, Momentum (Circuit); Golden Route (Salvage).
The pause menu lists what each one you own does. Runner damage (cyan numbers) stays small on purpose.

## Settings

*Settings* (title or pause menu): volume, fullscreen, screen shake, damage numbers, hit-stop,
debug overlay, key rebinding and a reset. They are stored in `user://settings.cfg`
(on Windows: `%APPDATA%\Godot\app_userdata\Relay Run\`), next to the run save `run_save.json`.

## Editing balance

Every number lives in the `.tres` tables in `data/`. Open one in the Godot inspector (the `data`
dictionary) or in a text editor:

- `arena.tres`: core HP, lanes, build spots, spawn points, the runner, hit-stop and shake amounts
- `towers.tres`: tower stats, costs, both upgrade paths with every tier, the gold economy
- `enemies.tres`: enemy stats and gold, elite multipliers, the boss
- `waves.tres`: the 12 wave scripts (time, type, lane, count, gap, elite, hp_mult)
- `augments.tres`: every augment, rarity weights, synergy sets, choices and rerolls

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
scripts/enemy.gd       lane foes, hunters, flyers, elites, the boss (pooled)
scripts/tower.gd       towers, upgrade tiers, activation zones, cooldown display
scripts/augments.gd    augments, rarities, synergy sets, runner-movement effects
scripts/bolt.gd, shell.gd, fx.gd    projectiles (pooled) and effects
scripts/arena.gd, hud.gd            backdrop, HUD, menus and all screens
scripts/art.gd, sfx.gd              sprite loading and synthesised sound
art/sprites/*.png      "Warm & Soft" pixel art
tools/sprites.py       generator for the Darter, Harrier, Mender and Breaker sprites (ignored by Godot)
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
godot --headless --fixed-fps 60 -- --test=economy    # start gold, soft cap, refusal, sell refunds, kill/elite/wave gold
godot --headless --fixed-fps 60 -- --test=upgrades   # crosspath rules and 9 tier behaviours (twin, airburst, carpet, harpoon...)
godot --headless --fixed-fps 60 -- --test=enemies    # darter, mender, harrier, elites, 12 waves with elites from 6
godot --headless --fixed-fps 60 -- --test=boss       # Breaker slam jams towers, lane switch + escorts, no stun
godot --headless --fixed-fps 60 -- --test=sets       # rarities, draft rolls, set bonuses, reroll, chain reaction
godot --headless --fixed-fps 60 -- --test=save       # snapshot, restore, mid-wave save keeps the wave start
godot --headless --fixed-fps 60 -- --test=menus      # title, settings, rebinding, pause, save and quit, continue
godot --headless --fixed-fps 60 -- --test=pool       # enemies and bolts are reused
godot --headless --fixed-fps 60 -- --test=juice      # hit-stop, damage numbers and screen shake toggles
godot --headless --fixed-fps 60 -- --autopilot=A --seed=1   # full run with the bot, layout "Core Ring"
godot --headless --fixed-fps 60 -- --autopilot=B --seed=1   # full run with the bot, layout "Lane Split"
```

Add `--augment=<id>` to start a bot run with that augment. Each prints PASS/FAIL lines and exits with
code 0 on success. The `menus` and `save` tests write and then delete `run_save.json`, and restore your settings.
The autopilot buys towers and upgrades from a fixed plan, prints per-wave results, then presses R on
the end screen and checks that the restart is clean.

## Playtest notes (bot, alpha 0.3)

Six seeds per layout, with the bot buying from a fixed plan and picking augments from a preference list:

- **Core Ring** (Ballista, Coil, Mortar around the core, later a Bell, a second Ballista and Mortar): 6 of 6 wins, core 23–150 of 150 left.
- **Lane Split** (Ballista and Mortar in the lane pockets, Bell on top, later Coil, Ballista, Mortar): 3 of 6 wins
  (core 28–69 left); the losses came in waves 9, 11 and 12 (two to The Breaker reaching the core).
- Darters do most of the core damage in the mid waves; the boss decides the close runs.
- Runner damage stayed at 0–2% of all damage in every run.

Tuning in this version: wave HP multipliers rise from ×1.0 to ×4.2, the boss has 3000 base HP (×4.2 on
wave 12) and 15 core damage per second, Coil damage 8 → 11 and range 96 → 110, Sanctuary heals 2.

## Known issues / alpha limits

- Balance comes from bot runs. The bot follows a fixed shopping list and keeps unspent gold late in
  the run, so a human who spends everything should find the later waves easier than the numbers suggest.
- Tower upgrades show as pips and a tier-3 halo; towers do not get new sprites per tier yet.
- The sprites have no walk or attack animation frames yet (they bob and flash only).
- Text uses Godot's default font.
- Controller buttons cannot be rebound (keyboard keys can). With a controller you build by standing on spots.
- Save and quit during a wave restarts that wave on Continue.
- Hunters ignore lane geometry and walk straight at you. They slide around towers and the core.
- Built and tested in the cloud with Godot 4.4.1 (headless checks, screenshots under Xvfb). Fullscreen,
  controller input and the Windows exe still need a check on a real Windows PC.
