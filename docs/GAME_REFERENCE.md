# chud-run: full game reference

The detailed rules and numbers behind the short overview in the [README](../README.md): how a run works, every foe,
every tower with all its upgrade tiers, the full augment lists and the settings. These notes grew version by version,
so a few lines mention when something was added; [CHANGELOG.md](../CHANGELOG.md) has the full history.
The numbers themselves live in the `.tres` tables in `data/`, which always win over this page.

## How a run works

- **Bigger waves (0.6).** Every group sends 3× the foes (elites and the boss excepted), spawning faster
  (gap ×0.4). To keep the run winnable foes have 60% of their 0.5 HP, kills pay 40% of the old gold
  (random rounding), and a Darter hits the core for 1 instead of 5. Knobs: `count_mult`, `gap_mult`,
  `hp_scale` in data/waves.tres, `kill_gold_mult`, `pickup_radius`, `coin_life` in data/towers.tres.
- **Maps (0.26).** Red Canyon Oasis: the road is the floor of a canyon cut into red mesas, opening into a palm basin
  with a spring and the core; towers stand on the canyon floor or on the mesa tops. Wild Cliffside: three green terraces
  with mossy rock ledges; the road can only go down where a ledge is broken, a stream runs under two wooden bridges,
  falls over both ledges and ends in a pond by the core. Both are made with the map maker (see [DEVELOPMENT.md](DEVELOPMENT.md#map-maker-026)).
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

## Last Stand (0.39, reworked in 0.40 and 0.43)

**Waves 0.44 (packs):** each wave sends packs of foes from one side (or two at once: 10% on wave 1 up to 65% on wave 9),
with 1.0-2.2 s breaks; pack sizes 4-6 slots on wave 1 up to 8-10 on wave 10 (a foe takes cost / 1.5 slots, 1-4).
New types per wave: 1 Grunt; 2 Darter, Hunter; 3 Sapper, Harrier; 4 Heavy, Mender; 5 boss; 6 Glimmer, Broodsack;
7 Bulwark, Tollwing; 8 Standardbearer, Threadkeeper; 9 Kilnback; 10 boss (Emberbrook: Burrling, Pilgrim; Bell Hare,
Needlewing; Pastepot, Gourd Monk; Sentinel, Cloud Carp; boss; Rain Caller, Hollow Stag; Granary Ox; Mirror Adept;
Walking Shrine; boss). New types come twice as often in their first wave. Foe HP x1.4, 1.6, 1.8, 2.0, 2.25, 2.45, 2.65,
2.9, 3.15, 3.5 by wave; boss groups x1.6. Leaders crowned from wave 4 (5% up to 20%). The view is 800 x 450 world units
(zoom 0.8). Foes pathfind on every map: off-road steps cost x2.6, each foe keeps to its own side of the road (up to 9).

**Waves (0.43, replaces the clock, chapters and levels below):** 10 waves of 45 s (foes stop spawning 6 s before the end,
stragglers flee 15 s after). Each wave rolls its foes and sides; difficulty climbs by 1.7 old-minutes per wave, spawn
budget x2. Bosses: wave 5 The Breaker with an escort, wave 10 The Breaker behind a crowned shieldwall (ring of foes on
boss waves only). Keep 250 HP, full before each wave. Keep at 0 = wave lost (foes vanish, keep refills); otherwise a
trophy. After wave 10 the run ends: N / 10 trophies, 10 = victory. Gold: kill gold x0.2, wave payout 40 + 8 x wave
(+ boss gold), x0.5 on a lost wave. The shop opens after every wave; the run starts in it. Reroll 5, +2 per roll after
15 in one shop. Freeze one card (free, any time). Wrecks repaired for free. Towers gain +20% damage per 4 old minutes.

**Tower fun (0.43):** attack interval x0.6 Ballista, x0.65 Bell, x0.62 Mortar / Winch, x0.7 Coil, x0.64 C.D.S., x0.67
Spore; shot damage x0.78 Ballista, x0.8 Mortar, x0.85 Coil. Every 4th Ballista / Mortar / Coil / Bell attack x2.5.
Knock-back per hit: Ballista 4, Mortar 10, Bell 8 px, Coil stuns 0.15 s every 3rd zap; elites / heavies half, bosses and
flyers none. x1.6 damage to a foe attacking that tower. Special cooldowns x0.7. Level-3 specials add an ultimate
(Ballista ring of 24 bolts, Bell 1.5 s stun on all, Mortar 12 shells toward the lens, Coil 20-jump chain, C.D.S. ring of 8
traps, Prism 8-way sweep, Spore 4 seeds, Winch grounds all flyers and pulls the 5 strongest back 60 px). Ranks at 25 /
75 / 200 kills: +10% damage and attack speed each. Traits on level-2/3 shop towers: Swift +30% speed, Stout +60% health,
Far-sighted +25% range, Keen 15% crit x2.5, Thorned 40% back to biters, Restless special cooldown -25%, Hungry kills heal
5%, Heavy double knock-back, Twin 2nd shot at 50% (not Prism / Winch / C.D.S.), Lucky +1 gold per kill.
Fixes: lens centre re-arms C.D.S. traps; Winch tether x2.5 + drag; Bell pulse 10 damage + toll (+50% from other towers
for 2 s); Spore x1.5 and +50% on the front foe; Mortar stomps foes within 40.

Hollow Hill, 12 minutes in 3 chapters of 4:00. Bosses at 3:30: **The Crowned Pack** (a crowned Heavy and four crowned
Grunts from every side), **The Breaker** with an escort, **The Breaker** behind a crowned shieldwall. 24 s before each
boss a ring of foes closes from 8 sides. Kill every boss foe and the rest flee. After chapter 3: Endless, a boss every
4 minutes.

**Levels (0.40):** a kill gives its threat cost as XP (crowned x3, boss foes +30 more). Level needs 68, 98, 128, 158, 188,
225, 248, 270, 293, 315, 330, 345, 360, then x1.08 per level. On a level-up all foes are pushed back off screen and the
shop opens; the clock stops until you fight again. The run starts in the shop at level 1. The runner on the keep shoots
6% harder per level.

**The Iron Vault (shop):** 3 towers (left) and 3 Last Stand cards (right). A tower costs 60; level-2 towers show up from
level 6 (12% chance, +3% per level, at most 40%) and cost 3.3x. Cards cost 60 / 110 / 180 by rarity, +8% for each Last
Stand card you own; rare and mythic cards get likelier with your level. Reroll: free, then 10, 20, 35, 55, 80, 110, then
x1.3, reset every shop. Freeze keeps the whole shop for next time, once every 3 shops. Under the shop: lens levels and
Mend. Bought towers go to the bench; the placement view puts up to 6 on the field. Selling: full price from the bench,
half from the field.

**Merging:** 3 towers of a kind at the same level merge into one of the next level (bench and field both count, the
field tower keeps its spot). Level 2 / 3: damage x1.7 / x3.2, health x1.9 / x3.6, special power x1.4 / x2.0.

| Tower | Level 2 | Level 3 |
| --- | --- | --- |
| Ballista | Twin Rack | Skewer |
| Bell | Deep Toll | Death Knell |
| Mortar | Cluster Shells | Hellfire |
| Coil | Forked Coil | Storm Crown |
| C.D.S. | Iron Cages | Gibbet |
| Prism Relay | Split Beam | Twin Sun |
| Spore Still | Bloom | Blight |
| Kite Winch | Twin Lines | Gallows |

**Keep:** 420 health, takes 60% of what foes deal, mends 20% after each chapter. Mend more in the shop (+60, 50 gold,
x1.3 each time). **Gold:** 220 at the start, kills pay 0.34 x their base value (Normal: 0.4), bosses pay 160 / 220 / 280 / 320.

**Lens:** radius 30, a tick every 0.25 s, 12 damage, 5% crits for x2.5. Armour counts at half. Shop levels (no caps):
Damage +25% (70 gold, x1.4), Radius +4 (80, x1.45), Tick rate +12% (90, x1.45), Crit +5% (60, x1.4).

**Towers:** at most 6 on the field (wrecks count), placed and moved only between fights. Health 340 x the kind's
factor x the merge level's health, +35% per chapter. Ground foes hit the towers in their way first (heavies and
Kilnbacks deal double to towers). A wreck rebuilds for 50% of what the tower cost, level kept.

| Runner | On the keep | Lens passive |
| --- | --- | --- |
| Chuddy | Ballista | Bolts fly at the foe nearest the lens. |
| Kestrel | Coil | Every 4th tick arcs to 3 foes just outside the lens. |
| Lamplighter | Bell (rings round the keep's foot) | The lens slows foes 30%. A special fired by the lens also rings the keep (8 s). Lens +25%. |
| Warden | Mortar | Foes in the lens are spotted (towers hit harder). A shell lands on the lens every 3 s. |
| Vesper | Prism Relay | Fast sweeps leave a line of burning light for 1 s. |
| Bracken | Spore Still | Foes that die in the lens burst into a spore cloud. |
| Rook | Kite Winch | Flyers in the lens are pulled down (grounded). Lens +25%. |
| Latch | C.D.S. | Rest the lens on a foe for 1 s: it is caged and the next tower hit deals double. Lens +25%. |

**Cards** (only in Last Stand):

| Card | Rarity | Set | Effect |
| --- | --- | --- | --- |
| Wide Lens | Standard | Lens | The lens is 20% wider. |
| Rapid Lens | Standard | Lens | The lens ticks 30% faster but each tick deals 10% less. |
| Keen Lens | Standard | Lens | Lens crit chance +10%, crits deal +1x more. |
| Heavy Lens | Standard | Lens | Lens ticks ignore armour (normally half of it counts). |
| Frost Lens | Rare | Lens | Foes in the lens are slowed 35%. The lens turns ice blue. |
| Arc Lens | Rare | Lens | Every tick arcs from the centre to 2 foes just outside the lens for 50% damage. |
| Focus Lens | Rare | Lens | Hold the lens still for 0.5s: it narrows to 70% and deals double. |
| Executioner | Rare | Lens | Lens ticks deal triple to foes under 25% health. |
| Twin Lens | Mythic | Lens | A second lens (60% size and damage) trails behind the first. |
| Slam | Mythic | Lens | Click to slam: triple damage in a 50% wider ring, knocks foes back. 4s cooldown. |
| Chalk Wake | Standard | Wake | A fast sweep through a foe chips it for 6 (grows with lens damage). |
| Tailwind Lens | Standard | Wake | For 2s after a special the lens ticks 50% faster. |
| Ember Trail | Rare | Wake | The lens leaves embers behind it for 2s: ground foes on them burn 15/s. |
| Undertow | Rare | Wake | Foes in the lens are dragged toward its centre. |
| Sweeper | Rare | Wake | A special fired within 2s of another gets +30% power. |
| Afterimage | Mythic | Wake | Every special sends a shockwave from the lens: 40 damage around it. |
| Stone Skin | Standard | Rampart | Towers have 40% more health. |
| Keep Walls | Standard | Rampart | The keep gets +100 max health and heals 100. |
| Rebuild | Standard | Rampart | Rebuilding a wreck costs 25% instead of 50%, and it comes back at full health. |
| Murder Slits | Standard | Rampart | The runner on the keep shoots 30% faster. |
| Thornwall | Rare | Rampart | Foes hitting a tower take half of that damage back. |
| Murder Holes | Rare | Rampart | Foes at the keep take 25 damage a second, through armour. |
| Watchfire | Rare | Rampart | Towers within 90 of the keep attack 20% faster. |
| Iron Will | Rare | Rampart | Below 30% keep health, towers and the lens deal 40% more. |
| Bulwark Ring | Mythic | Rampart | Every 20s the keep shoves ground foes near it back and stuns them. |
| War Chest | Standard | Hoard | +120 gold now. |
| Interest | Standard | Hoard | Each shop pays 8% of your unspent gold. |
| Scavenger | Standard | Hoard | Kills drop +1 gold. Clearing a wreck pays back 25% of it. |
| Bounty Board | Rare | Hoard | Crowned foes drop +20 gold and bosses pay 50% more. |
| Tithe | Rare | Hoard | Every 30s of a chapter pays 12 gold. |
| Mouse Enjoyer | Standard | Greentext | The lens deals 15% more while you move it fast. |
| Gamer Grip | Rare | Greentext | Lens crit chance +15%, but crits no longer freeze the frame. |
| Copium Wall | Mythic | Greentext | The first time the keep would fall, it holds at 1 health. |

Sets: **Lens** 2: lens damage +15%, 4: lens radius +15%. **Wake** 2: special cooldowns -10%, 4: specials +20% power.
**Rampart** 2: towers +25% health, 4: the keep takes 20% less. **Hoard** 2: kill gold +20%, 4: boss gold doubled.

## Settings

*Settings* (title or pause menu): master volume, music volume, sound-effects volume, fullscreen, screen shake, damage numbers, hit-stop,
the arrow to the next ready zone (0.25), debug overlay, key rebinding, the Benchmark (0.25: from the title only, under
*Advanced*) and a reset. They are stored in `user://settings.cfg`
(on Windows: `%APPDATA%\Godot\app_userdata\chud-run\`), next to the run save `run_save.json`.


## Full controls list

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

