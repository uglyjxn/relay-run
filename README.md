# chud-run (alpha 0.38)

An original top-down tower-defense roguelite made in Godot 4 with typed GDScript (called Relay Run
until 0.10; the folder, the class names and the repository keep the old name).
Between waves you buy, upgrade and place towers anywhere off the lane, which plans the route you will run.
During a wave the towers attack on their own, and entering a tower's activation zone fires its
special attack if it is ready. Hunters and Harriers chase you, so the route you planned may stop being safe.

<p align="center">
  <a href="https://github.com/uglyjxn/relay-run/releases/latest/download/chud-run.exe">
    <img alt="Download the alpha for Windows" src="https://img.shields.io/badge/%E2%AC%87%20DOWNLOAD%20THE%20ALPHA-Windows%20.exe-e8a33d?style=for-the-badge" height="56">
  </a>
</p>

<p align="center">
  <b><a href="https://github.com/uglyjxn/relay-run/releases/latest/download/chud-run.exe">Download chud-run.exe</a></b>
  (Windows 10/11, 64-bit, one file, nothing to install) ·
  <a href="https://github.com/uglyjxn/relay-run/releases">all versions</a>
</p>

If Windows shows "Windows protected your PC", click **More info**, then **Run anyway**. The game isn't code-signed.
Controls are listed [below](#controls).

![Title screen](docs/screenshots/title.png)

| | |
|---|---|
| ![Red Canyon Oasis at night](docs/screenshots/red-canyon-night.png) | ![Wild Cliffside by day](docs/screenshots/wild-cliffside-day.png) |
| ![A wave in progress](docs/screenshots/wave-combat.png) | ![Augment draft](docs/screenshots/augment-draft.png) |

![Runner select](docs/screenshots/runner-select.png)

## At a glance

- **Eight maps:** Alpha Map (Red Canyon Oasis, 15 waves, The Breaker on wave 15) and Switchback (Wild Cliffside,
  a road switching back down three terraces) since 0.26; since 0.28 Slate Quarry, Frostgate Pass and Ashen Cloister
  (ChatGPT map concepts, built with the map maker); since 0.30 Cinder Switchyard, two roads that merge before the core,
  where a signal lever set between waves decides which road the flagged reserve packet takes; since 0.31 Tidemill Floodway (one causeway between two low shelves that take turns flooding: towers on the flooded shelf stop) and Waystone Divide (two roads from opposite sides; dash into a waystone to come out at the other). Each lane follows something in the world: canyon walls, ledges, walls.
  Towers cannot stand on water, cliff faces, fields or big props.
- **Cliff moves (0.27):** walk up a ledge and the runner jumps and mantles over it (slower than walking), walk off one and
  they scree-slide down it (faster), dash into one and they vault it at full dash speed, as smooth as dashing on flat ground.
  Both shift from day to night as the run goes on. Endless mode opens after a Normal victory.
- **Eight runners**, each paired with a tower: Chuddy (Ballista), Kestrel (Coil), Lamplighter (Bell), Warden (Mortar);
  since 0.32 Vesper (Prism Relay), Bracken (Spore Still), Rook (Kite Winch) and Latch (C.D.S.).
- **Map select (0.32):** *New run* opens a grid of map cards (picture, difficulty, best wave, which runners cleared it), then the runner select.
- **Eight towers** (Ballista, Bell, Mortar, Coil, C.D.S.; Prism Relay, Spore Still and Kite Winch since 0.29), each with three upgrade paths of three tiers (0.36; two in use per tower) and its own look per path,
  at most five of each type on the field.
- **Fifteen foe types** (the Bulwark since 0.25; Kilnback, Standardbearer, Threadkeeper and Tollwing since 0.28) plus crowned elites, a boss, and optional contracts from wave 6.
- **189 augments** in drafts of three (tower cards only once you have built that tower, 0.34), with rerolls, a frozen card and six synergy sets.
- Original painted pixel art (3D-modelled, rendered to sprites), original procedural sound and music.

Version history: [CHANGELOG.md](CHANGELOG.md). Rules for working on the project: [CLAUDE.md](CLAUDE.md).

## What's new in 0.38

Smooth 360° movement: the runner steers round a turn instead of cutting the corner, so a keyboard turn is a short
curve with no speed dip (a full reversal still stops and pushes off). The controller stick keeps its exact angle,
and a half-tilted stick walks slower. All eight runners now have 16 views instead of 8, so they turn through every
angle. Dropped gold has a new painted look (jan's pick "Nuggets and bars"): a small nugget under 4 gold, a gold bar
from 4 to 9, a pile of three bars from 10; the purse icon in the top bar is a nugget too.

## What's new in 0.37

Every tower that picks a target has a target mode you can switch per tower: **First** (the foe furthest along the
lane), **Strongest** (the foe with the most HP) or **Grouped** (the foe with the most others close by, good for
splash). Select a tower and click the target button right of the upgrade cards, or press B (controller: left
trigger). Each tower keeps its mode in the save. The Bell (it pulses around itself) and the C.D.S. (it throws traps)
do not target, so they have no button. The runner can now hop over towers: in the air towers do not block, and a hop
that would come down on a roof glides on until it is clear. Walking and ground dashes still bump into towers, so
placement still shapes the route, and the core still blocks.

## What's new in 0.36

Every tower has a third upgrade path (jan's picks: Spotter, Knell, Siege Gun, Overvolt, Iron Cages, Lattice, Fairy
Ring, Kite Corps). A tower can use two of its three paths: one up to tier 3, the other up to tier 1. All tower damage
is +20% and counter-crowned elites resist their tower less (0.8 instead of 0.6), so late elites melt faster. The runner
hop movement (Space jumps, Shift dashes) is in this build. Full notes: [CHANGELOG.md](CHANGELOG.md).

## What's new in 0.35

The title, map select and runner select are redrawn in pixel art (jan's pick: "Trail sign"): a hand-built
CHUD-RUN logo, a painted canyon scene with the core on a mesa behind the menus, plank panels, signboard buttons, a ribbon
header, framed map pictures with difficulty gems, runner portraits on tinted stages and key-cap hints. The controls
screen now fits in two columns. Full notes: [CHANGELOG.md](CHANGELOG.md).

## What was new in 0.32

Four new runners for the newer towers (ChatGPT's concepts, finished with jan) and a map select. Full notes: [CHANGELOG.md](CHANGELOG.md).

- **Vesper** (Prism Relay): Afterglow, Laser Jump, Light Show. **Bracken** (Spore Still): Popcorn, Toadstool Toss
  (replaces the dash), Backblast. **Rook** (Kite Winch, hovers): Low Hook, Springboard, Bowling Drop.
  **Latch** (C.D.S.): Easy Pickings, Repo Run, Return to Sender. Each has 4 own augment cards (165 in all).
- **Map select:** *New run* opens a grid of map cards with a picture, a difficulty tier, your best wave and a pip for
  each runner who cleared the map; then the runner select, now two rows of four with a detail panel.

0.25 to 0.31 notes: [CHANGELOG.md](CHANGELOG.md).

## Launch

- **Windows build with bunny hopping:** run `builds/windows/chud-run-bunny-hop.exe`. The game data is embedded in the executable.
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

Tap Jump just before or just after landing to build momentum. Holding Jump gives a smaller boost on
each landing. Steer in the air or pull back to brake. Tower zones work at any hop height, and Sapper
kegs need ground contact.

| Keyboard / mouse | Controller | Action |
| --- | --- | --- |
| WASD / arrow keys | Left stick / d-pad | Move |
| Space | A | Jump. Tap near landing for the largest speed bonus, or hold to auto-hop. A hop clears towers (0.37), not the core |
| Shift | B / X / right trigger | Dash (short, invulnerable). Lamplighter plants a lantern, Bracken tosses a toadstool, and Warden uses Shield Bash |
| Enter a zone | Enter a zone | Fire that tower's special (only when it shows READY) |
| Stay inside a zone | | Nothing happens. Step out and back in to fire again ("STEP OUT") |
| Build: left-click open ground | | Buy the selected tower type there (the ghost shows if it fits) |
| Build: F | A | Buy the selected tower type where the runner stands |
| Build: 1–8, Z / C, Tab, mouse wheel | LB / RB | Choose the tower type |
| Build: left-click a tower | Stand next to it | Select it: the bottom panel shows its upgrades |
| Build: Q / E / T or click the card | X / Y / right stick click | Buy the next tier of upgrade path 1 / 2 / 3 (0.36: two of the three paths per tower). On a finished tower the maxed path's card buys Overcharge (0.25) |
| Build: B, or click the target button right of the upgrade cards | Left trigger | Switch the selected tower's target mode: First, Strongest, Grouped (0.37; not on the Bell and C.D.S.) |
| Build: X, right-click a tower | B | Sell the tower. A tower you bought earlier (not this build phase) asks for a second press within 2.5 s |
| Build: drag a tower | | Move it anywhere valid (drop on another tower to swap; Esc cancels) |
| Esc with a tower selected | Start | Close the tower panel (the next Esc opens the pause menu) |
| Enter | Back | Start the next wave |
| V, or click the contract button | Left stick click | Accept or undo the optional contract |
| Augment pick: 1–4, arrows + Enter, click | D-pad + A | Pick an augment |
| Augment pick: R, or click the Reroll button under a card | Y | Reroll the highlighted card (2 rerolls per newly rolled card) |
| Augment pick: F, or click the Freeze button under a card | X | Freeze the highlighted card: it comes back in the next draft with 0 rerolls (press again to unfreeze) |
| G, or click the ▶▶ button top-right | Right stick click (not while a tower is selected in a build) | Game speed x1 / x2 (during build and waves) |
| New run: arrows + Enter, or click a map card | D-pad + A | Choose the map (0.32: a grid of 8 cards; Esc goes back) |
| Build (Cinder Switchyard): click a signal lever, or stand on it and press Place | Place button on the lever | Send the flagged reserve packet down that road next wave |
| Wave (Waystone Divide): dash into a waystone | Dash into a waystone | Come out at the other stone (shared 6 s cooldown; leave the stone you arrived at before it can carry you back) |
| After the map: arrows + Enter, or click a card | D-pad + A | Choose the runner (2 rows of 4; Esc goes back to the maps) |
| Wave (Bracken): dash key | B / X / right trigger | Toadstool Toss instead of a dash (5 s cooldown) |
| Esc / P | Start | Pause menu (resume, settings, restart, save and quit, quit), also during an augment draft. *Restart run* and *New run* (over a saved run) need a second press |
| Hold Alt | | Show every tower's attack range, in a wave too (0.25) |
| F3 | | Debug overlay: DPS per tower, runner DPS, pool counters |
| F9 | | Profiler overlay: FPS, frame-time graph, 1% low, counts, ms per game system (0.23) |
| F10 | | Save a profiler report of the last 10 s and copy it to the clipboard (0.23) |
| M | | Mute (sound and music) |

## How a run works

- **Bigger waves (0.6).** Every group sends 3× the foes (elites and the boss excepted), spawning faster
  (gap ×0.4). To keep the run winnable foes have 60% of their 0.5 HP, kills pay 40% of the old gold
  (random rounding), and a Darter hits the core for 1 instead of 5. Knobs: `count_mult`, `gap_mult`,
  `hp_scale` in data/waves.tres, `kill_gold_mult`, `pickup_radius`, `coin_life` in data/towers.tres.
- **Maps (0.26).** Red Canyon Oasis: the road is the floor of a canyon cut into red mesas, opening into a palm basin
  with a spring and the core; towers stand on the canyon floor or on the mesa tops. Wild Cliffside: three green terraces
  with mossy rock ledges; the road can only go down where a ledge is broken, a stream runs under two wooden bridges,
  falls over both ledges and ends in a pond by the core. Both are made with the map maker (see below).
- **Day to night (0.6.1; the Old Town Square floor it was made for was replaced in 0.26).** The arena was a market square: a red-brick road is the lane,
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
| Bulwark | Lane foe behind a round shell shield (0.25, jan's pick "Shell Dome"). Ballista bolts that hit the shield from the front deal 15%; from the side or behind, and every other attack, hit normally. Shatter Pulse, stuns, nets and the Harpoon get past the shield. From wave 7 on both maps |
| Kilnback | Armoured bruiser (0.28). At half health its shell cracks: a short stop, then it sprints with no armour. Save a special for the sprint |
| Standardbearer | Raises its flag (0.75 s, "!") and speeds up the next 3 foes ahead on its lane for 3 s. A stun or a C.D.S. hold during the flag raise breaks the rally (0.28) |
| Threadkeeper | Stops now and then to string a tripline off the road (two bright end pips). Walking across it slows you for 1.4 s; go round it or dash through to cut it. Lines vanish with their owner (0.28) |
| Tollwing | Flyer that grabs loose gold coins on its lane (count shown over it). Shot down, it drops the loot plus its bounty; at the core the loot is gone (0.28) |
| The Breaker | Wave 15 boss (see above) |

Flyers: the Mortar cannot hit them until it has **Airburst**. The other towers can.

### Towers and upgrade paths

**Target modes (0.37).** Ballista, Mortar, Coil, Prism Relay, Spore Still and Kite Winch each have a target mode,
set per tower: First (furthest along the lane; flyers and chasers count by how close they are to the core),
Strongest (most HP) or Grouped (most foes within 28 px; the Mortar counts its blast, the Spore Still its cloud).
New towers start on First, except the Mortar and the Spore Still (Grouped, their old picks). Upgrade rules still
come first: painted foes (Tracer Run) and, with Long Sight, flyers for the Ballista; flyers for the Kite Winch.

Each tower has two paths of three tiers. One path can go to tier 3 while the other stays at tier 1
(3-1 or 1-3). Bought tiers show as coloured pips beside the tower; a tier 3 adds a coloured halo.

| Tower (cost) | Basic attack / special | Path 1 | Path 2 |
| --- | --- | --- | --- |
| Ballista (100) | Shoots the lane foe furthest along / piercing volley of 5 bolts (60 each) | **Siege Rack**: Heavy Bolts (pierce +1, +3 dmg), Twin Rack (2 bolts per shot, the second at 75%), Storm Volley (special fires 3 volleys) | **Hawkeye**: Long Sight (+35% range, flyers first), Barbed Tips (bleed through armour), Harpoon (special becomes a map-crossing harpoon that drags lane foes back) |
| Bell (90) | Pulse slows nearby foes / marks foes in a ring: next special hit ×4 | **Toll**: Echo Peal (pulses mark lightly), Resonance (marks jump on when a marked foe dies), Grand Toll (special stuns 3 s, marks ×6) | **Ward**: Quickening (towers within 100 px attack 20% faster), Shatter Pulse (pulses strip armour), Sanctuary (special readies the nearest tower and heals the core 2) |
| Mortar (120) | Shells on ground groups / Lane Bombardment: 3 near-instant shells on the biggest groups | **Barrage**: Cluster Shells (3 bomblets), Firebed (burning ground), Carpet Bombing (special walks 8 shells up the busiest lane) | **Flak**: Airburst (hits flyers), Concussion (stun + knock back), Skyfall (special ×2 vs elites and boss, craters slow) |
| C.D.S. (95, 0.17) | Throws cage traps onto the lane (3 hits; run over a spent one to re-arm it) / Tripwire: a wire across the lane, 60 + root 2 s | **Barbs**: Serrated Spikes (5 hits, bleed), Minefield (last hit explodes, 6 traps), Killing Floor (wires on every lane stretch in range drop traps) | **Nets**: Skyhook Nets (traps hold flyers), Snag Line (wires hold elites, held foes take +50%), Gallows Net (special nets the biggest foe, boss too, x2 damage) |
| Coil (110) | Shocks the nearest foe (range 140) / chain lightning that starts at you | **Arc**: Fork (shock jumps to 2 more foes), Overload (every 3rd shock chains 4), Storm Cloak (special wraps you in static for 4 s) | **Capacitor**: Conductor (chain starts farther, +2 jumps), Ground Rod (special makes every tower fire at once), Relay Coil (any other special also fires a ready Coil) |
| Prism Relay (115, 0.29) | A beam on the foe furthest along, 4 per 0.25 s, charging +0.25x per tick up to x3 while it stays on one foe, a new target keeps 35% of the charge (hits flyers) / Refraction: a 230 px piercing beam down the busiest line, 85 to each foe | **Focus**: Steady Lens (a new target keeps 80% of the charge, base 35%), Burning Focus (charges to x4, ignores armour at full charge), Solar Lance (Refraction up to x2 with the charge, ignores armour) | **Split Lens**: Split Lens (second beam at 50%), Twin Prism (second beam 100%, range +15%), Rainbow Fan (Refraction fans 5 beams at 75%) |
| Spore Still (105, 0.29) | Seeds a spore cloud under ground foes (14/s, 6 s, up to 4; spreads to foes not yet in a cloud) / Full Bloom: every cloud bursts for 80, older clouds up to x2 | **Corrosion**: Acid Spores (clouds strip armour), Caustic Bloom (+50%, ignores armour), Rot Bloom (clouds x2; kills in a cloud seed a new one) | **Mycelium**: Deep Roots (+3 s, 5 clouds), Spreading Mats (35% wider, slow 20%, 6 clouds), Fruiting Body (clouds grow back after the bloom) |
| Kite Winch (100, 0.29) | Tethers the nearest flyer (a ground foe if none) for 2.5 s: slow 45% (ground 25%), 10/s / Reel In: tethered flyers are pulled down for 3 s (not flyers then, so the Mortar and spore clouds reach them) and take +40% damage | **Twin Spool**: Twin Spool (2 tethers), Steel Line (slow 60%, x3 tether damage), Storm Reel (Reel In pulls down every flyer in range, stun 1.5 s) | **Ground Crew**: Stake Down (6 s down), Pile On (+80% while down), Crash Landing (120 around each reeled-in foe) |

Alpha 0.4 tower tuning: basic damage +30% (Ballista 15.6, Coil 14.3, Mortar 20.8; Bell slows last 30% longer),
special cooldowns doubled (Ballista 18 s, Bell 20 s, Coil 16 s, Mortar 24 s) and special effects doubled
(volley, harpoon, bombardment, chain and cloak damage, mark bonus, Grand Toll stun, Sanctuary heal).
Wave scripts are unchanged.

Alpha 0.5 upgrade looks: every tower changes its sprite by upgrade stage on each path, with the path's own
colour. Tiers 1-2 show the stage I look, tier 3 the bigger stage II look (e.g. Siege Rack stacks bows,
Hawkeye ends in a giant harpoon, Toll gets a temple roof, Ward a green shrine, Barrage a three-tube battery,
Flak a tall sky cannon, Arc a storm cloud, Capacitor a copper tesla coil). The higher path decides the look;
on a 1/1 tie the path bought first wins. The upgrade pips still show both paths.

**Overcharge (0.25):** once neither path of a tower can take another tier (3-1 or 1-3), the maxed path's card
sells *Overcharge*: +10% damage, attack speed and special power per level, 300 gold, doubling each level
(`towers.tres` -> `economy.overcharge`). Gold studs under the tower show its level. It is the late-game gold sink;
the 5-per-type cap is unchanged.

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
New in 0.32 (runner-only):
Vesper: Long Exposure (Standard, Light Show 16s), Wide Aperture (Standard, Laser Jump ring +50% wider, +30%),
Slow Burn (Rare, Afterglow 4s and +50%), Mirror Step (Mythic, a Laser Jump gives the dash back, every 2s).
Bracken: Deep Pockets (Standard, toss every 3.5s), Springy Cap (Standard, 5 bounces), Puffball (Rare, Popcorn
+50% wider and harder), Gale Bloom (Mythic, Backblast twice as far plus a 0.6s stun).
Rook: Updraft (Standard, Springboard every 1.8s), Heavy Ball (Standard, skids +50% further, +0.5s knockdown),
Steel Line (Rare, skids hit twice as hard), Two Hooks (Mythic, Low Hook holds 2 extra lines).
Latch: Sticky Fingers (Standard, Repo Run grabs from 50% further), Long Leash (Standard, Return to Sender reaches
50% further), Cheap Shot (Rare, Easy Pickings x3), Open House (Mythic, Easy Pickings lasts 2 tower hits).
For everyone: Rest Stop (Standard, Stride), Loose Change (Standard, Salvage), Hard Hat (Standard, Bastion),
Encore (Rare, Circuit), Last Stand (Rare, Bastion), All In (Mythic, Wager: towers +40%, but 1 reroll per draft
in total). Runner augments change kit numbers through a `kit` entry in `data/augments.tres` (add / mult / set).

Wager augments are risky: each has a reward and a cost written on its card (for example Glass Engine:
towers +40% damage, but the core loses 40 max HP; Bounty Hunter: 4 cards per draft, but 2 extra elites
every wave from wave 3). Tower augments show the tower's name on the card. Since 0.34 a tower card is only offered once you have built that
tower this run (your runner's own tower counts from the start; selling does not lock it again). Combo cards that name
two towers need both (`needs` / `needs_any` in augments.tres).
The pause menu lists what each one you own does. Runner damage (cyan numbers) stays small on purpose.

## Settings

*Settings* (title or pause menu): master volume, music volume, sound-effects volume, fullscreen, screen shake, damage numbers, hit-stop,
the arrow to the next ready zone (0.25), debug overlay, key rebinding, the Benchmark (0.25: from the title only, under
*Advanced*) and a reset. They are stored in `user://settings.cfg`
(on Windows: `%APPDATA%\Godot\app_userdata\chud-run\`), next to the run save `run_save.json`.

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
godot --headless --fixed-fps 60 -- --test=audio      # sounds and loops load, buses, coin pitch chain, music follows the run, sliders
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
