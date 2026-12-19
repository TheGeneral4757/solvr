-- Expressions: expand / simplify, and factor.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Polynomials"

local function oneExpr(ctx)
  if #ctx.exprs ~= 1 or #ctx.eqs > 0 or #ctx.points > 0 then return nil end
  return ctx.exprs[1]
end

---------------------------------------------------------------- expand
local function astText(e)
  local k = e[1]
  if k == "num" then return tostring(e[2]) end
  if k == "var" then return e[2] end
  if k == "paren" then return "(" .. astText(e[2]) .. ")" end
  if k == "neg" then return "-" .. astText(e[2]) end
  if k == "add" then return astText(e[2]) .. " + " .. astText(e[3]) end
  if k == "sub" then return astText(e[2]) .. " - " .. astText(e[3]) end
  if k == "mul" then
    local a, b = astText(e[2]), astText(e[3])
    return a .. (b:match("^[%d%-]") and "*" or "") .. b
  end
  if k == "div" then return astText(e[2]) .. "/" .. astText(e[3]) end
  if k == "pow" then return astText(e[2]) .. "^" .. astText(e[3]) end
end

-- (a + b)^2 -> (a + b)(a + b)
local function unpow(e)
  if type(e) ~= "table" or not e[1] or e[1] == "num" or e[1] == "var" then return e end
  if e[1] == "pow" then
    local base, ex = e[2], e[3]
    local inner = base
    while inner[1] == "paren" do inner = inner[2] end
    local n = ex[1] == "num" and F.isInt(ex[2]) and ex[2].n
    if (inner[1] == "add" or inner[1] == "sub") and n and n >= 2 and n <= 3 then
      local r = unpow(base)
      for _ = 2, n do r = { "mul", r, unpow(base) } end
      return r
    end
  end
  local o = { e[1] }
  for i = 2, #e do o[i] = unpow(e[i]) end
  return o
end

local function isFoil(e)
  while e[1] == "paren" do e = e[2] end
  if e[1] ~= "mul" then return false end
  local function bin(x)
    while x[1] == "paren" do x = x[2] end
    return (x[1] == "add" or x[1] == "sub") and #P.rawTerms(x) == 2
  end
  return bin(e[2]) and bin(e[3])
end

C.add {
  id = "expand", verbs = { "Simplify" }, group = G, name = "Expand / simplify", example = "(x+2)(x+3)",
  form = { fill = I.one("e"), fields = { { k = "e", label = "Expression", kind = "expr", hint = "like (x+2)(x+3)" } }, build = function(v) return "expand " .. v.e end },
  formula = { "Distribute: a(b + c) = ab + ac", "FOIL: (a + b)(c + d) = ac + ad + bc + bd", "(a + b)^2 = a^2 + 2ab + b^2" },
  teach = { spot = "Parentheses multiplied together, or like terms to combine.",
    plan = { "Multiply every term in the first group by every term in the second.", "Combine like terms.", "Write it with the highest power first." },
    warn = { "(x + 3)^2 is not x^2 + 9. Write it as (x + 3)(x + 3) and FOIL." } },
  detect = function(ctx)
    local x = oneExpr(ctx)
    if not x or ctx.hints.factor then return nil end
    if ctx.hints.expand or ctx.hints.simplify then return 100 end
    if P.hasGroups(x.ast) then return 80 end
    if #P.rawTerms(x.ast) > P.nterms(x.p) then return 80 end
  end,
  solve = function(ctx)
    local x = ctx.exprs[1]
    local st = C.steps()
    local u = unpow(x.ast)
    if astText(u) ~= astText(x.ast) then C.step(st, "Rewrite the power", astText(u), "A square means the group times itself.") end
    local raw = fmt.terms(P.rawTerms(u))
    local done = fmt.poly(x.p)
    if P.hasGroups(u) then C.step(st, isFoil(u) and "FOIL" or "Distribute", raw,
      isFoil(u) and "First, Outer, Inner, Last: multiply each term in the first group by each term in the second." or "Multiply the outside by every term inside the parentheses.") end
    if raw ~= done then C.step(st, "Combine like terms", done, "Add the terms that have the same letter and power.").key = true end
    if #st == 0 then C.step(st, "Already simplified", done, "Nothing to distribute or combine.") end
    return C.one(P.hasGroups(x.ast) and "Expand" or "Simplify", nil, done, st)
  end,
}

---------------------------------------------------------------- factor
local function isqrt(n)
  if n < 0 then return nil end
  local r = math.floor(math.sqrt(n) + 0.5)
  if r * r == n then return r end
end

local function grp(p)
  if P.nterms(p) > 1 then return "(" .. fmt.poly(p) .. ")" end
  return fmt.poly(p)
end

-- GCF of all terms (integer coefficients only), sign follows the leading term.
local function gcfOf(p)
  local g, first = 0, true
  local minv = {}
  for _, t in pairs(p.t) do
    if not F.isInt(t.c) then return P.const(1) end
    g = F.gcd(g, t.c.n)
    if first then
      for n, e in pairs(t.v) do minv[n] = e end
      first = false
    else
      for n, e in pairs(minv) do minv[n] = math.min(e, t.v[n] or 0) end
    end
  end
  if F.neg(P.lead(p).c) then g = -g end
  return P.term(F.new(g), minv)
end

-- Divide p by a single-term polynomial m.
local function divMono(p, m)
  local mt = P.lead(m)
  local terms = {}
  for _, t in pairs(p.t) do
    local v = {}
    for n, e in pairs(t.v) do v[n] = e - (mt.v[n] or 0) end
    terms[#terms + 1] = { c = t.c / mt.c, v = v }
  end
  return P.fromTerms(terms)
end

-- Factor a primitive polynomial into a list of polys, adding steps. One variable only.
local factorList
local function quad(q, v, st)
  local lt = P.lead(q)
  local k = lt.v[v] / 2
  if P.nterms(q) > 3 or k ~= math.floor(k) or #P.vars(q) ~= 1 then return nil end
  local w = k == 1 and { [v] = 1 } or { [v] = k }
  local a, b, c = P.coef(q, { [v] = 2 * k }), P.coef(q, w), P.coef(q, {})
  if P.nterms(q) ~= (F.isZero(b) and 2 or 3) - (F.isZero(c) and 1 or 0) or F.isZero(c) then return nil end
  if not (F.isInt(a) and F.isInt(b) and F.isInt(c)) then return nil end
  a, b, c = a.n, b.n, c.n
  local s = isqrt(b * b - 4 * a * c)
  if not s then return nil end
  local W = P.term(F.new(1), w)
  local function lin(x, y) return P.add(P.scale(W, x), P.const(y)) end
  if b == 0 then -- difference of squares
    local ra, rc = isqrt(a), isqrt(-c)
    if not ra or not rc then return nil end
    local f1, f2 = lin(ra, -rc), lin(ra, rc)
    C.step(st, "Difference of squares", grp(f1) .. grp(f2), "a^2 - b^2 = (a - b)(a + b).")
    return { f1, f2 }
  end
  local p1, p2 = (b + s) / 2, (b - s) / 2
  if a == 1 then
    C.step(st, "Multiply to " .. c .. ", add to " .. b, p1 .. " and " .. p2, "Find two numbers that multiply to " .. c .. " and add to " .. b .. ".")
    local f1, f2 = lin(1, p1), lin(1, p2)
    C.step(st, p1 == p2 and "Perfect square" or "Factor", p1 == p2 and (grp(f1) .. "^2") or (grp(f1) .. grp(f2)))
    return { f1, f2 }
  end
  -- ac method; pick the split order that groups with whole numbers
  for _, pq in ipairs({ { p1, p2 }, { p2, p1 } }) do
    local p, qq = pq[1], pq[2]
    local g1 = F.gcd(a, p)
    local a1 = a / g1
    local g2 = F.new(qq, a1)
    if F.isInt(g2) then
      C.step(st, "a*c = " .. (a * c) .. ": numbers", p .. " and " .. qq, "Find two numbers that multiply to a*c = " .. (a * c) .. " and add to b = " .. b .. ".")
      C.step(st, "Split the middle", fmt.terms({ { c = F.new(a), v = { [v] = 2 * k } }, { c = F.new(p), v = w },
        { c = F.new(qq), v = w }, { c = F.new(c), v = {} } }), "Write the middle term as two terms using those numbers.")
      local bin = lin(a1, p / g1)
      local g1t = fmt.poly(P.term(F.new(g1), w))
      C.step(st, "Group", g1t .. grp(bin) .. (F.neg(g2) and " - " or " + ") .. tostring(F.abs(g2)) .. grp(bin), "Take the GCF out of the first two terms and the last two terms.")
      local other = lin(g1, g2.n)
      C.step(st, "Factor out " .. grp(bin), grp(other) .. grp(bin), "Both parts share " .. grp(bin) .. ", so pull it out.")
      return { other, bin }
    end
  end
  return nil
end

local function icbrt(n)
  local r = math.floor((n < 0 and -1 or 1) * math.abs(n) ^ (1 / 3) + 0.5)
  if r * r * r == n then return r end
end

-- a^3 x^3k +- b^3 = (A +- B)(A^2 -+ AB + B^2)
local function cubes(q, v, st)
  if P.nterms(q) ~= 2 or #P.vars(q) ~= 1 then return nil end
  local lt = P.lead(q)
  local k = (lt.v[v] or 0) / 3
  local c = P.coef(q, {})
  if k < 1 or k ~= math.floor(k) or F.isZero(c) or not F.isInt(lt.c) or not F.isInt(c) then return nil end
  local a, b = icbrt(lt.c.n), icbrt(c.n)
  if not a or not b then return nil end
  local A = P.term(F.new(a), { [v] = k })
  local B = P.const(F.new(b))
  local f1 = P.add(A, B)
  local f2 = P.add(P.sub(P.mul(A, A), P.mul(A, B)), P.mul(B, B))
  local sum = b > 0
  local At, Bt = fmt.poly(A), tostring(math.abs(b))
  C.step(st, sum and "Sum of cubes" or "Difference of cubes", "(" .. At .. ")^3 " .. (sum and "+ " or "- ") .. "(" .. Bt .. ")^3",
    "Both terms are perfect cubes: " .. fmt.poly(P.mul(P.mul(A, A), A)) .. " = (" .. At .. ")^3 and " .. math.abs(c.n) .. " = " .. Bt .. "^3.")
  C.step(st, "Use the pattern", grp(f1) .. grp(f2),
    sum and "a^3 + b^3 = (a + b)(a^2 - ab + b^2), with a = " .. At .. " and b = " .. Bt .. "." or "a^3 - b^3 = (a - b)(a^2 + ab + b^2), with a = " .. At .. " and b = " .. Bt .. ".")
  return { f1, f2 }
end

local function grouping(q, st)
  if P.nterms(q) ~= 4 or #P.vars(q) ~= 1 then return nil end
  local ts = P.sorted(q)
  local A, B = P.fromTerms({ ts[1], ts[2] }), P.fromTerms({ ts[3], ts[4] })
  local gA, gB = gcfOf(A), gcfOf(B)
  local bA, bB = divMono(A, gA), divMono(B, gB)
  if not P.eq(bA, bB) then
    bB = P.neg(bB); gB = P.neg(gB)
    if not P.eq(bA, bB) then return nil end
  end
  C.step(st, "Group", grp(A) .. " + " .. grp(B), "Four terms: split into two pairs.")
  local gbt = fmt.poly(gB)
  C.step(st, "Factor each group", fmt.poly(gA) .. grp(bA) .. (gbt:sub(1, 1) == "-" and (" - " .. gbt:sub(2)) or (" + " .. gbt)) .. grp(bA))
  local other = P.add(gA, gB)
  C.step(st, "Factor out " .. grp(bA), grp(other) .. grp(bA), "Both pairs share " .. grp(bA) .. ".")
  return { other, bA }
end

factorList = function(q, st, depth)
  depth = depth or 0
  if depth > 6 then return { q } end
  local parts = quad(q, P.vars(q)[1], st) or cubes(q, P.vars(q)[1], st) or grouping(q, st)
  if not parts then return { q } end
  local out = {}
  for _, f in ipairs(parts) do
    local g = gcfOf(f)
    if not P.eq(g, P.const(1)) and P.nterms(f) > 1 then
      -- a factor like (2x + 4) has its own GCF; keep it whole, the outer GCF already came out
      out[#out + 1] = f
    else
      for _, x in ipairs(factorList(f, st, depth + 1)) do out[#out + 1] = x end
    end
  end
  return out
end

-- Text like 3x(x + 4)(x - 2) or (x + 3)^2.
local function product(g, list)
  local s = ""
  local gs = fmt.poly(g)
  if gs == "-1" then s = "-" elseif gs ~= "1" then s = gs end
  local used = {}
  for i, f in ipairs(list) do
    if not used[i] then
      local n = 1
      for j = i + 1, #list do
        if not used[j] and P.eq(list[j], f) then used[j] = true; n = n + 1 end
      end
      s = s .. grp(f) .. (n > 1 and ("^" .. n) or "")
    end
  end
  return s
end

local function doFactor(p)
  local st = C.steps()
  local g = gcfOf(p)
  local q = divMono(p, g)
  if not P.eq(g, P.const(1)) then
    C.step(st, "Factor out the GCF " .. fmt.poly(g), product(g, { q }), fmt.poly(g) .. " divides every term, so pull it out front.")
  end
  local list = factorList(q, st)
  return g, list, st
end
C.factorPoly, C.factorText = doFactor, product

C.add {
  id = "factor", verbs = { "Factor" }, group = G, name = "Factor", example = "x^2+5x+6",
  form = { fill = I.one("e"), fields = { { k = "e", label = "Expression", kind = "expr", hint = "like 6x^2+x-2" } }, build = function(v) return "factor " .. v.e end },
  formula = { "Always take out the GCF first", "x^2 + bx + c: two numbers that multiply to c and add to b", "a^2 - b^2 = (a - b)(a + b)",
    "a^3 - b^3 = (a - b)(a^2 + ab + b^2)", "a^3 + b^3 = (a + b)(a^2 - ab + b^2)" },
  teach = { spot = "A polynomial to write as a product (multiplied pieces).",
    plan = { "Take out the greatest common factor (GCF).", "2 terms: difference of squares or cubes. 3 terms: find two numbers (ac method). 4 terms: grouping.", "Keep going until nothing factors more." } },
  detect = function(ctx)
    local x = oneExpr(ctx)
    if not x or P.nterms(x.p) < 2 then return nil end
    if ctx.hints.factor then return 100 end
    if ctx.hints.expand or ctx.hints.simplify or P.hasGroups(x.ast) then return nil end
    local g, list = doFactor(x.p)
    if #list > 1 or not P.eq(g, P.const(1)) then return 70 end
    return 30 -- lone expression that doesn't factor: still say so
  end,
  solve = function(ctx)
    local x = ctx.exprs[1]
    local g, list, st = doFactor(x.p)
    local ans = product(g, list)
    if #list == 1 and P.eq(g, P.const(1)) then
      C.step(st, "No GCF, no integer factors", "prime", "Nothing divides every term and no two whole numbers work, so it's prime.")
      return C.one("Factor", nil, "Prime (doesn't factor): " .. fmt.poly(x.p), st)
    end
    if #st > 0 and st[#st][2] ~= ans then C.step(st, "Fully factored", ans, "Put all the pieces together.") end
    local r = C.one("Factor", nil, ans, st)
    r.factors = { g = g, list = list }
    return r
  end,
}

return true
