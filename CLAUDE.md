# Solvr (TI-Nspire CX II CAS step-by-step solver)

Lua 5.1 app (Nspire apilevel 2.4). Source in `src/`, bundled by `build.lua` into `dist/solvr.lua`, packaged into `dist/Solvr.tns` with Luna. Design decisions: `PLAN.md`. How it fits together: `docs/architecture.md`.

## Commands

| Command | Does |
|---|---|
| `./check.sh` | Must pass before every commit: test bank, mathdraw test, build, `luac -p`, UI test on a fake Nspire |
| `lua5.1 test/bank.lua` | Solver tests only (fast) |
| `./deploy.sh` | check + package + `solvr-link install` to a USB-connected calculator: saved state carried over, old copy in `/backup`, verified, rolled back on failure |
| `lua5.1 tools/catalog.lua` | Regenerate `docs/solver-catalog.md` after adding or renaming solvers |
| `lua5.1 tools/shots/shots.lua <metrics.lua> <ops.txt> ["p1;p2"]` then `python3 tools/shots/render.py <ops.txt> <outdir>` | PNG screenshots of every screen (`tools/shots/metrics.py <out>` makes the metrics). Use them to review layout. |

Luna lives at `~/GitHub/Luna/luna` (override with `LUNA=`).

## Rules

- Adding a solver: follow `docs/adding-a-solver.md`. Every solver needs `example`, `form`, `formula`, `teach`. Its example must auto-detect itself (the bank enforces this). Add fixed and random self-checking cases to `test/bank.lua`. New files go in `src/modules.lua`.
- `detect` scores: 100+ auto-solves when it is the strict top; lower scores go into a pick list. Check that new solvers don't steal other solvers' inputs (the example test catches most of this).
- Step math is plain text (`x = (4 ± √12)/2`); `src/mathdraw.lua` draws it in 2D. Steps align on a single `=`, `<`, `>`, `≤` or `≥`. `why` lines must stay short and simple.
- Unicode used in strings: `≤ ≥ ≠ ± √ ≈`. Use byte escapes (`\226\137\164`) in Lua source.
- Keys: esc only goes back; ctrl+del (clearKey) clears; letters are typed only for variables. Keep keypad-first input.
- Plain hyphens and straight quotes in docs. No em dashes.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Releases

Semver. Add a `## [x.y.z] - date` section to `CHANGELOG.md` (the About screen's "What's new" and the release notes both read it), bump `VERSION` in `src/core.lua`, then push a `vx.y.z` tag. `.github/workflows/release.yml` builds `Solvr.tns` and creates the GitHub release. Tag only after James has tested the build on the real calculator.

## Hardware testing

When the calculator is needed, say "turn on calc" in chat, wait about 10 s (background `sleep`), then go on with `./deploy.sh`. `lsusb | grep 0451:e022` shows whether it is connected.

Emulator (no calc needed): `~/GitHub/nspire-emu/send.sh` sends `dist/Solvr.tns` to Firebird (starts it if closed), `~/GitHub/nspire-emu/shot.sh out.png` screenshots it. See that folder's README. The emulator does not replace James's test on the real calc before a tag.

## Open

- Calculator page: TI.Calculator card XML is unknown. James made a reference document (`calcref`) on the calculator to copy it from. The .tns parts are DES-XOR encrypted; the keystream is in `~/GitHub/Luna/luna.c`.
