# chud-run (alpha 0.20)

An original single-player, top-down tower-defense roguelite made in Godot 4 with typed GDScript.
It was called **Relay Run** until alpha 0.10; the repository, the folder and the class names keep the old name.

Between waves you buy, upgrade and place towers anywhere off the lane, and that placement plans the route
you will run. During a wave the towers attack on their own, and walking **into** a tower's activation zone
fires its special attack if it is ready. Hunters, Harriers, Sappers and Glimmers pull you off your route,
so the path you planned may stop being safe.

> **Where the newest code is.** This `main` branch still holds the alpha 0.8 code. Alpha 0.10 to 0.20 live
> on a chain of stacked branches; the newest, complete one is **`claude/0.19-endless`** (0.20 was merged into
> it). Pull requests #1 to #9 bring that chain into `main` one version at a time. This README already
> describes 0.20.

## Launch

- **Windows build:** run `chud-run.exe` (up to 0.9 it was `RelayRun.exe`). It is one file with the game data
  embedded. Builds are not stored in the repository; they are shared separately. Windows SmartScreen may warn
  because the exe is unsigned: choose *More info → Run anyway*.
- **From source:** open the project folder in Godot 4.4 or newer (the standard build, not .NET) and press F5.
  Built and tested with Godot 4.4.1; the target PC uses 4.7.2.
- **Export:** *Project → Export → Windows Desktop*. The preset writes `builds/windows/chud-run.exe`.
  You need the matching export templates installed.

## Controls

Keyboard keys can be rebound in *Settings → Controls*. Controller buttons are fixed.

| Keyboard / mouse | Controller | Action |
| --- | --- | --- |
| WASD / arrow keys | Left stick / d-pad | Move |
| Space / Shift | A / right trigger | Dash (short, invulnerable). Lamplighter: plant a lantern. Warden: Shield Bash |
| Walk into a zone | Walk into a zone | Fire that tower's special (only when it shows READY) |
| Stay inside a zone | | Nothing happens. Step out and back in to fire again ("STEP OUT") |
| Build: left-click open ground | | Buy the selected tower there (the ghost shows whether it fits) |
| Build: F | A | Buy the selected tower where the runner stands |
| Build: 1–5, Z / C, Tab, mouse wheel | LB / RB | Choose the tower type |
| Build: left-click a tower | Stand next to it | Select it: the bottom panel shows its upgrades |
| Build: Q / E or click the card | X / Y | Buy the next tier of upgrade path 1 / 2 |
| Build: X, right-click a tower | B | Sell the tower (an older or upgraded tower asks for a second press) |
| Build: drag a tower | | Move it anywhere valid (drop on another tower to swap; Esc cancels) |
| Esc with a tower selected | Start | Close the tower panel (the next Esc opens the pause menu) |
| Enter | Back | Start the next wave |
| Draft: 1–4, arrows + Enter, click | D-pad + A | Pick an augment |
| Draft: R, or the Reroll button under a card | Y | Reroll the highlighted card (2 rerolls per card, every draft) |
| Draft: F, or the Freeze button under a card | X | Freeze the highlighted card so it comes back in the next draft |
| G, or the ▶▶ button top right | Right stick click | Game speed x1 / x2 |
| Title: Map row, left / right or click | D-pad left / right | Choose the map (Alpha Map, Switchback) |
| New run: left / right + Enter, or click a card | D-pad + A | Choose the runner |
| Esc / P | Start | Pause menu (resume, settings, damage breakdown, restart, save and quit, quit) |
| F3 | | Debug overlay: DPS per tower, runner DPS, pool counters |
| M | | Mute sound and music |

*Restart run* and *New run* over a saved run need a second press.

## How a run works

- **Pick a map and a runner.** The title screen has a map selector; *New run* opens the runner select.
- **Normal is 15 waves** on both maps. You defend a central core (150 HP) against foes that walk one long
  lane from a single entrance; flyers follow the lane too. Each wave has one main threat, named in the wave
  preview before you start it. Elites (bigger, ×4 HP, +3 armour, gold crown) appear in every wave from 6.
- **Endless.** Winning Normal offers *Continue to Endless*: towers, upgrades, augments, gold and core HP carry
  over and new waves are generated without end, growing tougher. The top bar shows ENDLESS N.
- **Your runner** has hearts. Losing them all knocks you out for 3 s and costs the core 12 HP; hearts refill
  after each wave. The run is lost only when the core falls.
- **Gold.** You start with 330 gold (about three towers). Every kill drops a coin; walk near it to collect it.
  Coins left on the floor are collected when the wave is cleared, and each cleared wave pays a bonus.
  Gold buys towers and upgrades. Every tower after the third costs 50% more each (soft cap).
- **Tower cap.** At most **5 towers of each type** at once. Each build card shows the count (e.g. 3/5), and a
  full type says FULL 5/5. Selling frees a slot.
- **Placement.** Towers go anywhere on open ground: off the lane, away from the core and screen edge, and at
  least 22 px apart. A ghost previews the zone, range and spacing. Selling refunds 50%, or 100% in the same
  build phase.
- **Augment drafts.** Pick 1 of 3 at the start of the run and after every second wave (1, 3, 5 ... 15, then
  every second Endless wave). All cards in one draft share a rarity (Standard, Rare, Mythic); later waves
  roll rarer drafts. Each card has **2 rerolls** per draft, and you can **Freeze** one card so it returns in
  the next draft. Drafts prefer cards you have not seen yet this run.
- **Damage breakdown** in the pause menu and on the end screens: damage per tower type, per damage-dealing
  augment and for the runner.
- **Saving.** The run saves at the start of each build phase, each wave and on wave clear (with the open
  draft). *Save and quit* or closing the window mid-wave replays that wave on *Continue*.

### Maps

| Map | Layout | Finale |
| --- | --- | --- |
| Alpha Map | Old Town Square, day turns to night every 2 waves, long lane round a central core | The Breaker (boss) on wave 15 |
| Switchback | Zigzag lane from the top left into a core in the lower middle; the easier map | The Long Night (crowned waves, no boss) |

### Runners

| Runner | Pairs with | Kit |
| --- | --- | --- |
| Chuddy | Ballista | 5 hearts. Leaves a chalk trail that splits and powers up Ballista bolts; dashing into a zone fires it early; every 5th special fires every Ballista volley |
| Kestrel | Coil | 4 hearts, fast, 2 dashes. Running builds Static that arcs Coil shocks off her; Arc Dash; Thunder Run fires every zone she enters for 5 s |
| Lamplighter | Bell | 5 hearts, no dash: plants up to 3 lanterns that fire a tower's special when it is ready; lanterns slow and mark foes |
| Warden | Mortar | 8 hearts, slower. Lane foes stop at him; Shield Bash shoves and spots foes (+50% tower damage, ×2 Mortar); Siege Order shells every spotted foe |

### Towers

Each tower has two upgrade paths of three tiers that change how it behaves. One path can reach tier 3
while the other stays at tier 1. Every upgrade stage has its own look.

| Tower (cost) | Basic attack / special | Path 1 | Path 2 |
| --- | --- | --- | --- |
| Ballista (100) | Shoots the foe furthest along / piercing volley | **Siege Rack**: heavier bolts, twin shots, triple volley | **Hawkeye**: range and flyers first, bleed, a harpoon that drags foes back |
| Bell (90) | Pulse slows / marks foes so the next special hit deals ×4 | **Toll**: lighter marks on pulses, marks spread, Grand Toll stun | **Ward**: nearby towers attack faster, armour strip, Sanctuary readies a tower and heals the core |
| Mortar (120) | Shells on ground groups / Lane Bombardment | **Barrage**: cluster shells, burning ground, carpet bombing | **Flak**: Airburst (hits flyers), concussion, Skyfall |
| C.D.S. (95) | Throws cage traps on the lane (run over a spent trap to re-arm it) / Tripwire | **Barbs**: spikes and bleed, minefield, Killing Floor | **Nets**: traps catch flyers, wires hold elites, Gallows Net holds the biggest foe |
| Coil (110) | Shocks the nearest foe / chain lightning that starts at you | **Arc**: extra jumps, overload, Storm Cloak | **Capacitor**: longer chains, Ground Rod fires every tower, Relay Coil |

Combo: trigger the Bell, then run to the Ballista. The volley cashes every mark at once.

### Enemies

| Enemy | Role |
| --- | --- |
| Grunt | Walks the lane and attacks the core |
| Heavy | Slow, armour 6: basic hits barely hurt it, specials do |
| Mender | Heals foes around it. Kill it first |
| Hunter | Chases you and lunges after a "!" warning |
| Broodsack | Slow; bursts into 4 fast Mites when it dies |
| Sapper | Plants a powder keg beside a tower that jams it after 5 s. Walk over the keg to stamp it out |
| Darter | Fast flyer along the lane; bursts on the core |
| Harrier | Flying bat that swoops through you when you come close |
| Glimmer | Flyer that fades out (cannot be hit) part of the time, unless you stay within 60 px of it |
| The Breaker | Alpha Map boss: slams to jam towers and leaps back up the lane with escorts at 66% and 33% HP |

The Mortar cannot hit flyers until it has **Airburst**. The other towers can.

### Augments

143 augments (59 Standard, 54 Rare, 30 Mythic), some only offered to one runner, and one (Overtime) only in
Endless. Each carries one of six set tags; owning 2 or 4 of a tag unlocks a set bonus.

| Set | 2 augments | 4 augments |
| --- | --- | --- |
| Stride | Dash cooldown −25% | Move speed +12% |
| Circuit | Special cooldowns −10% | Specials +20% power |
| Salvage | Kill gold +25% | Wave bonus +50% |
| Bastion | Tower basic damage +15% | Towers attack 15% faster |
| Wager | All gold +20% | Towers deal +15% damage |
| Greentext | Kills drop +1 gold | Specials +15% power |

Wager augments are risky: the card states both the reward and the cost. The pause menu lists what every
augment you own does.

## Settings and save files

*Settings* (title or pause menu): master, music and sound-effects volume, fullscreen, screen shake,
damage numbers, hit-stop, debug overlay, key rebinding and a reset. Settings are stored in `settings.cfg`
and the run in `run_save.json`, both in `%APPDATA%\Godot\app_userdata\chud-run\` on Windows. On first start
chud-run copies them over from the old "Relay Run" folder.

All sound and music is original and generated by the scripts in `tools/audio/`. All art is original
pixel art generated by the scripts in `tools/`.

## Editing balance

Every number lives in the `.tres` tables in `data/`; edit them in the Godot inspector or a text editor.
Game logic reads them through `scripts/balance.gd` and holds no balance numbers.

- `maps.tres`: the maps on the title screen and which arena and wave tables each uses
- `arena.tres`, `arena_switchback.tres`: core HP, lanes, placement rules, floor, day-to-night steps, ambience
- `towers.tres`: tower stats, costs, upgrade paths, the gold economy (incl. `max_per_kind`), tower motion
- `enemies.tres`: enemy stats and gold, elites, the boss
- `waves.tres`, `waves_switchback.tres`: the 15 Normal waves and the `endless` settings
- `augments.tres`: every augment, rarities, sets, cards per draft, rerolls, `draft_every`
- `characters.tres`: the four runners

## Automated checks

Run from the project folder with Godot 4.4+ on the PATH. On a fresh copy run `godot --headless --import`
once first. Every check prints PASS/FAIL lines and exits with code 0 on success.

```
godot --headless --fixed-fps 60 -- --test=<suite>
godot --headless --fixed-fps 60 -- --autopilot=A --seed=1                    # bot plays a full run
godot --headless --fixed-fps 60 -- --autopilot=C --seed=1 --map=switchback
```

Suites: combo, cooldown, defeat, bombard, augments, augments2, augments3, augments4, augments5, economy,
upgrades, enemies, boss, sets, save, menus, pool, juice, coins, speed, anim, looks, daynight, qol, audio,
newfoes, characters, polish, maps, placement, motion, cds, ambience, endless, damage, drafts, towercap.
Screenshot suites need a window and `--shots=DIR`: uishots, motionshots, cdsshots, ambienceshots, endlessshots.

Bot layouts: A (Core Ring) and B (Lane Split) and E (Lane Split with a C.D.S.) on the Alpha Map, C and D on
Switchback. Extra flags: `--char=<runner>`, `--augment=<id>`, `--spend` (spend leftover gold), `--endless=N`.
Run `menus`, `save` and `qol` one at a time, because they touch the real save and settings.

## Project layout

```
project.godot        Godot project (main scene scenes/Main.tscn)
data/*.tres          all tunable numbers (see "Editing balance")
scripts/             game logic: game.gd (run, economy, waves, combat), tower.gd, enemy.gd, player.gd,
                     kit.gd (runner kits), augments.gd, endless.gd, hud.gd, save.gd, settings.gd,
                     sfx.gd, music.gd, ambience.gd, autopilot.gd (tests and bot, left out of the export)
art/                 sprites and floors
audio/               sound effects and music loops
tools/               generators for the art and audio (Python, ignored by Godot)
```

## Known issues

- Balance comes mostly from bot runs. A build with ten fully upgraded towers still beats Normal without much
  core damage, and late in the run gold piles up with nothing to buy.
- Controller buttons cannot be rebound, and in the build phase A both dashes and places a tower.
- Save and quit during a wave restarts that wave on Continue.
- Switchback has no drawn floor art yet (only a baked ground) and is the easier map.
- The title screen still uses Godot's default font; the in-game UI uses Jersey 20.
- At 1280x720 and at 1080p fullscreen the pixel art does not scale by a whole number.
- The C.D.S. and several 0.17 to 0.20 augments were checked in tests and screenshots, not yet tuned by hand.
- Hunters ignore the lane and slide around towers and the core.
- Fullscreen, controller input and alt-tab pausing need checking on a real Windows PC after each version.

## Version history

| Version | Highlights |
| --- | --- |
| 0.20 | Max 5 towers per type, drafts every second wave, 2 rerolls, Freeze, 23 new augments (143) |
| 0.19 | Harder 15-wave Normal, Endless after victory, damage breakdown |
| 0.18 | Ground life: pigeons, leaves, bugs; planters paved over |
| 0.17 | 5th tower (C.D.S.), 18 augments, no augment caps, placement markers |
| 0.16 | Free tower placement, tower aim and attack animations, bigger effects |
| 0.15 | Polish pass, 22 augments (16 runner-only) |
| 0.14 | One-rarity drafts, ornate UI, joke augments |
| 0.13 | Four runners with their own kits |
| 0.12 | Broodsack, Sapper, Glimmer |
| 0.11 | Tougher lane foes, Hunter logo |
| 0.10 | Renamed to chud-run, map selector, Switchback |
| 0.9 | 32 px HD art |
| 0.8 | Original sound and music |
| 0.7 | UI and quality-of-life pass |
| 0.2–0.6 | Core loop, gold, upgrade paths, elites and boss, augments, art, animations |

Full notes for each version and the bot playtest results are in [CHANGELOG.md](CHANGELOG.md).
