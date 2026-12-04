# chud-run (alpha 0.24)

An original top-down tower-defense roguelite made in Godot 4 with typed GDScript (called Relay Run
until 0.10; the folder, the class names and the repository keep the old name).
Between waves you buy, upgrade and place towers anywhere off the lane, which plans the route you will run.
During a wave the towers attack on their own, and walking **into** a tower's activation zone fires its
special attack if it is ready. Hunters and Harriers chase you, so the route you planned may stop being safe.

![Title screen](docs/screenshots/title.png)

| | |
|---|---|
| ![Old Town Square at night](docs/screenshots/old-town-night.png) | ![Mountain Pass by day](docs/screenshots/mountain-pass-day.png) |
| ![A wave in progress](docs/screenshots/wave-combat.png) | ![Augment draft](docs/screenshots/augment-draft.png) |

![Runner select](docs/screenshots/runner-select.png)

## At a glance

- **Two maps:** Alpha Map (Old Town Square, 15 waves, The Breaker on wave 15) and Switchback (Mountain Pass, zigzag lane).
  Both shift from day to night as the run goes on. Endless mode opens after a Normal victory.
- **Four runners**, each paired with a tower: Chuddy (Ballista), Kestrel (Coil), Lamplighter (Bell), Warden (Mortar).
- **Five towers** (Ballista, Bell, Mortar, Coil, C.D.S.), each with two upgrade paths of three tiers and its own look per path,
  at most five of each type on the field.
- **Ten foe types** plus crowned elites, a boss, and optional contracts from wave 6.
- **143 augments** in drafts of three, with rerolls, a frozen card and six synergy sets.
- Original painted pixel art (3D-modelled, rendered to sprites), original procedural sound and music.

Version history: [CHANGELOG.md](CHANGELOG.md). Rules for working on the project: [CLAUDE.md](CLAUDE.md).

## What's new in 0.24

### New art: painted 3D-modelled sprites, animations and lit maps (0.24)

jan scrapped the old unit art and picked style **B "Painted"** (no outlines, 8 soft tones, deep shading) from a
style test, then approved the full set and picked one look per map.

- **Every runner, foe, tower and the core** is now modelled in 3D and rendered to pixel art (`tools/art_b/`).
  One texel is 0.375 world units, one screen pixel at the 1708x960 window. Sprites live in `art/hd2/` as atlases;
  `scripts/hd2_meta.gd` describes them.
- **Facing:** runners and walking foes have five views (front, front-side, side, back-side, back; the west side is
  mirrored), flyers three. They turn to where they walk.
- **Animations:** 4-frame walk cycles for every walker (legs, arms, body bob; Broodsack and Mites walk on six legs),
  2-frame dash for the runners, 4-frame wing flaps / bob for the flyers.
- **Towers:** two looks per upgrade path (tiers 1-2 and tier 3), so 5 looks per tower:
  Ballista (Siege Rack: twin, then triple bolts and iron plates; Hawkeye: brass scope, then a barbed harpoon),
  Bell (Toll: bigger bell and finial, then gold with a second bell; Ward: rune rings, then a ward crystal),
  Mortar (Barrage: shell racks, then twin barrels; Flak: long steep barrel with fins, then brass bands),
  Coil (Arc: bigger orb, then a storm ring; Capacitor: glowing jars, then a second orb mast),
  C.D.S. (Barbs: roof spikes, then iron side plates; Nets: a net bundle, then a gallows net).
  The Ballista and the Mortar are rendered at 32 aim angles (the Ballista with 3 reload frames: empty, bolt sliding in,
  loaded), the Bell at 7 swing angles, the C.D.S. with 4 dispense frames. The Mortar now turns toward its target too.
  Looks only: the benchmark checksum is the same as 0.23.
- **Maps:** Alpha Map = Old Town Square, Switchback = Mountain Pass (jan's picks of the calm, lit round). The floors
  were rendered in Godot with normal maps: by day the sun casts the props' shadows; at night the lamp light is a
  separate layer added on top (`day_night.light_add`), so the lamps really light the ground as the map gets darker.
  Switchback now has floor art and the same day-to-night steps.
- Title screen, wave preview, build cards and the runner select use the new sprites.

### Harder Normal waves (0.24)

- Crowned foes keep their existing HP and base elite bonuses. Iron adds 6 armour, Swift moves 40% faster,
  Warded takes half damage from specials, and Brood leaves 3 Grunts on death. The wave preview shows each crown type.
- Starting on wave 10, crowns take 40% less damage from the tower type that recorded the most damage in the
  previous wave. The preview names that tower type.
- On both maps, waves 9–15 get one extra crown per wave and 25% less time between group starts.
- Tower prices add 30% of base price for each tower past three total. The fourth and fifth towers of the same
  type add another 50% and 100% of base price, respectively.
- Each foe that leaks charges its baseline kill gold, including the usual crown multiplier and payout scaling.
  Gold bottoms out at zero. Doomer still pays its existing bonus.
- Freeze carries one card into the next draft with zero rerolls on its slot.
- From wave 6 the preview offers one optional contract. Click its button or press V to accept or undo.
  Contracts add two crowned Heavies, make foes 15% faster, or disable Bell slows for that wave.
  Each cleared contract raises the next draft one rarity. A step past Mythic gives four card slots.
- Save & Continue preserves crown rolls, the countered tower type, the frozen card and its reroll state,
  and accepted contracts or pending rewards. A mid-wave Continue replays the wave.

## Launch

- **Windows build:** run `builds/windows/chud-run.exe` (up to 0.9 it was `RelayRun.exe`). It is a single file with the game data embedded.
  Windows SmartScreen may warn because the exe is unsigned: choose *More info → Run anyway*.
- **From source:** open this folder in Godot 4.4 or newer (the standard build, not .NET), then press F5.
- **Re-export:** in Godot use *Project → Export → Windows Desktop*. The preset already writes to
  `builds/windows/chud-run.exe`. You need the matching export templates installed.
- **Exe icon:** the cute 16 px Hunter (jan's pick from the icon page), in `art/icon/hunter.ico` (16 to 256 px) and
  `art/icon/hunter_256.png` (project icon). The designs live in `tools/icon/icons.js`; rebuild the icon with
  `node tools/icon/make_ico.js cutepix art/icon/hunter.ico art/icon/hunter_256.png` (any pixel design id works).
  Windows caches icons: if Explorer still shows the old one after a rebuild, rename or move the exe once.

## Controls

Keyboard keys can be rebound in *Settings → Controls*. Controller buttons are fixed.

| Keyboard / mouse | Controller | Action |
| --- | --- | --- |
| WASD / arrow keys | Left stick / d-pad | Move |
| Space / Shift | A / right trigger | Dash (short, invulnerable). Lamplighter: plant a lantern. Warden: Shield Bash |
| Walk into a zone | Walk into a zone | Fire that tower's special (only when it shows READY) |
| Stay inside a zone | | Nothing happens. Step out and back in to fire again ("STEP OUT") |
| Build: left-click open ground | | Buy the selected tower type there (the ghost shows if it fits) |
| Build: F | A | Buy the selected tower type where the runner stands |
| Build: 1–5, Z / C, Tab, mouse wheel | LB / RB | Choose the tower type |
| Build: left-click a tower | Stand next to it | Select it: the bottom panel shows its upgrades |
| Build: Q / E or click the card | X / Y | Buy the next tier of upgrade path 1 / 2 |
| Build: X, right-click a tower | B | Sell the tower. A tower you bought earlier (not this build phase) asks for a second press within 2.5 s |
| Build: drag a tower | | Move it anywhere valid (drop on another tower to swap; Esc cancels) |
| Esc with a tower selected | Start | Close the tower panel (the next Esc opens the pause menu) |
| Enter | Back | Start the next wave |
| V, or click the contract button | Left stick click | Accept or undo the optional contract |
| Augment pick: 1–4, arrows + Enter, click | D-pad + A | Pick an augment |
| Augment pick: R, or click the Reroll button under a card | Y | Reroll the highlighted card (2 rerolls per newly rolled card) |
| Augment pick: F, or click the Freeze button under a card | X | Freeze the highlighted card: it comes back in the next draft with 0 rerolls (press again to unfreeze) |
| G, or click the ▶▶ button top-right | Right stick click | Game speed x1 / x2 (during build and waves) |
| Title: Map row + left / right, or click | D-pad left / right | Choose the map (Alpha Map, Switchback) |
| New run: left / right + Enter, or click a card | D-pad + A | Choose the runner (Chuddy, Kestrel, Lamplighter, Warden) |
| Esc / P | Start | Pause menu (resume, settings, restart, save and quit, quit), also during an augment draft. *Restart run* and *New run* (over a saved run) need a second press |
| F3 | | Debug overlay: DPS per tower, runner DPS, pool counters |
| F9 | | Profiler overlay: FPS, frame-time graph, 1% low, counts, ms per game system (0.23) |
| F10 | | Save a profiler report of the last 10 s and copy it to the clipboard (0.23) |
| M | | Mute (sound and music) |

## How a run works

- **Bigger waves (0.6).** Every group sends 3× the foes (elites and the boss excepted), spawning faster
  (gap ×0.4). To keep the run winnable foes have 60% of their 0.5 HP, kills pay 40% of the old gold
  (random rounding), and a Darter hits the core for 1 instead of 5. Knobs: `count_mult`, `gap_mult`,
  `hp_scale` in data/waves.tres, `kill_gold_mult`, `pickup_radius`, `coin_life` in data/towers.tres.
- **Old Town Square, day to night (0.6.1).** The arena is a market square: a red-brick road is the lane,
  round stone planters are the build spots. Every 2 waves the square gets darker during the break
  (2 s fade): noon, golden hour, dusk (lamps light up), night, night market (lanterns), deepest night for
  the boss. The road and planters catch the lamplight so they stay readable. Knobs: `floor` and
  `day_night` (steps with tint, lamps, lanterns; `waves_per_step`, `fade_time`) in data/arena.tres.
  Set `floor` to "" for the old plain tiles.
- **Animations (0.6).** Foes and the runner use 4-frame cycles (walk, waddle, robe sway, wing beats),
  the runner has a 2-frame dash lean. Frames are art/sprites/<name>@<frame>.png, built by tools/animate.py.
- **Fifteen waves** (0.19; twelve before) defend a central core (150 HP). Lane enemies come through a single ENTRANCE on the
  west side and walk one long lane (left side, along the bottom, up the east side) into the core.
  The 0.3 two-entrance layout is kept in `data/arena.tres` (`lanes_two_entrances`) for later levels. Since 0.10 flyers follow the lane too. If you run out of hearts you are knocked out for 3 s,
  respawn at the core, and the core loses 12 HP. Hearts refill after each wave. The run is lost only when the core falls.
- **Gold.** You start with 330 gold, enough for about three towers. Every kill drops a gold coin where the
  foe died (elites ×5): walk within 56 px of it and it flies to you. Coins blink and fade after 25 s; coins
  still on the floor when the wave is cleared are collected for you. Each cleared wave pays a bonus (40 + 10 per wave). Gold buys towers and tower upgrades between waves.
  Towers past the first three add 30% each. The fourth and fifth of a type add another 50% and 100%.
  Since 0.20 no more than 5 towers of one type can stand at once.
  Selling refunds 50% of everything spent on the tower, or 100% if you bought it in the same build phase.
- **Placement.** Anywhere off the lane, at least 22 px apart. Near the core (110 px) and lane side (58 px) matter to some augments.
  The top-right card shows which foes the next wave brings and how many elites.
- **Elites** (every wave from 6 on) are bigger, have ×4 HP and +3 armour (0.19; ×3 and +2 before), glow gold and wear a crown.
- **Wave 15** (Alpha Map) brings **The Breaker**: it slams the ground every 7 s and *jams* nearby towers
  (no basic attacks for 3 s), and at 66% and 33% HP it leaps back up the lane (35% of its length) with
  three escorts, so the route you planned has to change mid-wave. It cannot be stunned.
- **Saving.** The run saves itself at the start of every build phase, every wave and right after a wave is
  cleared (with the draft). *Save and quit* during a wave keeps the state from the start of that wave, so
  *Continue* replays the wave. Closing the window saves the same way.
  The save is deleted when a run ends. After a Normal victory the save keeps the Endless offer until you pick.

### Enemies

| Enemy | Role |
| --- | --- |
| Grunt | Walks a lane, attacks the core (since 0.11: 3x HP, +25% speed, like Heavy and Mender) |
| Heavy | Slow, armour 6: basic hits barely hurt it (grey numbers), specials do |
| Mender | Walks a lane and heals foes around it every 2.2 s. Kill it first |
| Hunter | Chases you and lunges after a "!" warning |
| Darter | Fast flyer that flies the lane and bursts on the core at its end (1 damage) |
| Harrier | Fast flying bat that flies the lane, swoops through you when you come close, then returns to the lane |
| Broodsack | Slow lane foe that bursts into 4 fast Mites when it dies (0.12) |
| Sapper | Plants a powder keg beside a tower; after 5 s it jams the tower. Walk over the keg to stamp it out (0.12) |
| Glimmer | Flyer that fades out (cannot be hit) 1.5 s of every 4 s, unless the runner is within 60 px (0.12) |
| The Breaker | Wave 12 boss (see above) |

Flyers: the Mortar cannot hit them until it has **Airburst**. The other towers can.

### Towers and upgrade paths

Each tower has two paths of three tiers. One path can go to tier 3 while the other stays at tier 1
(3-1 or 1-3). Bought tiers show as coloured pips beside the tower; a tier 3 adds a coloured halo.

| Tower (cost) | Basic attack / special | Path 1 | Path 2 |
| --- | --- | --- | --- |
| Ballista (100) | Shoots the lane foe furthest along / piercing volley of 5 bolts (60 each) | **Siege Rack**: Heavy Bolts (pierce +1, +4 dmg), Twin Rack (2 bolts per shot), Storm Volley (special fires 3 volleys) | **Hawkeye**: Long Sight (+35% range, flyers first), Barbed Tips (bleed through armour), Harpoon (special becomes a map-crossing harpoon that drags lane foes back) |
| Bell (90) | Pulse slows nearby foes / marks foes in a ring: next special hit ×4 | **Toll**: Echo Peal (pulses mark lightly), Resonance (marks jump on when a marked foe dies), Grand Toll (special stuns 3 s, marks ×6) | **Ward**: Quickening (towers within 100 px attack 20% faster), Shatter Pulse (pulses strip armour), Sanctuary (special readies the nearest tower and heals the core 4) |
| Mortar (120) | Shells on ground groups / Lane Bombardment: 3 near-instant shells on the biggest groups | **Barrage**: Cluster Shells (3 bomblets), Firebed (burning ground), Carpet Bombing (special walks 8 shells up the busiest lane) | **Flak**: Airburst (hits flyers), Concussion (stun + knock back), Skyfall (special ×2 vs elites and boss, craters slow) |
| C.D.S. (95, 0.17) | Throws cage traps onto the lane (3 hits; run over a spent one to re-arm it) / Tripwire: a wire across the lane, 60 + root 2 s | **Barbs**: Serrated Spikes (5 hits, bleed), Minefield (last hit explodes, 6 traps), Killing Floor (wires on every lane stretch in range drop traps) | **Nets**: Skyhook Nets (traps hold flyers), Snag Line (wires hold elites, held foes take +50%), Gallows Net (special nets the biggest foe, boss too, x2 damage) |
| Coil (110) | Shocks the nearest foe / chain lightning that starts at you | **Arc**: Fork (shock jumps once more), Overload (every 4th shock chains 4), Storm Cloak (special wraps you in static for 4 s) | **Capacitor**: Conductor (chain starts farther, +2 jumps), Ground Rod (special makes every tower fire at once), Relay Coil (any other special also fires a ready Coil) |

Alpha 0.4 tower tuning: basic damage +30% (Ballista 15.6, Coil 14.3, Mortar 20.8; Bell slows last 30% longer),
special cooldowns doubled (Ballista 18 s, Bell 20 s, Coil 16 s, Mortar 24 s) and special effects doubled
(volley, harpoon, bombardment, chain and cloak damage, mark bonus, Grand Toll stun, Sanctuary heal).
Wave scripts are unchanged.

Alpha 0.5 upgrade looks: every tower changes its sprite by upgrade stage on each path, with the path's own
colour. Tiers 1-2 show the stage I look, tier 3 the bigger stage II look (e.g. Siege Rack stacks bows,
Hawkeye ends in a giant harpoon, Toll gets a temple roof, Ward a green shrine, Barrage a three-tube battery,
Flak a tall sky cannon, Arc a storm cloud, Capacitor a copper tesla coil). The higher path decides the look;
on a 1/1 tie the path bought first wins. The upgrade pips still show both paths.

Combo: trigger the Bell, then run to the Ballista. The volley cashes every mark at once (pink numbers).

### Augments

You pick **1 of 3** at the start of the run (Standard only) and, since 0.20, after every second wave (waves 1, 3, 5 ... 15,
then every second Endless wave; `draft_every` in augments.tres). Waves without a draft go straight to the build phase. Since 0.14 every
card of a draft has the same rarity; later waves roll **Rare** and **Mythic** drafts more often. Each
augment carries one of six tags; owning 2 or 4 of
a tag unlocks its set bonus. **Rerolls:** every card in a draft has its own rerolls, two per card since 0.20, and they
reset every draft (unused rerolls do not carry over). **Freeze (0.20):** one card per draft can be frozen; it comes back
in the next draft and takes one of its slots (it keeps its own rarity). Rerolling or picking it ends the freeze.

| Set | 2 augments | 4 augments |
| --- | --- | --- |
| Stride | Dash cooldown −25% | Move speed +12% |
| Circuit | Special cooldowns −10% | Specials +20% power |
| Salvage | Kill gold +25% | Wave bonus +50% |
| Bastion | Tower basic damage +15% | Towers attack 15% faster |
| Wager | All gold +20% | Towers deal +15% damage |
| Greentext (0.14 jokes) | Kills drop +1 gold | Specials +15% power |

120 augments in total since 0.17 (18 new in 0.17, see the 0.17 section; 102 in 0.15, 80 in 0.14; 23 new in 0.4, marked *; the 28 new in 0.14 are listed after the old list).
Standard: Dash Strike, Wake Trail, Shoulder Check, Ricochet Dash, Slipstream, Slingshot*, Iron Shins* (Stride);
Tight Circuit, Long Echo* (Bell), Grounded* (Coil) (Circuit); Hot Pursuit, Lane Watch, Kindling, Skyhook,
Splinter Bolts* (Ballista), Big Payload* (Mortar) (Bastion); Scrap Collector, Contractor, Salvage Rights,
Bounty Board*, Coupon*, Scrapyard* (Salvage).
Rare: Static Step, Afterimage, Second Wind, Double Dash*, Tailwind* (Stride); Drag Line, Dead Run, Long Haul,
Overclock, Danger Close* (Mortar), Battery Pack* (Coil) (Circuit); Close Quarters, Bulwark Core, Giant Slayer,
Pinning Shot* (Ballista) (Bastion); Savings Vault, Gold Rush*, Toll for Gold* (Bell) (Salvage);
Glass Engine*, Double or Nothing* (Wager).
Mythic: Live Wire, Blink Relay* (Stride); Return Trip, Chain Reaction, Momentum (Circuit); Golden Route,
Dividend* (Salvage); Blood Pact*, Overdrive*, Bounty Hunter* (Wager).

New in 0.14:
Standard: Fresh Paint (Bastion), Pickpocket (Salvage), Detour (Stride); jokes: Touch Grass, Based, Cope,
Seethe, Skill Issue, Average Enjoyer, Bump.
Rare: Echo Chamber (Bell), Shell Shock (Mortar), Arc Lattice (Coil) (Circuit), Hail of Bolts (Ballista,
Bastion); jokes: Mald, Greentext Saga, Ratio, Mogged, Doomer (risk: core -20 max HP).
Mythic: Crowned Core (Bastion), Second Volley (Circuit), Grand Tour (Stride), Midas Touch (Salvage),
Hourglass (Wager); jokes: Gigachad (bigger runner that bulldozes foes, risk: 15% slower), Two More Weeks,
Copium Tank, Sigma Grindset.

New in 0.15 (runner-only, offered to that runner alone):
Chuddy: Thick Chalk (Standard, chalk +3s and 50% wider), Chalk Dust (Standard, foes on chalk -20% speed),
Baton Pass (Rare, Hot Hand-off from 50% recharge and +25%), Anchor Leg (Mythic, Grand Relay every 4th special
and it refunds the dash).
Kestrel: Ground Wire (Standard, static drains half as fast), Capacitor (Standard, +10% speed with a full bar),
Ball Lightning (Rare, Arc Dash leaves a spark orb that shocks foes for 3s), Supercell (Mythic, Thunder Run
after 2 fills, lasts 8s).
Lamplighter: Spare Wick (Standard, 4 lanterns), Long Wick (Standard, lantern radius +25%), Lantern Parade
(Rare, Festival every 3rd lantern shot), Beacon (Mythic, a tower with a lantern in its zone recharges 25% faster).
Warden: Iron Rim (Standard, bash every 1.8s), Shove Off (Standard, knockback +60%, stun +0.3s), Field Glasses
(Rare, the bash spots every foe within 60 px), Siege Master (Mythic, Siege Order every 2nd Mortar special).
For everyone: Rest Stop (Standard, Stride), Loose Change (Standard, Salvage), Hard Hat (Standard, Bastion),
Encore (Rare, Circuit), Last Stand (Rare, Bastion), All In (Mythic, Wager: towers +40%, but 1 reroll per draft
in total). Runner augments change kit numbers through a `kit` entry in `data/augments.tres` (add / mult / set).

Wager augments are risky: each has a reward and a cost written on its card (for example Glass Engine:
towers +40% damage, but the core loses 40 max HP; Bounty Hunter: 4 cards per draft, but 2 extra elites
every wave from wave 3). Tower augments show the tower's name on the card.
The pause menu lists what each one you own does. Runner damage (cyan numbers) stays small on purpose.

## Settings

*Settings* (title or pause menu): master volume, music volume, sound-effects volume, fullscreen, screen shake, damage numbers, hit-stop,
debug overlay, key rebinding and a reset. They are stored in `user://settings.cfg`
(on Windows: `%APPDATA%\Godot\app_userdata\Relay Run\`), next to the run save `run_save.json`.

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

## Editing balance

Every number lives in the `.tres` tables in `data/`. Open one in the Godot inspector (the `data`
dictionary) or in a text editor:

- `maps.tres`: the maps on the title's map selector (name, description, arena table, wave table)
- `arena_switchback.tres`, `waves_switchback.tres`: the Switchback map (same keys as below)
- `arena.tres`: floor art and the day-to-night steps, core HP, lanes (plus the stored two-entrance layout), build spots, spawn points, the runner, hit-stop and shake amounts
- `towers.tres`: tower stats, costs, both upgrade paths with every tier, the gold economy
- `enemies.tres`: enemy stats, elite multipliers, crown types, counter-crown and the boss
- `contracts.tres`: contract offers, reinforcement groups, reward and unlock wave
- `waves.tres`: the 15 wave scripts (time, type, lane, count, gap, elite, exact, hp_mult, threat) and the `endless` settings
- `augments.tres`: every augment, rarity weights, synergy sets, choices and rerolls per card
- `characters.tres`: the four runners (hearts, speed, action, kit numbers, card text, augments left out)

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
art/floors/town2_*, pass_*   0.24 lit floors (Old Town Square, Mountain Pass): day base + additive lamp light
art/floors/town_*.png  0.6.1 Old Town Square floor (kept, no longer used)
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
godot --headless --fixed-fps 60 -- --test=audio      # sounds and loops load, buses, coin pitch chain, music follows the run, sliders
godot --headless --fixed-fps 60 -- --test=newfoes    # Broodsack -> Mites, Sapper keg (jams / stamped), Glimmer fade + runner hold
godot --headless --fixed-fps 60 -- --test=characters # 0.13: four runners, every kit part, save keeps the runner, select screen
godot --headless --fixed-fps 60 -- --test=polish     # 0.15: 22 new augments, runner-only drafts, new sounds, merged numbers, corpses, coins to purse, warnings
godot --headless --fixed-fps 60 -- --test=maps       # map list, both maps' geometry, selector, flyers on Switchback's lane, save/continue keep the map
godot --headless --fixed-fps 60 -- --test=placement  # 0.16: free placement rules, refusals, near core / lane side, move + swap, runner build, saves
godot --headless --fixed-fps 60 -- --test=motion     # 0.16: every look splits and turns, heads track, recoil, swing, blasts; no firing delay
godot --fixed-fps 60 -- --test=titleshots --shots=DIR   # needs a window: title and runner select (0.24)
godot --fixed-fps 60 -- --test=motionshots --shots=DIR  # needs a window: pictures of all 12 tower looks turning, firing, recharging
godot --headless --fixed-fps 60 -- --test=augments4  # 0.17: 18 new augments, no caps, reworks, fresh cards first, save keeps their state
godot --headless --fixed-fps 60 -- --test=cds        # 0.17: C.D.S. traps, re-arm, max traps, flyers, Tripwire, all 6 tiers, dispense frames
godot --fixed-fps 60 -- --test=cdsshots --shots=DIR  # needs a window: placement markers, C.D.S. panel, traps / wires in a wave
godot --headless --fixed-fps 60 -- --test=ambience  # 0.18: planters paved over, pigeons scatter / land / freeze on pause, leaves, day and night bugs, Switchback ground
godot --fixed-fps 60 -- --test=ambienceshots --shots=DIR  # needs a window: both maps by day and night, zoomed, pigeons scattering
godot --headless --fixed-fps 60 -- --test=endless   # 0.19: 15 waves, Endless offer, Endless waves past the cap, saves in both modes, old saves, alive cap, defeat
godot --fixed-fps 60 -- --test=endlessshots --shots=DIR  # needs a window: victory offer, Endless build / wave, Endless defeat screen
godot --headless --fixed-fps 60 -- --test=damage    # 0.19: damage breakdown (tower special, direct-damage augment, buff augment, DoT, no overkill, save)
godot --headless --fixed-fps 60 -- --test=augments5 # 0.20: the 23 Workshop 2 augments each do what the card says
godot --headless --fixed-fps 60 -- --test=drafts    # 0.20: 2 rerolls, drafts after waves 1, 3, 5..., Freeze (carry, one at a time, reroll / pick end it, save)
godot --headless --fixed-fps 60 -- --test=towercap  # 0.20: max 5 per type, refused 6th costs nothing, Layaway, swap, sell frees a slot, save (windowed: preview label + pictures)
godot --headless --fixed-fps 60 -- --bench --bench-quit --bench-log   # 0.23: the Benchmark; prints a state line every second
                                                                     #   and a checksum (same build + same flags = same checksum)
godot --headless --fixed-fps 60 -- --autopilot=A --seed=1   # full run with the bot, layout "Core Ring"
godot --headless --fixed-fps 60 -- --autopilot=B --seed=1   # full run with the bot, layout "Lane Split"
godot --headless --fixed-fps 60 -- --autopilot=C --seed=1 --map=switchback   # bot on Switchback, towers round the core
godot --headless --fixed-fps 60 -- --autopilot=D --seed=1 --map=switchback   # bot on Switchback, towers along the zigzag
godot --headless --fixed-fps 60 -- --autopilot=E --seed=1   # 0.17: Lane Split with a C.D.S. instead of the Bell
```

Tests and bots always start on the Alpha Map unless you add `--map=<id>` (ids in data/maps.tres).
Bots play Chuddy unless you add `--char=<id>` (chuddy, kestrel, lamplighter, warden); the older
`--test=` suites run without a kit so their numbers stay the same.

0.19 bot flags: `--spend` makes the bot spend its leftover gold once its plan is done (cheapest upgrade, else
another tower, up to 10), so late waves are tested against a strong build; `--endless=N` continues into Endless
after the victory and stops once N Endless waves are cleared. The bot's end log lists the damage breakdown.

Add `--augment=<id>` to start a bot run with that augment. Each prints PASS/FAIL lines and exits with
code 0 on success. The `menus` and `save` tests write and then delete `run_save.json`, and restore your settings,
so run those (and `qol`) one at a time (not in parallel with other runs).
The autopilot buys towers and upgrades from a fixed plan, prints per-wave results, then presses R on
the end screen and checks that the restart is clean.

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

## Known issues / alpha limits

- A 0.23 save already on wave 10 or later starts tracking the previous wave damage leader after its first clear in 0.24. A rewarded rarity can fall back if it runs out of eligible cards.

- Balance comes from bot runs. The bot follows a fixed shopping list and keeps unspent gold late in
  the run, so a human who spends everything should find the later waves easier than the numbers suggest.
- The older 24 px art tools (tools/sprites.py, shade.py, animate.py, tower_stages.py) still describe the
  0.3-0.6 art; tools/hd/ is what builds the current art.
- At the 1280x720 fallback window and at 1080p fullscreen the HD pixels are not an exact multiple.
- The in-game UI uses Jersey 20 (since 0.15 the floating combat numbers too, with an outline); the title screen still uses Godot's default font.
- Buying several upgrades on one tower in quick succession stacks their name pop-ups on top of each other.
- 0.16 tower motion was checked in screenshots, not by playing on the target PC; with many towers firing at
  once (Copium Tank, Grand Tour) the screen gets very busy.
- 0.15 polish (dust, recoil, corpses, coin flights, stingers) was tuned from screenshots and headless runs;
  tell Claude if anything feels too busy or too quiet in play. "Desaturate" on a knock-out is a grey-blue wash,
  not a true colour filter.
- With many sets owned, the top-bar set badges fall back to 3-letter names to fit.
- With a controller, A both dashes and places a tower where the runner stands (build phase).
- Controller buttons cannot be rebound (keyboard keys can). With a controller you build where the runner stands.
- Save and quit during a wave restarts that wave on Continue.
- 0.17 bot runs (seed 1): Alpha Map A and B lost at wave 4 (Heavies + Menders) after weak early augment picks;
  0.16 loses the same way with seed 2, so this is draft luck, not a 0.17 change (A seed 2 wins on 0.17). Layout E
  (with a C.D.S. at 3-1, Killing Floor) won with the C.D.S. second in damage; it may need a nerf once played by hand.
- 0.17: the bot never re-arms C.D.S. traps on purpose (it only crosses them on its way between zones), so
  bot numbers undersell the tower. The C.D.S. was checked in headless tests and screenshots, not by hand.
- 0.17: Ghost Runner, Lure and Twin Towers stack with every other special bonus; with Twin Towers a
  pair fires at 70% each, so two of the same tower side by side is now a real build. Balance is untested by hand.
- Switchback is easy for the bot. Since 0.24 it has the Mountain Pass floor; the 0.18 baked ground stays in the code for maps without art.
- 0.24: the new sprites are about twice as tall on screen as the 0.9 ones for the small foes (jan approved them at this size
  on the map previews); hit sizes did not change. Towers can stand on the lamp posts / lanterns drawn into the floors.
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
