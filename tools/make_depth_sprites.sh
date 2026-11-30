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
