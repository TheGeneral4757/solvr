# Solver catalog

Generated from the code by `tools/catalog.lua`. Every example here is tested: it must pick its solver and solve (`test/bank.lua`).

On the calculator, press the group's digit on the home screen, then the solver's digit, and fill in the boxes. Or press tab and type the example the worksheet way.

## 1 Lines

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Slope from 2 points | `(-8,5) (-4,0)  or  -8 5 -4 0` | Slope: m = (y2 - y1)/(x2 - x1) |
| 2 | Line through 2 points | `line (-8,5) (-4,0)` | Slope: m = (y2 - y1)/(x2 - x1); Point-slope: y - y1 = m(x - x1); Slope-intercept: y = mx + b |
| 3 | Line from slope + point | `slope 3 (2,1)` | Point-slope: y - y1 = m(x - x1); Slope-intercept: y = mx + b |
| 4 | Slope of a line (equation) | `slope 3x+6y=-30` | Slope-intercept: y = mx + b |
| 5 | Parallel slope | `par 2x+12y=-192` | Parallel: same slope; Perpendicular: m2 = -1/m1 |
| 6 | Perpendicular slope | `perp 2x+12y=-192` | Parallel: same slope; Perpendicular: m2 = -1/m1 |
| 7 | Parallel line through a point | `par 2x+y=6 (4,-4)` | Parallel: same slope; Perpendicular: m2 = -1/m1; Point-slope: y - y1 = m(x - x1); Slope-intercept: y = mx + b |
| 8 | Perpendicular line through a point | `perp 2x+y=6 (4,-4)` | Parallel: same slope; Perpendicular: m2 = -1/m1; Point-slope: y - y1 = m(x - x1); Slope-intercept: y = mx + b |
| 9 | Slope-intercept form (y = mx + b) | `si 3x+6y=-30` | Slope-intercept: y = mx + b |
| 0 | Standard form (Ax + By = C) | `std y=2/3x+1` | Standard: Ax + By = C |
| arrows | x- and y-intercepts | `intercepts 2x+3y=6` | x-intercept: put y = 0; y-intercept: put x = 0 |

## 2 Equations

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Solve a linear equation | `3(x-2)=x+4` | Do the same thing to both sides; Undo + and - first, then * and / |
| 2 | Absolute value equation | `\|2x-3\|=7` | If \|A\| = c and c > 0: A = c or A = -c; If \|A\| = 0: A = 0; If \|A\| = a negative: no solution |
| 3 | Absolute value equation (letter on both sides) | `\|2x-1\|=x+4` | \|A\| = B  ->  A = B or A = -B; Check every answer: B can't be negative |
| 4 | Solve for a letter | `solve for h A=1/2bh` | Treat the other letters like numbers |

## 3 Inequalities

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Solve a linear inequality | `-3x+4>=10` | Solve it like an equation; Multiply or divide by a negative: flip the sign; < > : open circle.  <= >= : closed circle |
| 2 | Compound inequality (and / or) | `-3<2x+1<=7` | and: both must be true (overlap); or: either one can be true (both parts); a < x < b means x > a and x < b |
| 3 | Absolute value inequality | `\|2x-1\|<5` | \|A\| < c  ->  -c < A < c  (and); \|A\| > c  ->  A < -c or A > c; Less thAND, greatOR |

## 4 Systems

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | System of 2 equations | `y=2x+1, 3x+y=11` | Substitution: solve one for a letter, plug into the other; Elimination: add or subtract to cancel a letter |
| 2 | System of 3 equations | `x+y+z=6, 2x-y+z=3, x+2y-z=2` | Pick one letter to get rid of; Use two different pairs of equations; Solve the 2-letter system, then back-substitute |

## 5 Quadratics

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Solve a quadratic equation | `x^2-4x+1=0` | Standard form: ax^2 + bx + c = 0; Quadratic formula: x = (-b +- sqrt(b^2 - 4ac))/(2a); Discriminant: b^2 - 4ac |
| 2 | Discriminant (how many solutions) | `disc x^2+2x+5` | Discriminant: D = b^2 - 4ac; D > 0: 2 real solutions; D = 0: 1 real solution; D < 0: no real solutions (2 complex) |
| 3 | Vertex form and vertex | `vtx x^2-4x+1` | Vertex form: y = a(x - h)^2 + k; Vertex: (h, k); h = -b/(2a); Axis of symmetry: x = h |
| 4 | Vertex form to standard form | `y=2(x+1)^2-8` | (x + h)^2 = x^2 + 2hx + h^2; Standard form: y = ax^2 + bx + c |
| 5 | Quadratic inequality | `x^2-5x+6<0` | Find where it equals 0 (the roots); Test a number in each piece |

## 6 Polynomials

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Expand / simplify | `(x+2)(x+3)` | Distribute: a(b + c) = ab + ac; FOIL: (a + b)(c + d) = ac + ad + bc + bd; (a + b)^2 = a^2 + 2ab + b^2 |
| 2 | Factor | `x^2+5x+6` | Always take out the GCF first; x^2 + bx + c: two numbers that multiply to c and add to b; a^2 - b^2 = (a - b)(a + b); a^3 - b^3 = (a - b)(a^2 + ab + b^2); a^3 + b^3 = (a + b)(a^2 - ab + b^2) |
| 3 | Divide polynomials | `div (x^3-2x+5)/(x-1)` | Divide, multiply, subtract, bring down. Repeat.; Answer: quotient + remainder/divisor; Synthetic division: only for x - c |
| 4 | Classify a polynomial | `classify 3x^4-2x+1` | Degree: the highest power; 0 constant, 1 linear, 2 quadratic, 3 cubic, 4 quartic, 5 quintic; 1 term monomial, 2 binomial, 3 trinomial |

## 7 Rational

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Simplify a rational expression | `(x^2-9)/(x^2+5x+6)` | Factor the top and bottom; Cancel factors (not terms!) that match; Excluded values: where the original bottom = 0 |
| 2 | Multiply / divide rational expressions | `(x^2-4)/(x+3) * (x+3)/(x-2)` | Multiply: top * top over bottom * bottom; Divide: flip the second fraction, then multiply; Factor first, cancel, then multiply |
| 3 | Add / subtract rational expressions | `3/(x+2) + 5/(x-1)` | Find the LCD (least common denominator); Rewrite each fraction over the LCD; Add or subtract the tops, keep the bottom |
| 4 | Excluded values | `excluded (x+1)/(x^2-4)` | Excluded values make a bottom equal 0; Set each bottom factor = 0 and solve |
| 5 | Solve a rational equation | `3/(x-2)=5/(x+2)` | Multiply both sides by the LCD; Solve what's left; Throw out answers that make a bottom 0 (extraneous) |

## 8 Exponents & radicals

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Exponent rules (simplify) | `(2x^3y^-2)^3/(4xy)` | Product: x^a * x^b = x^(a+b); Quotient: x^a / x^b = x^(a-b); Power: (x^a)^b = x^(ab); (xy)^a = x^a y^a; Negative: x^-a = 1/x^a; Zero: x^0 = 1 |
| 2 | Simplify radicals | `√72 + 3√8` | √(ab) = √a * √b; Pull out perfect squares: 4, 9, 16, 25, 36, 49, 64, 81, 100; Add only like radicals: 2√3 + 5√3 = 7√3; No root on the bottom: multiply top and bottom by it |
| 3 | Rational exponents | `8^(2/3)` | x^(1/n) = nth root of x; x^(m/n) = (nth root of x)^m; x^(-a) = 1/x^a |
| 4 | Solve a radical equation | `√(x+3)=x-3` | Get the root alone; Square both sides; Check every answer (squaring can add fake ones) |
| 5 | Solve an exponential equation | `2^(x+1)=32` | Same base: if b^m = b^n then m = n; Write numbers as powers: 8 = 2^3, 27 = 3^3, 1/9 = 3^(-2); (b^m)^n = b^(mn) |
| 6 | Sig figs (also in Chem) | `sig figs 0.004050` | Nonzero digits count; Zeros between digits count; Leading zeros don't count; Trailing zeros count only with a decimal point; x and /: fewest sig figs; + and -: fewest decimal places |
| 7 | Scientific notation | `sci 0.000520` | a * 10^n with 1 <= a < 10; Big numbers: n > 0. Small numbers: n < 0; Move the point n places |

## 9 Functions

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Evaluate a function | `f(x)=2x^2-3x+1 f(-2)` | f(3) means: put 3 in for x |
| 2 | Composition f(g(x)) | `f(x)=x^2+1 g(x)=2x-3 f(g(x))` | f(g(x)): put all of g(x) in for x in f; Work from the inside out |
| 3 | Inverse function | `inverse f(x)=3x-2` | Write y = f(x); Swap x and y; Solve for y: that's the inverse |
| 4 | Table of values | `table f(x)=x^2-2x -2..3` | Pick x values, put each in, write down y |
| 5 | Domain and range | `domain f(x)=1/(x-2)` | Domain: all x that are allowed; No dividing by 0; No square root of a negative; Range: all y values that come out |
| 6 | Is it a function? | `function (1,2) (2,3) (1,4)` | A function: every x has only ONE y; Points: no x repeats with a different y; Graph: vertical line test |
| 7 | Graph |x|, exponential, rational | `graph y=\|x-2\|+1` | Absolute value: y = a\|x - h\| + k, corner (h, k); Exponential: y = a*b^x + k, asymptote y = k; Rational: bottom = 0 gives a vertical asymptote; Top degree < bottom: y = 0. Same degree: ratio of leading numbers |

## 0 Statistics

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Linear regression (best-fit line) | `reg (1,2) (2,4) (3,7)` | Slope: m = (nΣxy - ΣxΣy)/(nΣx^2 - (Σx)^2); Intercept: b = mean y - m(mean x); r = (nΣxy - ΣxΣy)/√((nΣx^2 - (Σx)^2)(nΣy^2 - (Σy)^2)); Residual = y - predicted y |
| 2 | Power regression (y = a*x^b) | `powreg (1,2) (2,6) (3,11)` | y = a*x^b; X = ln x, Y = ln y: Y = ln a + b*X; a = e^(intercept), b = slope |
| 3 | Log regression (y = a + b*ln x) | `lnreg (1,1) (2,3) (4,5) (8,6)` | y = a + b*ln x; X = ln x: y = a + b*X; a = intercept, b = slope |
| 4 | Exponential regression (y = a*b^x) | `expreg (0,2) (1,6) (2,17)` | y = a*b^x; Y = ln y is a line: Y = ln a + (ln b)x; a = e^(intercept), b = e^(slope) |
| 5 | Quadratic regression (parabola) | `quadreg (1,2) (2,5) (3,12) (4,25)` | y = ax^2 + bx + c; Σy = aΣx^2 + bΣx + cn; Σxy = aΣx^3 + bΣx^2 + cΣx; Σx^2y = aΣx^4 + bΣx^3 + cΣx^2; R^2 = 1 - SSres/SStot |

## Word problems

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Consecutive integers | `consecutive odd 3 sum 72` | Integers: n, n + 1, n + 2, ...; Even or odd: n, n + 2, n + 4, ... |
| 2 | Distance = rate * time | `distance 150 rate 60` | d = r * t; r = d / t; t = d / r |
| 3 | Mixture | `mixture 10 at 50% with 20% to make 30%` | amount * percent + amount * percent = total * percent |
| 4 | Percent problems | `what is 15% of 80` | part = percent * whole; percent = part / whole * 100; % change = (new - old) / old * 100 |
| 5 | Simple interest | `interest 500 at 4% for 3 years` | I = P * r * t; Total A = P + I; r as a decimal: 4% = 0.04 |

## 1 Chem

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Periodic table (screen) |  |  |
| 2 | Sig figs | `sig figs 0.004050` | Nonzero digits count; Zeros between digits count; Leading zeros don't count; Trailing zeros count only with a decimal point; x and /: fewest sig figs; + and -: fewest decimal places |
| 3 | Scientific notation (also in Exponents & radicals) | `sci 0.000520` | a * 10^n with 1 <= a < 10; Big numbers: n > 0. Small numbers: n < 0; Move the point n places |
| 4 | Unit conversion (also in Physics) | `5.0 km to m` | Multiply by a factor equal to 1: (new unit)/(old unit); Old units cancel; F = 9/5 C + 32, K = C + 273.15 |
| 5 | Element look-up | `element Fe` | Z = protons = electrons (neutral); Molar mass = g per mol of atoms; Group = column, period = row |
| 6 | Electron configuration | `config Fe` | Order: 1s 2s 2p 3s 3p 4s 3d 4p 5s 4d 5p 6s 4f 5d 6p 7s 5f 6d 7p; s holds 2, p 6, d 10, f 14; Hund: one electron per orbital first; Cations lose the highest shell first |
| 7 | Molar mass | `molar mass Ca(OH)2` | M = sum of (count x atomic mass); Units: g/mol; Hydrate: add the water too |
| 8 | Percent composition | `percent composition H2O` | % of element = (count x mass)/M x 100; The percents add to 100 |
| 9 | Mole conversions | `36.0 g H2O to mol` | n = m / M (mol = g / molar mass); N = n * 6.022 * 10^23; Go through moles: g <-> mol <-> particles |
| 0 | Name a compound | `name FeCl3` | Ionic: metal name + anion name; Metals with several charges get a Roman numeral; Covalent: prefixes mono di tri tetra penta hexa hepta octa nona deca; No mono on the first element |
| arrows | Write a formula | `formula aluminum sulfate` | Cation charge -> anion subscript, anion charge -> cation subscript; Reduce to the smallest whole numbers; Brackets around a polyatomic ion that needs a subscript |
| arrows | Polyatomic ions (card) |  |  |
| arrows | Ion charges (card) |  |  |

## 2 Bio

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Punnett square | `Aa x Aa` | Gamete: one allele of each gene; Two genes: FOIL (first, outer, inner, last); Each box: one gamete from each parent; Chance = boxes you want / all boxes; Aa x Aa: 1 AA : 2 Aa : 1 aa, 3 dominant : 1 recessive; AaBb x AaBb: 9 : 3 : 3 : 1; Sex-linked: dad passes Y to sons, X to daughters |
| 2 | Organelles (card) |  |  |
| 3 | Cell types (card) |  |  |
| 4 | Mitosis stages (card) |  |  |
| 5 | Meiosis stages (card) |  |  |
| 6 | Mitosis vs meiosis (card) |  |  |
| 7 | Photosynthesis (card) |  |  |
| 8 | Cellular respiration (card) |  |  |
| 9 | DNA and protein synthesis (card) |  |  |
| 0 | Body systems: move and protect (card) |  |  |
| arrows | Body systems: flow and fuel (card) |  |  |
| arrows | Taxonomy (card) |  |  |
| arrows | Genetics terms (card) |  |  |
| arrows | Ecology terms (card) |  |  |
| arrows | Bio vocab A-C (card) |  |  |
| arrows | Bio vocab D-J (card) |  |  |
| arrows | Bio vocab L-P (card) |  |  |
| arrows | Bio vocab R-Z (card) |  |  |

## 3 Physics

| Key | Solver | Type in the box | Formulas (key 3) |
|---|---|---|---|
| 1 | Sig figs (also in Chem) | `sig figs 0.004050` | Nonzero digits count; Zeros between digits count; Leading zeros don't count; Trailing zeros count only with a decimal point; x and /: fewest sig figs; + and -: fewest decimal places |
| 2 | Scientific notation (also in Exponents & radicals) | `sci 0.000520` | a * 10^n with 1 <= a < 10; Big numbers: n > 0. Small numbers: n < 0; Move the point n places |
| 3 | Unit conversion | `5.0 km to m` | Multiply by a factor equal to 1: (new unit)/(old unit); Old units cancel; F = 9/5 C + 32, K = C + 273.15 |
| 4 | Constants (card) |  |  |
