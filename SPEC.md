> **Superseded.** This is the v1 spec. Solvr v2 is described in [README.md](README.md), [PLAN.md](PLAN.md) and [docs/](docs/).

# Solver - TI-Nspire CX II CAS helper app (spec)

Lua app, one document `Solver.tns`: page 1 Solver, page 2 normal Calculator.

## Input
- Opens straight to the input box, cursor ready. Remembers last problem/answer between sessions.
- Smart box: type the problem the way the worksheet writes it; type is auto-detected.
- Forgiving: loose point formats (`(-8,5) (-4,0)`, `-8,5 -4,0`, `(-8,5),(-4,0)`, `and` between), implied multiplication (`2x`, `3(x+1)`, `-x`), ignores filler words from worksheet text.
- Ambiguous input -> quick pick list (number keys or arrows+enter, or click).
- menu = pick a solver by hand. History on up arrow.
- Help screen (`?`): simple examples of how to type each problem type.

## Output
- Answer first. Inline text math (`y = -5/4x - 5`), exact simplified fractions.
- Form matches the question (slope-intercept / standard / point-slope), default slope-intercept; key cycles forms incl. decimal.
- enter = all steps, scrollable; tab toggles all <-> one step per press.
- Steps at answer-key detail, each with a short label; must read as valid paper work.
- No steps available -> CAS answer, marked "answer only, no steps yet".

- Answer screen also shows: detected problem type (small gray line) and the key value (e.g. `m = -5/4`) above the answer. No hint bar.
- Step labels: short action words in a left column (`Distribute`, `Add 5`), math on the same line.
- Help screen: one example per problem type (what to type -> what it solves) + key list.

## Look
Clean light TI-style: white, TI blue (dark blue title bar, light blue answer box).

## Keys
enter solve/pick, esc back/clear, menu solver menu, tab step mode, up/down scroll/history, ctrl+c copy answer, ? help. Touchpad: click lists/menus, scroll steps.

## v1 solvers
- Lines: slope (2 points, from equation), forms, line through 2 points, parallel/perpendicular through a point, intercepts.
- Solve equations: one-variable linear (fast to type; user often uses normal solve), literal / solve for y.
- Systems: 2x2; auto method (substitution if a variable is already alone, else elimination), key re-solves with the other.
- Expand / factor / simplify.

## Build rules
- Solvers are plug-ins: one registry, each solver = detect() + solve() -> steps. Adding a solver touches nothing else.
- Parser/solver core is plain Lua that also runs on the PC; every update passes `./check.sh` before upload: test bank (user examples + ~21k random problems checked by plugging answers back in, re-expanding factors, and verifying each equation step) and a UI test on a fake Nspire.
- Calculator page: not generated yet (TI's Calculator page XML is unknown); user adds it with doc > Insert > Calculator.
- Updates: replace app, keep the previous copy in `/backup` on the calc.
- Emulator (Firebird) testing later, when the user says they are ready.

## Adding a solver
1. Make `src/solvers/<name>.lua` with one or more `C.add { id, group, name, detect, solve }` blocks (see `lines.lua`).
   `detect(ctx)` returns a score: 100+ = sure, 50 = plausible (goes in the pick list), nil = no.
2. Add it to `src/modules.lua`. It shows up in the menu under its group automatically.
3. Add fixed + random cases to `test/bank.lua`, run `./check.sh`, then `./deploy.sh`.
