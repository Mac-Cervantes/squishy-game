#!/bin/sh
# Plays the whole opening against a stand-in Roblox world and checks every property, method and
# Enum the code touches against Roblox's public API list. Run from the repo root before publishing:
#   sh tools/check/run.sh        (needs the luau CLI: set LUAU to its path)
# Any line starting "FAIL" means do not publish. It cannot prove how things look or sound.
set -e
mkdir -p tools/out
[ -f tools/out/api-dump.json ] || curl -sL -o tools/out/api-dump.json https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/Mini-API-Dump.json
python3 tools/check/gen.py "$@"
timeout 300 "${LUAU:-luau}" tools/out/test.luau
