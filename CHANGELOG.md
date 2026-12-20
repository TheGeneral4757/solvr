# Changelog

All notable changes to Solvr. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), versions: [SemVer](https://semver.org/).

## [3.0.0] - 2026-12-19
### Added
- solvr-link, a PC tool for the calculator over USB: info, list files, read saved data, back up and restore, send notes and files, install and update. Every command takes `--json`. Linux and Windows builds come with each release, plus an AUR package.
- solvr-link-mcp: an MCP server so Claude can read your history, send notes and back up the calculator. Deleting, restoring and installing ask first.
- Updates that keep your data: installing a new Solvr.tns carries over history, settings, memory and the Inbox. The old copy goes to /backup and a failed install is rolled back.
- Backup on plug-in (Linux): a udev rule and a user service back up Solvr.tns when the calculator is plugged in and show a notification. Unchanged files are not copied again.
- Inbox: notes and problems sent from the PC, with a "new" count on the home screen.
- About shows the last backup, saved data size and room left, plus License and Credits pages (keys 1 and 2).
- Update notice when the PC finds a newer release.
- Closing the document after a change asks "Save changes?".
### Changed
- Saved data format v3 (v2 documents open as before).
- `./deploy.sh` installs with solvr-link, so the calculator keeps its data.
- Repo ready to go public: README screenshots, install guide, CONTRIBUTING, issue and PR templates. CI also runs the solvr-link tests.

## [2.1.0] - 2026-12-19
### Added
- Stats group on key 0: linear regression with short steps, a sums table (x, y, xy, x², y²), residuals and predictions. Points go in a two-column grid.
- Paper-style work (new default): the +5 / ÷2 row sits under the line it acts on, cancelled terms are struck through, division is laid out like on paper, and substitutions are shown. Compact keeps the old look (Settings).
- Rounding: key 9 on a result cycles Auto, 1, 2, 3 decimal places; Settings sets the default.
- Settings: Arithmetic steps (default Hide) shows or hides every round of long and synthetic division.
- "By task" in the Solvr menu: pick a verb (Solve, Simplify, Factor, Graph, Find, Write, Evaluate), then the solver.
- Live hint under the smart box with the detected solver and its filled values; `tab` opens that solver's form already filled in.
- Type-it-all line on guided forms: type the problem, `enter` fills the boxes.
### Changed
- Word problems moved off the home keys; they are still in the menu.
- Home screen reads and detects once per text change instead of on every repaint.
### Fixed
- sin, cos, tan, log and ln are no longer silently dropped; the CAS answers them.
- A trailing / no longer breaks reading; percent change from 0 says undefined.
- Saved settings and history are checked when the document opens.

## [2.0.0] - 2026-12-14
### Added
- New name: Solvr. Dark look with a color for each group, splash screen, About and What's new.
- Home menu: digits open 10 groups; tab types in the smart box; recent problem types.
- Guided forms for every solver: number keys, (-) for negatives, 3/4 fractions, ans, live preview.
- 2D math: stacked fractions, powers, roots. Steps line up on = with +5 / ÷2 written under both sides.
- Explain mode, teach mode (5-page lesson), compare my answer, graph, formula cards.
- Inequalities: linear, compound, absolute value, with number line and interval answers.
- Quadratics: four methods, complex roots, discriminant, vertex form, quadratic inequalities.
- Polynomials: long and synthetic division, classify, sum and difference of cubes.
- Rational expressions: simplify, multiply, divide, add, subtract, excluded values, equations.
- Exponents and radicals: exponent rules, radicals, rational exponents, radical and exponential equations.
- Functions: evaluate, composition, inverse, table, domain and range, is it a function.
- 3-equation systems, absolute value equations, word problems.
- Several problems at once with ;. Settings saved in the document.
### Changed
- Clear a box with ctrl+del. Esc only goes back.
- Expand and factor moved to Polynomials.

## [1.0.0] - 2026-12-09
### Added
- First version, named "Solver": lines, linear/literal/quadratic equations, 2x2 systems, expand/factor/simplify.
- Smart input box, pick list for ambiguous input, answer-key steps, history, menu.
