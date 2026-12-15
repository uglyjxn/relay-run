# chud-run (alpha 0.45)

**A top-down tower-defense roguelite where you are the relay.** Between waves you build towers anywhere off the
road. During a wave they shoot on their own, but their big special attacks only fire when *you* run into them.
So where you put your towers is also the route you will have to run, while things chase you.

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

![Title screen](docs/screenshots/title.png)

| | |
|---|---|
| ![A wave in progress](docs/screenshots/wave-combat.png) | ![Augment draft](docs/screenshots/augment-draft.png) |
| ![Map select](docs/screenshots/map-select.png) | ![Runner select](docs/screenshots/runner-select.png) |

**Contents:** [How a run works](#how-a-run-works) · [Last Stand](#last-stand-mode) · [Controls](#controls) · [Runners](#runners) · [Towers](#towers) ·
[Foes](#foes) · [Maps](#maps) · [Augments](#augments-and-sets) · [Looks over time](#how-it-looked-over-time) · [Updates](#updates) · [Known issues](#known-issues) ·
[For developers](#for-developers)

## At a glance

- **8 maps**, from beginner to expert, some with a twist (a signal lever, flooding shelves, warp stones).
- **8 runners**, each paired with one tower and with their own passive, action and signature move.
- **8 towers**, each with 3 upgrade paths (you use 2), target modes and a special you trigger by running into it.
- **15 foe types** plus crowned elites, optional contracts and a boss, **The Breaker**.
- **189 augments** in pick-1-of-3 drafts, with rerolls, a freeze slot and six synergy sets.
- **Normal** is 15 waves. Win it and you can carry on into **Endless**.
- **Last Stand**, a second mode: hold a keep against foes from every side with a damage circle on your mouse.
- Painted pixel art (modelled in 3D, rendered to sprites), a day-to-night shift across the run, and original
  procedural music and sound.

## How a run works

1. **Pick a map, then a runner.** Your runner's own tower is unlocked for augment cards from the start.
2. **Pick a starting augment** (1 of 3).
3. **Build.** You start with gold for about three towers. Place them anywhere off the road (not on water, cliffs or
   big props), upgrade them, drag them around, sell them. Check the wave preview at the top right.
4. **Fight.** Towers attack by themselves. Walk *into* a tower's ring when it shows READY to fire its special. Stay
   inside and nothing more happens: step out and back in to fire again once it has recharged. Pick up the gold coins
   foes drop. Hunters and Harriers come for you, so the safe route you planned may not stay safe.
5. **Draft.** After waves 1, 3, 5 and so on you pick another augment.
6. Repeat until wave 15. If you lose all your hearts you are knocked out for 3 s and the core takes a hit. The run
   is only lost when the **core** falls.

**Tips**

- Plan your towers as a route: a tight loop lets you chain specials, a spread-out line covers more road.
- The classic combo: ring the **Bell** (marks foes), then run to the **Ballista** (its volley cashes every mark).
- Hold **Alt** to see every tower's range. The arrow at the bottom points to the nearest READY tower.
- Elites (from wave 6) wear crowns. Late in the run a counter-crown elite resists your top damage tower type, so
  don't build only one kind.
- A finished tower can still take gold: **Overcharge** gives +10% per level and gets pricier each time.
- At most 5 towers of each type can stand at once.

The run saves itself at every build phase, wave start and wave clear. *Save and quit* during a wave replays that
wave on *Continue*. Full rules and numbers: [docs/GAME_REFERENCE.md](docs/GAME_REFERENCE.md).

## Last Stand mode

A dark-fantasy survival mode, picked with **Last Stand** on the title screen (it has its own save and its own map,
**Hollow Hill**).

![Last Stand](docs/screenshots/last-stand.png)

![The Iron Vault shop](docs/screenshots/last-stand-shop.png)

- Your runner stands on top of the **Black Keep** in the middle and shoots on its own, like its tower.
- Foes walk in from **every side of the screen**. There are no roads. They break any tower in their way before they
  go for the keep. A broken tower leaves a wreck you can rebuild for half its price.
- Your mouse carries the **lens**, a circle that hurts every foe inside it 4 times a second (crits flash yellow).
  Move the **centre** of the lens into a READY tower ring to fire that tower's special.
- A run is **10 short waves** (about 45 s each). Foes come in packs from one or two sides with short breaks, and every
  wave brings one or two new foe types (bosses on waves 5 and 10). They keep to the roads, never cross water, and
  spread out a little over the road. The camera shows a wider view of the map than before. Win a wave and you get a **trophy**; lose it (the keep falls) and the wave ends, the keep is refilled
  and you still go on. Your score is trophies out of 10; 10/10 is a victory.
- After **every wave** the **Iron Vault** shop fills the screen: towers on the left, cards on the right, each with a
  price. Reroll for 5 gold (+2 more per roll after 15 rerolls in one shop), freeze ONE card for free (right-click it, its
  lock, or F) so it waits for the next shop, and level the lens (damage, radius, tick rate, crit). Broken towers come
  back for free. Then place your towers and fight on.
- Towers hit harder and faster, every 4th shot is a heavy one that shoves foes back, specials hit big, a level-3 tower's
  special adds an ultimate, towers rank up with kills (chevrons) and level-2/3 shop towers can roll a **trait** (gem).
- Towers have no upgrade buttons here: **3 copies of a tower merge into the next level** (L1 -> L2 -> L3), and every
  tower has its own merge path (Ballista Twin Rack -> Skewer, Bell Deep Toll -> Death Knell, and so on). Bought towers
  wait on the **bench**; drag them onto the field (6 at most). Right-click sells (full price from the bench, half from
  the field).
- Every runner gives the lens a trick: Chuddy's bolts follow it, Kestrel's ticks arc, Lamplighter's lens slows,
  Warden calls shells onto it, Vesper's fast sweeps leave burning light, Bracken's kills burst into spores, Rook pulls
  flyers down, Latch cages the foe it rests on.
- Its own 33 cards in four sets (Lens, Wake, Rampart, Hoard) plus a few jokes. Normal cards don't show up there.

Controls: move the mouse (or the right stick). In the shop: click to buy, R rerolls, right-click or F freezes a card, Space goes to the
field. On the field: drag towers, right-click to sell or clear a wreck, Space fights, R goes back to the shop.

## Controls

Keyboard keys can be rebound in *Settings → Controls*. Controller buttons are fixed.

**Moving and fighting**

| Keyboard / mouse | Controller | Action |
| --- | --- | --- |
| WASD / arrow keys | Left stick / d-pad | Move (the stick keeps its exact angle; half tilt walks slower) |
| Space | A | Jump. Tap it right around landing to build speed, or hold to auto-hop. Hops clear towers, not the core |
| Shift | B / X / right trigger | Dash (short, invulnerable). Lamplighter, Warden and Bracken have their own action here instead |
| Run into a READY zone | same | Fire that tower's special |
| Hold Alt | | Show every tower's range |
| G, or the ▶▶ button | Right stick click | Game speed x1 / x2 |
| Esc / P | Start | Pause menu (resume, settings, restart, save and quit) |
| M | | Mute |

**Building (between waves)**

| Keyboard / mouse | Controller | Action |
| --- | --- | --- |
| 1–8, Z / C, Tab, mouse wheel | LB / RB | Choose a tower type |
| Left-click open ground, or F | A (builds where you stand) | Buy the chosen tower there |
| Left-click a tower | Stand next to it | Select it and show its upgrades |
| Q / E / T, or click a card | X / Y / right stick click | Buy the next tier of path 1 / 2 / 3 (on a finished tower: Overcharge) |
| B, or the target button | Left trigger | Switch target mode: First / Strongest / Grouped |
| X, or right-click a tower | B | Sell (older towers ask for a second press) |
| Drag a tower | | Move it (drop on another tower to swap, Esc cancels) |
| V, or the contract button | Left stick click | Accept or undo the optional contract |
| Enter | Back | Start the next wave |

**Drafts and menus**

| Keyboard / mouse | Controller | Action |
| --- | --- | --- |
| 1–4, arrows + Enter, click | D-pad + A | Pick an augment (or a map / runner on the select screens) |
| R, or the Reroll button | Y | Reroll the highlighted card (2 rerolls per card) |
| F, or the Freeze button | X | Freeze a card: it comes back in the next draft |
| Esc | B | Back / close a panel |

Map extras: on **Cinder Switchyard** click a signal lever (or stand on it and press Place) to choose the reserve's
road. On **Waystone Divide** dash into a waystone to come out at the other one.

Debug keys: F3 shows DPS per tower, F9 a profiler overlay, F10 saves a profiler report.

## Runners

Every runner pairs with one tower and has a passive, an action on the dash button and a signature move.

| Runner | Tower | Style | Kit in short |
| --- | --- | --- | --- |
| **Chuddy** | Ballista | Trailblazer | Leaves a chalk trail: Ballista bolts crossing it split in 3. Dashing into a zone fires it early. Every 5th special fires every Ballista |
| **Kestrel** | Coil | Storm Runner | Running charges static, a full bar arcs Coil shocks off her. Arc Dash refunds the dash. Thunder Run fires every zone she touches |
| **Lamplighter** | Bell | Planner | No dash: plants up to 3 lanterns that fire towers for her, slow and mark foes. Festival fires every lit tower |
| **Warden** | Mortar | Spotter | A living wall: lane foes stop at him. Shield Bash shoves and spots foes (x2 Mortar damage). Siege Order shells every spotted foe |
| **Vesper** | Prism Relay | Refractor | Switching beams leave burning lines. Dash through a beam for a ring of light. Refraction fires a 2nd beam along her last dash |
| **Bracken** | Spore Still | Mycologist | Foes dying in spores pop and chain. Tosses a bouncing toadstool instead of dashing. Full Bloom blows foes back up the road |
| **Rook** | Kite Winch | Kite Flyer | Hovers. Winches hold an extra line on a ground foe. Bounces off foes to refresh his dash. Reel In bowls foes down the road |
| **Latch** | C.D.S. | Trapsmith | Caged foes take double damage from the next tower hit. Carries spent cages to re-arm them. Tripwire sends foes back to a cage |

Each runner also has 4 augment cards only they can draw.

## Towers

| Tower | Cost | Basic attack | Special (run into it) | Upgrade paths |
| --- | --- | --- | --- | --- |
| **Ballista** | 100 | Bolts at the foe furthest along | Piercing volley of 5 bolts | Siege Rack · Hawkeye · Spotter |
| **Bell** | 90 | Pulse that slows nearby foes | Marks foes: the next special hit deals x4 | Toll · Ward · Knell |
| **Mortar** | 120 | Shells on ground groups (not flyers, until Airburst) | Lane Bombardment on the 3 biggest groups | Barrage · Flak · Siege Gun |
| **Coil** | 110 | Shocks a foe | Chain lightning that starts at you | Arc · Capacitor · Overvolt |
| **C.D.S.** | 95 | Throws cage traps on the road (run over spent ones to re-arm) | Tripwire across the road, roots foes | Barbs · Nets · Iron Cages |
| **Prism Relay** | 115 | A beam that charges up while it stays on one foe | Refraction: a long piercing beam down the busiest line | Focus · Split Lens · Lattice |
| **Spore Still** | 105 | Seeds spore clouds under ground foes | Full Bloom: every cloud bursts | Corrosion · Mycelium · Fairy Ring |
| **Kite Winch** | 100 | Tethers and slows a flyer (or a ground foe) | Reel In: pulls flyers down, they take extra damage | Twin Spool · Ground Crew · Kite Corps |

Each path has 3 tiers that change how the tower behaves, not just its numbers. A tower can use 2 of its 3 paths: one
up to tier 3, the other up to tier 1. Its look changes with the path. Every tier is listed in
[docs/GAME_REFERENCE.md](docs/GAME_REFERENCE.md#towers-and-upgrade-paths).

## Foes

| Foe | What to know |
| --- | --- |
| Grunt | Walks the road and hits the core |
| Heavy | Armour 6: basic hits barely hurt, specials do |
| Mender | Heals foes around it. Kill it first |
| Hunter | Chases you and lunges after a "!" |
| Darter | Fast flyer that bursts on the core |
| Harrier | Flying bat that swoops through you when you get close |
| Broodsack | Bursts into 4 fast Mites when it dies |
| Sapper | Plants a keg by a tower that jams it. Walk over the keg to stamp it out |
| Glimmer | Flyer that fades out of reach, unless you stand near it |
| Bulwark | Shell shield blocks Ballista bolts from the front. Hit it from the side or with anything else |
| Kilnback | At half health its shell cracks and it sprints with no armour. Save a special |
| Standardbearer | Raises a flag that speeds up the foes ahead. Stun it mid-raise to break the rally |
| Threadkeeper | Strings triplines that slow you. Go round or dash through to cut them |
| Tollwing | Flyer that steals your dropped gold. Shoot it down to get it back |
| **The Breaker** | Boss on wave 15 (not on every map). Jams towers, leaps back up the road with escorts, can't be stunned |

From wave 6, elites wear crowns (more HP and armour, some with extra tricks). Optional **contracts** add
reinforcements for a reward.

## Maps

| Map | Level | What's special |
| --- | --- | --- |
| **Alpha Map** (Red Canyon Oasis) | Beginner | A canyon road to a palm oasis. The Breaker on wave 15 |
| **Switchback** (Wild Cliffside) | Beginner | A road zigzagging down three green terraces. Steady streams, no boss |
| **Slate Quarry** | Intermediate | A rim road that ramps down into the pit |
| **Frostgate Pass** | Intermediate | A short road down a snowy pass with a tight bend at the core |
| **Ashen Cloister** | Intermediate | Ruined walls steer the road round two courts. Streams, no boss |
| **Cinder Switchyard** | Advanced | Two roads that merge before the core. A lever set between waves picks the reserve group's road |
| **Tidemill Floodway** | Advanced | Two shelves take turns flooding mid-wave. Flooded towers stop |
| **Waystone Divide** | Expert | Two roads from opposite sides. Dash into a waystone to warp to the other |

Every road follows something in the world (canyon walls, ledges, water). You fight on flat ground, but you can
climb ledges (jump and mantle), slide down them, and vault them at full speed with a dash. The day turns to night
as the run goes on.

## Augments and sets

You draft 1 of 3 cards at the start and after every second wave. All cards in a draft share one rarity
(Standard, Rare or Mythic; later waves roll rarer drafts). Each card has 2 rerolls, and you can freeze one card to
see it again next draft. Tower cards only show up once you have built that tower this run.

Every card belongs to a set. Own 2 or 4 cards of a set for its bonus:

| Set | 2 cards | 4 cards |
| --- | --- | --- |
| Stride | Dash cooldown −25% | Move speed +12% |
| Circuit | Special cooldowns −10% | Specials +20% power |
| Salvage | Kill gold +25% | Wave bonus +50% |
| Bastion | Tower basic damage +15% | Towers attack 15% faster |
| Wager (risky cards with a cost) | All gold +20% | Towers deal +15% damage |
| Greentext (joke cards) | Kills drop +1 gold | Specials +15% power |

The pause menu lists what every augment you own does. Full card lists:
[docs/GAME_REFERENCE.md](docs/GAME_REFERENCE.md#augments).

## How it looked over time

Only the versions where the look changed. Click a picture for a bigger view.

<table>
<tr>
<td width="25%" align="center"><a href="docs/screenshots/history/v0.2.1.jpg"><img width="220" src="docs/screenshots/history/v0.2.1.jpg" alt="Version 0.2.1"></a><br><b>0.2.1</b> first pixel art</td>
<td width="25%" align="center"><a href="docs/screenshots/history/v0.6.1.jpg"><img width="220" src="docs/screenshots/history/v0.6.1.jpg" alt="Version 0.6.1"></a><br><b>0.6.1</b> town square, day to night</td>
<td width="25%" align="center"><a href="docs/screenshots/history/v0.9.jpg"><img width="220" src="docs/screenshots/history/v0.9.jpg" alt="Version 0.9"></a><br><b>0.9</b> 32 px HD art</td>
<td width="25%" align="center"><a href="docs/screenshots/history/v0.14.jpg"><img width="220" src="docs/screenshots/history/v0.14.jpg" alt="Version 0.14"></a><br><b>0.14</b> Gilded UI</td>
</tr>
<tr>
<td width="25%" align="center"><a href="docs/screenshots/history/v0.24.jpg"><img width="220" src="docs/screenshots/history/v0.24.jpg" alt="Version 0.24"></a><br><b>0.24</b> painted 3D-modelled art</td>
<td width="25%" align="center"><a href="docs/screenshots/history/v0.26.jpg"><img width="220" src="docs/screenshots/history/v0.26.jpg" alt="Version 0.26"></a><br><b>0.26</b> Red Canyon Oasis map</td>
<td width="25%" align="center"><a href="docs/screenshots/history/v0.28.jpg"><img width="220" src="docs/screenshots/history/v0.28.jpg" alt="Version 0.28"></a><br><b>0.28</b> more maps (Frostgate Pass)</td>
<td width="25%" align="center"><a href="docs/screenshots/history/v0.35.jpg"><img width="220" src="docs/screenshots/history/v0.35.jpg" alt="Version 0.35"></a><br><b>0.35</b> pixel-art menus</td>
</tr>
</table>

## Updates

Newest first. Full notes for every version: [CHANGELOG.md](CHANGELOG.md).

- **0.45:** Last Stand has a new look: the shop and the fight HUD use the "Soft Arcade" panels, the field stays visible behind the shop, bigger panels with smaller, cleaner text.
- **0.44b:** Last Stand has a new sound set: real wood, iron, stone and leather recordings, a sound for every tower, crunchy kills, and smarter mixing so big moments always cut through.
- **0.44:** Last Stand zooms out (all four maps drawn bigger), foes come in packs and keep to the roads, each wave brings new foe types instead of much more HP (easier overall), and the in-game screens fade and slide.
- **0.43:** Last Stand is now 10 short waves with a trophy for each one you win and the shop after every wave. Towers feel much stronger: faster, heavy shots that knock foes back, big specials, level-3 ultimates, ranks and traits.
- **0.42:** A fourth Last Stand map, Emberbrook, with its own 15 foes and 3 new bosses. Foes there find their way round the river and over the bridge, and you can build walls (W in the placement view) to steer them. Shop cards have their own icons.
- **0.41:** Last Stand only: new hand-pixel art for every runner, foe, tower (with a look per merge level) and the keep, walk and attack animations, two new maps (Hearthwick, Ashen Court). The title offers only Last Stand for now.
- **0.40:** Last Stand rework: XP and levels from every kill, a full-screen pixel-art shop on each level-up (towers
  and cards, rerolls, freeze), towers merge 3 into 1 along their own paths, and a bench to keep them on. The Last Stand title button has its own sealed look.
- **0.39:** New mode **Last Stand**: hold the Black Keep on Hollow Hill for 12 minutes against foes from every side,
  with a damage circle on the mouse, three bosses, a shop between chapters, its own cards, dark foe art and music.

- **0.38:** Smooth 360° movement: the runner curves through turns without slowing down, the controller stick keeps
  its exact angle, and every runner has 16 facings. New painted gold: nuggets, bars and piles of bars by value.
- **0.37:** Target modes per tower (First, Strongest, Grouped). The runner can hop over towers (not the core).
- **0.36:** A third upgrade path for every tower (use 2 of 3). Tower damage +20%, elites less tanky. Bunny-hop
  movement: Space jumps, Shift dashes.
- **0.35:** New pixel-art title, map select and runner select in a "trail sign" look.
- **0.34:** Tower cards only appear once you have built that tower. 24 new tower augments.
- **0.33:** The first four runners wear a piece of their tower. 0.33b: foes hitting the core take the same damage back.
- **0.32:** Four new runners (Vesper, Bracken, Rook, Latch) and the map select screen.
- **0.31:** Twist maps Tidemill Floodway (flooding shelves) and Waystone Divide (warp stones).
- **0.30:** Twist map Cinder Switchyard (two roads and a signal lever).
- **0.29:** Three new towers: Prism Relay, Spore Still, Kite Winch.
- **0.28:** Four new foes (Kilnback, Standardbearer, Threadkeeper, Tollwing) and three maps (Slate Quarry, Frostgate
  Pass, Ashen Cloister).
- **0.27:** Cliff moves: mantle up ledges, slide down them, vault them with a dash.
- **0.26:** Both maps redone so every road has a reason (Red Canyon Oasis, Wild Cliffside). Towers stay off water and
  cliffs.
- **0.25:** Smoother difficulty, Coil rework, Overcharge for finished towers, the Bulwark foe, a clearer HUD.
- **0.24:** All-new painted art (3D-modelled sprites, lit maps). Harder Normal waves.
- **0.23:** In-game profiler and a benchmark. **0.21:** performance pass.
- **0.20:** At most 5 towers per type. 23 new augments, 2 rerolls per card, drafts every second wave, Freeze.
- **0.19:** Normal is 15 harder waves, Endless after a win, a damage breakdown per tower.
- **0.18:** Ground life: pigeons, leaves, butterflies and fireflies.
- **0.17:** Fifth tower, the C.D.S. (cage traps). 18 new augments, no more augment caps.
- **0.16:** Place towers anywhere off the road (no fixed spots), move them, and towers that turn and recoil.
- **0.15:** Polish pass (corpses, dust, coin flights, warnings) and 22 new augments, 16 of them runner-only.
- **0.14:** Ornate "Gilded" UI, one rarity per draft, the Greentext joke augments.
- **0.13:** Runner select with four runners: Chuddy, Kestrel, Lamplighter, Warden.
- **0.12:** Three new foes: Broodsack, Sapper, Glimmer.
- **0.11:** Tougher road foes.
- **0.10:** Renamed from Relay Run to chud-run. A second map (Switchback). Flyers follow the road.
- **0.9:** 32 px HD art. **0.8:** original sound and music. **0.7:** UI and quality-of-life pass.
- **0.6:** Waves with 3x the foes, gold you walk over to collect, animations, x2 speed. 0.6.1: day turns to night.
- **0.5:** Towers change looks with each upgrade.
- **0.4:** One entrance, stronger towers, 52 augments, rerolls.
- **0.3:** Gold, upgrade paths, 12 waves with elites and a boss, flyers, settings, saves.
- **0.2 and earlier:** the first playable loop: Bell + Ballista, a handful of augments.

## Known issues

- This is an alpha. Balance mostly comes from bot runs, so some waves or towers may feel off. Please say what feels
  too easy or too hard.
- The newer towers (Prism Relay, Spore Still, Kite Winch) and the twist maps have had little hand play so far.
- *Save and quit* during a wave restarts that wave when you continue.
- Controller buttons can't be rebound (keyboard keys can). With a controller you build where the runner stands.
- Hunters walk straight at you and slide around towers instead of following the road.
- At 1280x720 and at 1080p fullscreen the pixels don't scale by an exact whole number.
- With many sets owned, the set badges in the top bar shorten to 3 letters.
- With lots of towers firing at once (some augments copy specials) the screen gets busy.
- Sound levels were set by measurement, not tuned by ear yet.
- Last Stand's level-up shop (0.40) is balanced with bots only. Please say if levels come too fast or too slow.
- Fullscreen, controllers and alt-tab still need more testing on real Windows PCs.

Older and development-side notes: [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md#known-issues-and-test-notes).

## For developers

**Tech:** Godot 4 (built and tested with 4.4.1, GL Compatibility renderer), typed GDScript, no plugins.

- **Run from source:** open this folder in Godot 4.4 or newer (standard build, not .NET) and press F5. On a fresh
  copy, run `godot --headless --import` once before any headless command.
- **Export:** *Project → Export → Windows Desktop* writes `builds/windows/chud-run.exe` (export templates needed).
  The download button needs each release to carry an asset named exactly `chud-run.exe`.
- **Balance:** every number lives in the `.tres` tables in `data/` (towers, foes, waves, augments, runners, maps,
  one arena and wave table per map). Edit them in the Godot inspector or a text editor; the game code holds no
  balance numbers.
- **Code:** `scripts/game.gd` runs the run (waves, economy, combat, specials), with `player.gd`, `kit.gd` (runner
  kits), `tower.gd`, `enemy.gd`, `augments.gd`, `hud.gd` and `balance.gd` (loads the tables) around it.
  Projectiles and foes are pooled.
- **Art and audio** are generated by scripts in `tools/` (3D-modelled sprites in `tools/art_b/`, maps from the map
  maker in `tools/mapmaker/`, sound and music in `tools/audio/`). Don't hand-edit the generated PNGs.
- **Checks:** headless test suites and a playtest bot, for example
  `godot --headless --fixed-fps 60 -- --test=combo` or `godot --headless --fixed-fps 60 -- --autopilot=A --seed=1 --smart`.
  Each prints PASS / FAIL lines.

More detail:

- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md): every test suite, bot flags, benchmark, balance tables, map maker,
  art and audio tools, project layout.
- [docs/GAME_REFERENCE.md](docs/GAME_REFERENCE.md): every rule, upgrade tier and augment in detail.
- [CHANGELOG.md](CHANGELOG.md): full notes for every version.
- [CLAUDE.md](CLAUDE.md): the rules for working on the project.

chud-run was called Relay Run until 0.10; the repository and some class names keep the old name. All art, sound and
music are original.
