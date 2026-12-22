#!/bin/sh
# Draws preview pictures of the carnival into tools/out/. From the repo root:
#   sh tools/render/run.sh            (needs luau, node with playwright, and `npm i three` in tools/render)
set -e
sh tools/check/run.sh --scene > tools/out/run.txt
grep '^SCENE' tools/out/run.txt | cut -c6- > tools/render/scene.json
rm -rf tools/render/gui && mkdir -p tools/render/gui
python3 - <<'PY'
import re
for line in open('tools/out/run.txt'):
    m = re.match(r'GUI (.+?) (\[.*)$', line)
    if m:
        open('tools/render/gui/' + re.sub(r'[^A-Za-z0-9-]+', '_', m.group(1)) + '.json', 'w').write(m.group(2))
PY
cd tools/render
python3 -m http.server 8766 >/dev/null 2>&1 &
SP=$!
sleep 1
for v in ${VIEWS:-spawn machine tent top wide}; do node shot.js ../out/preview-$v.png "?v=$v" 2>&1 | grep -v Driver || true; done
# interface snapshots, drawn over the arrival picture where the screen is see-through
cp ../out/preview-spawn.png bg.png
for f in ${GUIS:-gui/*.json}; do n=$(basename $f .json); node shot.js ../out/gui-$n.png "?f=$n&bg=bg.png" gui.html 2>&1 | grep -v Driver || true; done
kill $SP
