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
