#!/bin/sh
# Check, package and send Solvr.tns to the calculator, keeping the previous copy in /backup.
set -e
cd "$(dirname "$0")"
./check.sh
./package.sh
if nspire ls / | grep -qx "Solvr.tns"; then
  nspire ls / | grep -qx "backup/" || nspire mkdir /backup
  nspire ls /backup | grep -qx "Solvr.tns" && nspire rm /backup/Solvr.tns
  nspire move /Solvr.tns /backup/Solvr.tns
fi
nspire upload dist/Solvr.tns /
nspire ls /
