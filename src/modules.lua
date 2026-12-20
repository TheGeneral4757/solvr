-- Build order. Libraries first; each solver file registers itself with core; the UI last.
return {
  core = { "frac", "poly", "fmt", "core", "input" },
  solvers = { "solvers/lines", "solvers/equations", "solvers/quadratics", "solvers/inequalities", "solvers/systems", "solvers/expr", "solvers/polynomials", "solvers/rational", "solvers/exponents", "solvers/functions", "solvers/words", "solvers/stats" },
  ui = { "theme", "mathdraw", "graph", "teach", "compare", "state", "notes", "screens" },
}
