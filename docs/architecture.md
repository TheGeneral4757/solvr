# Architecture

Solvr is one Lua file on the calculator. The source is split into modules in `src/` and bundled by `build.lua`.

```mermaid
flowchart LR
  input[input.lua<br>read text into ctx] --> core[core.lua<br>registry, choose, step helpers]
  core --> solvers[solvers/*.lua<br>detect + solve]
  solvers --> result[result: variants of answer + steps]
  result --> screens[screens.lua<br>paint every screen]
  app[app.lua<br>events, navigation, save/restore] --> screens
  screens --> mathdraw[mathdraw.lua<br>2D math layout]
  screens --> graph[graph.lua]
  app --> teach[teach.lua] & compare[compare.lua]
```

## Modules

| File | Job |
|---|---|
| `src/frac.lua` | Exact fractions. |
| `src/poly.lua` | Tokenizer, parser (implicit multiplication, `√`, `|..|`), AST helpers, exact polynomials, division. |
| `src/fmt.lua` | Turns polynomials and numbers into text. |
| `src/input.lua` | Reads the smart box text into a context (`ctx`): points, equations, expressions, inequalities, functions, hint words. |
| `src/core.lua` | Version, subjects (`C.subjects`: Math, Science, Earth, Computer, Notes) and their groups (`C.groups` is the flat list over all subjects), the solver registry, `C.choose`, and step helpers (`C.step`, `C.isolate`, `C.check`, ...). |
| `src/sci.lua` | Science number system: sig figs, rounding, scientific notation, units and conversion (SI factor + dimensions), constants, reading `name = value unit` from the typed text. |
| `src/chemdata.lua` | All 118 elements (mass, place in the table, properties for the periodic table), formula parser (`CD.parse("Ca(OH)2")`), molar mass, electron configurations. |
| `src/solvers/*.lua` | The solvers, one file per group (Science: `science.lua` shared tools, `chem.lua`, `chemsol.lua`, `bio.lua`, `physics.lua`). |
| `src/theme.lua` | Dark and light themes (`T.setTheme`), subject accent (`T.setAccent`), the logo, colors, fonts, title bar, boxes, scrollbar. |
| `src/mathdraw.lua` | Lays out and draws plain-text math as 2D math (stacked fractions, powers, roots, subscripts). |
| `src/graph.lua` | Curves (solid or dashed), points, dashed asymptotes, open-circle holes, a fixed window, and number lines. |
| `src/teach.lua` | Builds the 5 teach pages from a result. |
| `src/compare.lua` | Checks a typed answer against the result. |
| `src/state.lua` | Shared app state and settings. |
| `src/study.lua` | Study stats: counts solves by solver, topic and ISO week (`docs/state.md`). |
| `src/ptable.lua` | The periodic table screen (Chem key 1): colors by property, arrows, enter opens the element look-up. |
| `src/notes.lua` | Notes: saved list, folders, reader (headings, lists, bold, solver links), quick note, search, pinned. `S.openNotes(id?)` opens it, `S.pinnedNotes()` lists pinned notes, `N.home` draws the Notes subject home. |
| `src/screens.lua` | One painter per screen, plus the touch hit areas. |
| `src/app.lua` | Nspire event handlers, navigation, menu, save/restore. |

## Data shapes

A solver returns a result:

```lua
{ title = "Quadratic equation in x", key = "a = 1, b = -4, c = 1",
  variants = { { label = "Quadratic formula", answer = "x = 2 ± √3", steps = { ... } }, ... },
  default = 1, graph = { curves = { { f = fn } }, points = { { x, y } } }, note = "..." }
```

A step is `{ label, math, why = "...", change = "+5", section = "...", key = true, check = "ok" | "bad" }`.
Optional: `strike` (byte ranges to cross out), `grid` (a table: `head`, `rows`, `rules`, `bar`, `bracket`, used for long division and sums tables), `detail = true` (arithmetic shown only when Settings > Arithmetic steps is Show).
`math` is plain text such as `x = (4 ± √12)/2`. The screens draw it in 2D. Copy gives the plain text.

## How a problem is solved

1. `I.read(text)` builds `ctx`.
2. `C.choose(ctx)` asks every solver's `detect(ctx)` for a score. A single score of 100 or more that beats the rest solves right away. Otherwise a pick list is shown, ordered by score plus how often you used each solver.
3. The solver's `solve(ctx)` returns the result. Settings pick the default variant (line form, decimals, method).
4. When nothing fits, the calculator's CAS (`math.evalStr`) gives an answer without steps.

## Testing

`./check.sh` runs:

- `test/bank.lua`: fixed worksheet problems and about 35,000 random ones. Each random answer is checked by putting it back in, re-expanding, or comparing values at sample points. Every `a = b` step must hold.
- `test/mathdraw.lua`: every answer and step lays out without errors.
- The build and a syntax check of the bundle.
- `test/ui.lua`: drives the bundle on a fake Nspire. Every solver's example goes through every screen and key.

`tools/shots/` renders the fake screen to PNG files for layout review.

## Subjects and the Notes hook

Home shows a subject bar. `S.subject` indexes `C.subjects`; left/right change it. A solver registers with `group = "<group name>"` (names are unique across subjects). The Notes subject draws with `SC.notes_home(gc, y)` in `src/screens.lua` (called from `home`, `y` is the first free row); `SC.notes_home` calls `N.home` in `src/notes.lua`.

## Science: cards, shared solvers, screens

- A group list holds solvers, cards and screens. `C.card { id, group, name, body }` adds a reference card: note text that opens read-only in the notes reader (notes search finds cards too). An entry with `screen = "<mode>"` opens that screen (the periodic table).
- `also = { "Group", ... }` lists a solver in more groups (sig figs is in Chem, Physics and Exponents & radicals). Its home is still `group`.
- The native menu (toolpalette) shows only Math groups: the calculator refuses more than about 12 menus of 11 items. Science is reached from the subject bar.
- Science solvers read `ctx.raw` with `src/sci.lua` (`X.assigns`, `X.quantities`) and round answers to the inputs' sig figs.
