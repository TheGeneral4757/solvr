# Solvr v2.1 and v3 plan

Written 2026-12-17 from an outside-session draft, checked against the v2.0.0 code and corrected with James's answers. v2 design decisions stay in `PLAN.md`.

## Facts from the code that shape this plan

| Fact | Effect on the plan |
|---|---|
| Nspire Lua can only see its own .tns: the script, resources built into it, and the `on.save` table. It can't open other files. | Notes and documents have to be built into a .tns. There's no "loads one chunk of pages at a time from a file". |
| `on.save` (`src/app.lua`) keeps history, settings, recent, memory, forms and last answer inside `Solvr.tns`. | `deploy.sh` replaces that file, so every update wipes them. Carrying data over is a v3.0 core job. |
| v2 already has: a Settings screen, a Help/keys screen, About, history recall (up/down), a menu listing every solver, a "Numbers: Fractions / Decimals" setting, and a "Step mode: All at once / One at a time" setting. | Upgrade these. Don't rebuild them. |
| All 10 digit keys open math groups. Arrows on the home screen move the box cursor. | The subject bar only uses left/right when the box is empty or not focused. |
| `nspire` is a Rust CLI (`nspire-cli 0.1.0`, built on libnspire). | solvr-link links the same Rust crate directly instead of calling the command. |

## Releases

The plan is a few big releases. Link comes first because notes, docs, stats and updates all need a way on and off the calculator.

| Release | When | Contents |
|---|---|---|
| **v2.1 Regression and paper work** | Released 2026-12-19 | Stats group (key 0) with linear regression and a grid editor, rounding everywhere, paper-style work, smart box hint, smart line in forms, verb picker in the menu |
| **v3.0 Link** | Released 2026-12-19 | solvr-link core, CLI (JSON) and MCP server; updates that keep your data; backup on plug-in; activity log; calc-side storage, Inbox, update notice, last backup; repo goes public |
| **v3.1 Subjects and notes** | Next | Subject bar, notes (hybrid), doc viewer .tns, study stats, more regression types, solver upgrades, focus view in paper mode, light theme and subject colors |
| **v3.2 Science** | Built 2026-12-20, waits on James's calc test | Science subject: number system, sig fig tool, Chem, Bio, Physics |
| **v3.3 Earth and Computer** | After 3.2 | Earth cards, astronomy, geologic time, ecology, half-life; base conversion, data units, Boolean algebra, networking |
| **v3.4 GUI and packs** | After 3.3 | Tauri GUI, subject packs, slide/OCR conversion |
| Later | | Pack editor, public pack sharing, docs website when the repo goes public |

History and English are out of v3. Problem sets from the PC and the exact-mistake compare are dropped for now.

---

## v2.1 Regression and paper work

Decided with James on 2026-12-19: paper-style work ships in 2.1 with regression, not later.

### Stats group (key 0)
- Stats replaces Word problems on home key 0. Word problems stay reachable from the menu (all solvers by group) and the verb picker.

### Solver: Linear regression (Stats group)
- Follows `docs/adding-a-solver.md`: `example`, `form`, `formula`, `teach`, bank cases (fixed and random, self-checking against a direct least-squares fit).
- Typed form still auto-detects, e.g. `reg (1,2) (2,4) (3,7)`, so the example test passes. The main way in is the grid.

### Grid editor (new form type)
- Two columns, `x | y`. Type a number, enter moves down (adds a row at the end), tab or left/right switches column, up/down moves rows, del on an empty cell removes the row. ctrl+del clears the table. esc goes back.
- Keypad first: `(-)`, `.`, `/` work as in other forms. `ans` works.
- The table survives restarts. `on.save` only keeps string and number form values today, so save the rows as a list.
- Enough rows for class data (around 50). Needs at least 2 points with different x values, otherwise a clear error.

### Result screen
- `y = mx + b`, then `r` and `r^2`, with a one-line note on fit strength (strong / moderate / weak, positive or negative).
- Short steps: n, mean x, mean y, then m, b, r. One step expands into the x, y, xy, x^2 sums table (Σx, Σy, Σxy, Σx²) with the formulas filled in.
- Scatter plot plus the fit line on the existing graph screen (key 7 as elsewhere).
- Residuals table: x, actual y, predicted y, residual.
- Evaluate:
  - y at a given x
  - x at a given y (error if m = 0)
  - several x values at once, giving a prediction table

### Rounding (all solvers, not only regression)
- New setting "Decimal places": Auto, 0 to 6 (1 = tenths, 2 = hundredths).
- Applies wherever a decimal is shown: regression, the Decimals variant under "Numbers", percent, interest, distance, mixture, graph readouts. Exact fractions and radicals don't change.
- On the result screen, key `9` cycles Auto / 1 / 2 / 3. The override is remembered for that solver. The setting is the default. (Typing a digit to set places is dropped: the other digits are already result keys.)
- Rounding is done in one place in `src/fmt.lua`, so every solver gets it.

### Paper-style work (new default)
Steps look like work written on paper, and stay easy to read.
- Both-sides operation row: `-5   -5` (or `÷2   ÷2`) under each side, in a softer second color, then the next line.
- Cancelling: terms that cancel are struck through (`+5 - 5`, `x/x`, common factors).
- Division layouts: long division and synthetic division drawn as tables.
- Substitution: formulas shown with the numbers plugged in, in brackets, before simplifying.
- The changed part is drawn in the accent color. The final answer is boxed.
- Setting "Work style: Paper / Compact". Compact is today's look.

### Smart box and forms
- Live hint under the smart box while typing: `Quadratic: a=1 b=-4 c=1`. `tab` opens that solver's form, filled in.
- Every guided form gets a smart line on top: type `x^2-4x+1` and it fills the boxes.

### Verb picker
- `menu` opens a verb list first (Solve, Simplify, Factor, Graph, Find, Write, Evaluate), picked with digits, then the solvers for that verb. "All solvers by group" stays as a row. No word typing needed.
- Each solver gets a `verbs` list.

### Done when
`./check.sh` passes, `docs/solver-catalog.md` is regenerated, the CHANGELOG has a 2.1.0 entry, James has tested it on the calculator, then tag `v2.1.0`.

---

## v3.0 Link (solvr-link, PC companion)

Name may change. Rust workspace: one `core` library and its front ends. Every feature lives once in core.

```
                 solvr-link core (Rust)
 usb (libnspire) · tns (Luna format) · state · backup · update · storage · log
        ^                       ^
   CLI (JSON out)          MCP server (Claude)
        |
   USB to TI-Nspire CX II  --  Solvr.tns
```

### Core jobs
| Job | What it does |
|---|---|
| USB | Uses the libnspire crate James's `nspire` CLI uses: list, upload, download, move, mkdir, free space. One calculator. |
| Read state | Downloads `Solvr.tns`, decrypts it (keystream is in `~/GitHub/Luna/luna.c`), reads the saved `on.save` table. |
| Carry-over update | Download the old file, read its state, put that state into the new build, upload, keep the old copy in `/backup`. `deploy.sh` switches to this. |
| Backup | On plug-in: save the calc's `Solvr.tns` and its state as plain JSON in the library folder, with dated copies. |
| Update | Check GitHub releases (the only time it goes online), offer the new `Solvr.tns`, install with carry-over. |
| Storage | Read real free space from the calculator before every upload. Keep a safety reserve. Keep a list of what solvr-link sent (size, date). |
| Activity log | Plain-text log of every action, with Claude's actions marked. |

### Front ends in v3.0
- **CLI**: every command can print `--json`. Replaces the upload part of `deploy.sh`.
- **MCP server**: send files, read history/settings/state, install updates, read the log. Claude may send without asking but must ask before deleting anything on the calc.
- Packages: Linux binary and AUR package, Windows `.exe`. Self-update can wait for the GUI.
- Windows release build fixed 2026-12-20 (UCRT64 libusb, GNU Rust host, sed patch on libnspire-sys 0.3.4 MSVC-only code; vendor the crate if it is bumped). v3.0.0 has the Windows zip.

### Calculator side for v3.0
- `on.save` gets `v = 3` and a stable, documented layout (`docs/state.md`) so the PC can read and write it. `on.restore` keeps reading v2 saves.
- Backup runs by itself on plug-in (a small background service, desktop notification).
- Hardware check 1 passed 2026-12-19: solvr-link wrote state (history, settings, an Inbox note, link fields) into a v3 build, the calc opened it, James used it and saved, and the state read back correctly.
- On the calc (James, 2026-12-19): storage readout (saved-data size, room left), an Inbox of what solvr-link sent that isn't opened yet (notes, docs, and short notes or worked problems Claude sends through MCP), an "update ready, plug in to install" notice after a sync, and the last backup time on About.

### Going public in v3.0
- The repo turns public with 3.0. First audit every commit for personal info, local paths, emails and secrets, fix what's found, keep the real history.
- Contributor setup: CONTRIBUTING.md, issue and PR templates, CI badge, README screenshots.

### Must check on real hardware first
1. That saved state can be read out of the .tns and written back, and that the calc accepts the result. If not, fall back to backup and restore by hand.
2. Real free storage and the Lua memory limit, measured on James's calculator.

---

## v3.1 Subjects and notes (calculator)

Built 2026-12-20 (on main, not tagged). Waits on James's real-calc test, mainly: the document viewer's image strings and size limits, `os.time()` for weekly study stats, and the light theme on the real screen. Not built: italics/tables in notes, slides in the viewer (LibreOffice add-on, v3.4).

### Subject bar
- Home screen subjects (decided 2026-12-19): Math, Science, Earth, Computer, Notes. Science holds Chem, Bio and Physics as groups inside it. Left/right switches when the box is empty or not focused. Digits open that subject's groups. The last subject is remembered.
- `C.groups` becomes per subject in `src/core.lua`. Math keeps today's 10 groups. Search in the menu covers every subject.
- A Statistics group (or Math "Data") holds regression and its new types.

### Notes (hybrid)
- Text notes are built into `Solvr.tns` by solvr-link, in folders by subject. Simple formatting solvr draws itself: headings, lists, bold. A note can open a related solver (same document, so this works).
- Quick capture: type a one-line note on the calc. It lives in saved state, and solvr-link pulls it to the library on the next sync so you can finish it on the PC.
- Library: a folder James picks, plain Markdown. The PC copy is the master.
- Also (2026-12-19): folders by subject, search across all notes, a pinned/favorites list on the home screen, and formula sheets per class (your own, with links to solvers).

### Document viewer (separate .tns)
- solvr-link turns each PDF or deck into its own small viewer .tns: pages as images sized for 318x212, compressed until they fit, plus page text where there is some. Zoom, pan, text-view toggle.
- Big documents are split into several .tns parts, because a .tns loads whole into memory.
- Storage rules from v3.0 apply. When space runs out, show what would be removed, back it up, and ask first.

### Other v3.1 items
- Regression types: quadratic, exponential, power, log, with the same grid, rounding and evaluation.
- Study stats: what was solved, by topic and week, kept in state. solvr-link and Claude can read it to suggest what to review.
- Focus view inside paper mode (replaces the old "Folded" idea): finished steps fold, a "3 of 7" counter moves with the arrows, and picking a step opens its full reasoning.
- Themes: dark (today), light, and one accent color per subject.
- Graphs for absolute value, exponential and rational functions.
- Logs for different-base exponential equations (`3^x=20`).
- Branding: a drawn splash logo, a full changelog on the calc (About already reads `CHANGELOG.md`), credits and license on About, one visual style across every screen.

---

## v3.2 Science

Built 2026-12-20 on branch `v3.2` (not merged, not tagged). Waits on James's real-calc test, mainly: does the 675 KB script load and run in the calculator's memory (3.1 was 446 KB), the periodic table colors and cell text on the real screen, and subscripts in formulas. Not built: drawn diagrams on Bio cards (text only), Lewis structures for molecules with more than one central atom.

Decided with James on 2026-12-19. Science is one subject with three groups: Chem, Bio, Physics. Every solver follows `docs/adding-a-solver.md` (example, form, formula, teach, auto-detect, steps). Reference cards are look-ups, not solvers. No quiz or flashcard mode in any subject.

- **Number system**, shared by every science tool: units (`5 g`), conversions, scientific notation, constants. `src/input.lua` reads units and chemical formulas (`H2O`). Smart box plus guided forms, as in math.
- **Sig fig calculator**: one shared tool, listed under both Math and Science. Counts sig figs, rounds to them, and applies the add/subtract and multiply/divide rules with steps.

### Chem
| Tool | Notes |
|---|---|
| Periodic table | mass, number, symbol, group, period, electron configuration and orbital diagram, electronegativity, radius, ionization energy, charges and oxidation states, melting and boiling point, state, color views by property |
| Equation balancing | with steps |
| Molar mass, unit conversions | sig figs |
| Stoichiometry | moles, grams, limiting reagent, percent yield |
| Gas laws and solutions | PV=nRT, combined/Boyle/Charles, molarity, dilution, pH |
| Naming and formulas | name <-> formula, ionic and covalent |
| Lewis structures and VSEPR shapes | drawn diagrams |

Watch script size and memory (periodic table data, Lewis drawing).

### Bio
| Tool | Notes |
|---|---|
| Cards | organelles, mitosis and meiosis stages, photosynthesis and respiration, body systems, taxonomy. Text plus simple drawn diagrams |
| Vocab/term cards | short definitions, searchable |
| Punnett squares | solver: drawn grid, genotype and phenotype ratios, with steps |

### Physics
| Tool | Notes |
|---|---|
| Kinematics | v/a/d/t, free fall, projectile |
| Forces and Newton | F=ma, friction, inclines |
| Energy, work, power | KE, PE, work, conservation |
| Circuits and electricity | Ohm's law, series and parallel, power |
| Waves, light, optics | wave speed, Snell's law, lenses and mirrors |
| Momentum and collisions | p=mv, impulse, elastic and inelastic |
| Thermal and gases | heat, specific heat, phase changes |
| Formula sheet and constants | look-up cards with units |

## v3.3 Earth and Computer

Same rules as v3.2: solvers have steps and forms, cards are look-ups.

### Earth
| Tool | Notes |
|---|---|
| Rocks and minerals | cards, plus a mineral ID helper: pick hardness, luster, streak and it narrows to a mineral |
| Plate tectonics, Earth's layers | cards and diagrams |
| Weather and water cycle | cards |
| Radiometric dating and half-life | solver, with steps |
| Astronomy | solar system, stars, orbits, moon phases |
| Geologic time scale | eras and periods timeline, fossils |
| Ecology and climate | biomes, food webs, climate zones |

### Computer
| Tool | Notes |
|---|---|
| Base conversion | binary, hex, decimal and ASCII, all ways, with division/remainder steps |
| Data sizes and units | bit, byte, KB/MB/GB (decimal) and KiB/MiB/GiB (binary), megabit vs megabyte, with notes; two's complement, floating point |
| Boolean algebra | simplify, truth tables, Karnaugh maps |
| Logic gates | truth tables |
| Networking | subnet math, plus short cards (IP, ports, protocols, OSI model) |
| Big-O and algorithms | look-up cards: complexity, sorting |

## v3.4 GUI and packs

- Tauri GUI on the same core: home, library with storage bar, calc file browser, one-click update, notes editor with a calc preview, backup and restore. Self-update.

### First run is the whole setup (James, 2026-12-19)
Goal: install the app, plug in the calc, done. No terminal, no manual file copying.

| Step | What happens |
|---|---|
| Install | One installer per platform: Windows `.exe` (and maybe `.msi`), Linux AppImage, AUR. Others (deb, Flatpak) if cheap. |
| Plug in | The app detects the calculator by itself. |
| Find Solvr | If `Solvr.tns` is on the calc, use it (read its state, offer an update if newer). If not, download the latest release and install it. |
| Settings | Solvr's settings (rounding, theme, subjects, etc.) can be changed in the app and written to the calc, so it is ready right away. |

> [!note] Solvr never needs Link
> Link is the preferred way, but `Solvr.tns` must keep working fully on its own: installed by hand (TI Student Software or any USB tool), no PC after that. Link only adds install, backup, sync and notes. No calc feature may require it.

### UI design rounds
The GUI gets several design rounds with James before it ships: mockups first (screenshots, compared side by side), then pick, refine, repeat until it looks good. Same for the first-run flow.
- Subject packs: a subject or unit built on the PC (or by Claude from class material) and installed into `Solvr.tns` without a new solvr release.
- Conversion: Markdown and PDF built in. Slides through LibreOffice as an optional add-on. OCR for worksheet photos: try a pure-Rust engine, with Tesseract as the add-on if quality is weak. Pick the libraries when this starts.

---

## Docs, public repo, testing

- Every new solver goes in `tools/catalog.lua` output. The on-calc guide gets worked examples. Full help for each solvr-link command. A developer guide for adding a subject (v3.1).
- Before going public: README with screenshots (`tools/shots/`), install guide for solvr and solvr-link, issue templates. Keep GPL-3.0.
- Testing: extend `test/bank.lua` for every new solver and the science math; Rust unit tests for the .tns read/write using a real calc file as a fixture; Firebird emulator runs in CI once it's reliable.

## Open questions for James

- solvr-link's final name and its GUI home page (v3.4).
- Whether the subject bar still feels right once it's built.
- (James, 2026-12-19) Some solver features sit behind the native Nspire menu, mainly "By task". It went there because the native toolpalette errors when it's too big. Move it back in-app when that fits best (likely with the v3.1 subject bar / home rework).
