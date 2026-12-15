-- Build order. Core modules first; each solver file registers itself with core.
return {
  core = { "frac", "poly", "fmt", "core", "input" },
  solvers = { "solvers/lines", "solvers/equations", "solvers/systems", "solvers/expr" },
}
