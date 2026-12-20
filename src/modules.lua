-- Build order. Libraries first; each solver file registers itself with core; the UI last.
return {
  core = { "frac", "poly", "fmt", "core", "input", "sci", "chemdata" },
  solvers = { "solvers/lines", "solvers/equations", "solvers/quadratics", "solvers/inequalities", "solvers/systems", "solvers/expr", "solvers/polynomials", "solvers/rational", "solvers/exponents", "solvers/functions", "solvers/graphs", "solvers/words", "solvers/stats", "solvers/science", "solvers/chem", "solvers/chemsol", "solvers/bio", "solvers/physics" },
  ui = { "theme", "mathdraw", "graph", "teach", "compare", "state", "study", "notes", "ptable", "screens" },
}
