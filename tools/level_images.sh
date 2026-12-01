#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
# tools/level_images.sh
#   Redraws docs/level-images/: room_<id>.png for every room and world.png for the map.
#   Geometry only (tools/render.sh, no solve), enlarged with sharp pixels (4x rooms, 3x map)
#   so they can be marked up on a tablet. Run it after every room change and commit the result.
tools/render.sh >/dev/null 2>&1 || true
python3 -c 'import PIL' 2>/dev/null || python3 -m pip install --quiet pillow
rm -rf docs/level-images
mkdir -p docs/level-images
python3 - <<'PY'
import glob, os
from PIL import Image
for f in sorted(glob.glob("build/renders/*_preview.png")):
    name = os.path.basename(f).replace("_preview", "")
    k = 3 if name == "world.png" else 4
    im = Image.open(f)
    im.resize((im.width * k, im.height * k), Image.NEAREST).save("docs/level-images/" + name)
PY
echo "wrote $(ls docs/level-images | wc -l) images to docs/level-images/"
