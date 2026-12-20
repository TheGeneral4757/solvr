# Solvr v2.0.0 - plan (for review, nothing built yet)

TI-Nspire CX II CAS step-by-step solver. Rename of "Solver" v1.
Mark anything you want changed, then say go.

Math in this doc is written in plain text (`<=`, `sqrt`, `^`). On the calculator it is drawn 2D (stacked fractions, superscripts, real radical signs, <= symbols).

---

## 1. Decisions so far

| Area | Decision |
|---|---|
| Name | **Solvr** (`Solvr.tns`, title bar, splash) |
| Version | Current code tagged `v1.0.0` in the first commit, rewrite ships as `v2.0.0`, semver after |
| Repo | Private GitHub repo `TheGeneral4757/solvr`, `dist/` gitignored |
| Releases | Tag `vX.Y.Z` -> GitHub Actions builds `Solvr.tns` and attaches it to a Release with changelog notes |
| CI | Actions runs `./check.sh` (test bank, build, syntax check, UI test) on every push and PR |
| License | GPL-3.0. `Copyright (c) 2026 James Thiessen (TheGeneral4757)` |
| Credits | About screen + home footer line `Solvr v2.0 by James Thiessen` + splash |
| Look | Dark only, one accent color per problem group |
| Math display | 2D pretty print on the answer card and steps; copy gives plain text |
| Input | Guided number-key menus and forms + the smart box |
| Clearing | **ctrl+del (clear)** clears the box. **esc only goes back.** del deletes one character |
| Steps | Two levels: answer-key (default) and explain (adds a short, plain "why" line under each step) |
| Step look | Paper style with the change written on the line, like a teacher would (see section 2a) |
| Teach mode | Key 5: a paged lesson using your numbers (see section 2b) |
| Extras | Formula card, mini graph, compare my answer |
| Tone | All explaining is simple and plain |
| Card style | Outlined: thin accent outlines on near-black |
| Density | Balanced: normal font, steps scroll, font size setting |
| Worksheets | `test/worksheets/`: James adds worksheet examples later; input reading and step style get tuned to them |
| Calculator page | Try to generate it automatically; fall back to manual if TI's XML can't be made to work |
| Docs | README (install, solver catalog, dev guide), `docs/`, CHANGELOG.md, LICENSE |

---

## 2. Screens

Screen is 318 x 212. Background near-black `#121418`, cards `#1E2228`, text `#E6E8EB`, muted `#8A9099`.

| Group | Key | Accent |
|---|---|---|
| Lines | 1 | blue `#4EA1FF` |
| Equations | 2 | green `#4CD08A` |
| Inequalities | 3 | teal `#3CC6C6` |
| Systems | 4 | orange `#FF9F43` |
| Quadratics | 5 | purple `#B784F7` |
| Polynomials (incl. expand/factor) | 6 | pink `#FF6FAE` |
| Rational expressions | 7 | yellow `#F5C542` |
| Exponents & radicals | 8 | red `#FF6B6B` |
| Functions | 9 | lime `#A3D65C` |
| Word problems | 0 | sand `#D9B38C` |

General: title bar is a breadcrumb (`Solvr > Quadratics > Vertex form`). Thin scrollbar on anything that scrolls. Touchpad can click menu items, form boxes, step lines and buttons. Key hints are only shown on the result screen; everything else is in `?` help.

### Splash (about 1 s, any key skips, only when the document opens)
```
            S o l v r            <- large, each letter in a group accent
        ==================       <- thin rainbow bar of the accents
       v2.0 by James Thiessen    <- muted
```

### Home
```
+ Solvr ------------------------ ? help +
| > type a problem...                   |   <- smart box
| 1 Lines        6 Polynomials          |
| 2 Equations    7 Rational             |
| 3 Inequalities 8 Exponents/radicals   |
| 4 Systems      9 Functions            |
| 5 Quadratics   0 Word problems        |
| Recent:  Line through 2 points        |
|          Solve a quadratic            |
| Solvr v2.0 by James Thiessen          |
+---------------------------------------+
```
- Digit = open that group. Then a digit picks the problem type and opens its form.
- **tab** (or any non-digit: `x`, `(`, `-`, `|` ...) starts typing in the smart box. So `3x+5=11` = tab, then type.
- Recent: last 5 problem types; arrow down into the list, enter opens it with its last values.

### Guided form (example: Line through 2 points)
```
+ Lines > Line through 2 points ---------+
|  Point 1   x1 [ -8  ]   y1 [ 5   ]     |
|  Point 2   x2 [ -4  ]   y2 [ _   ]     |
|                                        |
|  enter next box / solve   esc back     |
+----------------------------------------+
```
- enter = next box; enter on the last box solves. Space, comma, arrows and tab also move to the next box.
- `(-)` types minus. Fractions: `3/4` or the Nspire fraction template. Exact decimals become fractions (`0.75` -> `3/4`).
- Letters typed normally when a box needs them.
- Boxes remember their last values for that form (also after esc to home and back).
- Equation boxes: brackets and `sqrt(` auto-close; a live 2D preview under the box shows how it was read; anything unreadable is highlighted with a short fix (`missing )`, `two = signs`).
- Inequality forms: a digit picks the sign: `1 <  2 <=  3 >  4 >=`.
- Coefficient shortcut: quadratic form accepts `1 -4 1` = `x^2 - 4x + 1`.
- Ans: a key inserts the last answer into the current box (e.g. reuse a slope you just found).

### Result
```
+ Solvr  Lines - Line through 2 points  +
| m = -5/4                              |
| +-----------------------------------+ |
| |  y = -5/4 x - 5                   | |  <- answer card, group accent border, 2D
| +-----------------------------------+ |
| < slope-intercept >   1/3             |
| 1 explain 3 formula 4 copy 7 graph    |  <- only screen with a key hint line
| 5 teach 6 compare 0 edit              |
+---------------------------------------+
```

### Number keys on result / steps screens
| Key | Action |
|---|---|
| 1 | explain on/off |
| 3 | formula card |
| 4 | copy answer |
| 5 | teach mode |
| 6 | compare my answer |
| 7 | mini graph |
| 0 | edit and re-solve (reopens the same problem in its form/box) |
| 8 / 2 | back / forward a step (one-at-a-time mode); enter also goes forward |
| ( / ) | previous / next problem (multi-problem input, shown as `2/3` in the title) |
| left/right | other form or method |
| tab | all steps / one at a time |
| letters | start a new problem |

### 2a. Steps: paper style, annotated
Each step is a full line with `=` signs lined up down the screen, numbered, and the change written on the line like a teacher would. Long work is split into headed sections.
```
Find the slope
 1      m = (y2 - y1)/(x2 - x1)
 2      m = (0 - 5)/(-4 - (-8))
 3      m = -5/4                         <- key value in bold
            Slope is rise over run.      <- explain line (key 1)
Write the equation
 4  y - 5 = -5/4 (x + 8)                 point-slope
 5  y - 5 = -5/4 x - 10                  distribute
       +5            +5                  <- the change, under both sides
 6      y = -5/4 x - 5                   <- boxed final answer
```
- The part that changed since the last line is drawn in the group accent color.
- Key values (m, D, vertex) are bold.
- Check steps: `ok` in green; rejected/extraneous answers in red with a strikethrough.
- Final answer boxed.

### 2b. Teach mode (key 5)
A paged lesson built from your numbers. enter = next page, esc = back to result. All in simple words.
1. **What kind of problem**: what it is and how to spot it on a worksheet.
2. **The plan**: the steps in plain English, no numbers yet.
3. **Do it**: each step with your numbers, why, and how to do the arithmetic on a normal calculator (`type (0-5)/(-4+8) enter`).
4. **Watch out**: warnings for your numbers (`careful: minus a negative, -4 - (-8) = 4`).
5. **Words**: short definitions of terms used (slope, intercept, coefficient, extraneous), first time each appears.

### Compare my answer (key 6)
Type your answer; it says if it matches (equivalent forms count, e.g. `y = -5/4x - 5` and `5x + 4y = -20`). If not, it points to the step where that wrong answer usually comes from.

### Mini graph (key 7)
Full-screen plot, auto window around the important points (intercepts, vertex, given points). Lines/parabolas/functions drawn in the group accent, key points dotted and labeled. Inequalities: number line with open/closed dots and shaded ray. Systems: both lines and the intersection point. Arrows pan, `+`/`-` zoom, esc back.

### Formula card (key 3)
The rule(s) the solver used, 2D, e.g. `m = (y2 - y1)/(x2 - x1)` and `y - y1 = m(x - x1)`.

### Settings (menu > Settings)
| Setting | Options | Default |
|---|---|---|
| Line form | slope-intercept / standard / point-slope | slope-intercept |
| Numbers | fractions / decimals | fractions |
| Steps open in | answer-key / explain | answer-key |
| Step mode | all at once / one at a time | all at once |
| Font size | small / normal / large | normal |
| Systems method | auto / substitution / elimination | auto |
| Quadratic method | auto / factor / formula / complete the square | auto |

### About (menu > About)
```
Solvr v2.0.0
by James Thiessen (TheGeneral4757)
Copyright (c) 2026 - GPL-3.0
github.com/TheGeneral4757/solvr
Built 2026-xx-xx, commit abc1234
47 solvers, 21k tests passed
enter: what's new
```
What's new: short changelog for the current version (from CHANGELOG.md at build time).

### Keys (everywhere)
| Key | Action |
|---|---|
| enter | solve / next box / show steps / next step |
| esc | back one screen (never clears) |
| ctrl+del (clear) | clear the box |
| del | delete one character |
| menu | all solvers by group, Settings, Help, About, Clear history |
| tab | home: type in the smart box; result: step mode; form: next box |
| up/down | scroll; history in the smart box (filtered to entries starting with what you typed) |
| ctrl+c / ctrl+v | copy answer / paste |
| ? (box empty) | help for this screen (keys + one tip); ? again = full guide with examples for every problem type |

---

## 3. Smart box

Still types the worksheet way. New:

- **Nspire symbols**: `<=` `>=` `!=` keys, `sqrt(`, fraction template, `abs(`, `|x|`, `^`, superscripts, unicode minus all normalized.
- **Keyword prefixes** force a solver (no menu needed):

| Prefix | Solver | Example |
|---|---|---|
| `slope` | slope | `slope (2,1) (5,7)` |
| `line` | line through 2 points | `line (-8,5) (-4,0)` |
| `par` / `perp` | parallel/perpendicular line | `perp 2x+y=6 (4,-4)` |
| `std` / `si` | standard / slope-intercept form | `std y=3/4x-2` |
| `int` | intercepts | `int 2x+3y=6` |
| `for` | solve for a letter | `for h A=1/2bh` |
| `ineq` | inequality | `ineq -3x+4>=10` |
| `sys` | system | `sys x+y=6, x-y=2` |
| `vtx` | vertex form / vertex | `vtx x^2-4x+1` |
| `disc` | discriminant | `disc x^2+2x+5` |
| `cs` / `qf` | complete the square / quadratic formula | `cs x^2-4x+1=0` |
| `fac` / `exp` / `simp` | factor / expand / simplify | `fac x^3-8` |
| `div` / `syn` | long / synthetic division | `syn (x^3-2x^2-4)/(x-3)` |
| `rat` | rational expression | `rat (x^2-9)/(x^2+5x+6)` |
| `rad` | simplify radical | `rad sqrt(72)` |
| `dom` | domain/range | `dom sqrt(x-2)` |
| `inv` | inverse | `inv f(x)=2x+3` |
| `comp` | composition | `comp f(x)=2x+3 g(x)=x^2 f(g(x))` |
| `table` | table of values | `table f(x)=x^2-1 -2..2` |

- **Points without parens/commas**: `-8 5 -4 0` = two points. `(-8,5) (-4,0)` still works.
- **Fractions/decimals**: `3/4`, the fraction template, and exact decimals (`0.75` -> `3/4`).
- **Multi-problem**: `x+3=5; 2x-1=7; x^2=9` solves all three; `(` / `)` flip between them.
- **Live preview + error hints + auto-close brackets**, same as equation boxes in forms.
- **Smarter auto-detect with memory**: when input is ambiguous, solver types you used recently rank higher and the top guess is preselected (enter accepts). Clear matches are unaffected. You always see what it picked and can change it with menu.

---

## 4. Solver catalog

Each row: what you type in the smart box, the guided form, and the answer. Every solver gets answer-key steps + explain lines, a formula card where a rule is used, and a graph where it makes sense. Existing v1 solvers are marked (v1).

### 1 Lines
| Problem | Smart box | Form | Answer |
|---|---|---|---|
| Slope from 2 points (v1) | `(-8,5) (-4,0)` | x1 y1 x2 y2 | `m = -5/4` |
| Line through 2 points (v1) | `line (-8,5) (-4,0)` | x1 y1 x2 y2 | `y = -5/4x - 5` |
| Line from slope + point (v1) | `slope 3 (2,1)` | m, x1, y1 | `y = 3x - 5` |
| Slope of an equation (v1) | `slope 3x+6y=-30` | equation | `m = -1/2` |
| Parallel / perpendicular line (v1) | `perp 2x+y=6 (4,-4)` | equation, x1, y1 | `y = 1/2x - 6` |
| Slope-intercept / standard form (v1) | `std y=3/4x-2` | equation | `3x - 4y = 8` |
| Intercepts (v1) | `int 2x+3y=6` | equation | `x-int (3, 0), y-int (0, 2)` |

Variants (left/right): slope-intercept / standard / point-slope / decimal.

### 2 Equations
| Problem | Smart box | Form | Answer |
|---|---|---|---|
| Linear (v1) | `3(x-2)=x+4` | equation | `x = 5` |
| Solve for a letter (v1) | `for h A=1/2bh` | equation, letter | `h = 2A/b` |
| Absolute value (new) | `|2x-3|=7` | equation | `x = 5 or x = -2` |

Example steps, absolute value (explain on):
```
Split           2x - 3 = 7   or   2x - 3 = -7
  The inside is 7 away from 0, so it is 7 or -7.
Add 3           2x = 10      or   2x = -4
Divide by 2     x = 5        or   x = -2
Check           |2(5) - 3| = 7 ok, |2(-2) - 3| = 7 ok
```

### 3 Inequalities (new)
| Problem | Smart box | Answer (variants: inequality / interval / set-builder) |
|---|---|---|
| Linear | `-3x+4>=10` | `x <= -2`, `(-inf, -2]` |
| Compound "and" | `-1<2x+3<=9` | `-2 < x <= 3`, `(-2, 3]` |
| Compound "or" | `x+1<0 or x-2>3` | `x < -1 or x > 5` |
| Absolute value < | `|x-4|<3` | `1 < x < 7`, `(1, 7)` |
| Absolute value >= | `|2x+1|>=5` | `x <= -3 or x >= 2` |

Key step: `Divide by -3, flip the sign   x <= -2` with explain line "Dividing by a negative reverses the inequality." Graph shows the number line.

### 4 Systems
| Problem | Smart box | Form | Answer |
|---|---|---|---|
| 2x2 (v1) | `y=2x+1, 3x+y=11` | 2 equation boxes | `(2, 5)` |
| 3x3 (new) | `x+y+z=6, 2x-y+z=3, x+2y-z=2` | 3 equation boxes | `(1, 2, 3)` |

2x2 variants: substitution / elimination (default from settings). 3x3: elimination, steps tag equations (1) (2) (3) (4) (5). No-solution / infinite cases explained. Graph (2x2): both lines + intersection.

### 5 Quadratics
Form for all: `a`, `b`, `c` boxes (numbers only), or type the equation.

| Problem | Smart box | Answer |
|---|---|---|
| Solve (v1, extended) | `x^2-4x+1=0` | `x = 2 + sqrt3 or x = 2 - sqrt3` |
| Methods (variants) | `cs ...` / `qf ...` | factor / quadratic formula / complete the square |
| Discriminant | `disc x^2+2x+5` | `D = -16 < 0: No real solutions`; right arrow shows `x = -1 +- 2i` with steps |
| Vertex form | `vtx x^2-4x+1` | `y = (x - 2)^2 - 3` |
| Vertex, axis, min/max | `vtx x^2-4x+1` | `vertex (2, -3), axis x = 2, opens up, min -3` |
| Vertex form -> standard | `y=2(x+1)^2-8` | `y = 2x^2 + 4x - 6` |
| Quadratic inequality | `x^2-5x+6<0` | `2 < x < 3` |

Complete the square steps:
```
Move c          x^2 - 4x = -1
Add (b/2)^2     x^2 - 4x + 4 = -1 + 4
  Half of -4 is -2, and (-2)^2 = 4. Add it to both sides.
Factor          (x - 2)^2 = 3
Square root     x - 2 = +- sqrt3
Add 2           x = 2 +- sqrt3
```
Graph: parabola with vertex, roots, axis.

### 6 Polynomials (expand/factor/simplify move here)
| Problem | Smart box | Answer |
|---|---|---|
| Expand (v1) | `(x+2)(x+3)` | `x^2 + 5x + 6` |
| Factor (v1, extended) | `x^2+5x+6`, `x^3-8` | `(x+2)(x+3)`, `(x-2)(x^2+2x+4)` |
| Simplify / add / subtract (v1, extended) | `(3x^2+2x)-(x^2-5x+1)` | `2x^2 + 7x - 1` |
| Long division | `div (x^3-2x^2-4)/(x-3)` | `x^2 + x + 3 + 5/(x-3)` |
| Synthetic division | `syn (x^3-2x^2-4)/(x-3)` | same, shown as the synthetic table |
| Classify | `4x^3-2x+1` | `degree 3, cubic, trinomial, leading coeff 4` |

New factoring cases: sum/difference of cubes, difference of squares, perfect square trinomials, factor completely (GCF first, then repeat).

### 7 Rational expressions (new)
| Problem | Smart box | Answer |
|---|---|---|
| Simplify | `(x^2-9)/(x^2+5x+6)` | `(x - 3)/(x + 2), x != -3, -2` |
| Multiply / divide | `(x/(x+1))*((x+1)/x^2)` | `1/x, x != 0, -1` |
| Add / subtract (LCD) | `2/(x+1)+3/(x-1)` | `(5x + 1)/((x + 1)(x - 1))` |
| Solve equation | `3/x+1/2=2` | `x = 2` (extraneous roots crossed out with a reason) |
| Excluded values | any of the above | listed with the answer |

### 8 Exponents & radicals (new)
| Problem | Smart box | Answer |
|---|---|---|
| Exponent rules | `(2x^3y^-2)^2/(4x^2y)` | `x^4/y^5` |
| Simplify radical | `sqrt(72)`, `sqrt(50x^3)` | `6 sqrt2`, `5x sqrt(2x)` |
| Rational exponents | `8^(2/3)` | `4` (radical form variant) |
| Radical equation | `sqrt(x+3)=x-3` | `x = 6` (`x = 1` extraneous, check shown) |
| Exponential equation | `2^(x+1)=32` | `x = 4` (same-base method) |
| Exponential, different bases (low priority) | `3^x=20` | decimal answer; logs method `x = ln20/ln3 ~ 2.727` as a second answer, since logs may not be in the course yet |

Steps name the rule used: "Power of a power: multiply exponents", "Negative exponent: move to the denominator".

### 9 Functions (new)
| Problem | Smart box | Form | Answer |
|---|---|---|---|
| Evaluate | `f(x)=2x^2-3x+1 f(-2)` | f(x), x value | `f(-2) = 15` |
| Domain / range | `dom sqrt(x-2)` | f(x) | `domain [2, inf), range [0, inf)` |
| Composition | `comp f(x)=2x+3 g(x)=x^2 f(g(x))` | f, g, order | `2x^2 + 3` |
| Inverse | `inv f(x)=2x+3` | f(x) | `f^-1(x) = (x - 3)/2` |
| Table of values | `table f(x)=x^2-1 -2..2` | f(x), start, end, step | table |
| Is it a function? | `(1,2) (2,3) (1,4)` | points | `Not a function: x = 1 has two outputs` |

### 0 Word problems (new, guided forms, numbers only)
| Template | Form | Example answer |
|---|---|---|
| Consecutive integers | how many, sum, odd/even/any | `n + (n+1) + (n+2) = 72 -> 23, 24, 25` |
| Distance = rate x time | rate 1, rate 2, distance, same/opposite direction | `60t + 45t = 315 -> t = 3 h` |
| Mixture | total, %1, %2, target % | `10 L of 20%, 20 L of 50%` |
| Percent | of / change / discount+tax | `80 -> 92 is a 15% increase` |
| Simple interest | P, r, t (solve any one) | `I = Prt` with steps |

Each shows the equation it set up as the first step, with an explain line saying what each letter means.

---

## 5. Code changes (how)

- **Step format**: steps become `{ label, math, why, change, section, key }`: `change` is the annotation (`+5` under both sides), `section` starts a heading, `key` marks a bold key value. v1 solvers get why lines. Teach mode pages are built from the same steps plus per-solver `teach = { spot, plan, warnings(nums), words }`.
- **Compare**: equivalence check by expanding both answers to a normal form (reuses `poly`), plus per-solver `mistakes` list mapping common wrong answers to a step.
- **Registry**: solvers add `form = { fields... }` (guided form) and `keyword = "..."` (prefix), `formula = {...}`, `graph = fn(result)`. Menu, home groups, forms and keywords are built from the registry, so adding a solver is still one file.
- **2D renderer**: new `src/mathdraw.lua` parses the plain-text math the solvers already produce and draws it (fractions, powers, radicals, abs). Solvers stay text-only, so tests don't change.
- **Graph**: new `src/graph.lua` (window fitting, axes, line/curve/number line).
- **UI split**: `app.lua` (536 lines) splits into screens: `ui/home`, `ui/form`, `ui/result`, `ui/steps`, `ui/graph`, `ui/settings`, `ui/about`, `ui/splash`, plus `ui/theme` (palette, fonts, size setting).
- **Save/restore**: adds settings, recent types, form values, detection memory.
- **Tests**: every new solver gets fixed cases + random cases checked by plugging answers back in; UI test covers every screen and key; renderer gets layout tests (nothing drawn off-screen).
- **Calculator page**: research the TNS Calculator page XML and add it as page 2 in `deploy.sh`/CI packaging; manual steps stay in the README as fallback.

## 6. Repo layout
```
README.md  CHANGELOG.md  LICENSE  PLAN.md -> docs/SPEC.md
docs/  architecture.md  adding-a-solver.md  keys.md  solver-catalog.md
src/  core, input, frac, poly, fmt, mathdraw, graph, solvers/*, ui/*
test/  bank.lua  ui.lua  mathdraw.lua
.github/workflows/  ci.yml (check.sh)  release.yml (tag -> Solvr.tns -> Release)
build.lua  check.sh  deploy.sh
```

README: what it is, install (download from Releases, send with TI Connect CE or the `nspire` CLI, add Calculator page if needed), quick start, key reference, solver catalog (table above), dev guide (build/test/deploy/add a solver), credits and license.

## 7. Build order (each step passes check.sh and is a commit)
1. git init, tag v1.0.0, CI, LICENSE, CHANGELOG (the repo started private and went public with 3.0)
2. Rename to Solvr, dark theme, splash, home menu, recent, guided forms, new keys (clear/esc), settings, about
3. Step `why` lines + explain toggle, 2D renderer, formula card
4. Mini graph
5. New solvers in order: Quadratics+, Inequalities, Polynomials, Exponents/radicals, Rational, Functions, 3x3 + Word problems
6. Smart box: symbols, keyword prefixes, multi-problem, detection memory
7. Calculator page attempt
8. README, docs, release v2.0.0

---

## 8. Answered
Q1 tab to type - Q2 both (real first, complex on right arrow) - Q3 multi-problem flip (moved to `(` / `)` by Q7) - Q4 repo `solvr` - Q5 logs low priority, second answer only - Q6 recent via arrows + enter - Q7 graph on 7, 8/2 always step - Help is per-screen, ? twice for the full guide.
