#!/bin/sh
# Every change must pass this before it goes on the calculator.
set -e
cd "$(dirname "$0")"
mkdir -p dist
lua5.1 test/bank.lua | tail -1 | tee dist/bank.txt
sed -n 's/^\([0-9]*\) passed.*/\1/p' dist/bank.txt > dist/tests.txt
lua5.1 test/mathdraw.lua
lua5.1 build.lua
luac5.1 -p dist/solvr.lua
lua5.1 test/ui.lua
lua5.1 test/viewer.lua
