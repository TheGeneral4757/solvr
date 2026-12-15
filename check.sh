#!/bin/sh
# Every change must pass this before it goes on the calculator.
set -e
cd "$(dirname "$0")"
lua5.1 test/bank.lua | tail -1
lua5.1 build.lua
luac5.1 -p dist/solver.lua
lua5.1 test/ui.lua
