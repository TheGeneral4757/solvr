# Adding a solver

1. Pick the group file in `src/solvers/` (or make a new file and add it to `src/modules.lua`).
2. Add a block:

```lua
C.add {
  id = "myThing", group = "Equations", name = "Short name for the menu",
  example = "what to type",           -- shown in the guide; the bank tests it
  form = { fields = { { k = "eq", label = "Equation", kind = "expr", hint = "like 2x+1=7" } },
           build = function(v) return v.eq end },   -- guided form -> smart box text
  formula = { "Formula card lines" },
  teach = { spot = "How to recognize it.", plan = { "Step 1", "Step 2" }, warn = { "Common mistake" } },
  detect = function(ctx) ... return 100 end,         -- 100+ sure, 50 plausible, nil no
  solve = function(ctx)
    local st = C.steps()
    C.sec(st, "Section title")
    C.step(st, "Label", "x + 1 = 7", "Plain why line.").change = "-1"
    return C.one("Title", nil, "x = 6", st)
  end,
}
```

Field kinds: `expr` (any text), `num` (number), `sign` (`options` of `<` `<=` `>` `>=`, picked with 1-4), `choice` (`options`, picked with digits).

Science solvers: read the typed text with `src/sci.lua` (`X.assigns(ctx.raw)` for `P = 2.0 atm`, `X.quantities` for `5.0 km`), convert to the units the formula needs in a shown step, and round the answer to the inputs' sig figs (`X.round`, `X.minsf`). Detect only with units, formulas or keywords so math inputs like `v = 5` stay with the math solvers. Tests go in `test/science/<file>.lua`.

`also = { "Group" }` lists the solver in more groups. A look-up that isn't a solver is a card: `C.card { id = "card-name", group = "Bio", name = "Organelles", body = "# Organelles\n- **Nucleus** holds the DNA" }`.

3. Keep the explaining simple: short labels, one plain sentence of "why".
4. Add fixed cases and a random self-checking loop to `test/bank.lua`.
5. Run `./check.sh`, then `lua5.1 tools/catalog.lua` to refresh `docs/solver-catalog.md`.
6. `./deploy.sh` sends it to a connected calculator.

The solver shows up in the menu, the home group, the guide and the catalog automatically.
