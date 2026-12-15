"""0.42: the Emberbrook Last Stand floor bake (like stand_floor.py): emberbrook_ls without the keep sprite (the game
draws the keep), the keep's glow kept as a free light, dusk without motes or rays."""
import os, importlib.util
HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location('ember_base', os.path.join(HERE, 'emberbrook_ls.py'))
_b = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(_b)
for _k in dir(_b):
    if not _k.startswith('__'):
        globals()[_k] = getattr(_b, _k)
_core = [it for it in _b.ITEMS if it[0] == 'core'][0]
_kl = _b.KINDS['core'][5].get('light', {})
ITEMS = [it for it in _b.ITEMS if it[0] != 'core']
LIGHTS = [dict(x=_core[1], y=_core[2] + _kl.get('dy', 0), color=_kl.get('color'), energy=_kl.get('energy', 1.0),
               radius=_kl.get('radius', 150))]
ENV = dict(_b.ENV)
ENV['bake'] = dict(_b.ENV['dusk'], motes='#00000000', rays=False)
