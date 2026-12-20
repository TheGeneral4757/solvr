# Solvr

[![CI](https://github.com/TheGeneral4757/solvr/actions/workflows/ci.yml/badge.svg)](https://github.com/TheGeneral4757/solvr/actions/workflows/ci.yml)

A step-by-step math solver for the **TI-Nspire CX II CAS**. Type a problem the way the worksheet writes it, or pick it from a menu and fill in boxes with the number keys. Solvr gives the answer in the form the question asks for, and shows the work the way you would write it on paper, with a plain-English reason for every step.

By James Thiessen ([TheGeneral4757](https://github.com/TheGeneral4757)).

## Screenshots

| Home | Steps | Teach | About |
|---|---|---|---|
| ![Home screen](docs/img/home.png) | ![Quadratic formula steps](docs/img/steps.png) | ![Teach page](docs/img/teach.png) | ![About screen](docs/img/about.png) |

## What it does

- **50 solvers in 10 groups**, from slope to rational equations (full list in [docs/solver-catalog.md](docs/solver-catalog.md)).
- **Number keys first.** On the home screen, digits open groups. Guided forms take numbers, `(-)` and `/`. Letters are only needed for variables.
- **Smart box.** Press `tab` and type `perp 2x+y=6 (4,-4)` or `x^2-5x+6<0`. Solvr works out the problem type. When it isn't sure, it lists the likely types, with the one you use most at the top.
- **Paper-style steps.** Each `=` lines up, "+5 under both sides" is written in, the changed part is highlighted, and every answer is checked. Extraneous answers are crossed out.
- **Explain mode** (key `1`) adds a short "why" line to each step.
- **Teach mode** (key `5`) gives a 5-page lesson using your numbers: what kind of problem it is, the plan, the work with calculator keystrokes, mistakes to watch for, and vocabulary.
- **Compare my answer** (key `6`) says whether your answer matches, even in a different form, and points to the step to check.
- **Graph** (key `7`), **formula card** (key `3`), **copy** (key `4`), **edit and re-solve** (key `0`).
- **Other forms and methods** with `left`/`right`: slope-intercept, standard or point-slope; factoring, quadratic formula or completing the square; inequality, interval or set-builder; exact or decimal.
- **Several problems at once**: separate them with `;` and flip between them with `(` and `)`.
- Remembers your forms, settings, recent problem types and last answer (`ans`) in the document.

## Groups

| Key | Group | Examples |
|---|---|---|
| 1 | Lines | slope from 2 points, line through 2 points, parallel/perpendicular through a point, forms, intercepts |
| 2 | Equations | linear, absolute value, solve for a letter |
| 3 | Inequalities | linear, compound (and/or, 3-part), absolute value, with a number line |
| 4 | Systems | 2 equations (substitution or elimination), 3 equations |
| 5 | Quadratics | factoring / formula / completing the square / square roots, complex roots, discriminant, vertex form, quadratic inequalities |
| 6 | Polynomials | expand, factor (GCF, trinomials, grouping, squares, cubes), long and synthetic division, classify |
| 7 | Rational | simplify, multiply/divide, add/subtract with the LCD, excluded values, rational equations |
| 8 | Exponents & radicals | exponent rules, simplify radicals, rational exponents, radical and exponential equations |
| 9 | Functions | evaluate, composition, inverse, table of values, domain and range, is it a function |
| 0 | Stats | linear regression (line of best fit, sums table, residuals, predictions) |
| menu | Word problems | consecutive integers, distance/rate/time, mixture, percent, simple interest |

## Install

1. Download `Solvr.tns` from the [latest release](../../releases/latest).
2. Send it to the calculator with TI-Nspire Computer Link, the TI-Nspire CX Student Software, or the `nspire` command-line tool.
3. Open `Solvr.tns`. It needs OS 5.x or later on a CX II.

**Calculator page (optional):** with Solvr open, press `ctrl` + `doc` and pick Calculator. Then save. You can then flip between Solvr and a normal calculator with `ctrl` + left/right.

### solvr-link (optional PC tool)

Backs up and restores Solvr's saved data, sends notes, and installs or updates `Solvr.tns` over USB. Linux tarball, AUR package `solvr-link` and Windows zip are on the [releases page](../../releases/latest). Packaging details: [packaging/README.md](packaging/README.md).

## Quick start

| You want | Do this |
|---|---|
| Equation of the line through (-8, 5) and (-4, 0) | `1` Lines, `2`, type `-8 5 -4 0` (space moves to the next box), `enter` |
| Solve x^2 - 4x + 1 = 0 | `5` Quadratics, `1`, type `1 -4 1`, `enter` |
| Anything, typed | `tab`, type `3(x-2)=x+4`, `enter` |
| See the work | `enter` on the answer. `1` turns explaining on. |
| Learn it | `5` on the answer. |

All keys are in [docs/keys.md](docs/keys.md). On the calculator, `?` shows help for the screen you're on.

## solvr-link

A Rust CLI (`solvr-link`) for a USB-connected calculator. Every command takes `--json`.

| Command | Does |
|---|---|
| `info`, `ls`, `state` | calculator info, file list, Solvr's saved state |
| `backup`, `backups`, `restore` | save, list and put back Solvr's data |
| `send-note`, `send`, `sent` | send a note or a file; list what was sent |
| `install`, `update [--check]` | install `Solvr.tns`; update it from GitHub releases |
| `log`, `about`, `credits` | tool log, version, credits |

`solvr-link-mcp` is an MCP server over stdio for the same functions. Example Claude Code config (`.mcp.json`):

```json
{ "mcpServers": { "solvr-link": { "command": "solvr-link-mcp" } } }
```

Build and test: `cd link && cargo test`. Tests that need local calculator-saved files skip unless `SOLVR_LOCAL_FIXTURES` points at them.

## Settings

`menu` > Solvr > Settings: line form, fractions or decimals, whether steps open in answer-key or explain mode, steps all at once or one at a time, font size, systems method and quadratic method.

## Development

Requirements: `lua5.1`, `luac5.1`, and [Luna](https://github.com/ndless-nspire/Luna) (only to make the `.tns`).

```sh
./check.sh     # test bank (~35,000 checks), math layout test, build, syntax check, UI test
./package.sh   # dist/solvr.lua -> dist/Solvr.tns (LUNA=path/to/luna)
./deploy.sh    # check, package, then upload to a connected calculator (old copy goes to /backup)
lua5.1 tools/catalog.lua   # refresh docs/solver-catalog.md
```

`tools/shots/` renders every screen of the fake calculator to PNG files for layout checks.

- [docs/architecture.md](docs/architecture.md): how the pieces fit together.
- [docs/adding-a-solver.md](docs/adding-a-solver.md): add a new problem type.
- [docs/solver-catalog.md](docs/solver-catalog.md): every solver, with what to type.
- [docs/keys.md](docs/keys.md): every key.
- [CHANGELOG.md](CHANGELOG.md)

See [CONTRIBUTING.md](CONTRIBUTING.md). CI runs `./check.sh` and `cargo test` on every push and pull request. Pushing a `v*` tag builds `Solvr.tns` and attaches it to a GitHub release, with notes from the changelog.

## Credits and legal

By James Thiessen (TheGeneral4757).

Copyright © 2026 James Thiessen. GPL-3.0, no warranty. See [LICENSE](LICENSE).

Credits: [Luna](https://github.com/ndless-nspire/Luna) by Olivier Armand (MPL 1.1) packages the `.tns`; libnspire talks to the calculator over USB.

Not affiliated with Texas Instruments. TI-Nspire is a trademark of Texas Instruments.
