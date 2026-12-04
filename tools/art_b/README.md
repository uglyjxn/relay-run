# Style-B art tools (0.24, jan's pick "B Painted")

Units, towers, the core and the map props are 3D models built from SDF primitives (`models*.py`, `props.py`),
rendered orthographically at 28 degrees to pixel art (`sdf.py`) and shaded with hue-shifted OKLab ramps,
8 soft tones, no outline (`shade.py`, style `painted`). Python 3 + numpy + Pillow.

- `anim.py` auto-rigs the walkers (legs, arms, body bob; tripod gait for Broodsack / Mite) and poses them per frame.
- `build_game.py OUT [keys]` renders every atlas the game uses into OUT (units: 5 facings x 4 walk frames (+2 dash);
  Ballista / Mortar: 32 aim steps (Ballista x3 reload rows); Bell: 7 swing angles; C.D.S.: 4 dispense frames) and OUT/meta.json.
- `install_game.py OUT REPO [FLOORDIR]` copies them to `art/hd2/` with white flash atlases and `.import` stubs and writes
  `scripts/hd2_meta.gd`. Run Godot with `--headless --import` afterwards.
- Floors: `maps2.py OUT [names]` paints the calm floors (floor.png, floor_n.png normal map, props/, scene.json), then
  `mapview/` (a tiny Godot project) renders them lit: day with sun shadows, night with lamp lights.
  `art/floors/<floor>_base.png` = the day render, `<floor>_lamps.png` = night render minus the tinted day render
  (an additive light layer). See the 0.24 notes in README.md for the exact commands.
