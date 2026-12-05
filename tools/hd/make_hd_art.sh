#!/bin/sh
# 0.8: rebuilds the 32 px HD art (k = 4/3) into art/sprites and art/floors.
set -e
cd "$(dirname "$0")/../.."
python3 tools/hd/hd_sprites.py /tmp/rr_hd 1.3333
python3 tools/hd/hd_animate.py /tmp/rr_hd/flat /tmp/rr_hd 1.3333
cp /tmp/rr_hd/*.png art/sprites/
python3 tools/hd/hd_floor.py /tmp/rr_hd_floor 1.3333
cp /tmp/rr_hd_floor/town_base.png /tmp/rr_hd_floor/town_lamps.png /tmp/rr_hd_floor/town_lanterns.png art/floors/
