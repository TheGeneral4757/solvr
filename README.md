# Solvr

[![CI](https://github.com/TheGeneral4757/solvr/actions/workflows/ci.yml/badge.svg)](https://github.com/TheGeneral4757/solvr/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/TheGeneral4757/solvr)](https://github.com/TheGeneral4757/solvr/releases/latest)
[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue)](LICENSE)

**A step-by-step math solver for the TI-Nspire CX II CAS.**

Type a problem the way the worksheet writes it, or pick it from a menu and fill in boxes with the number keys. Solvr gives the answer in the form the question asks for and shows the work the way you would write it on paper, with a plain-English reason for every step. A companion PC tool, **solvr-link**, backs up your calculator, installs updates without losing your data, and lets an AI assistant send you notes and worked problems.

| | | |
|---|---|---|
| ![Home screen](docs/img/home.png) | ![Quadratic formula, step by step](docs/img/steps.png) | ![Teach mode lesson](docs/img/teach.png) |

## Contents

- [Highlights](#highlights)
- [Screenshots](#screenshots)
- [What it can do](#what-it-can-do)
- [Problem types](#problem-types)
- [Install](#install)
- [Quick start](#quick-start)
- [solvr-link (PC tool)](#solvr-link-pc-tool)
- [Roadmap](#roadmap)
- [Documentation](#documentation)
- [Development](#development)
- [Credits and legal](#credits-and-legal)

## Highlights

- **51 solvers in 10 groups**, from slope to linear regression.
- **Work you can copy onto paper**: lined-up equals signs, "-1 under both sides", crossed-out terms, and a check of every answer.
- **Explains and teaches**: a short reason on each step, or a 5-page lesson built from your own numbers.
- **Keypad first**: number keys open groups and fill in boxes. Letters are only needed for variables.
- **Keeps your data safe**: history, settings and notes live in the document, are backed up when you plug in, and survive updates.

## Screenshots

**Solving**

| Pick a type and fill in boxes | Answer in the asked-for form | Smart box reads what you type |
|---|---|---|
| ![Guided form](docs/img/form.png) | ![Result](docs/img/result.png) | ![Smart box hint](docs/img/smart-box.png) |
| **Not sure? Pick from a short list** | **Several problems at once** | **Every group on a number key** |
| ![Pick list](docs/img/pick.png) | ![Several problems](docs/img/multi.png) | ![Lines group](docs/img/group.png) |

**Steps and learning**

| Explain mode | Systems | Factoring |
|---|---|---|
| ![Steps with reasons](docs/img/explain.png) | ![Substitution steps](docs/img/system.png) | ![Factoring by grouping](docs/img/factor.png) |
| **Synthetic division, laid out** | **Compare my answer** | **Graph** |
| ![Synthetic division](docs/img/synthetic.png) | ![Compare answer](docs/img/compare.png) | ![Graph](docs/img/graph.png) |
| **Linear regression** | **Best-fit line** | **Number line** |
| ![Regression result](docs/img/regression.png) | ![Regression graph](docs/img/regression-graph.png) | ![Number line](docs/img/numline.png) |

**Your calculator, linked**

| Notices on the home screen | Inbox | A worked problem from the PC |
|---|---|---|
| ![Home with notices](docs/img/home-notices.png) | ![Inbox](docs/img/inbox.png) | ![Inbox item](docs/img/inbox-read.png) |
| **Settings** | **About** | |
| ![Settings](docs/img/settings.png) | ![About](docs/img/about.png) | |

## What it can do

### Solve
- **Guided forms** for every problem type: number keys, `(-)` for negatives, `3/4` for fractions, `ans` for the last answer, with a live preview.
- **Smart box**: press `tab` and type `perp 2x+y=6 (4,-4)` or `x^2-5x+6<0`. Solvr works out the problem type and shows what it found as you type. When it isn't sure, it lists the likely types, with the one you use most at the top.
- **Type-it-all line** on forms: type the whole problem and `enter` fills the boxes.
- **Several problems at once**: separate them with `;` and flip between them with `(` and `)`.
- **Other forms and methods** with `left`/`right`: slope-intercept, standard or point-slope; factoring, quadratic formula or completing the square; inequality, interval or set-builder; exact or decimal.
- **Rounding** on key `9`: Auto, 1, 2 or 3 decimal places.

### Show the work
- **Paper-style steps**: each `=` lines up, the operation is written under both sides, cancelled terms are struck through, and division is laid out like on paper. Extraneous answers are crossed out.
- **Explain mode** (key `1`): a short "why" line on each step.
- **Teach mode** (key `5`): a 5-page lesson with your numbers: what kind of problem it is, the plan, the work with calculator keystrokes, mistakes to watch for, and vocabulary.
- **Compare my answer** (key `6`): says whether your answer matches, even in a different form, and points to the step to check.
- **Graph** (key `7`), **formula card** (key `3`), **copy** (key `4`), **edit and re-solve** (key `0`).

### Remember
- Your forms, settings, recent problem types, history and last answer are saved in the document.
- Closing the document after a change asks "Save changes?" so nothing is lost by accident.
- **Inbox**: notes and worked problems sent from the PC, with a "new" count on the home screen.
- **About** shows the last backup, how much room your saved data takes, and how much is left on the calculator.

## Problem types

| Key | Group | Examples |
|---|---|---|
| 1 | Lines | slope from 2 points, line through 2 points, parallel/perpendicular through a point, forms, intercepts |
| 2 | Equations | linear, absolute value, solve for a letter |
| 3 | Inequalities | linear, compound (and/or, 3-part), absolute value, with a number line |
| 4 | Systems | 2 equations (substitution or elimination), 3 equations |
| 5 | Quadratics | factoring, formula, completing the square, square roots, complex roots, discriminant, vertex form, quadratic inequalities |
| 6 | Polynomials | expand, factor (GCF, trinomials, grouping, squares, cubes), long and synthetic division, classify |
| 7 | Rational | simplify, multiply/divide, add/subtract with the LCD, excluded values, rational equations |
| 8 | Exponents & radicals | exponent rules, simplify radicals, rational exponents, radical and exponential equations |
| 9 | Functions | evaluate, composition, inverse, table of values, domain and range, is it a function |
| 0 | Statistics | linear regression: line of best fit, sums table, residuals, predictions |
| menu | Word problems | consecutive integers, distance/rate/time, mixture, percent, simple interest |

Science (right arrow on the home screen):

| Key | Group | Examples |
|---|---|---|
| 1 | Chem | periodic table, elements, electron configurations, molar mass, moles, naming, balancing, stoichiometry, gas laws, molarity, pH, Lewis and VSEPR |
| 2 | Bio | Punnett squares, plus cards for cells, division, energy, DNA, body systems, taxonomy and vocab |
| 3 | Physics | motion, projectiles, forces, energy, circuits, waves and optics, momentum, heat, formula cards |

Sig figs, scientific notation and unit conversion work in every science group.

Every solver, with what to type: [docs/solver-catalog.md](docs/solver-catalog.md).

## Install

### On the calculator

1. Download `Solvr.tns` from the [latest release](https://github.com/TheGeneral4757/solvr/releases/latest).
2. Send it to the calculator with TI-Nspire Computer Link, the TI-Nspire CX Student Software, solvr-link (`solvr-link install Solvr.tns`), or the `nspire` command-line tool.
3. Open `Solvr.tns`. It needs a CX II with OS 5.x or later.

**Calculator page (optional):** with Solvr open, press `ctrl` + `doc`, pick Calculator and save. Then flip between Solvr and a normal calculator with `ctrl` + left/right.

### On the PC (optional)

solvr-link comes with each release:

| System | Download |
|---|---|
| Linux | `solvr-link-linux-x86_64.tar.gz`, or the AUR package `solvr-link` |
| Windows | `solvr-link-windows-x86_64.zip` (the calculator may need the WinUSB driver, see below) |

Setup details, including the Windows driver and automatic backup on plug-in: [packaging/README.md](packaging/README.md) and [link/service/README.md](link/service/README.md).

## Quick start

| You want | Do this |
|---|---|
| Equation of the line through (-8, 5) and (-4, 0) | `1` Lines, `2`, type `-8 5 -4 0` (space moves to the next box), `enter` |
| Solve x^2 - 4x + 1 = 0 | `5` Quadratics, `1`, type `1 -4 1`, `enter` |
| Anything, typed | `tab`, type `3(x-2)=x+4`, `enter` |
| See the work | `enter` on the answer. `1` turns explaining on. |
| Learn it | `5` on the answer. |
| Change the settings | `menu` > Solvr > Settings |

Keys: `esc` only goes back, `ctrl` + `del` clears. On the calculator, `?` shows help for the screen you're on. Every key: [docs/keys.md](docs/keys.md).

**Settings:** line form, fractions or decimals, decimal places, whether steps open in answer-key or explain mode, all steps at once or one at a time, paper or compact work, arithmetic steps, font size, systems method and quadratic method.

## solvr-link (PC tool)

`solvr-link` works with a calculator plugged in over USB. Every command can print JSON with `--json`.

```sh
solvr-link info                 # name, OS, free and total storage
solvr-link backup               # copy Solvr.tns and its saved data to the PC
solvr-link restore <name>       # put a backup back (the current copy is backed up first)
solvr-link install Solvr.tns    # install a new build, keeping history, settings and Inbox
solvr-link update --check       # is there a newer release? marks "Update ready" on the calculator
solvr-link send-note --title "Test Friday" --body "Chapter 5"
solvr-link log                  # who did what, and when
```

- **Updates keep your data.** The old copy goes to `/backup` on the calculator, the new one is checked after upload, and a failed install is rolled back.
- **Backup on plug-in** (Linux): plug the calculator in and a notification says "Solvr backed up". Unchanged files are not copied again.
- **AI assistant support.** `solvr-link-mcp` is an MCP server, so an assistant like Claude can read your history, send you a worked problem, and back up the calculator. Anything that replaces a file on the calculator asks you first.

Full guide with every command, the MCP tools and where backups are kept: [docs/solvr-link.md](docs/solvr-link.md).

## Roadmap

| Version | Status | What's in it |
|---|---|---|
| 2.1 | Released | Linear regression, rounding, paper-style work, smart box hints |
| **3.0 Link** | **Released** | solvr-link, MCP server, updates that keep your data, backup on plug-in, Inbox |
| **3.1 Subjects and notes** | **Released** | A subject bar, notes, a document viewer, study stats, more regression types, a light theme |
| **3.2 Science** | **Released** | Scientific notation and sig figs, chemistry, biology, physics |
| 3.3 Earth and computer science | Next | Astronomy, geologic time, ecology, half-life; number bases, data units, Boolean algebra, networking |
| 3.4 GUI and packs | Planned | A desktop app for solvr-link, subject packs, turning slides into notes |

Details and ideas under consideration: [PLAN-v3.md](PLAN-v3.md).

## Documentation

| Doc | For |
|---|---|
| [docs/solver-catalog.md](docs/solver-catalog.md) | Every solver, with what to type |
| [docs/keys.md](docs/keys.md) | Every key on every screen |
| [docs/solvr-link.md](docs/solvr-link.md) | The PC tool and MCP server |
| [packaging/README.md](packaging/README.md) | Installing solvr-link on Linux and Windows |
| [link/service/README.md](link/service/README.md) | Backup on plug-in |
| [docs/architecture.md](docs/architecture.md) | How the pieces fit together |
| [docs/state.md](docs/state.md) | The saved-data format |
| [docs/adding-a-solver.md](docs/adding-a-solver.md) | Adding a problem type |
| [CHANGELOG.md](CHANGELOG.md) | What changed in each release |

## Development

Requirements: `lua5.1`, `luac5.1`, [Luna](https://github.com/ndless-nspire/Luna) (only to make the `.tns`), and Rust with `libusb` for solvr-link.

```sh
./check.sh                  # test bank (~35,000 checks), math layout test, build, syntax check, UI test
./package.sh                # dist/solvr.lua -> dist/Solvr.tns (LUNA=path/to/luna)
./deploy.sh                 # check, package, install on a connected calculator (keeps saved data)
cd link && cargo test       # solvr-link tests
lua5.1 tools/catalog.lua    # refresh docs/solver-catalog.md
```

`tools/shots/` renders every screen of a simulated calculator to PNG (the images in this README come from it).

Contributions are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md). CI runs `./check.sh` and `cargo test` on every push and pull request. Pushing a `v*` tag builds `Solvr.tns` and solvr-link and publishes a GitHub release with notes from the changelog.

## Credits and legal

By James Thiessen ([TheGeneral4757](https://github.com/TheGeneral4757)).

Copyright © 2026 James Thiessen. Licensed under [GPL-3.0](LICENSE), with no warranty.

Built with [Luna](https://github.com/ndless-nspire/Luna) by Olivier Armand (MPL 1.1), which packages the `.tns`, and [libnspire](https://github.com/Vogtinator/libnspire) (through [libnspire-rs](https://github.com/lights0123/libnspire-rs)), which talks to the calculator over USB. `solvr-link credits` lists every third-party part and its license.

Not affiliated with Texas Instruments. TI-Nspire is a trademark of Texas Instruments.
