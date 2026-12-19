-- Polynomials: long division, synthetic division, classify.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Polynomials"

local function grp(p) return P.nterms(p) > 1 and ("(" .. fmt.poly(p) .. ")") or fmt.poly(p) end

-- (A)/(B) with A, B one-variable polynomials and B not a number: A, B, var.
local function division(ctx)
  if I.count(ctx) ~= 1 or #ctx.aexprs ~= 1 then return nil end
  local e = ctx.aexprs[1].ast
  if e[1] ~= "div" then return nil end
  local okA, A = pcall(P.fromAst, e[2])
  local okB, B = pcall(P.fromAst, e[3])
  if not okA or not okB then return nil end
  local vars = P.vars(P.add(A, B))
  if #vars ~= 1 or P.degree(B, vars[1]) < 1 or P.degree(A, vars[1]) < P.degree(B, vars[1]) then return nil end
  return A, B, vars[1]
end

local function quotientText(q, r, B)
  if P.isZero(r) then return fmt.poly(q) end
  local rt = fmt.poly(r)
  if P.nterms(r) > 1 then return fmt.poly(q) .. " + (" .. rt .. ")/" .. grp(B) end
  local lead = rt:sub(1, 1) == "-"
  return fmt.poly(q) .. (lead and " - " or " + ") .. (lead and rt:sub(2) or rt) .. "/" .. grp(B)
end

-- Cells of polynomial p, one per power from degree n down to 0 ("" for a missing power); every cell after the first carries its sign.
local function cells(p, v, n)
  local o, seen = {}, false
  for k = n, 0, -1 do
    local c = P.coef(p, k > 0 and { [v] = k } or {})
    if tostring(c) == "0" then o[#o + 1] = "" else
      local t = fmt.poly(P.term(c, k > 0 and { [v] = k } or {}))
      if seen and t:sub(1, 1) ~= "-" then t = "+" .. t end
      seen = true
      o[#o + 1] = t
    end
  end
  return o
end

local function longDiv(A, B, v)
  local st = C.steps()
  local q, r, rows = P.divmod(A, B, v)
  local bl = fmt.poly(P.term(P.lead(B).c, P.lead(B).v))
  local cur = A
  for i, row in ipairs(rows) do
    local t, prod, rem = row[1], row[2], row[3]
    local cl = fmt.poly(P.term(P.lead(cur).c, P.lead(cur).v))
    C.sec(st, "Round " .. i)
    C.step(st, "Divide", cl .. " / " .. bl .. " = " .. fmt.poly(t), "Divide the first term left (" .. cl .. ") by the first term of the divisor (" .. bl .. ").").detail = true
    local tt = fmt.poly(t)
    if tt:find("/") then tt = "(" .. tt .. ")" end
    C.step(st, "Multiply", tt .. grp(B) .. " = " .. fmt.poly(prod), "Multiply that by the whole divisor.").detail = true
    local sb = C.step(st, "Subtract", grp(cur) .. " - " .. grp(prod) .. " = " .. (P.isZero(rem) and "0" or fmt.poly(rem)),
      "Subtract to get what's left. Change every sign of the bottom line, then add.")
    sb.warn, sb.detail = true, true
    cur = rem
  end
  -- paper layout: quotient on top, divisor | dividend, then each product (minus) and what is left
  local n = P.degree(A, v)
  local g = { rows = { { "" }, { grp(B) } }, rules = {}, bracket = true }
  for _ = 1, P.degree(B, v) do g.rows[1][#g.rows[1] + 1] = "" end -- quotient term sits over the dividend term of the same power
  for _, c in ipairs(cells(q, v, n - P.degree(B, v))) do g.rows[1][#g.rows[1] + 1] = c end
  for _, c in ipairs(cells(A, v, n)) do g.rows[2][#g.rows[2] + 1] = c end
  for _, row in ipairs(rows) do
    local pr, rm = { "-" }, { "" }
    for _, c in ipairs(cells(row[2], v, n)) do pr[#pr + 1] = c end
    local rc = cells(row[3], v, n)
    if P.isZero(row[3]) then rc[#rc] = "0" end
    for _, c in ipairs(rc) do rm[#rm + 1] = c end
    g.rows[#g.rows + 1] = pr
    g.rules[#g.rows] = true
    g.rows[#g.rows + 1] = rm
  end
  C.step(st, "On paper", "").grid = g

  C.sec(st, "Answer")
  C.step(st, "Quotient", fmt.poly(q)).key = true
  C.step(st, "Remainder", P.isZero(r) and "0" or fmt.poly(r), P.isZero(r) and "Nothing is left, so it divides evenly." or "Its degree is less than the divisor's, so stop. Write it over the divisor.").key = true
  return st, q, r
end

-- x - c divisor? Returns c.
local function synthRoot(B, v)
  if P.degree(B, v) ~= 1 or not F.isOne(P.coef(B, { [v] = 1 })) then return nil end
  return -P.coef(B, {})
end

local function synth(A, B, v, c)
  local st = C.steps()
  local n = P.degree(A, v)
  local co = {}
  for k = n, 0, -1 do co[#co + 1] = P.coef(A, k > 0 and { [v] = k } or {}) end
  local function row(t) local o = {} for i, x in ipairs(t) do o[i] = tostring(x) end return table.concat(o, "   ") end
  C.step(st, "Divisor " .. fmt.poly(B) .. " -> c = " .. tostring(c), "c = " .. tostring(c), "For x - c, use c. (x + 3 means c = -3.)")
  C.step(st, "Coefficients", row(co), "Write the numbers in front of each power, highest first. Put 0 for any missing power.").warn = true
  local bottom = { co[1] }
  C.step(st, "Bring down", tostring(co[1]), "Bring the first number straight down.").detail = true
  for i = 2, #co do
    local m = bottom[i - 1] * c
    bottom[i] = co[i] + m
    C.step(st, "Multiply, add", tostring(bottom[i - 1]) .. " * " .. fmt.paren(c) .. " = " .. tostring(m) .. ", " .. tostring(co[i]) .. " + " .. fmt.paren(m) .. " = " .. tostring(bottom[i]),
      "Multiply the last bottom number by c, write it under the next number, and add.").detail = true
  end
  local rem = bottom[#bottom]
  bottom[#bottom] = nil
  local terms = {}
  for i, x in ipairs(bottom) do terms[#terms + 1] = P.term(x, (n - i) > 0 and { [v] = n - i } or {}) end
  local q = P.const(0)
  for _, t in ipairs(terms) do q = P.add(q, t) end
  local g = { bar = 1, rows = { { tostring(c) }, { "", "" }, { "", tostring(bottom[1]) } }, rules = { [2] = true } }
  for i, x in ipairs(co) do g.rows[1][i + 1] = tostring(x) end
  for i = 2, #co do g.rows[2][i + 1] = tostring(bottom[i - 1] * c); g.rows[3][i + 1] = tostring(i < #co and bottom[i] or rem) end
  C.step(st, "On paper", "").grid = g
  C.step(st, "Bottom row", row(bottom) .. "  |  " .. tostring(rem), "The last number is the remainder. The others are the quotient, one power lower than you started.").key = true
  C.step(st, "Quotient", fmt.poly(q)).key = true
  return st, q, P.const(rem)
end

C.add {
  id = "polydiv", verbs = { "Simplify" }, group = G, name = "Divide polynomials", example = "div (x^3-2x+5)/(x-1)",
  form = { fill = I.over("a", "b"), fields = { { k = "a", label = "Divide", kind = "expr", hint = "like x^3-2x+5" }, { k = "b", label = "by", kind = "expr", hint = "like x-1" } },
    build = function(v) return "div (" .. v.a .. ")/(" .. v.b .. ")" end },
  formula = { "Divide, multiply, subtract, bring down. Repeat.", "Answer: quotient + remainder/divisor", "Synthetic division: only for x - c" },
  teach = { spot = "A polynomial divided by another polynomial.",
    plan = { "Write both in order, highest power first. Fill missing powers with 0.", "Divide the first terms, multiply, subtract. Repeat.", "Stop when what's left has a lower power than the divisor." },
    warn = { "Subtracting means changing EVERY sign on the line you subtract.", "Don't skip missing powers: x^3 + 1 is x^3 + 0x^2 + 0x + 1." } },
  detect = function(ctx)
    if not division(ctx) then return nil end
    return (ctx.hints.div or ctx.hints.syn) and 110 or 60
  end,
  solve = function(ctx)
    local A, B, v = division(ctx)
    local vs = {}
    local st, q, r = longDiv(A, B, v)
    vs[1] = { label = "Long division", answer = quotientText(q, r, B), steps = st }
    local c = synthRoot(B, v)
    if c then
      local st2, q2, r2 = synth(A, B, v, c)
      vs[2] = { label = "Synthetic division", answer = quotientText(q2, r2, B), steps = st2 }
    end
    local key = "quotient " .. fmt.poly(q) .. ", remainder " .. (P.isZero(r) and "0" or fmt.poly(r))
    return { title = "Polynomial division", key = key, variants = vs, default = (ctx.hints.syn and c) and 2 or 1, hinted = ctx.hints.syn and c and true }
  end,
}

local DEG = { [0] = "constant", "linear", "quadratic", "cubic", "quartic", "quintic" }
local TERMS = { "monomial", "binomial", "trinomial" }

C.add {
  id = "classify", verbs = { "Find" }, group = G, name = "Classify a polynomial", example = "classify 3x^4-2x+1",
  form = { fill = I.one("e"), fields = { { k = "e", label = "Polynomial", kind = "expr", hint = "like 3x^4-2x+1" } }, build = function(v) return "classify " .. v.e end },
  formula = { "Degree: the highest power", "0 constant, 1 linear, 2 quadratic, 3 cubic, 4 quartic, 5 quintic", "1 term monomial, 2 binomial, 3 trinomial" },
  teach = { spot = "The question asks for the degree, number of terms, name, or leading coefficient.",
    plan = { "Combine like terms and write it in standard form (highest power first).", "Degree = highest power. Count the terms.", "Name it: degree name + term name." } },
  detect = function(ctx)
    if I.count(ctx) ~= 1 or #ctx.exprs ~= 1 or not ctx.hints.classify then return nil end
    return 120
  end,
  solve = function(ctx)
    local p = ctx.exprs[1].p
    local st = C.steps()
    local vars = P.vars(p)
    local std = fmt.poly(p)
    C.step(st, "Standard form", std, "Combine like terms and put the highest power first.")
    local deg = 0
    for _, t in pairs(p.t) do
      local d = 0
      for _, e in pairs(t.v) do d = d + e end
      if d > deg then deg = d end
    end
    local n = P.nterms(p)
    C.step(st, "Degree", tostring(deg), #vars > 1 and "Add the powers in each term; the biggest total is the degree." or "The highest power of " .. (vars[1] or "x") .. ".").key = true
    C.step(st, "Terms", tostring(n), "Count the pieces separated by + and -.").key = true
    local lc = P.lead(p) and P.lead(p).c or F.new(0)
    C.step(st, "Leading coefficient", tostring(lc), "The number in front of the highest-power term.")
    local name = (DEG[deg] or (deg .. "th degree")) .. " " .. (TERMS[n] or ("polynomial with " .. n .. " terms"))
    return C.one("Classify", "degree " .. deg .. ", " .. n .. " term" .. (n == 1 and "" or "s") .. ", leading coefficient " .. tostring(lc), name, st)
  end,
}

return true
