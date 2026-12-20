-- Rational expressions: simplify, multiply/divide, add/subtract, excluded values, rational equations.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Rational"

---------------------------------------------------------------- one-variable helpers
-- Monic copy (leading coefficient 1).
local function monic(p)
  local l = P.lead(p)
  return l and P.scale(p, F.new(1) / l.c) or p
end
local function gcd(a, b, v)
  while not P.isZero(b) do
    local _, r = P.divmod(a, b, v)
    a, b = b, r
  end
  return monic(a)
end
local function exact(a, b, v)
  local q, r = P.divmod(a, b, v)
  assert(P.isZero(r), "not exact")
  return q
end

-- A rational function {n, d} from an AST, or an error.
local function rf(e, v)
  local k = e[1]
  if k == "num" or k == "var" then return { n = P.fromAst(e), d = P.const(1) } end
  if k == "paren" then return rf(e[2], v) end
  if k == "neg" then local a = rf(e[2], v); return { n = P.neg(a.n), d = a.d } end
  if k == "add" or k == "sub" then
    local a, b = rf(e[2], v), rf(e[3], v)
    local n = (k == "add" and P.add or P.sub)(P.mul(a.n, b.d), P.mul(b.n, a.d))
    return { n = n, d = P.mul(a.d, b.d) }
  end
  if k == "mul" then local a, b = rf(e[2], v), rf(e[3], v); return { n = P.mul(a.n, b.n), d = P.mul(a.d, b.d) } end
  if k == "div" then
    local a, b = rf(e[2], v), rf(e[3], v)
    if P.isZero(b.n) then error("division by zero", 0) end
    return { n = P.mul(a.n, b.d), d = P.mul(a.d, b.n) }
  end
  if k == "pow" then
    local a = rf(e[2], v)
    local x = P.constVal(P.fromAst(e[3]))
    if not x or not F.isInt(x) or x.n < 0 or x.n > 8 then error("exponent must be a whole number", 0) end
    return { n = P.powi(a.n, x.n), d = P.powi(a.d, x.n) }
  end
  error("can't use that in a rational expression", 0)
end

-- Lowest terms with a monic-ish denominator (numerator carries the constant).
local function reduce(r, v)
  local g = gcd(r.n, r.d, v)
  local n, d = exact(r.n, g, v), exact(r.d, g, v)
  local l = P.lead(d).c
  return { n = P.scale(n, F.new(1) / l), d = P.scale(d, F.new(1) / l) }
end

local function fText(p)
  if #P.vars(p) == 0 or P.nterms(p) == 1 then return fmt.poly(p) end
  local g, list = C.factorPoly(p)
  return C.factorText(g, list)
end
local function grp(t)
  if t:match("^[%w%^]+$") or t:match("^%b()$") then return t end
  return "(" .. t .. ")"
end
local function over(n, d)
  if d == "1" then return n end
  return grp(n) .. "/" .. grp(d)
end
local function unwrap(t) return t:match("^%b()$") and t:sub(2, -2) or t end
local function rText(r) return unwrap(over(fText(r.n), fText(r.d))) end
local function rTextExpanded(r) return unwrap(over(fmt.poly(r.n), fmt.poly(r.d))) end

-- Paper cancelling: the multi-term factors of the common factor g, as "(x - 2)" strings for step.strike.
local function cancelList(g)
  local out = {}
  if #P.vars(g) == 0 then return out end
  local _, list = C.factorPoly(g)
  for _, f in ipairs(list) do if P.nterms(f) > 1 then out[#out + 1] = "(" .. fmt.poly(f) .. ")" end end
  return out
end

-- Flatten a * / chain into top and bottom factor lists. A fraction after / gets flipped.
local function chain(e, v, top, nums, dens, info)
  while e[1] == "paren" do
    if not top and e[2][1] == "div" then info.flip = true end
    e = e[2]
  end
  if e[1] == "mul" then chain(e[2], v, top, nums, dens, info); chain(e[3], v, top, nums, dens, info); return end
  if e[1] == "div" then
    info.divs = info.divs + 1
    chain(e[2], v, top, nums, dens, info); chain(e[3], v, not top, nums, dens, info); return
  end
  local r = rf(e, v)
  if top then nums[#nums + 1] = r.n; dens[#dens + 1] = r.d else nums[#nums + 1] = r.d; dens[#dens + 1] = r.n end
end
local function prodText(list, raw)
  local t = ""
  for _, p in ipairs(list) do
    local f = raw and fmt.poly(p) or fText(p)
    if f ~= "1" then t = t .. ((P.nterms(p) > 1 and not f:find("^%(")) and ("(" .. f .. ")") or f) end
  end
  return t == "" and "1" or t
end

-- Real rational roots of p (from its linear factors), sorted.
local function roots(p, v)
  if #P.vars(p) == 0 then return {} end
  local _, list = C.factorPoly(p)
  local out, seen = {}, {}
  for _, f in ipairs(list) do
    if P.degree(f, v) == 1 then
      local x = -P.coef(f, {}) / P.coef(f, { [v] = 1 })
      local key = tostring(x)
      if not seen[key] then seen[key] = true; out[#out + 1] = x end
    end
  end
  table.sort(out, function(a, b) return F.num(a) < F.num(b) end)
  return out
end
local function listText(v, xs)
  local t = {}
  for i, x in ipairs(xs) do t[i] = v .. " = " .. tostring(x) end
  return table.concat(t, ", ")
end
local function exclStep(st, d, v)
  local xs
  if d.t then xs = roots(d, v) else
    xs = {}
    local seen = {}
    for _, p in ipairs(d) do for _, x in ipairs(roots(p, v)) do if not seen[tostring(x)] then seen[tostring(x)] = true; xs[#xs + 1] = x end end end
    table.sort(xs, function(a, b) return F.num(a) < F.num(b) end)
  end
  if #xs == 0 then return xs end
  C.step(st, "Excluded values", v .. " " .. "\226\137\160" .. " " .. table.concat((function() local t = {} for i, x in ipairs(xs) do t[i] = tostring(x) end return t end)(), ", "),
    "The bottom can't be 0. Set each factor of the bottom equal to 0; those values are not allowed.")
  return xs
end

-- Rational expression: AST with at least one division by a non-constant.
local function oneVarRat(ctx)
  if I.count(ctx) ~= 1 or #ctx.aexprs ~= 1 then return nil end
  local e = ctx.aexprs[1].ast
  local vars = P.astVars(e)
  if #vars ~= 1 then return nil end
  local ok, r = pcall(rf, e, vars[1])
  if not ok or P.degree(r.d, vars[1]) < 1 then return nil end
  return e, vars[1], r
end

local function topKind(e)
  while e[1] == "paren" do e = e[2] end
  return e[1]
end

---------------------------------------------------------------- solvers
C.add {
  id = "ratSimplify", verbs = { "Simplify", "Factor" }, group = G, name = "Simplify a rational expression", example = "(x^2-9)/(x^2+5x+6)",
  form = { fill = I.over("n", "d"), fields = { { k = "n", label = "Top", kind = "expr", hint = "like x^2-9" }, { k = "d", label = "Bottom", kind = "expr", hint = "like x^2+5x+6" } },
    build = function(v) return "simplify (" .. v.n .. ")/(" .. v.d .. ")" end },
  formula = { "Factor the top and bottom", "Cancel factors (not terms!) that match", "Excluded values: where the original bottom = 0" },
  teach = { spot = "One fraction with letters on the top and bottom.",
    plan = { "Factor the top and the bottom completely.", "Write down the excluded values (bottom = 0).", "Cancel matching factors." },
    warn = { "Only cancel whole factors. In (x + 3)/3 you can't cancel the 3s." } },
  detect = function(ctx)
    local e, v = oneVarRat(ctx)
    if not e or topKind(e) ~= "div" then return nil end
    local info = { divs = 0 }
    if not pcall(chain, e, v, true, {}, {}, info) or info.divs > 1 then return nil end
    if ctx.hints.div or ctx.hints.syn then return 50 end
    return (ctx.hints.simplify or ctx.hints.rat) and 110 or 100
  end,
  solve = function(ctx)
    local e, v = oneVarRat(ctx)
    while e[1] == "paren" do e = e[2] end
    local top, bot = rf(e[2], v), rf(e[3], v)
    local r = { n = P.mul(top.n, bot.d), d = P.mul(top.d, bot.n) }
    local st = C.steps()
    local fs = C.step(st, "Factor top and bottom", rText(r), "Write the top and bottom as products so you can see matching factors.")
    local xs = exclStep(st, r.d, v)
    local s = reduce(r, v)
    local g = gcd(r.n, r.d, v)
    fs.strike = cancelList(g)
    if P.degree(g, v) > 0 then
      C.step(st, "Cancel " .. unwrap(fText(g)), rText(s), "A factor on top and bottom divides to 1.").key = true
    else
      C.step(st, "Nothing cancels", rText(s), "The top and bottom share no factor.")
    end
    local ans = rText(s)
    local r2 = C.one("Simplify", #xs > 0 and (v .. " " .. "\226\137\160" .. " " .. (function() local t = {} for i, x in ipairs(xs) do t[i] = tostring(x) end return table.concat(t, ", ") end)()) or nil, ans, st)
    if rText(s) ~= rTextExpanded(s) then r2.variants[2] = { label = "Multiplied out", answer = rTextExpanded(s), steps = st }; r2.variants[1].label = "Factored" end
    return r2
  end,
}

C.add {
  id = "ratMulDiv", verbs = { "Simplify" }, group = G, name = "Multiply / divide rational expressions", example = "(x^2-4)/(x+3) * (x+3)/(x-2)",
  form = { fields = { { k = "a", label = "First", kind = "expr", hint = "like (x^2-4)/(x+3)" }, { k = "s", label = "Do", kind = "choice", options = { "multiply", "divide" } }, { k = "b", label = "Second", kind = "expr", hint = "like (x+3)/(x-2)" } },
    build = function(v) return "(" .. v.a .. ")" .. (v.s == 2 and "/" or "*") .. "(" .. v.b .. ")" end },
  formula = { "Multiply: top * top over bottom * bottom", "Divide: flip the second fraction, then multiply", "Factor first, cancel, then multiply" },
  teach = { spot = "Two fractions with letters multiplied or divided.",
    plan = { "Dividing? Flip the second fraction and multiply.", "Factor every top and bottom.", "Cancel matching factors (top with any bottom).", "Multiply what's left." },
    warn = { "Flip only the fraction after the divide sign." } },
  detect = function(ctx)
    local e, v = oneVarRat(ctx)
    if not e then return nil end
    local k = topKind(e)
    if k ~= "mul" and k ~= "div" then return nil end
    local info = { divs = 0 }
    if pcall(chain, e, v, true, {}, {}, info) and info.divs >= 2 then return 100 end
  end,
  solve = function(ctx)
    local e, v = oneVarRat(ctx)
    local nums, dens, info = {}, {}, { divs = 0 }
    chain(e, v, true, nums, dens, info)
    local st = C.steps()
    local divide = info.flip
    if divide then
      C.step(st, "Flip and multiply", over(prodText(nums, true), prodText(dens, true)), "Dividing by a fraction is the same as multiplying by its flip.")
    end
    local fs = C.step(st, "Factor, one fraction", over(prodText(nums), prodText(dens)), "Factor every top and bottom, then write it as one fraction: tops together, bottoms together.")
    local all = { n = P.const(1), d = P.const(1) }
    for _, p in ipairs(nums) do all.n = P.mul(all.n, p) end
    for _, p in ipairs(dens) do all.d = P.mul(all.d, p) end
    exclStep(st, dens, v)
    local s = reduce(all, v)
    local g = gcd(all.n, all.d, v)
    fs.strike = cancelList(g)
    if P.degree(g, v) > 0 then C.step(st, "Cancel " .. unwrap(fText(g)), rText(s), "Matching factors on top and bottom divide to 1.").key = true end
    local r = C.one(divide and "Divide rational expressions" or "Multiply rational expressions", nil, rText(s), st)
    if rText(s) ~= rTextExpanded(s) then r.variants[2] = { label = "Multiplied out", answer = rTextExpanded(s), steps = st }; r.variants[1].label = "Factored" end
    return r
  end,
}

C.add {
  id = "ratAddSub", verbs = { "Simplify" }, group = G, name = "Add / subtract rational expressions", example = "3/(x+2) + 5/(x-1)",
  form = { fields = { { k = "a", label = "First", kind = "expr", hint = "like 3/(x+2)" }, { k = "s", label = "Do", kind = "choice", options = { "add", "subtract" } }, { k = "b", label = "Second", kind = "expr", hint = "like 5/(x-1)" } },
    build = function(v) return "(" .. v.a .. ")" .. (v.s == 2 and "-" or "+") .. "(" .. v.b .. ")" end },
  formula = { "Find the LCD (least common denominator)", "Rewrite each fraction over the LCD", "Add or subtract the tops, keep the bottom" },
  teach = { spot = "Fractions with letters on the bottom, added or subtracted.",
    plan = { "Factor each bottom.", "LCD = every factor that appears, the most times it appears.", "Multiply each top by what its bottom is missing.", "Combine the tops. Simplify." },
    warn = { "When subtracting, put the second top in parentheses: the minus goes to every term." } },
  detect = function(ctx)
    local e = oneVarRat(ctx)
    if not e then return nil end
    local k = topKind(e)
    if k == "add" or k == "sub" then return 100 end
  end,
  solve = function(ctx)
    local e, v = oneVarRat(ctx)
    while e[1] == "paren" do e = e[2] end
    local sub = e[1] == "sub"
    local A, B = reduce(rf(e[2], v), v), reduce(rf(e[3], v), v)
    local st = C.steps()
    C.step(st, "Factor the bottoms", rText(A) .. (sub and " - " or " + ") .. rText(B), "Factor each bottom to see what they share.")
    local g = gcd(A.d, B.d, v)
    local lcd = exact(P.mul(A.d, B.d), g, v)
    C.step(st, "LCD", unwrap(fText(lcd)), "Use every factor from the bottoms, each as many times as it shows up in one bottom.").key = true
    local ma, mb = exact(lcd, A.d, v), exact(lcd, B.d, v)
    local na, nb = P.mul(A.n, ma), P.mul(B.n, mb)
    local function piece(n, m, d)
      if fmt.poly(m) == "1" then return rText(d) end
      return over(grp(fmt.poly(n)) .. grp(fText(m)), fText(lcd))
    end
    local same = fmt.poly(ma) == "1" and fmt.poly(mb) == "1"
    if not same then C.step(st, "Rewrite over the LCD", piece(A.n, ma, A) .. (sub and " - " or " + ") .. piece(B.n, mb, B), "Multiply each top and bottom by the factor its bottom is missing.") end
    if not same then C.step(st, "Multiply out the tops", over(fmt.poly(na), fText(lcd)) .. (sub and " - " or " + ") .. over(fmt.poly(nb), fText(lcd)), "Distribute on top. Keep the bottom factored.") end
    local n = sub and P.sub(na, nb) or P.add(na, nb)
    local nbt = fmt.poly(nb)
    if P.nterms(nb) > 1 or nbt:sub(1, 1) == "-" then nbt = "(" .. nbt .. ")" end
    C.step(st, sub and "Subtract the tops" or "Add the tops", over((sub and (fmt.poly(na) .. " - " .. nbt) or (fmt.poly(na) .. " + " .. fmt.poly(nb))), fText(lcd)),
      sub and "Put the second top in parentheses so the minus reaches every term." or "Same bottom, so add the tops.")
    local s = reduce({ n = n, d = lcd }, v)
    C.step(st, "Simplify", rText(s), "Combine like terms on top, then cancel any factor the top shares with the bottom.").key = true
    local r = C.one(sub and "Subtract rational expressions" or "Add rational expressions", "LCD = " .. fText(lcd), rText(s), st)
    if rText(s) ~= rTextExpanded(s) then r.variants[2] = { label = "Multiplied out", answer = rTextExpanded(s), steps = st }; r.variants[1].label = "Factored" end
    return r
  end,
}

C.add {
  id = "excluded", verbs = { "Find" }, group = G, name = "Excluded values", example = "excluded (x+1)/(x^2-4)",
  form = { fill = I.one("e"), fields = { { k = "e", label = "Expression", kind = "expr", hint = "like (x+1)/(x^2-4)" } }, build = function(v) return "excluded " .. v.e end },
  formula = { "Excluded values make a bottom equal 0", "Set each bottom factor = 0 and solve" },
  teach = { spot = "The question asks for excluded values, restrictions, or where it is undefined.",
    plan = { "Factor every bottom.", "Set each factor equal to 0.", "Solve. Those values are excluded." } },
  detect = function(ctx)
    if ctx.hints.excl and oneVarRat(ctx) then return 120 end
  end,
  solve = function(ctx)
    local _, v, r = oneVarRat(ctx)
    local st = C.steps()
    local d = r.d
    C.step(st, "Bottom", fText(d), "Only the bottom matters: you can't divide by 0.")
    local xs = roots(d, v)
    for _, x in ipairs(xs) do C.step(st, "Set a factor = 0", v .. " = " .. tostring(x)) end
    if #xs == 0 then
      C.step(st, "No real zeros", "none", "The bottom is never 0 for a real number.")
      return C.one("Excluded values", nil, "None", st)
    end
    local t = {}
    for i, x in ipairs(xs) do t[i] = tostring(x) end
    return C.one("Excluded values", nil, v .. " " .. "\226\137\160" .. " " .. table.concat(t, ", "), st)
  end,
}

-- Rational equation: AST sides with a variable in a denominator.
local function ratEq(ctx)
  if I.count(ctx) ~= 1 or #ctx.aeqs ~= 1 then return nil end
  local e = ctx.aeqs[1]
  local vars = P.astVars({ "sub", e.la, e.ra })
  if #vars ~= 1 then return nil end
  local v = vars[1]
  local ok1, L = pcall(rf, e.la, v)
  local ok2, R = pcall(rf, e.ra, v)
  if not ok1 or not ok2 or (P.degree(L.d, v) < 1 and P.degree(R.d, v) < 1) then return nil end
  return e, v, L, R
end

C.add {
  id = "ratEq", verbs = { "Solve" }, group = G, name = "Solve a rational equation", example = "3/(x-2)=5/(x+2)",
  form = { fill = I.one("eq"), fields = { { k = "eq", label = "Equation", kind = "expr", hint = "like 3/(x-2)=5/(x+2)" } }, build = function(v) return v.eq end },
  formula = { "Multiply both sides by the LCD", "Solve what's left", "Throw out answers that make a bottom 0 (extraneous)" },
  teach = { spot = "An equation with the letter on the bottom of a fraction.",
    plan = { "Write the excluded values first.", "Multiply every term by the LCD to clear the fractions.", "Solve the equation that's left.", "Check: throw out any answer that is excluded." },
    warn = { "An answer that makes a bottom 0 is extraneous. Cross it out." } },
  detect = function(ctx)
    if ratEq(ctx) then return 100 end
  end,
  solve = function(ctx)
    local e, v, L, R = ratEq(ctx)
    local st = C.steps()
    C.sec(st, "Set up")
    local allD = P.mul(L.d, R.d)
    local xs = exclStep(st, allD, v)
    L, R = reduce(L, v), reduce(R, v)
    local lcd = exact(P.mul(L.d, R.d), gcd(L.d, R.d, v), v)
    C.step(st, "LCD", unwrap(fText(lcd)), "The smallest thing every bottom divides into.")
    local Lp, Rp = P.mul(L.n, exact(lcd, L.d, v)), P.mul(R.n, exact(lcd, R.d, v))
    C.step(st, "Multiply both sides by the LCD", fmt.poly(Lp) .. " = " .. fmt.poly(Rp), "Every bottom cancels, so the fractions are gone.").change = "*" .. grp(fText(lcd))
    C.sec(st, "Solve")
    local p = P.sub(Lp, Rp)
    local cands = {}
    local deg = P.degree(p, v)
    if deg <= 0 then
      local all = P.isZero(p)
      C.step(st, all and "Always true" or "Never true", all and "0 = 0" or "no value works")
      if not all then return C.one("Rational equation", nil, "No solution", st) end
      return C.one("Rational equation", nil, "All real numbers except excluded values", st)
    elseif deg == 1 then
      local _, R2 = C.isolate(Lp, Rp, v, st)
      cands[1] = P.constVal(R2)
    else
      C.step(st, "Set equal to 0", fmt.poly(p) .. " = 0", "It's a quadratic (or higher): get 0 on one side and factor.")
      cands = roots(p, v)
      if #cands > 0 then C.step(st, "Factor", fText(p) .. " = 0", "Write it as factors multiplied together.") end
      if #cands == 0 then
        local q = C.byId("quadratic").solve(I.read(fmt.poly(p) .. " = 0 qf"))
        local qv = q.variants[q.default or 1]
        for _, s2 in ipairs(qv.steps) do st[#st + 1] = s2 end
        return C.one("Rational equation", #xs > 0 and ("excluded: " .. listText(v, xs)) or nil, qv.answer, st)
      end
      local t = {}
      for i, x in ipairs(cands) do t[i] = v .. " = " .. tostring(x) end
      C.step(st, "Zero product property", table.concat(t, " or "), "Set each factor equal to 0.")
    end
    C.sec(st, "Check")
    local good = {}
    for _, x in ipairs(cands) do
      local bad = false
      for _, z in ipairs(xs) do if F.num(z) == F.num(x) then bad = true end end
      if bad then
        local s = C.step(st, "Extraneous", v .. " = " .. tostring(x), v .. " = " .. tostring(x) .. " makes a bottom 0, so it is not allowed. Throw it out.")
        s.check = "bad"
      else
        good[#good + 1] = x
        C.check(st, e.la, e.ra, v, x)
      end
    end
    local ans = #good == 0 and "No solution (extraneous)" or listText(v, good):gsub(", ", " or ")
    return C.one("Rational equation", #xs > 0 and ("excluded: " .. listText(v, xs)) or nil, ans, st)
  end,
}

C.ratRaw, C.ratReduce = rf, reduce -- used by the graph solver

return true
