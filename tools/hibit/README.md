# Hi-bit pixel art mock-ups (2026-12-14)

jan asked for pixel art "like Eastward" (and Owlboy). Mock-ups only, nothing in the game uses this yet.

- `hibit.py`: `render_ss` renders a tools/art_b SDF model at 2 screen px per art pixel (3x3 supersampled, small glowing
  parts kept), `shade_hb` shades it like hand pixel art: looks `east` (near-black outline, 3 tones, earthy) and `owl`
  (coloured sel-out outline, 4 tones, brighter), plus a normal map and an emission mask.
- `ground.py`: paints a ground at art resolution (cobbles, grass tufts / clumps, soil, pebbles) + height for a normal map.
- `props_hb.py`: cottages, clump trees, bushes, well, lamppost, ruins, rope bridge, clouds.
- `scenes/hamlet.py` (A Hearthwick, Eastward-like) and `scenes/skyhold.py` (B Skyhold, Owlboy-like).
- `python3 build_scene.py scenes/hamlet.py OUT east` (`HB_NIGHT=1` = lit windows) writes ground, sprites and scene.json.
- `godot/`: viewer that lights a built scene (normal maps, sun, lamp / window lights, cast shadows, dapple, mist, motes, grade):
  `xvfb-run -a godot --path godot --rendering-driver opengl3 --write-movie OUT/f.png --fixed-fps 20 --quit-after 80 -- --scene=OUT --mode=day|night`.
  Gotchas: GL Compatibility lights at most 16 lights per item (the ground is tiled), Light2D z range must cover the
  sprites' z_index, and the light texture is an Image (a GradientTexture2D came out empty).
- `python3 sheet.py OUT`: every runner, tower and foe as today / look A / look B.
