-- Quadratics: solve (factor / formula / complete the square / square roots), discriminant,
-- vertex form and vertex, vertex form to standard, quadratic inequalities.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Quadratics"
local PM, SQ, APPROX = fmt.PM, fmt.SQRT, fmt.APPROX

local function isqrt(n)
  if n < 0 then return nil end
  local r = math.floor(math.sqrt(n) + 0.5)
  if r * r == n then return r end
end
-- n = k^2 * r with r square-free
local function splitRoot(n)
  local k, r = 1, n
  local f = 2
  while f * f <= r do
    while r % (f * f) == 0 do r = r / (f * f); k = k * f end
    f = f + 1
  end
  return k, r
end
local function rootText(m, r)
  if r == 1 then return tostring(m) end
  return (m == 1 and "" or tostring(m)) .. SQ .. r
end
local function n(x) return x < 0 and ("(" .. x .. ")") or tostring(x) end

-- One-variable quadratic polynomial from an equation or expression: p, var.
local function quadOf(ctx)
  if I.count(ctx) ~= 1 then return nil end
  local p
  if #ctx.eqs == 1 then p = I.side0(ctx.eqs[1]) elseif #ctx.exprs == 1 then p = ctx.exprs[1].p else return nil end
  local vars = P.vars(p)
  if #vars ~= 1 or P.degree(p, vars[1]) ~= 2 then return nil end
  return p, vars[1]
end

-- Set = 0, clear fractions, make a positive. Returns integer a, b, c.
local function normalize(e, v, st)
  local L, R = C.prepEq(e, st)
  local p = P.sub(L, R)
  if not P.isZero(R) then
    C.step(st, "Set equal to 0", fmt.poly(p) .. " = 0", "Move everything to the left so the right side is 0.")
  end
  local lcd = 1
  for _, t in pairs(p.t) do lcd = lcd * t.c.d / F.gcd(lcd, t.c.d) end
  local mult = F.new(lcd)
  if F.neg(P.coef(p, { [v] = 2 })) then mult = -mult end
  if not F.isOne(mult) then
    p = P.scale(p, mult)
    C.step(st, "Multiply by " .. tostring(mult), fmt.poly(p) .. " = 0",
      F.neg(mult) and "Multiply by a negative so the x^2 number is positive (easier to factor)." or "Clear the fractions.").change = "*" .. fmt.paren(mult)
  end
  return P.coef(p, { [v] = 2 }).n, P.coef(p, { [v] = 1 }).n, P.coef(p, {}).n, p
end

local function copy(st)
  local o = {}
  for i, s in ipairs(st) do o[i] = s end
  return o
end

-- (q*v - p) as text for a root p/q.
local function linFactor(v, r)
  local q, p = F.new(r.d), F.new(r.n)
  local lead = F.isOne(q) and v or (tostring(q) .. v)
  if F.isZero(p) then return lead end
  return "(" .. lead .. (F.neg(p) and " + " or " - ") .. tostring(F.abs(p)) .. ")"
end
local function unparen(s) return (s:gsub("^%((.*)%)$", "%1")) end

---------------------------------------------------------------- methods
local function factoring(a, b, c, v, st)
  local s = isqrt(b * b - 4 * a * c)
  if not s then return nil end
  local r1, r2 = F.new(-b - s, 2 * a), F.new(-b + s, 2 * a)
  local f1, f2 = linFactor(v, r1), linFactor(v, r2)
  local k = F.new(a) / (F.new(r1.d) * F.new(r2.d))
  local kt = fmt.coef(k)
  if a == 1 then
    local p1, p2 = -r1.n, -r2.n
    C.step(st, "Find two numbers", p1 .. " and " .. p2, "They multiply to " .. c .. " and add to " .. b .. ".")
  end
  if r1 == r2 then
    C.step(st, "Factor", kt .. f1 .. "^2 = 0", "It's a perfect square.")
    C.step(st, "Zero product property", unparen(f1) .. " = 0", "If something squared is 0, the inside is 0.")
    C.step(st, "Solve", v .. " = " .. tostring(r1)).key = true
    return v .. " = " .. tostring(r1), { r1 }
  end
  C.step(st, "Factor", kt .. f1 .. f2 .. " = 0", "Write it as two factors multiplied together.")
  C.step(st, "Zero product property", unparen(f1) .. " = 0 or " .. unparen(f2) .. " = 0", "If two things multiply to 0, one of them must be 0.")
  local ans = v .. " = " .. tostring(r1) .. " or " .. v .. " = " .. tostring(r2)
  C.step(st, "Solve each", ans, "Solve each small equation.").key = true
  return ans, { r1, r2 }
end

local function sqrtProperty(a, c, v, st)
  local k = F.new(-c, a)
  C.step(st, "Isolate " .. v .. "^2", v .. "^2 = " .. tostring(k), "Get " .. v .. "^2 alone.")
  if F.neg(k) then
    C.step(st, "Square can't be negative", "no real solutions", "No real number squared gives a negative.").check = "bad"
    return "No real solutions"
  end
  if not F.isInt(k) then return nil end
  local m, r = splitRoot(k.n)
  C.step(st, "Square root both sides", v .. " = " .. PM .. SQ .. k.n, "Take the square root of both sides. Don't forget + and -.")
  local ans = v .. " = " .. PM .. rootText(m, r)
  if m > 1 then C.step(st, "Simplify the root", ans, SQ .. k.n .. " = " .. SQ .. (m * m) .. " * " .. SQ .. r .. " = " .. rootText(m, r)).key = true end
  if r > 1 then C.step(st, "Decimals", v .. " " .. APPROX .. " " .. PM .. F.round(math.sqrt(k.n))) end
  return ans
end

-- Quadratic formula. Returns answer text (real) and the complex answer text when D < 0.
local function formula(a, b, c, v, st)
  local disc = b * b - 4 * a * c
  C.step(st, "Quadratic formula", v .. " = (-b " .. PM .. " " .. SQ .. "(b^2 - 4ac))/(2a)", "Works for every quadratic ax^2 + bx + c = 0.")
  C.step(st, "Substitute",
    v .. " = (" .. (b == 0 and "0" or ("-" .. n(b))) .. " " .. PM .. " " .. SQ .. "(" .. n(b) .. "^2 - 4(" .. a .. ")(" .. c .. ")))/(2(" .. a .. "))",
    "a = " .. a .. ", b = " .. b .. ", c = " .. c .. ". Parentheses around negatives.")
  C.step(st, "Simplify", v .. " = (" .. (-b) .. " " .. PM .. " " .. SQ .. n(disc) .. ")/" .. (2 * a), "b^2 - 4ac = " .. disc .. " (this is the discriminant).").key = true
  local cplx
  if disc < 0 then
    local k, r = splitRoot(-disc)
    local re = F.new(-b, 2 * a)
    local im = F.new(k, 2 * a)
    local imt = (F.isOne(im) and "" or tostring(im)) .. (r == 1 and "" or (SQ .. r)) .. "i"
    if r ~= 1 and not F.isInt(im) then imt = "(" .. tostring(im) .. ")" .. SQ .. r .. "i" end
    cplx = v .. " = " .. (F.isZero(re) and "" or (tostring(re) .. " ")) .. PM .. (F.isZero(re) and "" or " ") .. imt
    C.step(st, "Negative under " .. SQ, "no real solutions", "You can't take the square root of a negative with real numbers.").check = "bad"
    return "No real solutions", cplx, disc
  end
  local k, r = splitRoot(disc)
  local g = F.gcd(F.gcd(b, k), 2 * a)
  local nb, nk, den = -b / g, k / g, 2 * a / g
  local rad = (nk == 1 and "" or tostring(nk)) .. SQ .. r
  if r == 1 then
    local r1, r2 = F.new(-b + k, 2 * a), F.new(-b - k, 2 * a)
    local ans = r1 == r2 and (v .. " = " .. tostring(r1)) or (v .. " = " .. tostring(r1) .. " or " .. v .. " = " .. tostring(r2))
    C.step(st, "Split + and -", ans, "Do it once with + and once with -.").key = true
    return ans, nil, disc
  end
  local top = (nb == 0) and rad or (nb .. " " .. PM .. " " .. rad)
  local ans
  if den == 1 then ans = v .. " = " .. (nb == 0 and (PM .. rad) or top)
  elseif nb == 0 then ans = v .. " = " .. PM .. rad .. "/" .. den
  else ans = v .. " = (" .. top .. ")/" .. den end
  if k > 1 or g > 1 then C.step(st, "Simplify the root", ans, SQ .. disc .. " = " .. rootText(k, r) .. ", then divide everything by " .. g .. " if you can.").key = true end
  local x1 = (-b + math.sqrt(disc)) / (2 * a)
  local x2 = (-b - math.sqrt(disc)) / (2 * a)
  C.step(st, "Decimals", v .. " " .. APPROX .. " " .. F.round(x1) .. " or " .. F.round(x2))
  return ans, nil, disc
end

local function completeSquare(a, b, c, v, st)
  local A, B, Cc = F.new(a), F.new(b), F.new(c)
  local bb, cc = B / A, Cc / A
  local X = P.var(v)
  if a ~= 1 then
    C.step(st, "Divide by " .. a, fmt.poly(P.add(P.add(P.powi(X, 2), P.scale(X, bb)), P.const(cc))) .. " = 0", "Make the " .. v .. "^2 number 1.").change = "/" .. a
  end
  C.step(st, "Move the number", fmt.poly(P.add(P.powi(X, 2), P.scale(X, bb))) .. " = " .. tostring(-cc), "Get the number term on the other side.")
  local h = bb / 2
  local h2 = h * h
  local rhs = h2 - cc
  C.step(st, "Add (b/2)^2", fmt.poly(P.add(P.add(P.powi(X, 2), P.scale(X, bb)), P.const(h2))) .. " = " .. tostring(-cc) .. " + " .. tostring(h2),
    "Half of " .. tostring(bb) .. " is " .. tostring(h) .. ", and (" .. tostring(h) .. ")^2 = " .. tostring(h2) .. ". Add it to both sides.").change = "+" .. tostring(h2)
  local sq = "(" .. fmt.minus(v, -h) .. ")^2"
  C.step(st, "Factor", sq .. " = " .. tostring(rhs), "The left side is now a perfect square.").key = true
  if F.neg(rhs) then
    C.step(st, "Square can't be negative", "no real solutions", "No real number squared is negative.").check = "bad"
    return "No real solutions"
  end
  C.step(st, "Square root both sides", fmt.minus(v, -h) .. " = " .. PM .. SQ .. tostring(rhs), "Take the square root of both sides, + and -.")
  -- sqrt(p/q) = sqrt(p*q)/q
  local m, r = splitRoot(rhs.n * rhs.d)
  local coef = F.new(m, rhs.d)
  local nh = -h
  local ans
  if r == 1 then
    local r1, r2 = nh + coef, nh - coef
    ans = F.isZero(coef) and (v .. " = " .. tostring(nh)) or (v .. " = " .. tostring(r1) .. " or " .. v .. " = " .. tostring(r2))
  else
    local ct = F.isOne(coef) and (SQ .. r) or (F.isInt(coef) and (tostring(coef) .. SQ .. r) or (SQ .. r .. "/" .. coef.d))
    if not F.isInt(coef) and coef.n ~= 1 then ct = coef.n .. SQ .. r .. "/" .. coef.d end
    ans = v .. " = " .. (F.isZero(nh) and "" or (tostring(nh) .. " ")) .. PM .. (F.isZero(nh) and "" or " ") .. ct
  end
  C.step(st, F.isZero(nh) and "Simplify" or (F.neg(nh) and ("Subtract " .. tostring(-nh)) or ("Add " .. tostring(nh))), ans, "Get " .. v .. " alone.").key = true
  return ans
end

local function parabola(a, b, c)
  local A, B, Cc = a, b, c
  local h = -B / (2 * A)
  local g = { curves = { { f = function(x) return A * x * x + B * x + Cc end } }, points = { { h, A * h * h + B * h + Cc } } }
  local d = B * B - 4 * A * Cc
  if d >= 0 then
    for _, s in ipairs({ 1, -1 }) do g.points[#g.points + 1] = { (-B + s * math.sqrt(d)) / (2 * A), 0 } end
  end
  return g
end

local QF = "Quadratic formula: x = (-b +- sqrt(b^2 - 4ac))/(2a)"
local ABC = { { k = "a", label = "a", kind = "num" }, { k = "b", label = "b", kind = "num" }, { k = "c", label = "c", kind = "num", note = "Tip: type 1 -4 1 with spaces to fill a, b, c for x^2 - 4x + 1." } }
local function abcText(v) return "(" .. v.a .. ")x^2+(" .. v.b .. ")x+(" .. v.c .. ")" end

C.add {
  id = "quadratic", verbs = { "Solve", "Graph" }, group = G, name = "Solve a quadratic equation", example = "x^2-4x+1=0",
  form = { fill = I.abc, fields = ABC, build = function(v) return abcText(v) .. "=0" end },
  formula = { "Standard form: ax^2 + bx + c = 0", QF, "Discriminant: b^2 - 4ac" },
  teach = { spot = "There is an x^2 (and no higher power) and an = sign.",
    plan = { "Get everything on one side so it equals 0.", "Try factoring. If it doesn't factor nicely, use the quadratic formula.", "Solve for x." },
    warn = { "Get 0 on one side before you factor or use the formula." } },
  detect = function(ctx)
    if #ctx.eqs ~= 1 then return nil end
    local p, v = quadOf(ctx)
    if not p then return nil end
    return (ctx.hints.cs or ctx.hints.qf) and 110 or 90
  end,
  solve = function(ctx)
    local e = ctx.eqs[1]
    local _, v = quadOf(ctx)
    local base = C.steps()
    local a, b, c = normalize(e, v, base)
    local title = "Quadratic equation in " .. v
    local vs, def = {}, nil
    local fst = copy(base)
    local fans = factoring(a, b, c, v, fst)
    if fans then vs[#vs + 1] = { label = "Factoring", answer = fans, steps = fst } end
    if b == 0 and not fans then
      local sst = copy(base)
      local sans = sqrtProperty(a, c, v, sst)
      if sans then vs[#vs + 1] = { label = "Square roots", answer = sans, steps = sst } end
    end
    local qst = copy(base)
    local qans, cplx, disc = formula(a, b, c, v, qst)
    local qv = { label = "Quadratic formula", answer = qans, steps = qst }
    vs[#vs + 1] = qv
    local cst = copy(base)
    vs[#vs + 1] = { label = "Completing the square", answer = completeSquare(a, b, c, v, cst), steps = cst }
    if cplx then
      local xs = copy(qst)
      xs[#xs] = nil
      C.step(xs, "Use i = " .. SQ .. "(-1)", cplx, "With complex numbers, " .. SQ .. "(-1) = i, so " .. SQ .. disc .. " becomes i" .. SQ .. (-disc) .. ".").key = true
      vs[#vs + 1] = { label = "Complex", answer = cplx, steps = xs }
    end
    def = 1
    if ctx.hints.qf then for i, x in ipairs(vs) do if x.label == "Quadratic formula" then def = i end end end
    if ctx.hints.cs then for i, x in ipairs(vs) do if x.label == "Completing the square" then def = i end end end
    if not fans and b ~= 0 then for i, x in ipairs(vs) do if x.label == "Quadratic formula" then def = def == 1 and i or def end end end
    return { title = title, key = "a = " .. a .. ", b = " .. b .. ", c = " .. c .. "   D = " .. disc, variants = vs, default = def,
      hinted = ctx.hints.qf or ctx.hints.cs, graph = parabola(a, b, c) }
  end,
}

C.add {
  id = "discriminant", verbs = { "Find" }, group = G, name = "Discriminant (how many solutions)", example = "disc x^2+2x+5",
  form = { fill = I.abc, fields = ABC, build = function(v) return "disc " .. abcText(v) end },
  formula = { "Discriminant: D = b^2 - 4ac", "D > 0: 2 real solutions", "D = 0: 1 real solution", "D < 0: no real solutions (2 complex)" },
  teach = { spot = "The question asks how many (or what kind of) solutions, or says discriminant.",
    plan = { "Find a, b and c.", "Work out b^2 - 4ac.", "Positive: 2 solutions. Zero: 1. Negative: none (real)." } },
  detect = function(ctx)
    local p = quadOf(ctx)
    if p and ctx.hints.disc then return 120 end
  end,
  solve = function(ctx)
    local p, v = quadOf(ctx)
    local st = C.steps()
    local e = ctx.eqs[1] or { la = ctx.exprs[1].ast, ra = { "num", F.new(0) }, L = p, R = P.const(0) }
    local a, b, c = normalize(e, v, st)
    C.step(st, "a, b, c", "a = " .. a .. ", b = " .. b .. ", c = " .. c, "a goes with " .. v .. "^2, b with " .. v .. ", c is the number.")
    C.step(st, "Formula", "D = b^2 - 4ac")
    local d = b * b - 4 * a * c
    C.step(st, "Substitute", "D = " .. n(b) .. "^2 - 4(" .. a .. ")(" .. c .. ")", "Use parentheses around negatives.")
    C.step(st, "Simplify", "D = " .. d).key = true
    local kind
    if d > 0 then kind = isqrt(d) and "2 real solutions (rational, it factors)" or "2 real solutions (irrational)"
    elseif d == 0 then kind = "1 real solution (a double root)"
    else kind = "No real solutions (2 complex)" end
    C.step(st, d > 0 and "D > 0" or (d == 0 and "D = 0" or "D < 0"), kind, "The sign of D tells how many times the parabola crosses the x-axis.")
    local r = C.one("Discriminant", nil, "D = " .. d .. ": " .. kind, st)
    r.graph = parabola(a, b, c)
    return r
  end,
}

-- y = a x^2 + b x + c from "y = ..." or an expression.
local function yQuad(ctx)
  if I.count(ctx) ~= 1 then return nil end
  local p
  if #ctx.exprs == 1 then p = ctx.exprs[1].p
  elseif #ctx.eqs == 1 then
    local e = ctx.eqs[1]
    if fmt.poly(e.L) == "y" then p = e.R elseif fmt.poly(e.R) == "y" then p = e.L else return nil end
  else return nil end
  local vars = P.vars(p)
  if #vars ~= 1 or P.degree(p, vars[1]) ~= 2 then return nil end
  return p, vars[1]
end

local function vertexForm(a, h, k, v)
  local s = fmt.coef(a) .. "(" .. fmt.minus(v, h) .. ")^2"
  if not F.isZero(k) then s = s .. (F.neg(k) and " - " or " + ") .. tostring(F.abs(k)) end
  return s
end

C.add {
  id = "vertex", verbs = { "Find", "Write", "Graph" }, group = G, name = "Vertex form and vertex", example = "vtx x^2-4x+1",
  form = { fill = I.abc, fields = ABC, build = function(v) return "vertex y=" .. abcText(v) end },
  formula = { "Vertex form: y = a(x - h)^2 + k", "Vertex: (h, k)", "h = -b/(2a)", "Axis of symmetry: x = h" },
  teach = { spot = "The question asks for the vertex, vertex form, axis of symmetry, or the max/min.",
    plan = { "Find h = -b/(2a).", "Put h in to get k.", "Write y = a(x - h)^2 + k." },
    warn = { "In y = a(x - h)^2 + k the sign inside is opposite: (x - 2) means h = 2, (x + 2) means h = -2." } },
  detect = function(ctx)
    local p = yQuad(ctx)
    if not p then return nil end
    if ctx.hints.vtx then return 120 end
    if #ctx.eqs == 1 and not P.hasGroups(ctx.eqs[1].la) and not P.hasGroups(ctx.eqs[1].ra) then return 60 end
  end,
  solve = function(ctx)
    local p, v = yQuad(ctx)
    local a, b, c = P.coef(p, { [v] = 2 }), P.coef(p, { [v] = 1 }), P.coef(p, {})
    local h = -b / (a * 2)
    local k = a * h * h + b * h + c
    local X = P.var(v)
    -- vertex form by completing the square
    local st = C.steps()
    C.step(st, "Start", "y = " .. fmt.poly(p))
    local bb = b / a
    local inner = P.add(P.powi(X, 2), P.scale(X, bb))
    if not F.isOne(a) then
      C.step(st, "Factor out " .. tostring(a), "y = " .. fmt.coef(a) .. "(" .. fmt.poly(inner) .. ")" .. (F.isZero(c) and "" or ((F.neg(c) and " - " or " + ") .. tostring(F.abs(c)))),
        "Pull the " .. v .. "^2 number out of the " .. v .. " terms.")
    end
    local hh = bb / 2
    local h2 = hh * hh
    C.step(st, "(b/2)^2", "(" .. tostring(hh) .. ")^2 = " .. tostring(h2), "Half of " .. tostring(bb) .. " is " .. tostring(hh) .. "; square it.")
    local outside = c - a * h2
    C.step(st, "Add and subtract", "y = " .. fmt.coef(a) .. "(" .. fmt.poly(P.add(inner, P.const(h2))) .. ")" .. ((F.neg(a * h2) and " + " or " - ") .. tostring(F.abs(a * h2))) ..
      (F.isZero(c) and "" or ((F.neg(c) and " - " or " + ") .. tostring(F.abs(c)))),
      "Add " .. tostring(h2) .. " inside to make a perfect square, and take away " .. (F.isOne(a) and "" or (tostring(a) .. " * ")) .. tostring(h2) .. " outside so nothing changes.")
    local ans = "y = " .. vertexForm(a, h, k, v)
    C.step(st, "Factor the square", ans, "x^2 + " .. tostring(bb) .. "x + " .. tostring(h2) .. " = (x + " .. tostring(hh) .. ")^2.").key = true
    -- vertex by formula
    local st2 = C.steps()
    C.step(st2, "Formula for h", "h = -b/(2a)", "The x of the vertex.")
    C.step(st2, "Substitute", "h = -" .. fmt.paren(b) .. "/(2 * " .. fmt.paren(a) .. ")", "a = " .. tostring(a) .. ", b = " .. tostring(b) .. ". Parentheses around negatives.")
    C.step(st2, "Simplify", "h = " .. tostring(h)).key = true
    C.step(st2, "Substitute h", "k = " .. fmt.paren(a) .. "(" .. fmt.paren(h) .. ")^2 + " .. fmt.paren(b) .. "(" .. fmt.paren(h) .. ") + " .. fmt.paren(c), "Put h into the equation to get the y of the vertex.")
    C.step(st2, "Simplify", "k = " .. tostring(k)).key = true
    local dir = F.neg(a) and "opens down, max " or "opens up, min "
    local vtx = "vertex (" .. tostring(h) .. ", " .. tostring(k) .. "), axis " .. v .. " = " .. tostring(h) .. ", " .. dir .. tostring(k)
    C.step(st2, "Read it off", vtx, F.neg(a) and "a is negative, so the parabola opens down and the vertex is the highest point." or "a is positive, so it opens up and the vertex is the lowest point.")
    local A, B, Cc = F.num(a), F.num(b), F.num(c)
    return { title = "Vertex form", key = "vertex (" .. tostring(h) .. ", " .. tostring(k) .. ")",
      variants = { { label = "Vertex form", answer = ans, steps = st }, { label = "Vertex", answer = vtx, steps = st2 } },
      graph = parabola(A, B, Cc) }
  end,
}

C.add {
  id = "vtxToStd", verbs = { "Write", "Simplify" }, group = G, name = "Vertex form to standard form", example = "y=2(x+1)^2-8",
  form = { fill = I.rhs("eq"), fields = { { k = "eq", label = "y =", kind = "expr", hint = "like 2(x+1)^2-8" } }, build = function(v) return "y=" .. v.eq end },
  formula = { "(x + h)^2 = x^2 + 2hx + h^2", "Standard form: y = ax^2 + bx + c" },
  teach = { spot = "A parabola is given as y = a(x - h)^2 + k and you need y = ax^2 + bx + c.",
    plan = { "Square the binomial.", "Distribute a.", "Combine like terms." },
    warn = { "(x + 1)^2 is NOT x^2 + 1. Multiply (x + 1)(x + 1)." } },
  detect = function(ctx)
    local p = yQuad(ctx)
    if not p or #ctx.eqs ~= 1 then return nil end
    local e = ctx.eqs[1]
    if P.hasGroups(e.la) or P.hasGroups(e.ra) then return 80 end
  end,
  solve = function(ctx)
    local e = ctx.eqs[1]
    local st = C.steps()
    if fmt.poly(e.L) ~= "y" then e = { la = e.ra, ra = e.la, L = e.R, R = e.L } end
    C.prepEq(e, st)
    local ans = "y = " .. fmt.poly(e.R)
    if #st == 0 or st[#st][2] ~= ans then C.step(st, "Standard form", ans) end
    st[#st].key = true
    local p, v = e.R, P.vars(e.R)[1]
    local r = C.one("Standard form", nil, ans, st)
    r.graph = parabola(F.num(P.coef(p, { [v] = 2 })), F.num(P.coef(p, { [v] = 1 })), F.num(P.coef(p, {})))
    return r
  end,
}

---------------------------------------------------------------- quadratic inequality
local FLIP = { ["<"] = ">", [">"] = "<", ["<="] = ">=", [">="] = "<=" }

C.add {
  id = "quadIneq", verbs = { "Solve", "Graph" }, group = G, name = "Quadratic inequality", example = "x^2-5x+6<0",
  form = { fill = I.abc, fields = { { k = "a", label = "a", kind = "num" }, { k = "b", label = "b", kind = "num" }, { k = "c", label = "c", kind = "num" },
    { k = "s", label = "ax^2+bx+c", kind = "sign", options = { "<", "<=", ">", ">=" } } },
    build = function(v) return abcText(v) .. ({ "<", "<=", ">", ">=" })[v.s] .. "0" end },
  formula = { "Find where it equals 0 (the roots)", "Test a number in each piece" },
  teach = { spot = "An x^2 with <, >, <= or >=.",
    plan = { "Move everything to one side (compare with 0).", "Find the roots: where it equals 0.", "The roots cut the number line into pieces. Test one number in each piece.", "Keep the pieces that make it true." } },
  detect = function(ctx)
    if #ctx.ineqs ~= 1 or I.count(ctx) ~= 1 then return nil end
    local q = ctx.ineqs[1]
    if #q.parts ~= 2 or q.nonpoly or q.ops[1] == "!=" then return nil end
    local p = P.sub(q.polys[1], q.polys[2])
    local vars = P.vars(p)
    if #vars == 1 and P.degree(p, vars[1]) == 2 then return 100 end
  end,
  solve = function(ctx)
    local q = ctx.ineqs[1]
    local op = q.ops[1]
    local p = P.sub(q.polys[1], q.polys[2])
    local v = P.vars(p)[1]
    local st = C.steps()
    C.step(st, "Compare with 0", fmt.poly(p) .. " " .. op .. " 0", "Move everything to the left side.")
    if F.neg(P.coef(p, { [v] = 2 })) then
      p = P.neg(p); op = FLIP[op]
      C.step(st, "Multiply by -1", fmt.poly(p) .. " " .. op .. " 0", "Make the " .. v .. "^2 number positive. Multiplying by a negative flips the sign.")
    end
    local a, b, c = F.num(P.coef(p, { [v] = 2 })), F.num(P.coef(p, { [v] = 1 })), F.num(P.coef(p, {}))
    local d = b * b - 4 * a * c
    local title = "Quadratic inequality"
    local closed = op == "<=" or op == ">="
    local wantPos = op == ">" or op == ">="
    if d < 0 then
      C.step(st, "No roots", "D = " .. d .. " < 0", "The parabola never touches the x-axis, and it opens up, so it is always positive.")
      local all = wantPos
      local r = C.one(title, nil, all and "All real numbers" or "No solution", st)
      r.ineq = true
      return r
    end
    -- exact roots: rational when D is a perfect square of the integer version
    local e = { la = { "num", F.new(0) }, ra = { "num", F.new(0) }, L = p, R = P.const(0) }
    local tmp = {}
    local ia, ib, ic = normalize(e, v, tmp)
    local s = isqrt(ib * ib - 4 * ia * ic)
    local r1t, r2t, r1, r2
    if s then
      local x1, x2 = F.new(-ib - s, 2 * ia), F.new(-ib + s, 2 * ia)
      r1t, r2t, r1, r2 = tostring(x1), tostring(x2), F.num(x1), F.num(x2)
      C.step(st, "Roots", v .. " = " .. r1t .. (x1 == x2 and "" or (" or " .. v .. " = " .. r2t)), "Factor (or use the formula) to find where it equals 0.").key = true
    else
      local D = ib * ib - 4 * ia * ic
      local k, rr = splitRoot(D)
      local g = F.gcd(F.gcd(ib, k), 2 * ia)
      local nb, nk, den = -ib / g, k / g, 2 * ia / g
      local rad = (nk == 1 and "" or tostring(nk)) .. SQ .. rr
      local function t(sg) local x = nb .. " " .. sg .. " " .. rad; return den == 1 and x or ("(" .. x .. ")/" .. den) end
      r1t, r2t = t("-"), t("+")
      r1, r2 = (-ib - math.sqrt(D)) / (2 * ia), (-ib + math.sqrt(D)) / (2 * ia)
      C.step(st, "Roots (formula)", v .. " = " .. t(PM), "It doesn't factor, so use the quadratic formula.").key = true
    end
    local f = function(x) return a * x * x + b * x + c end
    local tests = { r1 - 1, (r1 + r2) / 2, r2 + 1 }
    if r1 == r2 then tests = { r1 - 1, r1 + 1 } end
    for _, tx in ipairs(tests) do
      local tv = math.floor(tx * 100 + 0.5) / 100
      local val = f(tv)
      C.step(st, "Test " .. v .. " = " .. string.format("%g", tv), string.format("%g", val) .. (val > 0 and " > 0" or " < 0"),
        "Put a number from this piece into the left side.").check = ((val > 0) == wantPos) and "ok" or "bad"
    end
    local ans, pieces
    local R1, R2 = s and F.new(-ib - s, 2 * ia) or r1, s and F.new(-ib + s, 2 * ia) or r2
    local lt, gt = closed and "\226\137\164" or "<", closed and "\226\137\165" or ">"
    if r1 == r2 then
      if wantPos then ans = closed and "All real numbers" or ("All real numbers except " .. v .. " = " .. r1t)
      else ans = closed and (v .. " = " .. r1t) or "No solution" end
    elseif wantPos then
      ans = v .. " " .. lt .. " " .. r1t .. " or " .. v .. " " .. gt .. " " .. r2t
      pieces = { { nil, R1, false, closed }, { R2, nil, closed, false } }
    else
      ans = r1t .. " " .. lt .. " " .. v .. " " .. lt .. " " .. r2t
      pieces = { { R1, R2, closed, closed } }
    end
    local vs = { { label = "Inequality", answer = ans, steps = st } }
    if pieces and s then
      local iv = {}
      for _, pc in ipairs(pieces) do iv[#iv + 1] = C.interval(pc) end
      vs[2] = { label = "Interval", answer = table.concat(iv, " U "), steps = st }
    end
    local r = { title = title, variants = vs, ineq = true }
    if pieces and s then r.graph = C.numline(pieces) else r.graph = parabola(a, b, c) end
    return r
  end,
}

return true
