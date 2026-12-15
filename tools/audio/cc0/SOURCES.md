# Last Stand sound bank sources (0.44)

All recordings are CC0 (public domain). jan downloaded them by hand on 2026-12-15 (kenney.nl and
opengameart.org ask AI tools not to fetch from them). Kept in `piss1\_sound_src\` (has a .gdignore) and
the project files `ls-sounds/sound_src_all.zip`. Unzip each pack so `build_ls.py SRC OUT` finds:

| Folder under SRC | Pack | Author | Page |
|---|---|---|---|
| kenney/kenney_impact-sounds | Impact Sounds | Kenney | https://kenney.nl/assets/impact-sounds |
| kenney/kenney_rpg-audio | RPG Audio | Kenney | https://kenney.nl/assets/rpg-audio |
| kenney/kenney_interface-sounds | Interface Sounds | Kenney | https://kenney.nl/assets/interface-sounds |
| kenney/kenney_casino-audio | Casino Audio | Kenney | https://kenney.nl/assets/casino-audio |
| oga/100-CC0-wood-metal-SFX | 100 CC0 metal and wood SFX | rubberduck | https://opengameart.org/content/100-cc0-metal-and-wood-sfx |
| oga/sfx_breaking_and_falling | 75 CC0 breaking / falling / hit sfx | rubberduck | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx |
| oga/80-CC0-RPG-SFX | 80 CC0 RPG SFX | rubberduck | https://opengameart.org/content/80-cc0-rpg-sfx |
| oga/80-CC0-creature-SFX | 80 CC0 creature SFX | rubberduck | https://opengameart.org/content/80-cc0-creature-sfx |
| oga/ind/hits | 37 hits/punches (.7z) | qubodup | https://opengameart.org/content/37-hitspunches |
| oga/swishes/swishes | Swishes Sound Pack | artisticdude | https://opengameart.org/content/swishes-sound-pack |
| oga/magical_1..7.ogg | Magic Spell SFX | jaggedstone | https://opengameart.org/content/magic-spell-sfx |
| oga/wood_and_metal_vol.2_0 | Wood and Metal Sound Effects Vol. 2 (.aif) | ogrebane | https://opengameart.org/content/wood-and-metal-sound-effects-volume-2 |
| oga/sword_* | 20 Sword Sound Effects | starninjas | https://opengameart.org/content/20-sword-sound-effects-attacks-and-clashes |

Synth layers (sub thumps, electric crackle, blast noise) are generated in `build_ls.py` (own work).
Needs python with numpy, scipy, soundfile and ffmpeg on PATH. `wave_mix.py` renders a 30 s test wave.
