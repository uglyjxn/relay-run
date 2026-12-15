# chud-run version history

Detailed notes for each alpha, newest first. Earlier versions (0.2 to 0.8) are summarised in the git history of the `main` branch.

## Soft Arcade UI (0.45)

jan (2026-12-15) had ChatGPT design Last Stand UI themes in the UI-Kit handoff folder, picked "Soft Arcade" from the
Mossbound set and approved round 2 of https://claude.ai/artifact/9Raz6LBWrE8qfqMCrP51LF ("make the windows a little
bigger, the text a little smaller, the added elements more subtle").

- **Shop**: the field shows through a light scrim. Towers down the left, cards down the right (ChatGPT's painted panels),
  reroll under the towers, LENS rows on the right, a 5 x 2 bench dock bottom-left, "To the field" bottom centre. Gold and
  keep sit in a chip under THE IRON VAULT, with the wave and a quiet trophy row.
- **Fight HUD**: keep panel bottom-left (no bar across the screen), lens / gold / speed beside it, the wave chip top centre
  (WAVE n/10, clock, trophies, a hairline of the wave's time with the boss mark), tower cards bottom-right in a 3-wide grid.
  The boss bar moved under the wave chip. Set badges top-left, card states top-right.
- Panels: `tools/ui_art/make_soft_ui.py` 9-slices ChatGPT's 2x illustrations (`tools/ui_art/soft_arcade/`) to their sizes
  into `art/ui/soft/`; the vault icons (coin, dice, lens icons, locks, pips ...) are the pack's (`import_ui_pack.py`).
- Small UI text is drawn at 2x and scaled down (`StandShop.ft`), so it stays sharp at the smaller sizes.
- **Placement view** matches: Shop, the wave chip (wave, trophies, gold), Walls and Fight as panels along the top, the
  bench in a Soft Arcade strip at the bottom.
- Normal mode unchanged (benchmark checksum 1387510579).

## Last Stand sound rework (0.44b)

jan (2026-12-15, after playtesting 0.43): "rework all sounds, they don't fit the vibe, no low quality audio cues, it needs
to feel satisfying". His answers: combat and UI only (music stays), grounded and physical, CC0 recordings cut and layered
with readability first and nothing harsh, crunchy kills with variation, parchment and leather UI, smart mixing. He marked
all 58 sounds on the sound board as good (https://claude.ai/artifact/NDE37u3bHKZPwons7v85fY).

- **New Last Stand sound bank** (`audio/sfx_ls/`, 112 WAVs) from 13 CC0 packs (Kenney, rubberduck, qubodup, artisticdude,
  jaggedstone, ogrebane, starninjas; `tools/audio/cc0/SOURCES.md`), built by `tools/audio/cc0/build_ls.py`. Plays only in
  Last Stand; Normal keeps its sounds.
- **Every tower has its own attack voice**: Ballista latch and string, Bell struck bell, Mortar thump, Coil snap, Prism glass
  tick, Spore Still wet puff, Kite Winch chain, C.D.S. cage clank (the last four were silent).
- Kills: six crunchy variants (meaty pop, crunch, small bass hit), heavier elites and bosses. Soft round lens ticks that
  still climb in pitch. New tower-hit and tower-down sounds, a stone-and-iron keep hit.
- Shop and menus: parchment, cards and leather, short and dry.
- **Smart mixing**: stacked copies get quieter, per-sound voice caps, big cues (specials, boss, wave start / clear, keep hit,
  tower down) duck everything else for a moment, limiter on the SFX bus.

## Last Stand: zoom out, packs, roads, transitions (0.44)

jan's playtest of 0.43 (2026-12-15): it felt cramped with many foes, too hard "in a way where it's hard to have fun",
the HP growth was too drastic, and he wanted foes in groups, new foe types per wave, road pathing without rigid lines,
and smooth in-game transitions. His answers: +25% view, fixed zoom, the maps drawn bigger; every in-game screen with a
quick fade and slide; packs of 4-10 from one or two sides; HP about x2.5 over the run; one or two new foe types per
wave in a fixed order; roads strongly preferred, loose spread; all four maps. (Sound and a ChatGPT UI-asset tool are
separate threads.)

- **Zoom:** arena tables `view` (world rect the camera shows, -80,-45 800x450 = zoom 0.8) and `floor_rect` (where the
  floor art and every mask lie). `Balance.VIEW / VIEW_ZOOM / FLOOR_RECT`, `Game.w2h / h2w / world_xform / play_rect`.
  Spawns leave the view's edges. Floors are 1068 x 600 art px (1 px = 0.75 world, the units' pixel size):
  `tools/hibit/scenes/stand_pad.py` pads Hearthwick / Ashen Court / Emberbrook (roads run on, the border gets the
  map's own props); Hollow Hill = `tools/mapmaker/maps/hollow_hill_ls.py` (`MM_ARENA=801,450`), boxed down to the
  same pixel size. The hibit viewer has `--full`; `make_floor.py` / `make_walk.py` take any size (`OFF`, `VIEW`, `CORE`).
- **Waves:** `stand.packs` in the wave tables (`Stand._pack_queue`): per-wave pack sizes, breaks, two-side chance,
  crowns, `unlock` order, HP list (1.4 .. 3.5), boss HP x1.6. Total foe HP over a run is about a fifth of 0.43's.
  `--stand=queues` prints every wave's queue and HP mass.
- **Pathing:** every Last Stand map pathfinds. `<floor>_road.png` makes off-road steps cost `offroad` (2.6);
  `loose` (9 world units) gives each foe its own side of the road (`Enemy.path_off`) plus a slow sway.
- **Transitions:** `Hud._screen_key` / `_update_transition`: 0.25 s fade from dark (0.35 for pause / draft) and a
  10 px slide for panels. A cleared wave holds 1.3 s on the field (`phase "cleared"`) so the trophy banner shows.

## Last Stand waves and tower fun (0.43)

jan (2026-12-15): Last Stand towers "don't feel strong, they shoot slow and the enemies always reach the tower", and
"the foes reach the main tower way too easy". He picked 19 of 28 ideas on the pick page
(https://claude.ai/artifact/RhaLBTaCef1rMH4w7zabCf: A1-A3, B1-B2, C1-C4, D1-D2, E1-E5, F1-F3) and asked for a wave rework.
From now on only Last Stand matters unless he says otherwise. jan tests the feel himself; bots only check that it runs.

- **Waves instead of levels** (`stand.waves` in the 4 arena tables): 10 waves of 45 s, random foes from random sides,
  budget x2.0, difficulty `minute_per_wave` 1.7 of the old ramp per wave, bosses on waves 5 and 10 (Breaker groups).
  A won wave = a trophy; a lost wave (keep at 0) ends the wave, the keep refills and the run goes on. The score is
  trophies / 10, 10/10 = victory, no Endless. Keep 250 HP, refilled before every wave. Stragglers flee 15 s after the wave
  time. XP and levels are off. Gold: kills (x0.2) + 40 + 8 per wave (+ boss gold), half on a lost wave.
- **Shop after every wave:** reroll 5 g flat, +2 per roll after 15 rerolls (jan: "like Oaken Tower"), reset per shop.
  Freeze ONE card at any time for free (right-click, its lock or F); it stays in the next shop. Wrecks are repaired for
  free. Mend and the whole-shop freeze are gone in this mode.
- **Tower fun** (`scripts/tower_fun.gd`, numbers `towers.tres` -> `last_stand`): faster attacks per kind, per-wave damage
  growth (+20% per wave-equivalent), every 4th shot heavy (x2.5, ring, shake), hits shove foes back (bosses and flyers
  immune), x1.6 damage to foes biting that tower, specials 30% shorter cooldown with hit-stop / flash / shake and a charge
  tick, level-3 specials add an ultimate, veteran ranks at 25 / 75 / 200 kills (+10% dmg and rate each, chevrons),
  random traits on L2/L3 shop towers (Twin, Swift, Keen, Restless, Heavy, Far-sighted, Thorned, Stout, Hungry, Lucky;
  merges keep the best one).
- **Weak tower fixes:** the lens centre re-arms C.D.S. traps and throws land in front; the Winch picks the strongest
  ground foe, tethers harder and drags it back; the Bell pulse deals damage and marks foes to take +50% from others;
  the Spore Still ticks harder and favours the front; the Mortar stomps foes on top of it.
- **Lens feel:** hits squash foes and spray sparks, kills hit-stop, a tick combo raises the pitch and makes the rim glow.

## Emberbrook, pathfinding and walls (0.42)

jan (2026-12-15) had ChatGPT make a second hi-bit map (Emberbrook), 15 foes for it, 33 Last Stand card icons and a
placeholder wall set (Claude-Handoff), and asked to add it all to Last Stand: bosses at Breaker size, my lane-fixed
version of the map as it is, ChatGPT's foe models as they are, and new Last Stand rules for every foe
(rules doc https://claude.ai/artifact/3miPeewN87n3geDcBw1JoX, approved as written). His brainstorm: foes that find a
path over the terrain (not through water, over bridges), towers that "block" only by being attacked, and walls.

- **Map:** `tools/hibit/scenes/emberbrook_ls.py` (keep on the game's keep spot, 14 lane-blocking trees cut), baked by
  `scenes/ember_floor.py` + `stand/make_floor.py` + `stand/make_walk.py` into `art/floors/ember_*` and `ember_walk.png`.
- **Pathfinding** (`scripts/stand_path.gd`, maps with `stand.pathfind`): ground foes follow a flow field from the keep over
  the walk mask (6-unit cells, no corner cutting, smooth look-ahead). Radial lanes only pick the spawn points
  (`lane_ok` = edge points with a way in). Pull-backs go back up the field. Towers still are not obstacles.
- **Walls** (`scripts/stand_walls.gd`, `stand.walls`): segments on an 18-unit grid round the keep, joined to their 4
  neighbours (ChatGPT's Vesper slate set, `art/walls/`, swappable by `look`). 15 gold each, 12 a shop, this shop's
  refund in full, older ones half by health. W or the wall button in the placement view; drag to build, right-drag to
  take down. A wall cell costs its health to cross, so a sealed keep makes foes bash the weakest wall
  (cracked at 50%, broken at 15%, rubble at 0). Saved with the run.
- **Foes** (`tools/hibit/ember_anim.py` rigs + `build_stand.py`; rules `scripts/ember_foes.gd`, `ls_rule` in enemies.tres):
  Burrling, Chestnut Pilgrim, Bell Hare, Hollow Stag, Tea Sentinel, Granary Ox, Rain Caller, Gourd Monk, Pastepot,
  Needlewing, Cloud Carp, Mirror Adept, Walking Shrine; bosses The Bell Below (chapter 2) and Abbess of the Veil
  (chapter 3) at x2 model size. Chapter 1 ends with a crowned Granary Ox. Wave table `data/waves_ember.tres`.
- **Card icons:** `art/ui/ls_icons/` (33 icons, one per Last Stand card), drawn by `StandShop.card_icon`.

## Last Stand only, with the hi-bit art (0.41)

jan (2026-12-14) approved the Eastward-style "hi-bit" art with a Hades tone (page https://claude.ai/artifact/99oS8RYiTjRo6rLMWfhyrR:
new designs, smooth walk + attack animations, the 8 redesigned foes, Hearthwick and Ashen Court) and asked to put it
into Last Stand first, as a build that offers only Last Stand.

- **Title:** `maps.tres` -> `stand_only` (Balance.STAND_ONLY): Continue (stand save) / Last Stand / Settings / Quit.
  Normal's code is untouched and its suites still run (`--test=standonly` checks the menu).
- **Art** (`tools/hibit/build_stand.py`, `stand_towers.py`, then `tools/art_b/install_game.py`): foes `<key>_dk` with 8-frame
  walks and 6 attack frames (`Enemy` plays them on `attack_anim`), runners `<runner>_ls` (9 views, a still pose and the
  attack when the keep shot fires), towers L1 / L2 / L3 (`_dk`, `_0_1_dk`, `_0_2_dk`: crenels, house banners, gold, one part
  per merge name), the tall keep. Atlases carry `texel` 0.75 (Art reads it per key), `fps_k` and `atk`.
- **Maps:** Hearthwick and Ashen Court, baked from the mock-up scenes (`tools/hibit/scenes/stand_floor.py`, Godot viewer,
  `tools/hibit/stand/make_floor.py`). Props are in the floor, so `stand.lane_ok` keeps only the radial lanes that pass
  no big prop (`Balance.stand_lane_at` finds a lane by angle). Hollow Hill stays as the third map.

## Last Stand rework: levels, the Iron Vault and merging (0.40)

jan asked (2026-12-13) for a new Last Stand flow: every kill counts toward a level, a level-up opens a full-screen shop
(towers and cards, each priced, rerolls with a rising price), and towers merge 3 into 1 instead of buying upgrades, with
a path of their own in this mode. Two rounds of questions and a concept page
(https://claude.ai/artifact/7xCFc125ANFvFbkTup3s7r) came first; jan took all of my round-2 picks (look C "Iron Vault")
and asked for far less text and more pixel art in the shop.

- **Levels** (`Stand.gain_xp`): a kill gives its threat cost as XP (crowned x3, boss foes +30). Needs come from
  `stand.levels.xp` (fast early, slower later, then x1.08 per level). The runner's turret gains 6% per level.
- **Level-up:** a ring, "LEVEL n", then every foe slides back to its lane start (0.75 s) and the shop opens. The clock
  and spawns stop while the shop or the placement view is open (`Stand.phase`, `update_intermission`). A boss rout gives
  XP and gold; a chapter clear only opens the shop when a level is due. The run starts in the shop at level 1 (no draft).
- **The Iron Vault** (`scripts/stand_shop.gd`, art `tools/ui_art/make_vault.py` -> `art/ui/vault/`): towers left, cards
  right, 3 each. Rerolls: free, then 10, 20, 35, 55, 80, 110 and x1.3 after, reset every shop. Freeze keeps the whole
  shop for the next one, ready once every 3 shops (three lamps). Tower price 60 flat, L2 offers from level 6 (x3.3).
  Card prices by rarity 60 / 110 / 180, +8% per Last Stand card owned; rarity odds shift with the level. Lens levels and
  Mend sit under the shop. Hardly any text: icons, prices, sockets and lamps show the rules.
- **Merging:** 3 copies of a kind at the same level (bench or field) merge at once; the field tower keeps its spot.
  Each kind has its own L2 / L3 recipe built from its normal upgrade tiers (`stand.merge.recipes`), plus damage, health
  and special-power multipliers per level. The old upgrade buttons are gone in this mode.
- **Bench and placement:** bought towers go to the bench (no limit); the placement view after the shop lets you drag
  towers between bench and field (6 on the field), rebuild or clear wrecks and sell (bench full price, field half).
- **Balance:** merged towers made the old numbers far too easy. More foes (threat budget 2 -> 7 per s over the run),
  tougher foes (hp x7.9 by minute 12), kill gold 0.34 x base value, level needs raised to match. Five rounds of 4 bot
  runs; the last: 3 of 4 won (one with skill 0.35), Chuddy (skill 0.7) fell at 11:36.
- **Title button:** the Last Stand button got its own pixel art. jan picked look C "Blood Seal" of three
  (https://claude.ai/artifact/FHWKjVZUCzdK2kCv6haJBA): a red wax seal of the keep over the wooden board, a red band and two
  short chains; the seal pulses when selected. `tools/ui_art/make_stand_button.py` -> `art/ui/stand_btn/`.
- Normal: unchanged, all 55 suites pass, benchmark checksum 1387510579.

## Last Stand, a tower-survival mode (0.39)

jan asked (2026-12-13) for a new mode inspired by arena-survival games (not their card packs): a big tower in the
middle with the runner on top, foes from every side, and a damage circle on the cursor. Three rounds of questions and a
concept page with mock-ups (https://claude.ai/artifact/VNag5WQiQHspjULWqrTv1j) came first; jan asked for it to look
"way more dark fantasy", picked look A "Black Keep" (with a round platform that matches its perspective), new dark foe
art, towers a little more on theme, darker music and an iron / dark-red HUD, then approved the build.

- **Flow:** title **Last Stand** -> its own page (Continue / New stand) -> its own map select (Hollow Hill) -> runner
  select (shows the keep shot and lens passive). Own save `user://stand_save.json` (`SaveGame.path(1)`). Maps with
  `mode: "stand"` in maps.tres are only listed there (`Balance.STAND_MAPS`); `Balance.MODE` says which mode is loaded.
- **Run:** 3 chapters of 4 minutes (one "wave" each for the wave machinery). The spawner never pauses: a threat budget
  (`waves_stand.tres` -> `stand.budget`) buys formations (pack, wedge, line, pincer, swarm, siege, hunters, shieldwall,
  tollers, rally, weavers, kiln, brood, ambush opposite the lens from minute 9) on 64 radial lanes
  (`Balance.stand_lanes`), foe health follows `hp_ramp`. 24 s before each boss a ring closes from 8 sides, then the boss
  group (crowned pack / The Breaker / The Breaker behind a crowned shieldwall). Killing every `chief` routs the rest and
  wins the chapter; past 4:00 the clock runs into overtime. Draft, then the shop. Endless after the win loops
  `endless_bosses`.
- **Lens** (`scripts/stand.gd`): radius 30, 4 ticks/s, 12 damage, 5% crits x2.5 (big yellow number + 30 ms hit-stop),
  hits flyers, armour counts at half (`cursor.armor_mult`). The lens centre fires READY zones and stamps kegs.
  Shop levels: damage +25%, radius +4, tick rate +12%, crit +5%, no caps. Credited to the new **Lens** damage row.
- **Runner:** stands on the keep, can't be hit, shoots with a hidden tower of its own kind (`Stand.turret`,
  `turret_per_chapter`), plus a lens passive per runner (`arena_stand.tres` -> `stand.runners`). Lamplighter, Rook and
  Latch, whose towers deal little damage, get a 25% stronger lens.
- **Towers:** free placement, built / moved only in the shop, at most 6 (wrecks count), 3 random kinds on sale per shop
  (the runner's own in the first). Towers have health (`stand.tower_hp`, grows per tier and per chapter); ground foes
  attack the towers in their way first (heavies and kilnbacks x2), flyers ignore them. A broken tower becomes a wreck:
  click to rebuild for 50% of what it cost (upgrades kept), right-click to clear it.
- **Keep:** 420 health, takes 60% of the core damage, core reflect kept, mends 20% after each chapter, more for gold.
- **Cards:** 33 `ls_*` cards (`mode: "stand"`) in four new sets Lens, Wake, Rampart, Hoard plus Greentext jokes;
  Normal drafts never show them and Last Stand drafts show only them.
- **Look:** Hollow Hill floor from the map maker (dead trees, graves, braziers, banners: `tools/mapmaker/props_dark.py`),
  the Black Keep model and dark foe / tower atlases (`tools/art_b/dark_stand.py` -> `<key>_dk` atlases, picked through
  `Enemy.look()` and `Tower.look_key()` only in this mode), fog banks and embers, the `iron` Ornate palette, new loops
  `stand` and `stand_boss` (`tools/audio/music.py`).
- **Balance:** bot runs (`--stand=bot`, cursor AI with reaction delay and capped speed): at skill 0.7, 7 of 8 runners won
  their seed (the loss came at minute 11.6); at skill 0.35, 2 of 3 fell in chapter 3. After a last small raise of the
  late budget one check run (Warden, seed 5) won with the keep at full health. Normal is untouched: every `--test=`
  suite passes and the benchmark checksum is still 1387510579.
- Tests: `--stand=test` (29 checks), `--stand=bot`, `--stand=shots` / `--stand=menushots` (under a display).

## Smooth 360° movement and new coins (0.38)

jan asked (2026-12-08) for "smooth 360 movement", saw a preview (side-by-side GIF + an exe with an old/new switch) and
approved it, then asked for a coin rework and picked look D "Nuggets and bars" from four
(https://claude.ai/artifact/Bazg7V2T7Gu634J8GCx6LJ).

- **Steering:** on the ground the heading turns toward the input at `player.steer_turn` (15 rad/s) while the speed eases
  to the target (`Player._ground_move`), so a 90° keyboard turn is a ~0.1 s curve with no speed dip. Past
  `steer_reverse_angle` (140°) the runner still plants and pushes off; below `steer_min_speed` it starts like before.
  `smooth_move` turns it off. Numbers in every arena table. Air control, hops, dashes and cliffs are unchanged.
- **Analog:** the stick's angle and strength were already read with `Input.get_vector`; now steering keeps the exact
  angle (no pull toward 8 directions) and a half tilt walks at half speed (`--test=move360`).
- **16 runner views:** the runner atlases have 9 rendered views (s, sse, se, ese, e, ene, ne, nne, n; the west half is
  mirrored), `build_game.py` `RDIRS`; `Player.look_sectors()` = `player.look_sectors` (16). `Art.facing_dir` now picks the
  view with the nearest yaw from whatever views an atlas has (foes keep 5, flyers 3). Rook's idle atlas too.
- **Coins:** `tools/art_b/coins.py` (4 looks, `PICK = 'ingot'`) renders `art/hd2/coin_0..2` (8 sway frames each) through
  `build_game.py`; `Coins.tier_of` picks the tier (under 4 / 4-9 / 10+). The purse and flying coins in the HUD use the
  nugget. Looks only.
- Seeded bot runs keep the classic movement, so the benchmark checksum is unchanged (1387510579, same as 0.37).
- New suites: `--test=move360`; `--test=move360shots` / `--test=coinshots` (under a display, `--shots=DIR`) make the
  preview pictures.

## Target modes and hopping over towers (0.37)

jan asked (2026-12-08) for a First / Strongest / Grouped toggle on every tower that can target, and for the runner to
be able to jump over towers.

- **Target modes:** Ballista, Mortar, Coil, Prism Relay, Spore Still and Kite Winch have a per-tower mode. First = the
  foe furthest along its lane (flyers and chasers by how close they are to the core, foes at the core first),
  Strongest = most HP, Grouped = most foes within `targeting.group_radius` (28 px). The Mortar's Grouped is its old
  pick (most foes in one blast, lane groups preferred); the Spore Still's Grouped is its old pick (busiest spot not yet in
  one of its clouds). Upgrades that choose targets still go first (Tracer Run paint, Long Sight flyers, Kite Winch flyers).
  The Bell and the C.D.S. do not target and have no mode.
- **Defaults** (`towers.tres` -> `targeting.default`): First for Ballista, Coil, Prism, Winch; Grouped for Mortar and
  Spore Still. Ballista, Mortar, Prism and Spore start with exactly their old pick. **Coil and Kite Winch change:** they used
  to take the nearest foe and now take the leading one on First, so the benchmark checksum changes on purpose.
- **UI:** a target button sits right of the three upgrade cards (they are 16 px narrower for it) and shows the key and
  the mode; hovering explains the three modes. B (rebindable) or the left trigger switches the selected tower; a
  "Target: ..." label pops over the tower. Saved per tower (`tm`), older saves load the defaults.
- **Hops clear towers:** while airborne the runner is not pushed out of towers (`Player._resolve_collisions(skip_towers)`).
  A hop that would come down on a roof glides on at `player.hop_roof_lift` height for up to `player.hop_tower_hang`
  (0.25 s) until it is clear; hopping in place on a roof edge lands beside the tower. Walking, ground dashes and the
  core still block, so tower placement still shapes the route. Bots keep their classic (no-hop) movement.
- Checks: `--test=targeting` (new) and 5 new `--test=hop` checks.

## Third upgrade paths and stronger towers (0.36)

jan asked for a third upgrade line on every tower and for towers to be stronger overall, because late elites were
bullet sponges. Bot data showed late elites with 9.5k-19k HP living 40-60 s, with about half the damage fired at them
lost to flat armour and the counter-crown. jan picked on https://claude.ai/artifact/SzrbgA37r7AZJMRt78JzUj:

- **Global:** every tower hit deals +20% (`economy.tower_damage_mult` 1.2) and a counter-crowned elite takes 0.8 of its
  tower's damage instead of 0.6. Smart bots (seeds 1-2) went from losing on waves 9-12 to wave 15 / victory.
- **Rule:** each tower uses two of its three paths, one up to tier 3 and the other up to tier 1. Path 3 is bought with
  T (pad: right stick click while a tower is selected). The panel shows three rows; the locked one says why.
- **Ballista, Spotter:** Fresh Quiver (leaving the zone: +50% fire rate for 5 s), Tracer Run (the dash paints foes for 6 s:
  every Ballista shoots them first for +40%), Crossfire (the special makes every other Ballista fire a 3-bolt volley).
- **Bell, Knell:** Iron Clapper (pulses deal 10, through armour), Death Knell (pulses take 3% of an elite's max HP, 1% of
  the boss's; weak foes under 15% are finished), Requiem (the special strikes every foe in the ring for 150).
- **Mortar, Siege Gun:** Heavy Shells (+60% shell damage, 20% smaller blast), Shaped Charge (shells ignore armour, +50% on
  heavies, elites and the boss), Bunker Buster (the special opens with a 900 shell on the toughest foe: x2 on elites and
  the boss, 1.5 s stun).
- **Coil, Overvolt:** High Voltage (+35% shocks), Arc Welder (each shock melts 1 armour for 4 s, up to 10), Thunderhead
  (the special first strikes the toughest foe in 220 px for 10% of its max HP, 3% on the boss).
- **C.D.S., Iron Cages:** Bear Traps (traps ignore armour, x2 on big foes), Lockdown (the first trap an elite steps on holds
  it for 1.2 s, the boss 0.4 s), Iron Maiden (the special stands a maiden on the lane: the first elite to reach it takes
  1200 + 6% of its max HP).
- **Prism Relay, Lattice:** Linked Lenses (Prisms within 110 px share the highest charge), Sun Shard (a zone visit fully
  charges the beam), Light Wall (the special lays a burning, slowing wall across the lane ahead of the leading foe).
- **Spore Still, Fairy Ring:** Trodden Caps (walking into a cloud bursts it for 30), Footprints (after a zone visit,
  running the lane leaves small clouds for 4 s), Fairy Ring (Full Bloom also grows 6 clouds on the busiest lane stretch).
- **Kite Winch, Kite Corps:** Line Cutter (dashing through a line snaps it: 80 damage, 1 s stun, fresh line at once),
  Quick Reel (a zone visit: +40% reel rate for 6 s), Kite Swarm (the special sends 3 kites that tether, slow and hurt more foes).
- 16 new tower looks (stage I / II of every third path), shown to jan first.
- Saves keep the third path (`c`; older saves load with 0). New suite `--test=paths36`.

## Runner movement (0.36, made 2026-12-05)

- Space or controller A jumps. Timed hops build more speed than holding the jump button. Air strafing trades speed for tighter turns, and walking or hitting an obstacle sheds momentum.
- Shift or controller B, X or right trigger activates each runner's dash or kit action. Dashes retain speed on exit, and a jump can end a ground dash early.
- Hopping runners still activate tower zones and can vault up cliff faces. Sapper kegs are stamped on ground contact.
- All eight runners turn through intermediate views, including in their dash. Hops have a short sprite lift, a soft landing and speed afterimages.

## Pixel-art menus: title, map select, runner select (0.35)

jan asked for the start menu, the map select and the runner select to "actually look good", with pixel-art UI elements
and a pixel-art title instead of a font. Three looks were shown on a pick page
(https://claude.ai/artifact/CVX2hBPUijXiXX2pgfaWMW); jan picked **B "Trail sign"** and had the towers taken out of the
background.

- **Logo:** "CHUD-RUN" is hand-built pixel lettering (8x10-cell glyphs at 4 px, banded orange face, bevel, 4 px depth,
  cream rim, a slant), with speed lines, a dashed chalk trail and dust puffs. It bobs gently on the title.
- **Background:** a painted pixel scene instead of the dimmed map: a dim late-afternoon sky with sun and drifting
  clouds, two mountain ranges, buttes, a canyon valley with shrubs and cacti, the lane winding up to a mesa, lamp
  posts, and a rock ledge on each side where the eight runners idle. No towers and no core crystal (jan, round 2).
  The map select, runner select and the title's settings show the same scene, darkened.
- **UI kit (pixel art, 1 art px = 1 screen px at 640x360):** round 2 (jan: "too bright, not detailed enough") made it
  darker and more detailed (`tools/ui_art/trail2.py`): dark boards in carved timber frames with iron corner plates and
  brass rivets, dark plank buttons with iron end bands (warm lit boards when selected), a stitched red ribbon header, sunken picture frames, nameplates, key caps, difficulty gems.
  All 9-slices (tiled), drawn by `tools/ui_art/make_ui.py` into `art/ui/trail/`; `scripts/ui_kit.gd` (UiKit) draws them.
- **Title:** each entry is its own button (Continue shows the save under its label), arrow markers on the selected one,
  the runners on the ledges, key-cap hints (Up / Down, Enter / A).
- **Map select:** framed map pictures, difficulty as 1-4 gems on a plate, best wave, one square per runner who cleared
  the map, a details panel with the map's name, gems and tier.
- **Runner select:** portraits on a small stage tinted in the runner's colour, the selected card lifts, kit and own
  cards in the plank panel, key-cap hints.
- **Controls screen:** two columns (the single list ran off the bottom of the screen, hiding *Reset keys* and *Back*).
- Navigation is unchanged (4 cards per row, same keys and controller buttons). `--test=titleshots` now also checks the
  art loads and the cards / buttons fit, and takes pictures of the title's settings and controls.
- The in-game HUD and pause menu stay Gilded. `--ui-skin=` and `make_ui.py --all` keep the two looks jan did not pick
  (gilded, crystal) reproducible for comparison; only `trail` ships.

## Tower-gated drafts and 24 new tower augments (0.34)

jan asked that tower augments only show up for towers you have built, and for more augments for the newer towers
(pick page https://claude.ai/artifact/9dXpRVYPdmgxVNLGqNFazt; jan took all 24). 189 augments.

- **Gated drafts.** A card with a `tower` joins drafts once a tower of that kind was placed this run (`Game.built_kinds`,
  saved; selling does not lock it again). The runner's own tower counts from the start, so the start draft can show its
  cards. `needs` (all listed towers) / `needs_any` in augments.tres for combo cards: Static Cling needs a Ballista too,
  Afterglow a Bell or a Coil, Kite in a Storm a Coil, Shell Game a Mortar. Placing the first tower of a kind says
  "<TOWER> AUGMENTS UNLOCKED (n)". Old saves count the towers on the field. `--test=gating`.
- **Prism Relay:** Relay Chain (a Refraction through another Prism fires it too), Sun Dial (running in range: x2 charge,
  no charge loss on retarget), Burning Glass (Refraction scorches its line 4 s, 20/s), Focal Point (two Prisms on one
  foe: x2 charge, +25%), Polished Lens (+20% range, +15% beam), Prism Break (mythic: a full-beam kill opens 2 extra
  full-charge beams for 3 s).
- **Spore Still:** Spore Trail (after Full Bloom the lane you run sprouts up to 6 clouds), Chain Bloom (a burst sets off
  other stills' clouds at 70%, their cooldown stays), Spore Pods (deaths in clouds drop pods; run over one: nearest still
  -2 s), Hay Fever (clouds hurt flyers at 50%), Overgrowth (+25% cloud life, +1 cloud), Carrier (mythic: bloom survivors
  carry spores 4 s that hurt foes beside them).
- **Kite Winch:** Cutting Line (ground foes crossing a held tether take 15, once per line), Zip Line (mythic: dash into a
  Winch zone while it holds a line and ride it to the foe: 60 damage + grounded), Kite in a Storm (Coil +40% on tethered
  foes, the shock runs down the line at 50%), Sky Anchor (mythic: reeled flyers stay down all wave), Spool Back
  (tethered kill: Winch -2 s), Strong Twine (+2 s tethers, +30%).
- **C.D.S.:** Trap Line (Tripwire also wires neighbouring armed traps up to 90 px apart), Decoy Cage (hunters go for
  spent cages near them), Hair Trigger (re-arming snaps for x3 trap damage within 20 px), Shell Game (Mortar blasts
  re-arm spent cages), Bulk Order (+2 traps), Cage Fight (mythic: two held foes within 40 px take x2).
- Logic in `scripts/aug34.gd` (`Game.a34`), numbers in augments.tres. Full Bloom is split into `_spore_burst` (same
  order of hits). Benchmark checksum unchanged against 0.33 (1113549139). `--test=augments34` checks every card.

## Core hits hurt the attacker (0.33b)

jan: "when an enemy reaches the core, each hit it gets on the core it takes the same dmg".
- A foe that attacks the core takes back exactly the core damage it deals (shield-absorbed hits count too).
  It is paid as one armour-piercing hit every 0.5 s (so the 1-damage minimum per hit never inflates it),
  with a small core-blue damage number. A foe that dies to it is a normal kill (gold, on-kill effects).
- Numbers in `enemies.tres` -> `core_reflect` (`mult` 1.0, `every` 0.5). Darters still burst once and die.
- The damage breakdown shows it as its own "Core" row. New check `--test=reflect`.
- Gameplay change: the benchmark checksum changes on purpose.

## The first four runners wear their towers (0.33)

jan asked for the original runners to carry a visible part of their tower and for more uniform colours (pick page
https://claude.ai/artifact/L7Sw6BjUM6WYqgkwrKxS1C, 3 looks each). Looks only: kits, hearts, speed unchanged.
Models in `tools/art_b/models8.py` (all 12 looks kept there), `build_game.py` WALKERS use jan's picks.

- **Chuddy** (Ballista) A "Bolt beanie": a bolt rammed through his beanie, quiver of bolts on his back.
- **Kestrel** (Coil) B "Coil pack": a copper-wound column with the glowing orb on her back.
- **Lamplighter** (Bell) B "Bell staff": the lantern is now a bronze bell under a little blue roof, glowing inside.
- **Warden** (Mortar) A "Mortar helm": his helm is a squat mortar barrel with brass bands and a puff of smoke.
- Shared runner palette (from the 0.32 four): void face, grey-plum trousers and boots, tan gloves, one gold trim,
  then one main colour per runner + a tower accent. Chuddy crimson, Kestrel copper (was teal: Rook's), Lamplighter
  bell blue (was purple: Vesper's), Warden iron and slate. Select-card colours in `characters.tres` follow.
- Walk, dash and cliff strips re-rendered for the four.

## Four tower runners and a map select (0.32)

ChatGPT's runner workshop (Vesper, Bracken, Rook, Latch), finished with jan: three kit fixes and four rounds of art
(preview page https://claude.ai/artifact/HPvmrmkD7Zb6AHdVfANRBx). Art in `tools/art_b/models7.py` (rendered 1.2x
bigger than ChatGPT's models so they match the first four runners).

- **Vesper** (Prism Relay, 4 hearts, +5% speed; prism hood, robe with a gold hem, crystal shoes).
  Afterglow: a Prism beam that switches targets leaves a burning line for 2 s. Laser Jump (dash): dashing through a
  Prism beam bursts a ring of light where you cross it. Light Show (jan's fix, was a 360 sweep round the tower): every
  Refraction also fires a second beam along your last dash for 8 s.
- **Bracken** (Spore Still, 5 hearts; half the height of the others, mossy belly, glowing pouches). Popcorn: ground foes
  that die in a spore cloud burst and hurt foes nearby (bursts chain, capped per frame). Toadstool Toss replaces the
  dash: a mushroom bounces 3 times up the lane, a Spore Still cloud on each bounce; with no Still in reach it slows
  foes instead (jan's fix). Backblast: Full Bloom blows the survivors back up the lane (the Breaker half as far).
- **Rook** (Kite Winch, 4 hearts, +12% speed): hovers low while moving (the lift is drawn in code, so take-off and
  landing are smooth), lands when idle, leans into a hover dash; flies a kite on a line. Low Hook (jan's fix): every
  Winch holds one extra line, always on a ground foe. Springboard (dash): dash into a foe to bounce over it and get
  your dash back (every 3 s). Bowling Drop: Reel In skids its targets back down the lane, knocking down foes they hit.
- **Latch** (C.D.S., 6 hearts; padlock head, iron boots). Easy Pickings: a foe caught by a cage takes double damage
  from the next tower hit. Repo Run (dash): dash through a spent cage to carry it; it lands re-armed on the lane where
  you stop. Return to Sender: Tripwire sends snared foes back to the last armed cage they passed (once per cast, not
  the Breaker).
- **16 own cards** (4 per new runner, 165 augments): Long Exposure, Wide Aperture, Slow Burn, Mirror Step; Deep
  Pockets, Springy Cap, Puffball, Gale Bloom; Updraft, Heavy Ball, Steel Line, Two Hooks; Sticky Fingers, Long Leash,
  Cheap Shot, Open House. New kit numbers: `laser_jump_refund`, `bloom_stun_s`, `low_hook_lines`, `pickings_hits`.
- **Map select** (jan: "like bloons td6", our own look): *New run* opens a 4x2 grid of map cards (floor picture with
  roads, entrances and core; difficulty tier from `data/maps.tres` `tier`; best wave reached; a pip per runner who
  cleared Normal there, kept in `settings.cfg` `[play] records`), the selected map's description below. Enter goes on
  to the runner select; Esc there goes back to the maps. The title lost its map row and map preview.
- **Runner select:** two rows of four compact cards and a detail panel with the kit lines and the runner's own cards.
- `--test=runners32` (all 12 kit parts, the 16 cards); menus, qol, maps, augments3 and titleshots follow the new flow.
- Smart bot, layout A seed 1, each runner's tower first in `--kinds`, start card fixed to Lane Watch (`--augment=`):
  Rook lost on wave 10 (15 in a run where Lane Watch came up by chance; wave 9 on jan's PC), Vesper 12, Bracken 10, Latch 9. With a random start card Vesper, Bracken and Latch drew Long
  Echo / Iron Shins and fell on wave 5 (no Bell on the field), so the start card matters more than the runner. The bot
  never uses Toadstool Toss aiming, Repo Run or Laser Jump on purpose; no balance change made.

## ChatGPT's twist maps: Tidemill Floodway and Waystone Divide (0.31)

Batch 3 of the ChatGPT pack, maps 2 and 3 (jan's go). Built from ChatGPT's specs with our map maker
(`tools/mapmaker/maps/tidemill_floodway*.py`, `waystone_divide.py`).

- **Tidemill Floodway** (`tide`): one raised causeway between two low shelves. One shelf is always flooded
  (floors `tide_w` / `tide_e`, saturation lowered to 0.6 to keep the water muted; lane end moved to reach the core).
  Halfway through every wave (`floodway.swap_at`) the gates swap, with a 6 s warning: the shelf about to flood
  pulses, a banner names it. Towers on the flooded shelf stop (no attacks, no special, blue tint and FLOODED);
  nothing can be built there. The flooded side is saved. Waves: the Alpha waves at hp x0.95, wave 15 x0.85 more.
- **Waystone Divide** (`waystone`): two roads of 438 px from opposite sides (0 WEST, 1 EAST) that meet at the core.
  During a wave, dash into a waystone to come out at the other: shared 6 s cooldown (a filling ring), the arrival
  stone stays dim until the runner leaves it, and no zone on the skipped route fires. Towers cannot stand on a
  stone. Waves: the Alpha waves, groups WEST / EAST in turns of 12 s on waves 1-7 (staggered), side by side from
  wave 8 (overlapping); hp x0.85, x0.70 from wave 8, wave 15 x0.85 more.
- Cinder Switchyard: wave 15 (the Breaker) hp x0.85 after the PC bot lost there.
- `--test=floodway`, `--test=waystone`; `--test=maps` takes both.
- Smart bot A seed 1, Tidemill: -12 (a KO) and -13 core on waves 1-14, lost to the Breaker and heavies on wave 15 (then eased).
- Smart bot A seed 1, Waystone (the bot never warps): first try at hp x0.78 lost 115 core on wave 10 (a cliff), so
  waves 8-15 went to x0.70; the re-run took no damage on waves 1-10, -8 / -86 / -45 on waves 11-13 (heavies) and fell on wave 15.
  jan's PC bot then lost 137 core on wave 12 (heavies), so waves 10-15 send heavies down one road at a time with one
  crowned heavy fewer, and wave 13 is x0.8: the re-run lost -11 / -14 / 0 / -31 / -29 core on waves 10-14 and fell on wave 15.

## ChatGPT's twist map: Cinder Switchyard (0.30)

Batch 3 of the ChatGPT pack, first map (jan's go). Built from ChatGPT's spec with our map maker
(`tools/mapmaker/maps/cinder_switchyard*.py`, both variants rendered: floors `cinder_n` and `cinder_s`).

- Two roads, NORTH (808 px) and SOUTH (590 px), merge before the core (`arena_cinder.tres`, `lane_names`).
- Signal lever: between waves, click a lever (or stand on it and press Place) to choose the road for the flagged
  reserve packet (`reserve: true` groups in `waves_cinder.tres`, one per wave from wave 2). The floor art swaps
  to show the signalled road (cobbles), the active lever pulses, reserve foes carry an orange pennant. The lever
  is locked during a wave and kept in the save. Towers cannot cover a lever.
- Reserve sent south and stopped before any of it reaches the core: +25 gold +5 per wave at the clear.
- Waves: the Alpha waves (with the 0.28 foes), groups alternating between the roads, hp x0.8 and x0.72 from wave 8.
  Build spots (for the bots) sorted from the merge point outwards.
- `--test=switchyard` (21 checks), `--test=maps` takes two-lane maps; bot flag `--signal=north|south`.
- Smart bot A seed 1 (signal south): no core damage on waves 1-14, lost to the Breaker on wave 15. Earlier runs with
  the first spot order lost on waves 9-11 (the bot's towers stood far from the roads).

## ChatGPT's towers: Prism Relay, Spore Still, Kite Winch (0.29)

Batch 2 of the ChatGPT pack (jan's go, check page https://claude.ai/artifact/G8hA148mquA7ktzGFJVjqq). ChatGPT's
`tower_models.py` came with 4 action frames and no upgrade looks; `tools/art_b/models6.py` keeps its models and adds
the path looks (stage 1 and 2 of both paths), rendered by `build_game.py` as `frames` atlases (`<look>@0-3`).

- **Prism Relay** (`prism`, 115): a beam on the foe furthest along that ticks 4 times a second and charges while it
  stays on one foe (x1 to x3); it hits flyers. Special Refraction: a piercing beam (230 px) down the busiest line.
  Paths Focus (Steady Lens / Burning Focus / Solar Lance) and Split Lens (Split Lens / Twin Prism / Rainbow Fan).
- **Spore Still** (`spore`, 105): seeds clouds under ground foes (up to 4, prefers foes not yet in a cloud) that hurt
  ground foes 14/s. Special Full Bloom: every cloud bursts, older clouds hit harder. Paths Corrosion (Acid Spores /
  Caustic Bloom / Rot Bloom) and Mycelium (Deep Roots / Spreading Mats / Fruiting Body).
- **Kite Winch** (`winch`, 100): tethers the nearest flyer (a ground foe if none) and slows it. Special Reel In:
  tethered flyers are pulled down (`Enemy.grounded_t`: not a flyer for 3 s, so the Mortar and spore clouds reach
  it) and take +40% damage. This answers our flag that Reel In only helped the Mortar. Paths Twin Spool (Twin Spool /
  Steel Line / Storm Reel) and Ground Crew (Stake Down / Pile On / Crash Landing).
- 6 augments (149 in all): Hot Lens, Kaleidoscope, Bloom Season, Thick Fog, Long Line, Kite Fight.
- Build bar: 8 cards (66 px, price on the second line, the short text moved to the tooltip with the controls);
  keys 1-8. The damage breakdown names them Prism Relays / Spore Stills / Kite Winches (`row_name`).
- `fx.beam` (straight fading beams), spore clouds drawn by the arena, tethers and the Prism beam drawn by the tower.
- Tests: `--test=towers28` (49 checks, `--shots=DIR` for pictures). Smart bot: `--autopilot=F` (Core Ring with
  Ballista, Prism, Spore) and `--kinds=` (what the smart bot buys). All headless suites pass.
- Bot tuning: Prism 4 per tick (was 3), a new target keeps 35% of the charge; spore clouds 14/s, bloom 80;
  tether 10/s. Layout F seeds 1-4: lost on waves 14, 7, 13, 10 (Alpha A seed 2: wave 10). Seed 2 dies on wave 7 with
  4 towers; the smart bot rates towers by damage and under-buys the Kite Winch.

## ChatGPT's foes and maps: Kilnback, Standardbearer, Threadkeeper, Tollwing, three new maps (0.28)

jan had ChatGPT use the project's own tools (tools/art_b SDF models, tools/mapmaker specs) to make foes, towers and
maps, and gave the go to add all of it in three batches (check page: https://claude.ai/artifact/G8hA148mquA7ktzGFJVjqq).
This is batch 1: the four foes and the three plain maps. Re-rendering ChatGPT's sources with our tools gave
pixel-identical sprites and build masks.

- **Foes** (`tools/art_b/models5.py`, ChatGPT's models, rendered about 25% bigger and a little brighter so they read
  next to Grunt and Heavy; `kilnback_open`, `tollwing_loaded` and `*_tell` cast atlases picked by `Enemy.look()`):
  - Kilnback: armour 5, slow. At half hp the shell cracks (0.45 s stop), then it runs open at 50 px/s with no armour.
    A killing blow skips the crack.
  - Standardbearer: raises its flag (0.75 s, a growing gold ring) and hastens up to 3 foes ahead on its lane (x1.28 for
    3 s, no stacking, not itself). A stun or hold during the raise breaks it and spends the 6 s cooldown.
  - Threadkeeper: every 125 px of lane it stops (0.7 s) and strings a 38 px tripline off the road, sides alternating,
    at most 2 alive, 4 s each (`Game.triplines`). Walking across one slows the runner by 30% for 1.4 s; a dash cuts it.
    Lines go when their owner dies or the wave ends. Fits the core idea: it bends the route you run.
  - Tollwing: flyer on the lane that grabs loose coins within 24 px (up to 10 gold, the count shows over it). Shot
    down it drops the loot on top of its bounty; at the core the loot is gone (`stats.gold_stolen`).
  - In the waves of every map from wave 4 (exact groups, threat lines on the first meeting).
- **Maps** (`tools/mapmaker/maps/slate_quarry.py`, `frostgate_pass.py`, `ashen_cloister.py`; floors `quarry`, `frost`,
  `cloister`): Slate Quarry (rim road down a ramp into a pit, lane 1,128, Alpha waves x1.05), Frostgate Pass (snowy
  pass, lane 751, Alpha waves x0.88; the snow is the new muted `drift` material instead of near-white snow), Ashen
  Cloister (ruined walls, lane 998, Switchback waves x0.80, lane end moved to 336 so it meets the core).
- Tests: `--test=foes28` (30 checks). Every headless suite passes.
- Smart bots (chuddy, seed 1-2): Slate Quarry A win; Frostgate A seed 1 lost on wave 15, seed 2 won; Ashen Cloister
  A lost on wave 13 (after hp x0.80; losses on 12-13), C lost on wave 15. Switchback C seed 1 (same waves) won.

## Cliff moves: mantle up, scree slide down, ledge-dash vault (0.27)

jan picked three cliff moves (climb, hop down, ledge dash; not vine spots, high-ground bonus or runner flavour) and
then one look each from 11 animated options (pick page https://claude.ai/artifact/G3hibLc9ayHV4aAQCN99VS): Climb B
"jump and mantle", Hop down C "scree slide", Ledge dash B "vault", with the note that the vault must feel like dashing
on flat ground.

- **Climb:** walking north into a cliff face, the runner crouches, leaps, grabs the lip, pulls up and swings a knee
  over (6 frames picked by height; the leap runs a little ahead of the real position). 0.625x speed: 0.30 s per ledge.
- **Scree slide:** walking south off a ledge, the runner skids down on the heels with a dust stream (2 frames), then a
  short skid frame and a dust ring at the bottom. 1.25x speed: 0.15 s per ledge.
- **Vault:** dashing north into a face: hands on the lip, legs through, landing frame on top. Full dash speed; if the
  dash runs out on the face it keeps going to the top (at most one face height longer), unless something blocks it.
- No shadow on a face. Sideways along a face nothing changes. Cliffs never block the runner.
- Art: `tools/art_b/cliffmoves.py` (free poses on the anim rig, the preview frames), `build_game.py` renders
  `<runner>_cliff` strips for all four runners (`art/hd2/`, 12 frames: mantle 0-5, slide 6-8, vault 9-11).
- Map maker: `cliff.png` climb map per floor (`art/floors/canyon_cliff.png`, `cliff_cliff.png`), `Balance.cliff_at`.
- Bots: a vault into a tower right behind the lip kept the dash alive forever (the bot never fired a special again);
  fixed and covered by `--test=cliff`. Smart bot seeds 1-4: Switchback 4/8 wins (0.26: 5/8), Alpha 3/8.

## New maps with a reason for every lane, and a map maker (0.26)

jan asked for both maps to be reworked so the lanes have an in-world reason for their route, Sea of Stars style,
plus a map-making tool. Round 1 concepts: https://claude.ai/artifact/RmnZGKYLtTjxP7LGF7qm7v, Alpha round 2:
https://claude.ai/artifact/PzC3oV6MPEd5F17HNg8XCR. jan's picks: Switchback = Wild Cliffside (lush, wild),
Alpha Map = Red Canyon Oasis.

- **Red Canyon Oasis (Alpha Map):** the road is the floor of a winding canyon cut into red mesas; it opens into a
  basin with a spring, palms and the core on a mossy stone. Towers stand on the canyon floor or on the mesa tops,
  not on the canyon walls or in the spring. Lane 847 (was 832), same shape (in from the west, round, in from the east).
- **Wild Cliffside (Switchback):** three green terraces with mossy rock ledges. The road can only drop a terrace where a
  ledge is broken, so it switches back east, west, east. A stream crosses both upper roads under wooden bridges,
  falls over both ledges and ends in a pond by the core, which stands on a raised mossy stone. Lane 1275 (was 1206).
- **Build mask:** towers cannot stand on water, cliff faces, fields, flower beds or big props (trees, lamps, rocks):
  `Game.placement_block` says "not build ground". The runner still walks anywhere. Pigeons only land on open ground.
- **Map maker** (`tools/mapmaker/`, a dev tool): map specs in Python, tileable style-B terrain materials
  (`tools/art_b/materials.py`), new props (trees, bushes, ferns, palms, cactus, reeds, lilies, pillars, windmill,
  fences, bridge rails, garden lamps...), height with cliff faces / waterfalls / ramps, sun shadows, the Godot lit
  renderer for day and night, the build mask, 14 suggested spots and an `install` step. See README "Map maker".
- The 0.24 floors (Old Town Square `town2_*`, Mountain Pass `pass_*`) and the 0.6.1 `town_*` floor are no longer used.
- Tests: `placement` finds its open ground on the map; `ambience` checks the floor, mask, spots and pigeons; `combo`
  and the Grounded check set their towers directly; `maps` checks the new floor and mask.

## Review picks: smoother difficulty, Coil rework, Overcharge, Bulwark, clearer HUD (0.25)

jan picked 16 of the 34 suggestions from the 0.24 review (pick page https://claude.ai/artifact/TVViYTQuLwGMn44fojnVQZ).

Balance (all numbers in `data/`):
- **Wave 9 wall spread out (#1):** the 0.24 Harder Normal rules no longer all start on wave 9. Extra crowns stay from
  wave 9, the shorter gaps come in steps (waves 9-10 as before 0.24, 11-12 10% shorter, 13-15 25% shorter), and the
  counter-crown starts on wave 12 (was 10).
- **Waves 4-8 harder (#2):** HP x1.5 / 1.75 / 2.0 / 2.35 / 2.75 on the Alpha Map (was 1.35 / 1.55 / 1.75 / 2.1 / 2.5),
  Switchback alike. Waves 1-3 unchanged.
- **Shorter late waves (#6):** waves 12-15 have less HP per foe (Alpha 5.4 / 7.8 / 11 / 15.5, was 7.2 / 10.5 / 15 / 21;
  Switchback 5.4 / 6.5 / 7.9 / 9.4) and 20% more foes in the same time. Endless starts lower and grows its foe count
  faster than its HP (Alpha hp_base 18, hp_growth 0.06, count_growth 0.06, count_cap 2.0).
- **Coil rework (#3):** range and chain start 110 -> 140, basic shock 14.3 -> 19, chain 52 -> 70, Fork jumps to 2 more
  foes, Overload every 3rd shock.
- **Ballista trim (#4):** Heavy Bolts +3 damage (was +4), Twin Rack's second bolt deals 75%.
- **Sanctuary (#5):** heals the core 2 per special (was 4).
- **Overcharge (#7):** a finished tower (3-1 or 1-3) can be Overcharged in the build phase with its maxed path's button:
  +10% damage, attack speed and special power per level; 300 gold, doubling per level. Saved with the run.
- **Bulwark (#23):** new lane foe, jan's look B "Shell Dome". Ballista bolts that hit its shield from the front deal 15%;
  side and back hits, all other towers, Shatter Pulse, stuns, nets and the Harpoon get through. 380 HP, armour 2,
  speed 28. From wave 7 on both maps, a crowned one on wave 13. `--test=bulwark`.

HUD and readability:
- **Ready zones (#14):** the bottom bar shows each tower's icon and a cooldown pie, ready ones first; the ready zone
  nearest the runner gets a white frame, and a soft arrow at the runner's feet points to it (Settings: on / off).
- **Wave progress bar (#15)** under the top bar, with a crown mark for each crowned foe still to beat.
- **Zone states (#21):** a cooling zone fills with a pie in the tower's colour; hold Alt to see all attack ranges.
- **Crowds (#18):** lane foes are drawn up to 3 px to either side of their path (looks only), with a dark contact
  shadow; crowned foes get a bigger outlined crown and a glow in their crown's colour.
- **Kestrel (#34):** her static bar shows as an arc under her feet; standing in a Coil zone shows the chain's reach.
- **Title (#16):** Gilded like the rest of the UI, Jersey 20, the Hunter logos beside the name; Benchmark moved to
  Settings -> Advanced (title only).
- **Known issues (#17):** upgrade name pop-ups stack upwards instead of on top of each other; towers can no longer
  stand on the lamp posts in the floors (three Switchback bot spots moved); the controller A-button issue was already
  gone (dash only works in a wave).

Tools:
- **Smart bot (#9):** `--smart` spends all gold before every wave like a player and re-arms C.D.S. traps;
  `tools/bot_report.py` runs many seeds and layouts at once and sums them up.
- `tools/art_b/install_game.py` keeps the atlases it did not rebuild (only the Bulwark was rendered for 0.25).

## New art: painted 3D-modelled sprites, animations and lit maps (0.24)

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

## Harder Normal waves (0.24)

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

## Profiler, benchmark and smoother Chalk Line volleys (0.23)

- **Profiler (F9):** an overlay with FPS, a frame-time graph (green under 16.7 ms, yellow under 33 ms, red above),
  average / p95 / worst frame time, the 1% low, live counts (foes, bolts, shells, sparks, dust, numbers, decals, chalk
  points, nodes, draw calls) and the milliseconds each game system took in the last 2 seconds.
- **Profiler report (F10):** writes the last 10 seconds (frame times, every system, peak counts, your towers, augments,
  settings, GPU / CPU) to `%APPDATA%\Godot\app_userdata\chud-run\profiler\report_<time>.txt` and copies it to the clipboard,
  so you can paste it straight into a chat. Works any time, also when the overlay is closed.
- **Benchmark (title menu):** a 40 s scripted test of the case that lagged: Chuddy runs a loop through five maxed
  Ballistas (Storm Volley 3 + path 2 tier 1) laying chalk, against a steady stream of tough foes. Phase 1 is towers +
  Chalk Line, phase 2 adds Splinter Bolts, Hail of Bolts and Thick Chalk. V-sync is off while it runs; the last
  10 s of each phase are measured. The result shows on screen, is saved as `benchmark_<time>.txt` next to the reports
  and copied to the clipboard. It never touches your saved run. From a shell: `chud-run.exe -- --bench`.
- **The lag fix:** every bolt tested every chalk point every frame, and read the chalk width (which walks your augment
  list) once per point. With 150+ bolts and a long trail that took up to 15 ms a frame. Bolts now test only the chalk
  in the grid cells around them, and read the width once. Bolts also stop redrawing themselves after they leave the
  muzzle. Gameplay is unchanged: the seeded benchmark replays to the same state, frame for frame.
- Benchmark on the dev PC (Ryzen 7 5700X, RX 9060 XT, window 1708x960), phase 2: 1% low 30 -> about 100 fps,
  worst frame 38-42 ms -> 13-15 ms, average 128 -> 187 fps.

## 23 new augments, 2 rerolls, drafts every second wave, Freeze (0.20)

- **143 augments.** The 23 from Augment Workshop 2 fill the parts of the game that had none: the C.D.S. (Spring Steel,
  Long Reach, Trapper's Stride, Cage Fee, Snare Drum, Spring Cleaning), the Bell's Ward path (Choir Practice, Bare
  Steel, Vigil), Mortar Firebed / Flak (Napalm, Flak Screen), Storm Cloak (Faraday Suit), Coil + Ballista (Static
  Cling), stuns and holds (Kick 'Em While Down), the crosspath rule (Cross-Training: 3-2 and 2-3 builds), tier 3
  (Masterwork), unupgraded towers (Proving Ground), the tower cap (Full Roster, Mixed Bag, Franchise), Endless
  (Overtime, only offered once the run is in Endless), Glimmers (Afterglow) and Sapper kegs (Keg Stand).
- **Drafts:** 2 rerolls per card, a draft after every second wave, and a Freeze button under every card.

## Max 5 towers per type (0.20)

- **At most 5 towers of each type** stand on the field at once (`economy.max_per_kind` in `data/towers.tres`).
  Each build card shows how many you have, e.g. "3/5" on the icon. A full type greys out and says FULL 5/5, the
  placement preview says "can't build: max 5 Ballista", and buying a 6th is refused without taking gold.
  Selling one frees the slot; moving and swapping towers do not change the count. Layaway cannot buy past the cap.
- No augment builds, copies or changes towers, so the cap has no exceptions. Saves from before 0.20 with more
  than 5 of a type still load as they were; you just cannot add more of that type.

## Harder Normal, Endless and the damage breakdown (0.19)

- **Normal is 15 waves on both maps.** Waves 1-3 stay gentle, then the pressure climbs every wave (no single
  cliff; 0.17 often died on wave 4). Each wave has one main threat, written in the wave preview before you start
  it, e.g. "Sappers plant kegs beside your towers ... a tight loop has to leave its route". Waves mix frontline
  foes, Menders, fast flyers and Hunters; some pull a compact loop off its route (kegs, Glimmers that fade unless
  you are near), others split the lane so a spread layout must pick which tower to reach first.
  Elites are tougher (×4 HP, +3 armour). Alpha ends with The Breaker on wave 15; Switchback ends with
  The Long Night (crowned columns, no boss).
- **Endless.** Every run starts in Normal. Winning shows the summary with **Continue to Endless** (Enter) or
  **End Run** (Esc, press twice). Endless keeps towers, upgrades, augments, gold and core HP, and builds new waves
  without end: themes rotate in a shuffled order, crowned waves come every few waves, the Breaker returns every
  5 Endless waves on the Alpha Map, and HP, counts and elites keep climbing. Past a spawn budget foes get
  tougher instead of more, and at `max_alive` foes on the field the rest of the wave waits. The top bar reads
  ENDLESS N. The defeat screen shows the Endless wave you fell in and the highest wave cleared. Save and quit /
  Continue work in Endless and replay the same generated wave; saves from 0.18 and older load as Normal.
- **Damage breakdown** in the pause menu and on the victory and defeat screens: one row per tower type (all
  towers of that kind, basic attacks, specials, bleed, fire, traps), one row per augment that deals damage
  itself (Chain Reaction, Live Wire, Kindling burn, ...), and Runner / Other rows. Buff augments (Fresh Paint and
  friends) count for the tower that hit. Only HP actually removed after armour counts (no overkill), each hit
  once. Sorted by damage with total and share. Kept in the save, reset on a new run.
- **Title screen fix:** with a save, the "Continue run" line no longer overlaps the runner name in the save info.

## Ground life (0.18)

jan approved the ground mock-up (https://claude.ai/artifact/M2Xq7WZTFx46sWruNS8dzB). All of it is looks only and draws
under towers and foes.

- **Old Town Square floor**: the 14 planters of the old fixed build spots are paved over with matching flagstones
  (and their warm patches are gone from the night lamp layer). New floor details: weeds and moss in the joints,
  fallen leaves, petals by the stalls, four puddles, three drain grates and a chalk hopscotch.
  `tools/floors/floor_ground.gd` makes the floor from the 0.17 layers in `tools/floors/src-0.17/`
  (`godot --headless --path . --script tools/floors/floor_ground.gd -- art/floors`); it needs no Python.
- **Live ground life** (`scripts/ambience.gd`): pigeons peck about in small flocks and fly off when the runner or a
  foe comes close, then land again somewhere quiet a few seconds later. Leaves blow across the square. Butterflies
  by day, fireflies at night, moths round the lit lamps on the Alpha Map.
- **Switchback** gets a baked ground instead of one flat colour: soft patches, grit, cracks, pebbles, grass tufts
  and dry leaves, all off the lane and kept dark so the lane reads first.
- Numbers per map in the arena tables under `ambience` (Switchback's ground under `ambience` -> `ground`).

## New tower, 18 augments and placement markers (0.17)

jan's picks from the augment and tower workshops (2026-12-02), built on 0.16.

- **Cockcage Distribution System** ("C.D.S.", 95 gold, key 5): a vending cabinet with padlocked cages.
  Every 2.5 s it throws a cage trap onto the nearest free lane spot in range (up to 4 out). A trap hits
  3 foes for 12 each, then lies flat and spent with a pulsing cyan ring: **run over it to re-arm it**.
  When all 4 are out, the oldest spent one is thrown again. Flyers pass over traps. Special **Tripwire**
  (18 s): a wire across the lane at the point nearest the tower for 8 s; each foe that crosses takes 60 and
  is rooted 2 s (not elites or the boss). Paths: **Barbs** = Serrated Spikes (5 hits, bleed through armour),
  Minefield (last hit blows up for 40, 6 traps), Killing Floor (wires on every lane stretch in range, each
  dropping a trap every second); **Nets** = Skyhook Nets (traps snag flyers, held 1 s), Snag Line (wires hold
  elites, held foes take +50%), Gallows Net (special also nets the biggest foe, boss included: held 4 s,
  double damage). The cabinet plays a 4-frame dispense each throw; every upgrade look has it too.
- **18 new augments (120 in total):** Hot Spot, Lure, Hit and Run, Ghost Runner, Far Flung, Hermit, Twin Towers,
  Rent Control, Lightning Rod, Bank Shot, Hoarder, Layaway, Speedrun, plus fillers Sharpened Heads,
  Brass Tongue, Heavy Charge, Copper Coil and Lucky Coin.
- **No more caps:** every "max X" limit on augments is gone (Mald, Momentum, Long Haul, Battery Pack,
  Savings Vault, Skill Issue, Static Step, Detour, Tailwind).
- **5 reworks:** All In = specials +50%, RISK drafts show only 2 cards. Pickpocket became **Magnet Dash**
  (a dash pulls in every coin within 120 px). Coupon = every 3rd upgrade is free. Overclock became
  **Underdog**: towers that fired their special fewer times this wave than your busiest tower recharge 50%
  faster (every tower starts a wave ready, so "has not fired yet" alone would never trigger). Second Wind =
  getting knocked out refills your dash and gives +40% speed for 4 s after you get back up (no extra hearts).
- **Fresh cards first:** drafts prefer cards you have not been shown this run and only repeat once that
  rarity runs dry. The seen list is saved with the run.
- **Placement markers:** while placing or dragging a tower, the zones your owned position augments care
  about light up: the Lane Watch band and the Close Quarters ring get brighter when the preview is inside
  them, Far Flung draws rings every 50 px from the core, Hermit a 120 px ring (red when another tower is
  inside), Twin Towers a link to the same-type partner within 80 px. The label above the preview lists the
  bonuses the tower would get there (e.g. "Lane Watch, Far Flung +18%, Hermit").
- Build bar: five tower cards. Keys 1–5 pick the type.

## Tower motion and bigger effects (0.16)

jan approved the motion mock-up; it is now in the game. All of it is looks only: towers fire at exactly the
same moments and places as in 0.15.

- **Towers are split into a base and a moving head** (the Coil into a column and an orb), rotated with a
  pixel-art-safe rotation so the pixels stay clean. Upgraded looks move too.
- **Ballista**: redrawn top-down crossbow head that turns to follow its target (and slowly sweeps when idle).
  It kicks back on every shot and reloads in three frames (string straight, half drawn, loaded with its bolts).
  Bolts are real little bolts with a motion streak, throw splinters on a hit and stick in the ground on a miss.
- **Mortar**: the barrel tilts toward its target, the tower squashes and springs back, muzzle flash and smoke.
  A lit fuse shows while the special is ready, smoke curls up while it recharges. Shells trail smoke, cast a
  shadow that grows as they fall and have a blinking landing marker. Blasts flash white, throw a fireball, a flat
  shock ring and bouncing debris, leave smoke and a scorch mark, and give a small screen shake.
- **Coil**: a charge light climbs the column just before each zap, the orb flashes, and the lightning is layered
  (glow, colour, white core) with forks and flickers. While recharging the orb goes dark and fills up from the
  bottom; when ready, sparks circle it.
- **Bell**: swings when it rings (much harder on the special), with double rings and sound-wave arcs.
  Slowed foes get a turning frost ring under their feet.
- Recharging towers are tinted cool instead of grey, and a ready tower glints. All motion numbers are in
  `data/towers.tres` under `motion`.

## Free tower placement (0.16)

- **No more fixed build spots.** Towers go anywhere on open ground: not on the lane, not on the core,
  not at the screen edge, and at least 22 px from the next tower (centre to centre, a little less than the
  26 px activation zone, so zones may overlap a bit but towers never stack). The numbers are
  `tower_spacing`, `lane_clear` and `core_clear` in `data/arena.tres` (and `arena_switchback.tres`).
- **Preview.** In the build phase a ghost of the selected tower follows the mouse (or the runner, once the
  mouse has been still for 2.5 s, and always with a controller). It shows the activation zone, the attack
  range, the spacing rings of nearby towers (red when too close) and a red X when it cannot go there.
  The label above it names the reason, or the price and whether the point counts as near core / lane side.
- **Close Quarters / Lane Watch** now check the position: within 110 px of the core counts as near core,
  within 58 px of a lane counts as lane side (`near_core_dist`, `lane_side_dist`). While you own one of
  them the build phase draws its area (a dashed ring round the core, a shaded band along the lane).
- **Moving** a tower: drag it anywhere valid. Dropping it on another tower swaps them; an invalid drop puts
  it back. Keys 1-4 now only choose the type; F / A builds where the runner stands.
- The stone planters in the Old Town Square art are now just decoration.
- Saves keep each tower's position; saves from 0.15 put towers on the old spots.

## Polish pass and 22 new augments (0.15)

jan picked every item from the 0.15 polish plan except screen fades (the title flow stays as it is).

- **Game feel.** Foes squash, tip over and fade when they die. Towers recoil when they fire (a bigger kick and
  a dust ring on a special) and bounce when bought or upgraded. A ready zone breathes and glows with three
  orbiting sparkles instead of a READY label, and throws a sparkle ring the moment it recharges. Stepping into
  a zone that fires gives a burst ring in the tower's colour. Footstep dust, dash dust.
- **Knocked out:** the runner lies where they fell, the world goes grey-blue, a countdown ring shows at the
  respawn spot by the core, and a small "KNOCKED OUT - back in" line sits under the top bar.
- **Damage numbers** have a dark outline, take the tower's colour, and quick hits on one foe merge into one
  number that pops as it grows.
- **Gold:** picked-up coins fly to the purse in the top bar, which counts them in as they land. The wave bonus
  counts into the purse during the draft.
- **Core:** shakes and throws shards when hit. Below 30% the screen edge pulses red with a heartbeat.
- **Readability:** build spots show small icons (core gem = near core, lane chevron = lane side) instead of
  C / L letters (0.16 replaces them with the placement preview). Set badges in the top bar show pips up to the top
  tier; hover lists each tier. Flyers and elites entering get a blinking edge arrow with their icon, and the
  wave preview tags waves with flyers.
- **Draft:** cards deal in one by one, flip over on a reroll, lift when focused, carry an emblem in the set's
  (or runner's) colour, and Rare / Mythic cards get a light sweep. Rare and Mythic drafts play a reveal.
- **End screen:** stats come in one by one and count up, augments show as coloured chips, and there are two
  clickable buttons (Run again, Title).
- **UI feedback:** wave and message ribbons sweep in; a refused buy or upgrade shakes its price red; the new
  tier pip flashes; drawn buttons press down 1 px, tick on hover and click on press.
- **Small fix:** floating text no longer hides under the tutorial or sell banner.
- **Sound:** 18 new original sounds made by `tools/audio/sfx.py` (zone entry, lantern plant and fire, Shield
  Bash, static bar full, Thunder Run, chalk split, Broodsack pop, Sapper fuse, Glimmer fade, card deal,
  reroll, Rare / Mythic reveal, set bonus, low-core heartbeat, elite-wave and last-wave stingers).
  `python3 tools/audio/sfx.py audio/sfx name ...` rebuilds only the named sounds.
- **22 new augments (102 in total):** 4 runner-only augments per runner (only offered to that runner; the
  card names the runner) and 6 for everyone. See the Augments section.

## Ornate UI, one-rarity drafts and joke augments (0.14)

- **Every draft between waves is one rarity.** The draft rolls Standard, Rare or Mythic once and all cards
  (and their rerolls) share it. The banner over the cards names it ("- MYTHIC DRAFT -"). If a rarity has
  run dry late in a run, the draft drops to the next rarity down. The starting pick stays Standard.
- **Ornate in-game UI** (jan picked look A, "Gilded"): wooden top and bottom bars with gold trim, ribbon
  banners, framed panels with corner brackets and gems, bevelled buttons. Draft cards show their rarity in
  the frame: Standard bronze, Rare silver with filigree and a gem crest, Mythic gold with a glow, wings, a
  shimmer sweep and twinkles. The title screen keeps the old look for now. Drawing code: `scripts/ornate.gd`
  (`--ui-style=arcane` shows the other mock-up look, B).
- **28 new augments (80 in total)**, 16 of them joke augments in the new green **Greentext** set. See the
  Augments section.
- **UI font: Jersey 20** (jan's pick, OFL, `art/fonts/`) for the in-game UI; the title screen keeps Godot's
  default font for now. `--ui-font=pixelify` or `--ui-font=default` shows the alternatives.

## Character select (0.13)

*New run* now opens **CHOOSE YOUR RUNNER**: four runners, each with their own kit and a tower they pair
with (left / right or mouse, Enter or click to start, Esc goes back). The last pick is remembered,
*Restart run* keeps the runner and the saved run stores it. All numbers are in `data/characters.tres`.

- **Chuddy** (the hooded runner, pairs with the Ballista), 5 hearts, normal speed, dash.
  *Chalk Line*: you leave a chalk trail that stays 6 s. Every Ballista bolt (shots and volleys) that
  crosses it splits into 3 and deals +50%. Zones are 20% bigger for Chuddy.
  *Hot Hand-off*: dashing into a zone fires it once it is 70% recharged.
  *Grand Relay*: every 5th special also fires the volley of every other Ballista.
- **Kestrel** (Coil), 4 hearts, +20% speed, 2 dash charges.
  *Static*: running fills a bar, standing still drains it. With a full bar every Coil shock also
  arcs off Kestrel to the foe nearest her. *Arc Dash*: dashing into a zone fires it, gives the dash back
  and spends the bar for up to +60% power (Coil chains start from her with up to +3 jumps).
  *Thunder Run*: after filling the bar 3 times, every zone she enters for 5 s fires, cooldown or not.
- **Lamplighter** (Bell), 5 hearts, normal speed, **no dash**: the dash button plants a lantern
  (up to 3, one every 2 s, the oldest goes out). A lantern inside a tower's zone fires that special
  as soon as it is ready, then burns out. *Little Bells*: lanterns slow foes near them by 35% and
  mark them (x1.5 special damage); Bell specials also ring from every lantern. *Festival*: every 4th
  lantern shot flares every lantern and fires each tower that has one in its zone, cooldown or not.
  Dash-only augments are left out of the Lamplighter's drafts.
- **Warden** (Mortar), 8 hearts, -10% speed. *Living Wall*: lane foes touching the Warden stop
  walking and hit him instead (1 heart every 1.5 s; the Breaker pushes through). *Shield Bash*
  (dash button, 2.5 s): a short lunge that shoves foes back and spots them for 12 s (orange marker):
  spotted foes take +50% from every tower and x2 from the Mortar, and Mortar specials aim at them
  first. *Siege Order*: every 3rd Mortar special drops a shell on every spotted foe and stuns them 1.5 s.
- The top bar shows the runner's action (DASH, LAMP n/3, BASH) and their counter (Relay, Static,
  Festival, Siege). Sprites come from `tools/hd/characters.py` (`python3 characters.py ../../art/sprites 1.3333 game`).

## Three new foes (0.12)

jan picked three of the eight enemy mock-ups. All three push you to change your route mid-wave.

- **Broodsack** (lane, from Alpha Map wave 4): slow and bloated, 420 HP. When it dies it bursts into
  4 **Mites** (6 for an elite) that land on the lane where it burst: tiny, fast (62), 24 HP. Kill it
  where splash or chains can clean up the Mites, not right in front of the core.
- **Sapper** (lane, from wave 7): walks the lane until a tower is within 64 px, runs over to it, crouches
  for 0.8 s and plants a **powder keg** beside it, then runs back to the lane and walks on (one keg each).
  The keg burns for 5 s (a ring burns down, a dashed fuse line points at the tower) and then jams the
  tower's basic attacks for 6 s (9 s from an elite). **Walk over the keg to stamp it out.**
- **Glimmer** (flyer, from wave 5): flies the lane. For 1.5 s of every 4 s it fades out: see-through,
  no health bar, towers cannot target or hit it. It flickers just before it fades. While the runner is
  within 60 px it cannot fade (a teal ring shows you are holding it), so running alongside a Glimmer
  keeps it solid for your towers.
- They are in both maps' waves (Switchback from wave 4). All numbers are in data/enemies.tres
  (`split`, `fuse`, `jam_time`, `plant_range`, `stamp_radius`, `phase_cycle`, `phase_time`,
  `anchor_radius` ...). Sprites come from tools/hd/foes_012.py (part of `make_hd_art.sh`).

## Tougher lane foes and the Hunter logo (0.11)

- Lane foes have **3x HP and +25% speed** on both maps (jan's call): Grunt 102 HP / 37.5 speed,
  Heavy 510 / 22.5, Mender 210 / 30 (before wave and elite multipliers). The Breaker, Hunters and the
  flyers are unchanged. Values live in data/enemies.tres.
- The title screen shows the **Hunter as the game's logo**, drawn big behind "CHUD-RUN". The tagline
  under the title is gone.

## Maps and the rename (0.10)

- **Title is now chud-run**: window title, title screen, exe (`builds/windows/chud-run.exe`) and the
  Windows file info. Godot stores settings and the saved run in a folder named after the game, so on the
  first start chud-run copies `settings.cfg` and `run_save.json` over from the old "Relay Run" folder.
- **Map selector** on the title screen: the *Map* row (arrows, click, right-click to go back) switches
  between the maps and shows a small picture of the lane and core next to the menu.
  The pick is remembered in settings.cfg. A saved run remembers its map, and *Continue* loads it
  (saves from before 0.10 are Alpha Map runs).
- **Alpha Map** is the map from 0.9 (Old Town Square, day to night, The Breaker on wave 12), unchanged.
- **Switchback** (new): plain ground (no background art yet), one entrance at the top left and a long
  zigzag lane (right, back left, down, right into the core in the lower middle). Towers go
  between the rows, so the routes you run go up and down between the lane's switchbacks.
  Its 12 waves are modelled on the early rounds of the big lane-TD games: one long, steady stream of a
  single foe type at first (20 Grunts, then 35 Grunts, then 25 Grunts with 5 Darters at the end), and
  only slowly mixing in Hunters, Heavies, Menders and Harriers. Elites from wave 6, no boss.
  It plays as the easier map: the long lane gives towers a lot of time (see Playtest notes).
- **Flyers follow the lanes** on every map. Darters fly the lane fast and burst on the core at its end.
  Harriers fly the lane too, swoop through you when you come within about 68 px, then fly back onto the
  lane and carry on; at the end of the lane they peck at the core. They still fly (the Mortar needs
  Airburst, they cross towers and ignore lane-only effects like the Harpoon pull).
- Data: `data/maps.tres` lists the maps; each names its arena table (`arena.tres`,
  `arena_switchback.tres`) and wave table (`waves.tres`, `waves_switchback.tres`). Towers, enemies and
  augments are shared. A new map is one entry there plus its two tables.

## HD art (0.9)

All sprites are redrawn at 32 px (towers 32 px, stage looks 37 px, boss 43 px, small foes ~21 px), plus a
new HD Old Town Square floor (853x480), with a readability pass (flat colours, 3 light steps, no texture).
The game still plays in a 640x360 world: HD sprites are drawn at 0.75 world units per pixel
(`Art.HD_TEXEL`, `Art.tex_scale`), so sizes and hit areas are unchanged.
The default window is now **1708x960**: there every art pixel is exactly 2x2 screen pixels. On screens
smaller than that the window opens at 1280x720 (pixels are then 1.5x and slightly uneven). Fullscreen on a
1440p screen is exactly 3x; on 1080p it is 2.25x.
Regenerate the art with `sh tools/hd/make_hd_art.sh` (Python 3 + Pillow).

## UI and quality-of-life pass (0.7)

- **Build bar** is now 24 px tall, like the wave bar, so the two planters at the bottom of the square are
  visible and clickable during the build phase (they used to sit under the bar). Hover a tower card for a
  short explanation; hover an upgrade card for its full text when it does not fit.
- **Saving**: the run is also saved the moment a wave is cleared, with the augment cards on offer. Quitting
  during a draft (menu, closing the window) no longer replays the wave you just won; *Continue* shows
  the same cards and rerolls. Closing the window with the X button or Alt+F4 saves like *Save and quit*.
- **Safety**: selling an upgraded or older tower needs a second press, *Restart run* and *New run* over a
  saved run need a second press, and the first Esc in the build phase only closes the tower panel.
- **Pause**: Esc works during the augment draft. Alt-tabbing out of a wave pauses the game.
- **Gold feedback**: the purse flashes and shows "+N" while coins come in, and the wave bar shows how much
  gold is still lying on the floor.
- **Wave card** (top right) shows how many foes the next wave really sends.
- **Game speed** x1 / x2 is remembered between runs (settings.cfg).
- **Key rebinding** moves a key off any other action that is active at the same time and says so on the
  Controls screen (keys may be shared between the build phase and the draft).
- Fixes: augment chips no longer slide under the speed button, the spot label stays on screen near the top
  edge, the Controls screen's last row no longer overlaps the footer, the KO message and the end screen
  have a dark backing so they stay readable on the bright noon floor, cut-off text ends in "...".

## Older tuning notes (0.4 to 0.6.1)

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

Alpha 0.5 upgrade looks: every tower changes its sprite by upgrade stage on each path, with the path's own
colour. Tiers 1-2 show the stage I look, tier 3 the bigger stage II look (e.g. Siege Rack stacks bows,
Hawkeye ends in a giant harpoon, Toll gets a temple roof, Ward a green shrine, Barrage a three-tube battery,
Flak a tall sky cannon, Arc a storm cloud, Capacitor a copper tesla coil). The higher path decides the look;
on a 1/1 tie the path bought first wins. The upgrade pips still show both paths.

Combo: trigger the Bell, then run to the Ballista. The volley cashes every mark at once (pink numbers).

## Playtest notes (bot, alpha 0.19, harder Normal and Endless)

Bots with `--spend` (they spend all leftover gold, up to 10 towers), seeds 1-4. Layouts: A compact and B spread on
the Alpha Map, E spread with a C.D.S.; C compact and D spread on Switchback. Core damage per wave in brackets.

- **0.17 baseline (12 waves):** Alpha A1, A3, B1, B2 died on wave 4; the survivors took 0 core damage on waves 8-12.
  Switchback: every bot won with almost no core damage.
- **0.19 Alpha (HP x1 -> x21 over 15 waves):** 10 of 12 won, no deaths before wave 12. Wave 4 is gone as a cliff
  (worst: E2 -42). Deaths: B2 on wave 12 (-46, -61, -73 on waves 10-12), E2 on wave 13 (steady 11-26 a wave
  from wave 9). Builds that reach 10 maxed towers still clear waves 12-15 with little or no core damage.
- **0.19 Switchback (HP x1 -> x12.6):** 6 of 8 won; D2 died on wave 12, D3 on wave 13. Compact builds take their
  hits on waves 9, 13 and 15, spread builds on 8-9 and 12-13 (Powder Season).
- **Endless (`--endless=8`):** all six bots that won went 8 waves past the cap (wave 23). Alpha compact took
  4-58 core a wave from Endless 3 on; Switchback compact took -101 on wave 23; spread builds were untouched. Bots
  bank 7,000-19,000 unspent gold by then, because they stop at 10 towers.

## Playtest notes (bot, alpha 0.13, one bot per runner)

- **Alpha Map, Core Ring (A), seeds 1-3**: Chuddy 3/3 wins, Lamplighter 3/3, Kestrel 2/3, Warden 2/3
  (0.12 without kits: 1/3). Lane Split (B) stays the hard layout: Chuddy 2/2 wins (core 105-131), the
  other three lose in waves 2-4. The bot plays each kit simply (dash into zones, lanterns in zones,
  bash groups, hold the lane), so a person should do better with Kestrel, Lamplighter and Warden.
- **Switchback, seed 1**: all four win towers-round-the-core (C) without core damage; on D Chuddy and
  Lamplighter win untouched, Warden wins with 34 core left, Kestrel loses in wave 12.
- Runner damage stays at 0-2.3% of all damage in every run.

## Playtest notes (bot, alpha 0.12, with the three new foes)

- **Alpha Map**, Core Ring: seed 2 won (core 150), seed 1 lost in wave 6 (an elite Heavy), seed 3 lost in
  wave 4. 0.11 without the new foes: seed 1 won, seed 3 also lost in wave 4, so the 0.11 HP bump
  is still the main difficulty step. Lane Split lost in wave 4, as in 0.11.
- **Switchback**: C won without core damage; D lost in wave 12, as in 0.11.
- The bot stamps kegs it can reach before the fuse runs out.

## Playtest notes (bot, alpha 0.11, after 3x HP / +25% speed)

- **Alpha Map**: Core Ring won with seeds 1 and 2 (core 148-150 left). Lane Split lost in wave 4 with
  both seeds: its three starting towers sit far apart and cannot stop the faster, tankier stream.
- **Switchback**: towers round the core (C) won without core damage; towers along the zigzag (D) held
  waves 1-11 cleanly and then lost the whole core in wave 12 (Grand Parade).

## Playtest notes (bot, alpha 0.10)

- **Alpha Map** with flyers on the lane: Core Ring and Lane Split won with seeds 1 and 2, core 138-150 left.
  Flyers on the lane are easier to shoot than free-flying ones were.
- **Switchback**: both layouts won with seeds 1 and 2 without the core taking damage, about 1,040 kills
  per run (Alpha Map: about 1,780). Waves 5-12 were already made bigger and tougher twice; the long lane
  still gives towers so much time that it plays as the easy map. Knobs: `hp_mult` and counts per wave in
  data/waves_switchback.tres, or a shorter lane in data/arena_switchback.tres.

## Playtest notes (bot, alpha 0.6)

Six seeds per layout, bot buying from a fixed plan; it now also walks to dropped coins (always when
waiting for a tower, on the way when a coin is within 70 px):

- **Core Ring**: 6 of 6 wins, core 41-136 of 150 left. About 1,700 kills per run (0.4: about 570).
- **Lane Split**: 3 of 6 wins (core 56-122 left); two losses in the boss wave, one in wave 9.
- 0.4 had 6 of 6 and 5 of 6, so 0.6 is a little harder, about where 0.3 was.
- Tuning steps: 3x foes at full HP lost every run by wave 4-7, almost all core damage from Darters
  (3x as many dives). Then HP x0.5 and Darter core hit 2 still lost 11 of 12 to Darters.
  Darter hit 1 and HP x0.5 won 12 of 12, so HP went up to x0.6.

