#!/bin/sh
# Check, package and send Solver.tns to the calculator, keeping the previous copy in /backup.
set -e
cd "$(dirname "$0")"
./check.sh
LUNA="${LUNA:-$HOME/GitHub/Luna/luna}"
"$LUNA" dist/solver.lua dist/Solver.tns
if nspire ls / | grep -qx "Solver.tns"; then
  nspire ls / | grep -qx "backup/" || nspire mkdir /backup
  nspire ls /backup | grep -qx "Solver.tns" && nspire rm /backup/Solver.tns
  nspire move /Solver.tns /backup/Solver.tns
fi
nspire upload dist/Solver.tns /
nspire ls /
