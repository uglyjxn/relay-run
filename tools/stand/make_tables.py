"""0.39 Last Stand: writes data/arena_stand.tres and data/waves_stand.tres (the mode's balance tables) and the Last
Stand cards into data/augments.tres. Edit the numbers here or straight in the .tres files (Godot inspector); this
script is how they were first made and can rebuild them. Usage: python3 tools/stand/make_tables.py REPO"""
import re
import sys, math
REPO = next((a for a in sys.argv[1:] if not a.startswith('--')), '.')


class V2(tuple):
    pass


class Col(tuple):
    pass


def gd(v, ind=0):
    if isinstance(v, V2):
        return 'Vector2(%s, %s)' % (num(v[0]), num(v[1]))
    if isinstance(v, Col):
        return 'Color(%s)' % ', '.join(num(x) for x in v)
    if isinstance(v, bool):
        return 'true' if v else 'false'
    if isinstance(v, (int, float)):
        return num(v)
    if isinstance(v, str):
        return '"%s"' % v.replace('"', '\\"')
    if isinstance(v, dict):
        if not v:
            return '{}'
        return '{\n' + ',\n'.join('"%s": %s' % (k, gd(x)) for k, x in v.items()) + '\n}'
    if isinstance(v, (list, tuple)):
        return '[' + ', '.join(gd(x) for x in v) + ']'
    raise TypeError(v)


def num(x):
    if isinstance(x, int):
        return str(x)
    return repr(round(float(x), 4)) if not float(x).is_integer() else '%d.0' % int(x)


def hexcol(h, a=1.0):
    h = h.lstrip('#')
    return Col((int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a))


def set_key(text, key, value):
    pat = re.compile(r'^"%s": .*?,?$' % re.escape(key), re.M)
    m = pat.search(text)
    assert m, key
    end = ',' if m.group(0).endswith(',') else ''
    return text[:m.start()] + '"%s": %s%s' % (key, value, end) + text[m.end():]


STAND = {
    'lanes': 64, 'spawn_margin': 14.0, 'bastion_rx': 30.0, 'bastion_ry': 15.0, 'deck_lift': 37.6,
    'chapter_time': 240.0, 'chapters': 3, 'boss_at': 210.0,
    'start_gold': 220, 'keep_damage_mult': 0.6, 'keep_mend': 0.2, 'kill_gold_mult': 0.34, 'boss_gold': [160, 220, 280, 320],
    'max_towers': 6, 'offers': 3, 'rebuild_mult': 0.5,
    'repair': {'hp': 60.0, 'cost': 50, 'growth': 1.3},
    'turret_per_chapter': 0.4, 'turret_rate': 1.0,
    # 0.40 (jan): every kill gives XP (its threat cost; elites x elite_mult, boss chiefs + chief_xp). xp[i] = XP from level i+1
    # to i+2, past the list x xp_growth per level. A level-up throws the foes off screen (push_time) and opens the shop.
    'levels': {'xp': [68, 98, 128, 158, 188, 225, 248, 270, 293, 315, 330, 345, 360], 'xp_growth': 1.08, 'elite_mult': 3.0,
               'chief_xp': 30.0, 'push_time': 0.75, 'turret_per_level': 0.06},
    # the full-screen shop: towers + augments for gold, reroll (first free, then the list, then x growth), freeze the whole
    # shop (ready again freeze_every shops later), level-2 offers from l2_from (chance + per level, capped), augment
    # rarity weights = a + b x level, selling: the bench refunds in full, the field sell_field
    'shop': {'towers': 3, 'augments': 3, 'tower_price': 60, 'l2_price_mult': 3.3, 'l2_from': 6, 'l2_chance': 0.12,
             'l2_per_level': 0.03, 'l2_max': 0.4, 'aug_price': {'standard': 60, 'rare': 110, 'mythic': 180}, 'aug_step': 0.08,
             'rarity': {'standard': [1.0, -0.05], 'rare': [0.2, 0.05], 'mythic': [-0.1, 0.025]},
             'reroll': [0, 10, 20, 35, 55, 80, 110], 'reroll_growth': 1.3, 'freeze_every': 3, 'sell_field': 0.5, 'interest_cap': 0},
    # 3 alike merge into the next level. dmg / hp / special = multipliers per level (1-3); recipes = the existing upgrade tiers
    # a merged tower gets (path: tier), names + text = what the shop shows
    'merge': {'dmg': [1.0, 1.7, 3.2], 'hp': [1.0, 1.9, 3.6], 'special': [1.0, 1.4, 2.0],
              'recipes': {
                  'ballista': {'2': [[0, 2]], '3': [[0, 3], [1, 2]], 'names': ['Twin Rack', 'Skewer'],
                               'text': ['Bolts pierce and fly in pairs', 'Bleeding bolts, triple volley']},
                  'bell': {'2': [[2, 1], [0, 1]], '3': [[0, 3], [2, 2]], 'names': ['Deep Toll', 'Death Knell'],
                           'text': ['Tolls hurt and mark foes', 'Tolls execute, special stuns 3s']},
                  'mortar': {'2': [[0, 1], [2, 1]], '3': [[0, 3], [2, 1]], 'names': ['Cluster Shells', 'Hellfire'],
                             'text': ['Heavy shells burst in 3', 'Burning ground, carpet bombing']},
                  'coil': {'2': [[0, 1], [2, 1]], '3': [[0, 2], [2, 2], [1, 1]], 'names': ['Forked Coil', 'Storm Crown'],
                           'text': ['Chains fork, +35% shock', 'Long chains melt armour']},
                  'cds': {'2': [[2, 2]], '3': [[2, 2], [0, 2]], 'names': ['Iron Cages', 'Gibbet'],
                          'text': ['Traps pierce armour and lock elites', 'Traps bleed and blow up']},
                  'prism': {'2': [[1, 1], [0, 1]], '3': [[1, 2], [0, 2]], 'names': ['Split Beam', 'Twin Sun'],
                            'text': ['A second beam', 'Twin full beams burn through armour']},
                  'spore': {'2': [[1, 2]], '3': [[0, 3], [1, 2]], 'names': ['Bloom', 'Blight'],
                            'text': ['Wider clouds that last and slow', 'Acid clouds that spread on death']},
                  'winch': {'2': [[0, 1], [1, 1]], '3': [[1, 3], [0, 2]], 'names': ['Twin Lines', 'Gallows'],
                            'text': ['Two tethers, foes stay down', 'Steel lines, crash landings']},
              }},
    'tower_hp': {'base': 340.0, 'per_tier': 0.22, 'per_chapter': 0.35, 'ballista': 1.0, 'bell': 1.25, 'mortar': 1.1, 'coil': 1.0, 'cds': 0.9,
                 'prism': 0.9, 'spore': 1.0, 'winch': 1.0},
    'foe': {'aggro': 52.0, 'heavy_aggro_mult': 1.4, 'block_dist': 12.0, 'tower_dps_mult': 0.7, 'heavy_tower_mult': 2.0,
            'hunter_aggro': 420.0},
    'cursor': {'armor_mult': 0.5, 'radius': 30.0, 'tick': 0.25, 'damage': 12.0, 'crit_chance': 0.05, 'crit_mult': 2.5, 'crit_hitstop': 0.03,
               'arc_reach': 34.0, 'thread_slow': 0.6, 'pad_speed': 360.0, 'assist': 0.25, 'assist_reach': 22.0,
               'levels': {'damage': {'step': 0.25, 'cost': 70, 'growth': 1.4}, 'radius': {'step': 4.0, 'cost': 80, 'growth': 1.45},
                          'rate': {'step': 0.12, 'cost': 90, 'growth': 1.45}, 'crit': {'step': 0.05, 'cost': 60, 'growth': 1.4}}},
    # one passive per runner (on the lens) + its shot = its own tower's attack (hue = the lens colour)
    'runners': {
        'chuddy': {'hue': '4ab8e8', 'text': 'Bolts fly at the foe nearest the lens.'},
        'kestrel': {'hue': '5ad2ff', 'arc_every': 4, 'arc_count': 3, 'arc_mult': 0.8, 'text': 'Every 4th tick arcs to 3 foes just outside the lens.'},
        'lamplighter': {'hue': 'f4d24a', 'lens_mult': 1.25, 'lens_slow': 0.3, 'lens_slow_time': 0.4, 'echo_cd': 8.0, 'echo_power': 0.6,
                        'text': 'The lens slows foes 30%. A special fired by the lens also rings the keep (8s).'},
        'warden': {'hue': 'e8885a', 'spot_time': 0.6, 'shell_every': 3.0, 'shell_mult': 1.0,
                   'text': 'Foes in the lens are spotted (towers hit harder). A shell lands on the lens every 3s.'},
        'vesper': {'hue': 'ff7ad8', 'sweep_speed': 320.0, 'line_time': 1.0, 'line_dps': 30.0,
                   'text': 'Fast sweeps leave a line of burning light for 1s.'},
        'bracken': {'hue': '8cf06b', 'text': 'Foes that die in the lens burst into a spore cloud.'},
        'rook': {'hue': 'b8a0ff', 'lens_mult': 1.25, 'ground_time': 0.4, 'ground_mult': 1.25, 'text': 'Flyers in the lens are pulled down (grounded).'},
        'latch': {'hue': 'c8a0fa', 'lens_mult': 1.25, 'hold_time': 1.0, 'cage_time': 1.5, 'hold_cd': 1.0,
                  'text': 'Rest the lens on a foe for 1s: it is caged and the next tower hit deals double.'},
    },
}

# a foe's threat cost (what the spawner pays for it)
COSTS = {'grunt': 1.0, 'heavy': 4.0, 'mender': 2.5, 'hunter': 1.5, 'sapper': 2.5, 'broodsack': 3.5, 'mite': 0.3, 'bulwark': 3.5,
         'kilnback': 5.0, 'standardbearer': 3.0, 'threadkeeper': 2.5, 'darter': 0.7, 'harrier': 1.1, 'glimmer': 1.4, 'tollwing': 1.4,
         'breaker': 30.0}


def M(kind, count, **kw):
    d = {"type": kind, "count": count}
    d.update(kw)
    return d


FORMATIONS = [
    {'id': 'pack', 'shape': 'pack', 'from': 0.0, 'weight': 4.0, 'members': [M('grunt', 3)]},
    {'id': 'wedge', 'shape': 'wedge', 'from': 0.8, 'weight': 3.0, 'members': [M('heavy', 1, **{'from': 3.0, 'grows': False}), M('grunt', 5)]},
    {'id': 'line', 'shape': 'line', 'from': 1.5, 'weight': 2.0, 'members': [M('grunt', 5)]},
    {'id': 'pincer', 'shape': 'pincer', 'from': 2.0, 'weight': 2.0, 'members': [M('grunt', 6), M('mender', 1, **{'from': 5.0, 'grows': False})]},
    {'id': 'swarm', 'shape': 'pack', 'from': 1.5, 'weight': 2.0, 'gap': 0.2,
     'members': [M('darter', 5), M('harrier', 2, **{'from': 2.5}), M('glimmer', 2, **{'from': 4.0}), M('broodsack', 1, **{'from': 5.0, 'grows': False})]},
    {'id': 'siege', 'shape': 'pack', 'from': 2.5, 'weight': 1.6, 'members': [M('sapper', 2), M('heavy', 1, grows=False)]},
    {'id': 'hunters', 'shape': 'scatter', 'from': 2.0, 'weight': 1.4, 'members': [M('hunter', 3)]},
    {'id': 'shieldwall', 'shape': 'line', 'from': 4.0, 'weight': 1.5, 'members': [M('bulwark', 3, grows=False), M('mender', 2, t=1.2, grows=False)]},
    {'id': 'tollers', 'shape': 'scatter', 'from': 3.0, 'weight': 1.0, 'members': [M('tollwing', 3)]},
    {'id': 'rally', 'shape': 'wedge', 'from': 5.0, 'weight': 1.4, 'members': [M('standardbearer', 1, grows=False), M('grunt', 6)]},
    {'id': 'weavers', 'shape': 'pack', 'from': 5.0, 'weight': 1.2, 'members': [M('threadkeeper', 2, grows=False), M('grunt', 4)]},
    {'id': 'kiln', 'shape': 'pack', 'from': 6.0, 'weight': 1.2, 'members': [M('kilnback', 1, grows=False), M('grunt', 3)]},
    {'id': 'brood', 'shape': 'pincer', 'from': 6.5, 'weight': 1.0, 'members': [M('broodsack', 2, grows=False), M('heavy', 1, grows=False)]},
    {'id': 'ambush', 'shape': 'pack', 'from': 9.0, 'weight': 1.5, 'ambush': True, 'members': [M('grunt', 6), M('heavy', 1, grows=False)]},
]

BOSSES = [
    {'chapter': 'Chapter 1: The Gathering', 'name': 'The Crowned Pack', 'threat': 'At 3:30 a crowned pack comes from every side. Kill them all to open the shop.',
     'members': [M('heavy', 1, elite=True, spread=True, gap=0.0, hp_mult=0.45), M('grunt', 4, elite=True, spread=True, gap=0.0, t=1.0, hp_mult=0.35)]},
    {'chapter': 'Chapter 2: The Breaker', 'name': 'The Breaker', 'threat': 'At 3:30 The Breaker walks in with an escort. It jams towers it slams.',
     'members': [M('breaker', 1, hp_mult=0.35), M('grunt', 6, chief=False, t=0.6, gap=0.35)]},
    {'chapter': 'Chapter 3: The Last Stand', 'name': 'The Crowned Breaker', 'threat': 'At 3:30 The Breaker returns behind a crowned shieldwall.',
     'members': [M('breaker', 1, hp_mult=0.45), M('bulwark', 2, elite=True, t=0.4, gap=0.5), M('mender', 2, chief=False, t=1.2)]},
]
ENDLESS_BOSSES = [
    {'chapter': 'Endless', 'name': 'The Crowned Pack', 'threat': 'A crowned pack from every side.',
     'members': [M('heavy', 3, elite=True, spread=True, gap=0.0), M('kilnback', 2, elite=True, spread=True, gap=0.0, t=1.0)]},
    {'chapter': 'Endless', 'name': 'The Breaker', 'threat': 'The Breaker and a shieldwall.',
     'members': [M('breaker', 1, hp_mult=0.6), M('bulwark', 3, elite=True, t=0.4, gap=0.5)]},
]

WAVES = {
    'hp_scale': 0.6, 'count_mult': 1.0, 'gap_mult': 1.0, 'waves': [],
    'stand': {
        'hp_ramp': [[0, 1.0], [2, 1.5], [4, 2.25], [6, 3.25], [8, 4.55], [10, 6.1], [12, 7.9]], 'hp_growth': 1.15,
        'budget': [[0, 2.0], [4, 3.95], [8, 5.35], [12, 7.0]], 'budget_growth': 1.08,
        'start_bank': 4.0, 'first_spawn': 1.5, 'quiet_before_boss': 6.0, 'overtime_every': 3.0,
        'elite_from': 3.0, 'elite_per_min': 0.05, 'elite_max': 0.45,
        'costs': COSTS, 'formations': FORMATIONS,
        'encircle': {'before_boss': 24.0, 'dirs': 8, 'count': 2, 'per_chapter': 0.5, 'type': 'grunt', 'heavy_from': 1, 'heavy_every': 2},
        'bosses': BOSSES, 'endless_bosses': ENDLESS_BOSSES,
    },
    'endless': {},
}

# ---------------------------------------------------------------- Last Stand cards (mode "stand", ids ls_*)
def card(name, rarity, tag, desc, **kw):
    d = {'name': name, 'rarity': rarity, 'tag': tag, 'mode': 'stand', 'desc': desc}
    d.update(kw)
    return d


CARDS = {
    # Lens: the cursor
    'ls_wide_lens': card('Wide Lens', 'standard', 'lens', 'The lens is 20% wider.', radius_mult=1.2),
    'ls_rapid_lens': card('Rapid Lens', 'standard', 'lens', 'The lens ticks 30% faster but each tick deals 10% less.', rate_mult=1.3, dmg_mult=0.9),
    'ls_keen_lens': card('Keen Lens', 'standard', 'lens', 'Lens crit chance +10%, crits deal +1x more.', chance=0.1, mult_add=1.0),
    'ls_heavy_lens': card('Heavy Lens', 'standard', 'lens', 'Lens ticks ignore armour (normally half of it counts).'),
    'ls_frost_lens': card('Frost Lens', 'rare', 'lens', 'Foes in the lens are slowed 35%. The lens turns ice blue.', slow=0.35, time=0.6),
    'ls_arc_lens': card('Arc Lens', 'rare', 'lens', 'Every tick arcs from the centre to 2 foes just outside the lens for 50% damage.', count=2, mult=0.5),
    'ls_focus_lens': card('Focus Lens', 'rare', 'lens', 'Hold the lens still for 0.5s: it narrows to 70% and deals double.', after=0.5, radius_mult=0.7, dmg_mult=2.0),
    'ls_executioner': card('Executioner', 'rare', 'lens', 'Lens ticks deal triple to foes under 25% health.', below=0.25, mult=3.0),
    'ls_twin_lens': card('Twin Lens', 'mythic', 'lens', 'A second lens (60% size and damage) trails behind the first.', radius_mult=0.6, dmg_mult=0.6),
    'ls_slam': card('Slam', 'mythic', 'lens', 'Click to slam: triple damage in a 50% wider ring, knocks foes back. 4s cooldown.', cd=4.0, radius_mult=1.5, mult=3.0, push=22.0),
    # Wake: what the lens leaves behind and the specials it fires
    'ls_chalk_wake': card('Chalk Wake', 'standard', 'wake', 'A fast sweep through a foe chips it for 6 (grows with lens damage).', speed=250.0, damage=6.0),
    'ls_tailwind': card('Tailwind Lens', 'standard', 'wake', 'For 2s after a special the lens ticks 50% faster.', time=2.0, rate_mult=1.5),
    'ls_ember_trail': card('Ember Trail', 'rare', 'wake', 'The lens leaves embers behind it for 2s: ground foes on them burn 15/s.', gap=18.0, time=2.0, dps=15.0),
    'ls_undertow': card('Undertow', 'rare', 'wake', 'Foes in the lens are dragged toward its centre.', pull=18.0),
    'ls_sweeper': card('Sweeper', 'rare', 'wake', 'A special fired within 2s of another gets +30% power.', window=2.0, power=0.3),
    'ls_afterimage': card('Afterimage', 'mythic', 'wake', 'Every special sends a shockwave from the lens: 40 damage around it.', radius=50.0, damage=40.0),
    # Rampart: towers and the keep
    'ls_stone_skin': card('Stone Skin', 'standard', 'rampart', 'Towers have 40% more health.', hp_mult=1.4),
    'ls_keep_walls': card('Keep Walls', 'standard', 'rampart', 'The keep gets +100 max health and heals 100.', core_hp=100.0, heal=100.0),
    'ls_rebuild': card('Rebuild', 'standard', 'rampart', 'Rebuilding a wreck costs 25% instead of 50%, and it comes back at full health.', cost_mult=0.5, hp_mult=1.0),
    'ls_mortar_holes': card('Murder Slits', 'standard', 'rampart', 'The runner on the keep shoots 30% faster.', rate_mult=1.3),
    'ls_thornwall': card('Thornwall', 'rare', 'rampart', 'Foes hitting a tower take half of that damage back.', mult=0.5),
    'ls_murder_holes': card('Murder Holes', 'rare', 'rampart', 'Foes at the keep take 25 damage a second, through armour.', dps=25.0),
    'ls_watchfire': card('Watchfire', 'rare', 'rampart', 'Towers within 90 of the keep attack 20% faster.', reach=90.0, rate_mult=1.2),
    'ls_iron_will': card('Iron Will', 'rare', 'rampart', 'Below 30% keep health, towers and the lens deal 40% more.', below=0.3, mult=1.4),
    'ls_bulwark_ring': card('Bulwark Ring', 'mythic', 'rampart', 'Every 20s the keep shoves ground foes near it back and stuns them.', every=20.0, radius=70.0, push=40.0, stun=0.6),
    # Hoard: gold
    'ls_war_chest': card('War Chest', 'standard', 'hoard', '+120 gold now.', gold=120.0),
    'ls_interest': card('Interest', 'standard', 'hoard', 'Each shop pays 8% of your unspent gold.', rate=0.08),
    'ls_scavenger': card('Scavenger', 'standard', 'hoard', 'Kills drop +1 gold. Clearing a wreck pays back 25% of it.', per_kill=1.0, refund=0.25),
    'ls_bounty_board': card('Bounty Board', 'rare', 'hoard', 'Crowned foes drop +20 gold and bosses pay 50% more.', per_elite=20.0, boss_mult=1.5),
    'ls_tithe': card('Tithe', 'rare', 'hoard', 'Every 30s of a chapter pays 12 gold.', every=30.0, gold=12.0),
    # Greentext (jan's jokes, kept self-deprecating and absurd)
    'ls_mouse_enjoyer': card('Mouse Enjoyer', 'standard', 'greentext', 'The lens deals 15% more while you move it fast.', speed=200.0, mult=1.15),
    'ls_gamer_grip': card('Gamer Grip', 'rare', 'greentext', 'Lens crit chance +15%, but crits no longer freeze the frame.', chance=0.15),
    'ls_copium_wall': card('Copium Wall', 'mythic', 'greentext', 'The first time the keep would fall, it holds at 1 health.'),
}
SETS = {
    'lens': {'color': hexcol('e85c46'), 'name': 'Lens', 'tiers': [{'count': 2, 'desc': 'Lens damage +15%', 'damage_mult': 1.15},
                                                                {'count': 4, 'desc': 'Lens radius +15%', 'radius_mult': 1.15}]},
    'wake': {'color': hexcol('ffb070'), 'name': 'Wake', 'tiers': [{'count': 2, 'desc': 'Special cooldowns -10%', 'special_cd_mult': 0.9},
                                                                  {'count': 4, 'desc': 'Specials +20% power', 'special_power': 0.2}]},
    'rampart': {'color': hexcol('a8a0b8'), 'name': 'Rampart', 'tiers': [{'count': 2, 'desc': 'Towers +25% health', 'tower_hp_mult': 1.25},
                                                                        {'count': 4, 'desc': 'The keep takes 20% less damage', 'core_damage_mult': 0.8}]},
    'hoard': {'color': hexcol('ffd84a'), 'name': 'Hoard', 'tiers': [{'count': 2, 'desc': 'Kill gold +20%', 'kill_gold_mult': 1.2},
                                                                    {'count': 4, 'desc': 'Boss gold doubled', 'boss_mult': 2.0}]},
}


def tres(data, notes, uid):
    return ('[gd_resource type="Resource" script_class="BalanceTable" load_steps=2 format=3]\n\n'
            '[ext_resource type="Script" path="res://scripts/balance_table.gd" id="%s"]\n\n[resource]\nscript = ExtResource("%s")\n'
            'notes = "%s"\ndata = %s\n') % (uid, uid, notes.replace('"', "'"), gd(data))


def write_numbers():
    """--numbers: rewrite only waves_stand.tres and the "stand" block of arena_stand.tres (keeps the map maker's floor data)."""
    a = open(f'{REPO}/data/arena_stand.tres').read()
    i = a.index('"stand": {')
    a = a[:i] + '"stand": ' + gd(STAND) + '\n}\n'
    open(f'{REPO}/data/arena_stand.tres', 'w').write(a)
    w = open(f'{REPO}/data/waves_stand.tres').read()
    head = w[:w.index('data = ')]
    open(f'{REPO}/data/waves_stand.tres', 'w').write(head + 'data = ' + gd(WAVES) + '\n')
    print('numbers written')


if __name__ == '__main__' and '--numbers' in sys.argv:
    write_numbers()
elif __name__ == '__main__':
    # arena: start from the Alpha table (runner numbers, juice), then the Last Stand floor and numbers
    a = open(f'{REPO}/data/arena.tres').read()
    a = a.replace('id="1_nokjj"', 'id="1_stand"').replace('ExtResource("1_nokjj")', 'ExtResource("1_stand")')
    a = re.sub(r'^notes = ".*"$', 'notes = "0.39 Last Stand (jan 2026-12-13): Hollow Hill. The Black Keep stands at core_pos; foes walk in on radial lanes the game makes '
               '(stand.lanes from every screen edge to the keep\'s foot ring, bastion_rx x bastion_ry). stand = every number of the mode: chapters, the boss time, '
               'gold, the shop (max_towers, offers, rebuild_mult, repair), tower health, how foes go for towers (foe), the lens (cursor: radius, tick seconds, '
               'damage, crit, level steps and prices) and each runner\'s lens passive and colour (runners). The runner\'s shot = its own tower\'s attack, '
               'turret_per_chapter stronger each chapter. day_night is one fixed dusk step."', a, flags=re.M)
    a = set_key(a, 'core_hp', '420.0')
    a = set_key(a, 'core_radius', '24.0')
    a = set_key(a, 'core_pos', 'Vector2(320, 182)')
    a = set_key(a, 'core_clear', '58.0') if '"core_clear"' in a else a.replace('"core_hp": 420.0,', '"core_clear": 58.0,\n"core_hp": 420.0,')
    a = set_key(a, 'near_core_dist', '110.0')
    a = set_key(a, 'floor', '"hollow"')
    a = set_key(a, 'lane_names', '["EDGE"]')
    a = set_key(a, 'play_top', '24.0')
    i = a.index('"day_night": {')
    j = a.index('"waves_per_step"', i)
    j = a.index('\n}', j) + 2
    dn = {'fade_time': 2.0, 'light_add': True, 'night_luma': 0.72,
          'steps': [{'lamps': 1.0, 'lanterns': 0.0, 'name': 'Dusk', 'tint': Col((0.74, 0.68, 0.82, 1.0))}], 'waves_per_step': 99}
    a = a[:i] + '"day_night": ' + gd(dn) + a[j:]
    i = a.index('"ambience": {')
    j = a.index('\n}', a.index('"wind"', i)) + 2
    amb = {'butterflies': 0, 'fireflies': 14, 'flock': 0, 'lamp_clear': 0.0, 'lamps': [], 'leaf_every': [3.0, 7.0], 'leaf_max': 4,
           'moths': True, 'pigeon_return': [8.0, 16.0], 'pigeons': 0, 'props': [], 'scare_dist': 30.0, 'wind': V2((18, 4))}
    a = a[:i] + '"ambience": ' + gd(amb) + a[j:]
    a = a.rstrip()
    assert a.endswith('}')
    a = a[:-1].rstrip() + ',\n"stand": ' + gd(STAND) + '\n}\n'
    open(f'{REPO}/data/arena_stand.tres', 'w').write(a)
    open(f'{REPO}/data/waves_stand.tres', 'w').write(tres(WAVES, '0.39 Last Stand: no wave list. stand = the spawner: hp_ramp / budget = [minute, value] '
        '(foe health multiplier and threat bought per second; past the last point they grow by hp_growth / budget_growth a minute), costs = threat per foe, '
        'formations (shape pack / wedge / line / pincer / scatter, from = first minute, weight, members with from / t / grows), encircle = the ring from '
        'every side before each boss, bosses = the chapter bosses (members marked chief end the chapter when all are down), endless_bosses loop in Endless. '
        'Elites: chance (minute - elite_from) x elite_per_min, at most elite_max, crowns a formation leader.', '1_waves_stand'))
    # cards + sets
    g = open(f'{REPO}/data/augments.tres').read()
    if '"ls_wide_lens"' not in g:
        k = g.index('"augments": {') + len('"augments": {')
        body = ',\n'.join('"%s": %s' % (cid, gd(c)) for cid, c in CARDS.items())
        g = g[:k] + '\n' + body + ',' + g[k:]
        k2 = g.index('"sets": {') + len('"sets": {')
        sbody = ',\n'.join('"%s": %s' % (sid, gd(sd)) for sid, sd in SETS.items())
        g = g[:k2] + '\n' + sbody + ',' + g[k2:]
        open(f'{REPO}/data/augments.tres', 'w').write(g)
    print('tables written')
