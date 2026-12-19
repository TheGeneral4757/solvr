#!/bin/sh
# Check, package and send Solvr.tns to the calculator, keeping the previous copy in /backup.
set -e
cd "$(dirname "$0")"
./check.sh
./package.sh
if nspire ls / | grep -qx "Solvr.tns"; then
  nspire ls / | grep -qx "backup/" || nspire mkdir /backup
  nspire ls /backup | grep -qx "Solvr.tns" && nspire rm /backup/Solvr.tns
  # on-calc copy/move is refused (OS 6.4), so round-trip the old copy through the PC
  rm -rf dist/old && mkdir -p dist/old
  nspire download /Solvr.tns dist/old/
  nspire upload dist/old/Solvr.tns /backup/
fi
nspire upload dist/Solvr.tns /
nspire ls /
