"""0.41 Last Stand floors from the approved mock-up scenes (Hearthwick = hamlet4, Ashen Court = ashen4): the same
ground and props, without units, towers, the runner and the keep (the game draws those), dusk light with the keep's
glow kept as a free light, no motes. Set HB_BASE=hamlet4|ashen4 (build_scene loads this file as the scene)."""
import os, importlib.util
HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location('stand_base', os.path.join(HERE, os.environ.get('HB_BASE', 'hamlet4') + '.py'))
_b = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(_b)
for _k in dir(_b):
    if not _k.startswith('__'):
        globals()[_k] = getattr(_b, _k)
ITEMS = [it for it in _b.ITEMS if _b.KINDS[it[0]][0] == 'pix' and it[0] != 'keep']
_kl = _b.KINDS['keep'][5].get('light', {})
LIGHTS = [dict(x=_b.KX * ZOOM, y=(_b.KY + _kl.get('dy', 0)) * ZOOM, color=_kl.get('color', '#ffb070'), energy=_kl.get('energy', 1.0),
               radius=_kl.get('radius', 150) * ZOOM)]
ENV = dict(_b.ENV)
ENV['bake'] = dict(_b.ENV['dusk'], motes='#00000000', rays=False)

# 0.44: the zoomed-out Last Stand view needs a bigger floor (HB_PAD=0 bakes the old 854 x 480 one)
if os.environ.get('HB_PAD', '1') == '1':
    import sys as _sys
    _sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import stand_pad
    _FILL = {
        'hamlet4': [('tree0', 5, 14), ('tree1', 5, 12), ('tree2', 3, 16), ('bush0', 4, 6), ('bush2', 4, 5), ('dead0', 1.5, 10),
                    ('dead1', 1.5, 8), ('graves', 1, 10), ('graves2', 1, 8), ('barrel', 1, 4), ('crate', 1, 4),
                    ('pumpkins', 1, 4), ('fence', 1.2, 10), ('house0', 0.6, 30), ('house2', 0.5, 30)],
        'ashen4': [('dead0', 4, 10), ('dead1', 4, 8), ('rubble0', 3, 6), ('rubble1', 3, 6), ('rubble2', 2, 8),
                   ('pillar0', 1.5, 8), ('pillar1', 1.5, 8), ('fallen0', 1.5, 12), ('fallen1', 1.5, 12), ('bones0', 2, 5),
                   ('bones1', 2, 5), ('graves', 1.5, 10), ('graves2', 1.5, 8), ('wall1', 0.8, 26), ('bush0', 1.5, 6),
                   ('tree1', 1.5, 12)],
    }[os.environ.get('HB_BASE', 'hamlet4')]
    stand_pad.pad(globals(), _FILL, seed=31)
