#!/bin/sh
# level_fetch.sh <name> <leonardo image url>: saves the raw image and builds assets/christmas/level_<name>.png
set -e
cd "$(dirname "$0")/../.."
mkdir -p tool/christmas/_level_raw
curl -sf -o "tool/christmas/_level_raw/$1.jpg" "${2%%\?*}"
python -c "from PIL import Image;import sys;im=Image.open(sys.argv[1]);assert im.size==(1024,1024),im.size;im.save(sys.argv[2])" "tool/christmas/_level_raw/$1.jpg" "tool/christmas/_level_raw/$1.png"
python tool/christmas/level_art.py finish "$1"
