#!/bin/sh
# Rebuilds art/sprites/*.png (alpha 0.4 "deep" look, jan's option B) from the flat 0.3 sprites.
# Grounded big things (towers, core, Heavy, Breaker) get the 2 px raised base; small foes,
# the runner and flyers get the same lighting without the base.
set -e
cd "$(dirname "$0")/.."
python3 tools/shade.py tools/sprites-0.3-flat /tmp/rr_deep 1.7 2
python3 tools/shade.py tools/sprites-0.3-flat /tmp/rr_soft 1.4 0
for f in ballista bell mortar coil core heavy breaker; do cp /tmp/rr_deep/$f.png art/sprites/$f.png; done
for f in player grunt mender hunter darter harrier; do cp /tmp/rr_soft/$f.png art/sprites/$f.png; done
# alpha 0.5: tower upgrade-stage looks (<tower>_<path>_<stage>.png, 28 px), same raised-base lighting
python3 tools/tower_stages.py /tmp/rr_stage_flat
python3 tools/shade.py /tmp/rr_stage_flat /tmp/rr_stage_deep 1.7 2
cp /tmp/rr_stage_deep/*_[01]_[12].png art/sprites/
# alpha 0.6: frame animations (<name>@<frame>.png); heavy and breaker keep the raised base
python3 tools/animate.py tools/sprites-0.3-flat /tmp/rr_anim_flat
mkdir -p /tmp/rr_anim_big && cp /tmp/rr_anim_flat/heavy@*.png /tmp/rr_anim_flat/breaker@*.png /tmp/rr_anim_big/
python3 tools/shade.py /tmp/rr_anim_flat /tmp/rr_anim_soft 1.4 0
python3 tools/shade.py /tmp/rr_anim_big /tmp/rr_anim_deep 1.7 2
cp /tmp/rr_anim_soft/*@*.png art/sprites/ && cp /tmp/rr_anim_deep/*@*.png art/sprites/
