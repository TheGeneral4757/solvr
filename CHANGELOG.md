# Changelog

All notable changes to Solvr. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), versions: [SemVer](https://semver.org/).

## [3.2.0] - 2026-12-20
### Added
- Science subject with Chem, Bio and Physics. Every solver has steps, a guided form, a formula card and teach mode. Answers keep the right sig figs.
- Science number system: units (`5.0 km to m`, `g/mL`, `mi/h`, `C`/`F`/`K`), scientific notation (`3.0x10^8`, `6.02e23`, the EE key), constants, and `P = 2.0 atm V = 3.50 L` style input.
- Sig figs tool (count, round, and the x/÷ and +/- rules) and scientific notation, also listed under Math (Exponents & radicals).
- Chem: periodic table screen with 8 color views (category, electronegativity, radius, ionization energy, melting, boiling, state, mass), element look-up, electron configurations with orbital diagrams, molar mass, percent composition, mole conversions, naming compounds both ways, equation balancing, stoichiometry, limiting reagent, percent yield, ideal and combined gas laws, molarity, dilution, pH, Lewis structures and VSEPR shapes.
- Bio: Punnett squares (one gene, two genes, sex-linked) and cards: organelles, cell types, mitosis, meiosis, photosynthesis, respiration, DNA and protein synthesis, body systems, taxonomy, genetics, ecology and vocab.
- Physics: motion, projectiles, forces, inclines, energy and power, Ohm's law, series and parallel circuits, waves, Snell's law, lenses and mirrors, momentum, collisions and heat, plus a formula card for each topic, SI units and constants.
- Reference cards open in the notes reader, and notes search finds them.
- Chemical formulas draw with subscripts (H2O, Fe2O3).
### Changed
- The native menu lists only the Math groups (the calculator refuses bigger menus). Science is on the subject bar.

## [3.1.0] - 2026-12-20
### Added
- Subject bar on the home screen: Math, Science, Earth, Computer, Notes. Left/right switches subject, digits open its groups, and the last subject is remembered. Science, Earth and Computer tools arrive in 3.2 and 3.3.
- Notes: folders by subject, a reader with headings, lists, bold and links that open solvers, pinned notes, search, formula sheets and one-line quick notes. `solvr-link notes sync` keeps them in step with a Markdown folder on the PC. Quick notes from the calc land in that folder.
- Document viewer: `solvr-link doc file.pdf` turns a PDF into its own viewer .tns (page, zoom, pan, text view). Big documents are split into parts. When space runs out it lists what it would remove and asks first.
- Regression: quadratic, exponential, power and log, with the same grid, rounding and predictions as linear.
- Graphs of absolute value, exponential and rational functions, with asymptotes and holes.
- Different-base exponential equations such as `3^x=20` and `2^(x+1)=5^x`, solved with logs.
- Focus step mode: finished steps fold, a "3 of 7" counter moves with the arrows, and enter opens a step's full reasoning.
- Study stats: what you solved, by topic and week (About, key 3). solvr-link and Claude can read them.
- Light theme and an accent color per subject (Settings).
- Splash logo. About shows the logo, credits and license.
- New solvr-link commands and MCP tools: `doc`/`send_document`, `notes`/`notes_list`/`notes_send`/`notes_sync`, `stats`/`study_stats`.
### Changed
- The Stats group is now Statistics.
- "By task" moved back into the app (`.` on the Math home screen). The native Solvr menu is smaller.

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
