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
