#!/bin/sh
# Turn dist/solvr.lua into dist/Solvr.tns. Run ./check.sh first.
set -e
cd "$(dirname "$0")"
LUNA="${LUNA:-$HOME/GitHub/Luna/luna}"
"$LUNA" dist/solvr.lua dist/Solvr.tns
