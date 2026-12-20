-- Test bank: fixed problems + random self-checking problems. Run: lua5.1 test/bank.lua
local root = arg[0]:match("^(.*)/test/") or "."
package.path = root .. "/src/?.lua;" .. package.path
req = require
for _, m in ipairs(dofile(root .. "/src/modules.lua").solvers) do require(m) end
local C, I, P, F = require("core"), require("input"), require("poly"), require("frac")

local pass, fail = 0, 0
local function ok(cond, what)
  if cond then pass = pass + 1 else fail = fail + 1; print("FAIL: " .. what) end
end

local function run(text, id)
  local ctx = I.read(text)
  local s
  if id then s = C.byId(id) else
    local ch = C.choose(ctx)
    s = ch.auto
    if not s then return nil, ctx, ch end
  end
  local good, r = pcall(s.solve, ctx)
  if not good then return nil, ctx, r end
  return r, ctx, s
end
local function ans(r) return r.variants[r.default or 1].answer end

-- every "a = b" step that only uses the given vars must hold at env
local function stepsHold(r, env, label, from)
  for vi, v in ipairs(r.variants) do
    local on = not from
    for _, s in ipairs(v.steps) do
      if s[1] == from then on = true end
      local l, rr = s[2]:match("^([^=]+)=([^=]+)$")
      if on and l and s.check ~= "bad" and not s[2]:find("[" .. "\194\177\226" .. "]") and not s[2]:find(" or ") then
        local okp, L = pcall(P.parse, l)
        local okq, R = pcall(P.parse, rr)
        if okp and okq then
          local okv, Lp = pcall(P.fromAst, L)
          local okw, Rp = pcall(P.fromAst, R)
          local onlyKnown = okv and okw
          if onlyKnown then
            for _, x in ipairs(P.vars(P.add(Lp, Rp))) do if env[x] == nil then onlyKnown = false end end
          end
          if onlyKnown then
            local d = math.abs(P.evalAt(Lp, env) - P.evalAt(Rp, env))
            ok(d < 1e-6, label .. " [" .. v.label .. "] step '" .. s[1] .. "': " .. s[2])
          end
        end
      end
    end
    local _ = vi
  end
end

---------------------------------------------------------------- fixed cases
local fixed = {
  { "Find the slope of a line parallel to the line whose equation is 2x+12y=\226\136\146192. Fully simplify your answer.", "m = -1/6" },
  { "What is an equation of the line that passes through the point (4,\226\136\1464) and is parallel to the line 2x+y=6?", "y = -2x + 4" },
  { "What is an equation of the line that passes through the points (\226\136\1468,5) and (\226\136\1464,0)?", "y = -5/4x - 5" },
  { "Put the following equation of a line into slope-intercept form, simplifying all fractions. 3x+6y=\226\136\14630", "y = -1/2x - 5" },
  { "What is the slope of the line that passes through the points (\226\136\1462,\226\136\1464) and (3,\226\136\1469)? Write your answer in simplest form.", "m = -1" },
  { "perpendicular to y=2x+1 through (4,1)", "y = -1/2x + 3" },
  { "slope 3 through (2,1)", "y = 3x - 5" },
  { "m=-2 (0,5)", "y = -2x + 5" },
  { "standard form y=2/3x+1", "2x - 3y = -3" },
  { "intercepts 2x+3y=6", "x-int (3, 0), y-int (0, 2)" },
  { "(1,2) (1,5) line", "x = 1" },
  { "2x+5=17", "x = 6" },
  { "3(x-2)=x+4", "x = 5" },
  { "x/2+3=7", "x = 8" },
  { "2(x+1)=2x+2", "All real numbers" },
  { "2x+1=2x+5", "No solution" },
  { "x^2+2x=3", "x = -3 or x = 1" },
  { "6x^2+x-2=0", "x = -2/3 or x = 1/2" },
  { "x^2-4x+4=0", "x = 2" },
  { "x^2+3x-1=0", "x = (-3 \194\177 \226\136\15413)/2" },
  { "x^2=8", "x = \194\1772\226\136\1542" },
  { "x^2+1=0", "No real solutions" },
  { "solve for h: A=1/2bh", "h = 2A/b" },
  { "solve for w: P=2l+2w", "w = 1/2P - l" },
  { "y=2x+1, 3x+y=11", "(2, 5)" },
  { "2x+3y=12 4x-3y=6", "(3, 2)" },
  { "3x+2y=16; 7x+y=19", "(2, 5)" },
  { "x+y=5 and x+y=7", "No solution (parallel lines)" },
  { "2x+2y=10, x+y=5", "Infinitely many solutions (same line)" },
  { "(x+2)(x+3)", "x^2 + 5x + 6" },
  { "(x+1)^2", "x^2 + 2x + 1" },
  { "3(2x-4)+5x", "11x - 12" },
  { "x^2+5x+6", "(x + 3)(x + 2)" },
  { "6x^2+x-2", "(2x - 1)(3x + 2)" },
  { "3x^3+6x^2-24x", "3x(x + 4)(x - 2)" },
  { "x^4-16", "(x - 2)(x + 2)(x^2 + 4)" },
  { "x^2+6x+9", "(x + 3)^2" },
  { "x^3+2x^2+3x+6", "(x^2 + 3)(x + 2)" },
  { "|2x-3|=7", "x = 5 or x = -2" },
  { "2|x+1|-3=5", "x = 3 or x = -5" },
  { "|x-4|=-2", "No solution" },
  { "|x-4|=0", "x = 4" },
  { "x^2+2x+5=0", "No real solutions" },
  { "disc x^2+2x+5", "D = -16: No real solutions (2 complex)" },
  { "disc x^2-6x+9", "D = 0: 1 real solution (a double root)" },
  { "vtx x^2-4x+1", "y = (x - 2)^2 - 3" },
  { "vertex y=-2x^2+8x-3", "y = -2(x - 2)^2 + 5" },
  { "y=2(x+1)^2-8", "y = 2x^2 + 4x - 6" },
  { "x^2-5x+6<0", "2 < x < 3" },
  { "x^2-5x+6>=0", "x \226\137\164 2 or x \226\137\165 3" },
  { "x^2+1>0", "All real numbers" },
  { "-3x+4>=10", "x \226\137\164 -2" },
  { "2x-5<3x+1", "x > -6" },
  { "-3<2x+1<=7", "-2 < x \226\137\164 3" },
  { "6>-2x>=-4", "-3 < x \226\137\164 2" },
  { "x+1<2 or 3x>9", "x < 1 or x > 3" },
  { "x>1 and x<5", "1 < x < 5" },
  { "x<1 and x>5", "No solution" },
  { "|2x-1|<5", "-2 < x < 3" },
  { "|x+3|>=2", "x \226\137\164 -5 or x \226\137\165 -1" },
  { "|x|<-1", "No solution" },
  { "|x|>-2", "All real numbers" },
  { "x^3-8", "(x - 2)(x^2 + 2x + 4)" },
  { "8x^3+27", "(2x + 3)(4x^2 - 6x + 9)" },
  { "x^6-64", "(x - 2)(x^2 + 2x + 4)(x + 2)(x^2 - 2x + 4)" },
  { "div (x^3-2x+5)/(x-1)", "x^2 + x - 1 + 4/(x - 1)" },
  { "div (6x^3+5x^2-2)/(2x^2-1)", "3x + 5/2 + (3x + 1/2)/(2x^2 - 1)" },
  { "classify 3x^4-2x+1", "quartic trinomial" },
  { "(x^2-9)/(x^2+5x+6)", "(x - 3)/(x + 2)" },
  { "(x^2-4)/(x+3) * (x+3)/(x-2)", "x + 2" },
  { "3/(x+2) + 5/(x-1)", "(8x + 7)/((x + 2)(x - 1))" },
  { "excluded (x+1)/(x^2-4)", "x \226\137\160 -2, 2" },
  { "3/(x-2)=5/(x+2)", "x = 8" },
  { "x/(x-2)=2/(x-2)+5", "No solution (extraneous)" },
  { "(2x^3y^-2)^3/(4xy)", "2x^8/y^7" },
  { "(3a^2b)/(6ab^3)", "a/(2b^2)" },
  { "sqrt(72)+3sqrt(8)", "12\226\136\1542" },
  { "6/sqrt(3)", "2\226\136\1543" },
  { "sqrt(50x^3)", "5x\226\136\154(2x)" },
  { "8^(2/3)", "4" },
  { "27^(-1/3)", "1/3" },
  { "2^(-1/2)", "\226\136\1542/2" },
  { "sqrt(x+3)=x-3", "x = 6" },
  { "sqrt(x)=-2", "No solution" },
  { "3^(2x)=27^(x-1)", "x = 3" },
  { "4^x=8", "x = 3/2" },
  { "|2x-1|=x+4", "x = 5 or x = -1" },
  { "|x-1|=2x+5", "x = -4/3" },
  { "|x-1|=x-1", "x \226\137\165 1" },
  { "f(x)=2x^2-3x+1 f(-2)", "f(-2) = 15" },
  { "f(x)=x^2+1 g(x)=2x-3 f(g(x))", "f(g(x)) = 4x^2 - 12x + 10" },
  { "inverse f(x)=3x-2", "f^(-1)(x) = 1/3x + 2/3" },
  { "table y=2x+1", "(-2, -3) (-1, -1) (0, 1) (1, 3) (2, 5)" },
  { "domain f(x)=sqrt(x-3)+1", "Domain: x \226\137\165 3; Range: y \226\137\165 1" },
  { "domain f(x)=3/(x+1)-2", "Domain: all real numbers, x \226\137\160 -1; Range: all real numbers, y \226\137\160 -2" },
  { "function (1,2) (2,3) (1,4)", "Not a function" },
  { "function y=3x+1", "Yes, it's a function" },
  { "x+y+z=6, 2x-y+z=3, x+2y-z=2", "(1, 2, 3)" },
  { "2x+3y-z=5, x-y+2z=3, 3x+2y+z=10", "No solution" },
  { "consecutive odd 3 sum 75", "23, 25, 27" },
  { "consecutive even 4 sum 100", "22, 24, 26, 28" },
  { "distance 150 rate 60", "t = 2.5" },
  { "mixture 10 at 50% with 20% to make 30%", "x = 20 (amount to add)" },
  { "what is 15% of 80", "12" },
  { "12 is what percent of 48", "25%" },
  { "12 is 15% of what", "80" },
  { "percent change 50 to 65", "30% increase" },
  { "interest 500 at 4% for 3 years", "I = 60, total = 560" },
  { "slope 3x+6y=-30", "m = -1/2" },
}
for _, c in ipairs(fixed) do
  local r, _, e = run(c[1])
  ok(r and ans(r) == c[2], c[1] .. " -> " .. (r and ans(r) or ("no result: " .. tostring(e and (e.list and "pick list" or e) or ""))) .. " (want " .. c[2] .. ")")
end

-- every solver's example (shown in the guide) picks that solver and solves
for _, sv in ipairs(C.solvers) do
  ok(sv.example and sv.form and sv.formula and sv.teach, sv.id .. " has example, form, formula, teach")
  local ex = sv.example and sv.example:gsub("%s%s+or%s%s+.*$", "")
  if ex then
    local ch = C.choose(I.read(ex))
    ok(ch.auto == sv or (ch.list and ch.list[1] == sv), sv.id .. " example '" .. ex .. "' -> " .. (ch.auto and ch.auto.id or (ch.list and "pick list" or "nothing")))
    local r, _, e = run(ex, sv.id)
    ok(r, sv.id .. " example solves: " .. tostring(e))
  end
end

-- form.fill is the inverse of form.build: filling from the example and building it again gives the same answer
local VERBS = { Solve = 1, Simplify = 1, Factor = 1, Graph = 1, Find = 1, Write = 1, Evaluate = 1 }
local nfill = 0
for _, sv in ipairs(C.solvers) do
  ok(sv.verbs and #sv.verbs > 0, sv.id .. " has verbs")
  for _, v in ipairs(sv.verbs or {}) do ok(VERBS[v], sv.id .. " unknown verb " .. v) end
  local ex = sv.example and sv.example:gsub("%s%s+or%s%s+.*$", "")
  if ex and sv.form.fill then
    nfill = nfill + 1
    local vals = I.fill(sv, I.read(ex))
    ok(vals, sv.id .. " fill reads its example")
    if vals then
      for _, f in ipairs(sv.form.fields) do ok(vals[f.k] ~= nil or f.optional, sv.id .. " fill gives " .. f.k) end
      local good, text = pcall(sv.form.build, vals)
      ok(good, sv.id .. " build(fill(example)): " .. tostring(text))
      if good then
        local r1, _, e1 = run(ex, sv.id)
        local r2, _, e2 = run(text, sv.id)
        ok(r1 and r2 and ans(r1) == ans(r2), sv.id .. " filled '" .. text .. "' answers " .. (r2 and ans(r2) or tostring(e2)) .. " vs " .. (r1 and ans(r1) or tostring(e1)))
      end
    end
  end
end
ok(nfill >= 30, "fill covers " .. nfill .. " solvers")

-- ambiguous inputs must give a pick list
for _, t in ipairs({ "2x+y=6 (4,-4)", "-8,5 -4,0", "2x+3y=6" }) do
  local ch = C.choose(I.read(t))
  ok(ch.list and #ch.list >= 2, "pick list for " .. t)
end

---------------------------------------------------------------- random checks
math.randomseed(12345)
local function rint(a, b) return math.random(a, b) end
local function nz(a, b) local x repeat x = rint(a, b) until x ~= 0 return x end
local function rhsAt(answer, env)
  local rhs = answer:match("^%a = (.*)$")
  return P.evalAt(P.fromAst(P.parse(rhs)), env)
end

for i = 1, 300 do
  -- line through 2 points
  local x1, y1, x2, y2 = rint(-12, 12), rint(-12, 12), rint(-12, 12), rint(-12, 12)
  if x1 ~= x2 then
    local t = string.format("line through (%d,%d) and (%d,%d)", x1, y1, x2, y2)
    local r = run(t)
    ok(r, t .. " solved")
    if r then
      for _, v in ipairs(r.variants) do
        if v.label == "Slope-intercept" or v.label == "Decimal" then
          ok(math.abs(rhsAt(v.answer, { x = x1 }) - y1) < 1e-3 and math.abs(rhsAt(v.answer, { x = x2 }) - y2) < 1e-3, t .. " " .. v.answer)
        elseif v.label == "Standard" then
          local l, rr = v.answer:match("^(.*) = (.*)$")
          local Lp = P.fromAst(P.parse(l))
          ok(math.abs(P.evalAt(Lp, { x = x1, y = y1 }) - tonumber(rr)) < 1e-9 and math.abs(P.evalAt(Lp, { x = x2, y = y2 }) - tonumber(rr)) < 1e-9, t .. " std " .. v.answer)
        end
      end
      stepsHold(r, { x = x1, y = y1 }, t)
    end
  end

  -- parallel / perpendicular through a point
  local a, b, c = nz(-9, 9), nz(-9, 9), rint(-20, 20)
  local px, py = rint(-10, 10), rint(-10, 10)
  for _, kind in ipairs({ "parallel", "perpendicular" }) do
    local t = string.format("%s to %dx+%dy=%d through (%d,%d)", kind, a, b, c, px, py)
    local r = run(t)
    ok(r, t .. " solved")
    if r then
      local m = -a / b
      local want = kind == "parallel" and m or (-1 / m)
      local got = rhsAt(ans(r), { x = 1 }) - rhsAt(ans(r), { x = 0 })
      ok(math.abs(got - want) < 1e-9 and math.abs(rhsAt(ans(r), { x = px }) - py) < 1e-9, t .. " -> " .. ans(r))
      stepsHold(r, { x = px, y = py }, t, "Substitute (point-slope)")
    end
  end

  -- linear equation
  local A, B, Cc, D = nz(-9, 9), rint(-20, 20), rint(-9, 9), rint(-20, 20)
  if A ~= Cc then
    local k = nz(-5, 5)
    local t = string.format("%d(x+%d)=%dx+%d", k, A, Cc, D)
    local r = run(t)
    ok(r, t .. " solved")
    if r and ans(r):match("^x = ") then
      local x = rhsAt(ans(r), {})
      ok(math.abs(k * (x + A) - (Cc * x + D)) < 1e-9, t .. " -> " .. ans(r))
      stepsHold(r, { x = x }, t)
    end
  end

  -- factorable quadratic equation
  local r1, r2, lead = rint(-9, 9), rint(-9, 9), nz(-3, 3)
  local qa, qb, qc = lead, -lead * (r1 + r2), lead * r1 * r2
  local tq = string.format("%dx^2+%dx+%d=0", qa, qb, qc)
  local rq = run(tq)
  ok(rq, tq .. " solved")
  if rq then
    local got = ans(rq)
    ok(got:find("x = " .. r1, 1, true) and got:find("x = " .. r2, 1, true), tq .. " -> " .. got)
  end

  -- system with an integer solution
  local sx, sy = rint(-9, 9), rint(-9, 9)
  local a1, b1, a2, b2 = nz(-7, 7), nz(-7, 7), nz(-7, 7), nz(-7, 7)
  if a1 * b2 - a2 * b1 ~= 0 then
    local t = string.format("%dx+%dy=%d, %dx+%dy=%d", a1, b1, a1 * sx + b1 * sy, a2, b2, a2 * sx + b2 * sy)
    local r = run(t)
    ok(r, t .. " solved")
    if r then
      for _, v in ipairs(r.variants) do ok(v.answer == "(" .. sx .. ", " .. sy .. ")", t .. " [" .. v.label .. "] -> " .. v.answer) end
      stepsHold(r, { x = sx, y = sy }, t)
    end
  end

  -- expand a product, check numerically
  local e1, e2, e3, e4 = nz(-6, 6), rint(-9, 9), nz(-6, 6), rint(-9, 9)
  local te = string.format("(%dx+%d)(%dx+%d)", e1, e2, e3, e4)
  local re = run(te, "expand")
  ok(re, te .. " solved")
  if re then
    local p = P.fromAst(P.parse(ans(re)))
    for _, x in ipairs({ -2, 0, 3 }) do ok(math.abs(P.evalAt(p, { x = x }) - (e1 * x + e2) * (e3 * x + e4)) < 1e-9, te .. " -> " .. ans(re)) end
  end

  -- factor an expanded product, re-expand must match
  local f = P.fromAst(P.parse(te))
  local tf = "factor " .. require("fmt").poly(f)
  local rf = P.nterms(f) > 1 and run(tf) -- a single term has nothing to factor
  ok(rf or P.nterms(f) < 2, tf .. " solved")
  if rf and rf.factors then
    local prod = rf.factors.g
    for _, q in ipairs(rf.factors.list) do prod = P.mul(prod, q) end
    ok(P.eq(prod, f), tf .. " -> " .. ans(rf))
  end
end

---------------------------------------------------------------- random: polynomial division
for _ = 1, 300 do
  local a, b, c, d, k = nz(-5, 5), rint(-9, 9), rint(-9, 9), rint(-9, 9), rint(-6, 6)
  local A = P.fromAst(P.parse(string.format("%dx^3+%dx^2+%dx+%d", a, b, c, d)))
  local B = P.fromAst(P.parse(string.format("x+%d", k)))
  local t = "div (" .. require("fmt").poly(A) .. ")/(" .. require("fmt").poly(B) .. ")"
  local r = run(t)
  ok(r and #r.variants == 2, t .. " solved")
  if r then
    for _, v in ipairs(r.variants) do
      local got = v.answer
      for _, x in ipairs({ -3.5, 0.5, 2.25 }) do
        if math.abs(x + k) > 1e-9 then
          local want = P.evalAt(A, { x = x }) / (x + k)
          local e = P.evalAst(P.parse(got), { x = x })
          ok(math.abs(e - want) < 1e-6, t .. " [" .. v.label .. "] -> " .. got)
        end
      end
    end
  end
end

---------------------------------------------------------------- random: rational expressions
local function sameValue(t, got, ctx)
  local orig = ctx.aexprs[1].ast
  local okg, g = pcall(P.parse, got)
  ok(okg, t .. " answer parses: " .. got)
  if not okg then return end
  for _, x in ipairs({ -2.7, 0.35, 1.9, 4.6 }) do
    local okw, want = pcall(P.evalAst, orig, { x = x })
    if okw and want == want and math.abs(want) < 1e9 then
      local e = P.evalAst(g, { x = x })
      if math.abs(e - want) > 1e-6 * math.max(1, math.abs(want)) then ok(false, t .. " -> " .. got .. " at x = " .. x); return end
    end
  end
  ok(true, t)
end
local function lin() return string.format("(%dx+%d)", nz(-3, 3), rint(-6, 6)) end
for _ = 1, 200 do
  local f1, f2, f3, f4 = lin(), lin(), lin(), lin()
  for _, t in ipairs({ f1 .. f2 .. "/(" .. f2 .. f3 .. ")", f1 .. "/" .. f2 .. " * " .. f3 .. "/" .. f4, "(" .. f1 .. "/" .. f2 .. ") / (" .. f3 .. "/" .. f4 .. ")",
    rint(1, 9) .. "/" .. f1 .. " + " .. rint(1, 9) .. "/" .. f2, f3 .. "/" .. f1 .. " - " .. rint(-9, 9) .. "/" .. f1 .. f2 }) do
    local r, ctx, e = run(t)
    if r then for _, v in ipairs(r.variants) do sameValue(t, v.answer, ctx) end
    else ok(type(e) == "string" and e:find("zero"), t .. " solved: " .. tostring(e and (e.list and "pick list" or e))) end
  end
  -- rational equation: every answer satisfies it and isn't excluded
  local te = string.format("%d/(x+%d)=%d/(x+%d)", nz(-9, 9), rint(-6, 6), nz(-9, 9), rint(-6, 6))
  local re, ce = run(te)
  if re then
    for xs in ans(re):gmatch("x = ([^ ]+)") do
      if not xs:find("[\194\226]") then
        local x = F.num(I.num(xs))
        local l, rr = P.evalAst(ce.aeqs[1].la, { x = x }), P.evalAst(ce.aeqs[1].ra, { x = x })
        ok(l == l and math.abs(l - rr) < 1e-9, te .. " -> " .. ans(re))
      end
    end
  end
end

---------------------------------------------------------------- random: exponents and radicals
local function evalMatches(t, got, orig, env)
  local okg, g = pcall(P.parse, got)
  if not okg then ok(false, t .. " answer parses: " .. got); return end
  local w, e = P.evalAst(orig, env), P.evalAst(g, env)
  ok(math.abs(w - e) <= 1e-6 * math.max(1, math.abs(w)), t .. " -> " .. got)
end
for _ = 1, 200 do
  local t = string.format("(%dx^%dy^%d)^%d/(%dx^%dy)", nz(-4, 4), rint(-3, 4), rint(-3, 3), rint(-2, 3), nz(1, 6), rint(-2, 3))
  local r, ctx = run(t, "expRules")
  ok(r, t .. " solved")
  if r then evalMatches(t, ans(r), (ctx.exprs[1] or ctx.aexprs[1]).ast, { x = 1.7, y = 0.6 }) end
  local tr = string.format("%dsqrt(%d)+%dsqrt(%d)-sqrt(%d)", rint(1, 5), rint(1, 99), rint(-5, 5), rint(1, 200), rint(1, 50))
  local rr, cr = run(tr)
  ok(rr, tr .. " solved")
  if rr then evalMatches(tr, ans(rr), (cr.aexprs[1] or cr.exprs[1]).ast, {}) end
  -- radical equation: a sqrt(bx + c) + d = ex + f
  local te = string.format("%dsqrt(%dx+%d)+%d=%dx+%d", nz(1, 3), nz(1, 5), rint(-9, 9), rint(-9, 9), rint(-3, 3), rint(-9, 9))
  local re, ce = run(te)
  ok(re, te .. " solved")
  if re then
    for xs in ans(re):gmatch("x = ([^ ]+)") do
      local x = F.num(I.num(xs))
      local l, rr2 = P.evalAst(ce.aeqs[1].la, { x = x }), P.evalAst(ce.aeqs[1].ra, { x = x })
      ok(l == l and math.abs(l - rr2) < 1e-7, te .. " -> " .. ans(re))
    end
  end
  -- exponential equation with a common base
  local g = rint(2, 5)
  local tx = string.format("%d^(%dx+%d)=%d^(%dx+%d)", g ^ rint(1, 3), nz(-3, 3), rint(-5, 5), g ^ rint(1, 3), nz(-3, 3), rint(-5, 5))
  local rx, cx = run(tx)
  if rx and ans(rx):match("^x = ") then
    local x = F.num(I.num(ans(rx):match("^x = (.*)$")))
    local l, rr3 = P.evalAst(cx.aeqs[1].la, { x = x }), P.evalAst(cx.aeqs[1].ra, { x = x })
    ok(math.abs(l - rr3) <= 1e-6 * math.max(1, math.abs(l)), tx .. " -> " .. ans(rx))
  else ok(rx, tx .. " solved") end
end

---------------------------------------------------------------- random: functions
for _ = 1, 200 do
  local a, b, c, x = nz(-5, 5), rint(-9, 9), rint(-9, 9), rint(-6, 6)
  local t = string.format("f(x)=%dx^2+%dx+%d f(%d)", a, b, c, x)
  local r = run(t)
  ok(r and ans(r) == string.format("f(%d) = %d", x, a * x * x + b * x + c), t .. " -> " .. (r and ans(r) or "?"))
  local m, k = nz(-6, 6), rint(-9, 9)
  local ti = string.format("inverse f(x)=%dx+%d", m, k)
  local ri = run(ti)
  ok(ri, ti .. " solved")
  if ri then
    local rhs = P.fromAst(P.parse(ans(ri):match("= (.*)$")))
    for _, xx in ipairs({ -2, 0, 3 }) do ok(math.abs(P.evalAt(rhs, { x = m * xx + k }) - xx) < 1e-9, ti .. " -> " .. ans(ri)) end
  end
  local tc = string.format("f(x)=%dx^2+%d g(x)=%dx+%d f(g(x))", a, b, m, k)
  local rc = run(tc)
  ok(rc, tc .. " solved")
  if rc then
    local p = P.fromAst(P.parse(ans(rc):match("= (.*)$")))
    for _, xx in ipairs({ -2, 1, 4 }) do local g = m * xx + k; ok(math.abs(P.evalAt(p, { x = xx }) - (a * g * g + b)) < 1e-9, tc .. " -> " .. ans(rc)) end
  end
end

---------------------------------------------------------------- random: 3x3 systems
for _ = 1, 300 do
  local X, Y, Z = rint(-6, 6), rint(-6, 6), rint(-6, 6)
  local eqs = {}
  for i = 1, 3 do
    local a, b, c = rint(-5, 5), rint(-5, 5), rint(-5, 5)
    if a == 0 and b == 0 and c == 0 then a = 1 end
    eqs[i] = string.format("%dx+%dy+%dz=%d", a, b, c, a * X + b * Y + c * Z)
  end
  local t = table.concat(eqs, ", ")
  local r, ctx, e = run(t, "system3")
  ok(r, t .. " solved: " .. tostring(e))
  if r and ans(r):match("^%(") then
    ok(ans(r) == string.format("(%d, %d, %d)", X, Y, Z), t .. " -> " .. ans(r))
    for _, s2 in ipairs(r.variants[1].steps) do if s2.check == "bad" then ok(false, t .. " check failed") end end
  end
end

---------------------------------------------------------------- random: new solvers
-- x is in the answer's number line exactly when the typed inequality holds
local function inPieces(pcs, x)
  for _, p in ipairs(pcs) do
    local lo, hi, loIn, hiIn = p[1], p[2], p[3], p[4]
    if (x > lo or (loIn and x == lo)) and (x < hi or (hiIn and x == hi)) then return true end
  end
  return false
end
local CMP = { ["<"] = function(a, b) return a < b - 1e-9 end, ["<="] = function(a, b) return a <= b + 1e-9 end,
  [">"] = function(a, b) return a > b + 1e-9 end, [">="] = function(a, b) return a >= b - 1e-9 end }
local function holds(ctx, x)
  local res = {}
  for qi, q in ipairs(ctx.ineqs) do
    local t = true
    for k = 1, #q.ops do
      if not CMP[q.ops[k]](P.evalAst(q.asts[k], { x = x }), P.evalAst(q.asts[k + 1], { x = x })) then t = false end
    end
    res[qi] = t
  end
  if #res == 1 then return res[1] end
  if ctx.orJoin then return res[1] or res[2] end
  return res[1] and res[2]
end
local function checkIneq(t)
  local r, ctx, e = run(t)
  ok(r, t .. " solved " .. tostring(e))
  if not r then return end
  local a = ans(r)
  local pcs = r.graph and r.graph.numline and r.graph.numline.pieces or (a == "All real numbers" and { { -math.huge, math.huge, false, false } } or {})
  if r.graph and r.graph.curves then return end -- irrational quadratic roots: graph only
  for x2 = -40, 40 do
    local x = x2 / 4
    if inPieces(pcs, x) ~= holds(ctx, x) then ok(false, t .. " -> " .. a .. " wrong at x = " .. x); return end
  end
  ok(true, t)
end
local OPS = { "<", "<=", ">", ">=" }
for _ = 1, 300 do
  local a, b, c, d = nz(-6, 6), rint(-12, 12), rint(-4, 4), rint(-12, 12)
  local op = OPS[rint(1, 4)]
  if a ~= c then checkIneq(string.format("%dx+%d%s%dx+%d", a, b, op, c, d)) end
  local lo, hi = rint(-12, 0), rint(1, 12)
  checkIneq(string.format("%d%s%dx+%d%s%d", lo, OPS[rint(1, 2)], nz(-4, 4), rint(-6, 6), OPS[rint(1, 2)], hi))
  checkIneq(string.format("%dx+%d%s%d %s %dx+%d%s%d", nz(-4, 4), rint(-6, 6), OPS[rint(1, 4)], rint(-9, 9), rint(0, 1) == 1 and "or" or "and", nz(-4, 4), rint(-6, 6), OPS[rint(1, 4)], rint(-9, 9)))
  checkIneq(string.format("%d|%dx+%d|+%d%s%d", nz(-3, 3), nz(-4, 4), rint(-6, 6), rint(-5, 5), op, rint(-9, 9)))
  local r1, r2, k = rint(-6, 6), rint(-6, 6), nz(-2, 2)
  checkIneq(string.format("%dx^2+%dx+%d%s0", k, -k * (r1 + r2), k * r1 * r2, op))
  -- absolute value equation: every answer must satisfy it
  local te = string.format("%d|%dx+%d|+%d=%d", nz(-3, 3), nz(-4, 4), rint(-6, 6), rint(-5, 5), rint(-9, 9))
  local re, ce = run(te)
  ok(re, te .. " solved")
  if re then
    for v in ans(re):gmatch("x = ([^ ]+)") do
      local x = F.num(I.num(v))
      ok(math.abs(P.evalAst(ce.aeqs[1].la, { x = x }) - P.evalAst(ce.aeqs[1].ra, { x = x })) < 1e-9, te .. " -> " .. ans(re))
    end
  end
  -- vertex form re-expands to the original
  local qa, qb, qc = nz(-4, 4), rint(-9, 9), rint(-9, 9)
  local tv = string.format("vertex y=%dx^2+%dx+%d", qa, qb, qc)
  local rv = run(tv)
  ok(rv, tv .. " solved")
  if rv then
    local rhs = rv.variants[1].answer:match("^y = (.*)$")
    local p = P.fromAst(P.parse(rhs))
    ok(P.eq(p, P.fromAst(P.parse(string.format("%dx^2+%dx+%d", qa, qb, qc)))), tv .. " -> " .. rv.variants[1].answer)
  end
  -- any quadratic: every method agrees, real answers satisfy it
  local tq = string.format("%dx^2+%dx+%d=0", qa, qb, qc)
  local rq = run(tq)
  ok(rq, tq .. " solved")
  if rq then
    for _, v in ipairs(rq.variants) do
      if v.label ~= "Complex" then
        for num in v.answer:gmatch("x = ([^ ]+)") do
          if not num:find("[\194\226]") and not v.answer:find("\194\177") then
            local x = F.num(I.num(num))
            ok(math.abs(qa * x * x + qb * x + qc) < 1e-9, tq .. " [" .. v.label .. "] -> " .. v.answer)
          end
        end
      end
    end
    stepsHold(rq, {}, tq)
  end
end

-- audit fixes: half-typed fraction, unsupported functions, percent change from 0
ok(pcall(I.read, "1,3/"), "read 1,3/ without crashing")
ok(not C.choose(I.read("x+sin(2)=3")).auto, "sin is not dropped as a word")
local pgood, perr = pcall(C.byId("percent").solve, I.read("percent change from 0 to 5"))
ok(not pgood and tostring(perr):find("undefined"), "percent change from 0 says undefined")

-- rounding (F.places): auto keeps the solver's format; set places round every decimal
ok(F.round(3.14159) == "3.142", "round auto")
F.places = 2
ok(F.round(3.14159) == "3.14" and F.round(2.5) == "2.5" and F.round(-0.001) == "0", "round 2 places")
ok(F.dec(F.new(1, 3)) == "0.33", "F.dec 2 places")
F.places = 0
ok(F.round(2.6) == "3", "round 0 places")
F.places = 1
local rr = run("x^2-4x+1=0")
local dtext = ""
for _, v in ipairs(rr.variants) do for _, st in ipairs(v.steps) do dtext = dtext .. st[2] .. "\n" end end
ok(dtext:find("3%.7") and not dtext:find("3%.73"), "quadratic decimals at 1 place")
F.places = nil

-- paper tables: synthetic and long division, strikes for cancelled factors
local function gridOf(r, vi)
  for _, st in ipairs(r.variants[vi].steps) do if st.grid then return st.grid end end
end
local function rowText(g, i) return table.concat(g.rows[i], "|") end
do
  local r = run("div (x^3-2x+5)/(x-1)", "polydiv")
  local g = gridOf(r, 2)
  ok(g and g.bar == 1 and g.rules[2], "synthetic table has bar and rule")
  ok(g and rowText(g, 1) == "1|1|0|-2|5" and rowText(g, 3) == "|1|1|-1|4" and rowText(g, 2) == "||1|1|-1", "synthetic table numbers")
  g = gridOf(r, 1)
  ok(g and g.bracket and rowText(g, 1) == "||x^2|+x|-1" and rowText(g, 2) == "(x - 1)|x^3||-2x|+5", "long division top rows")
  ok(g and rowText(g, 3) == "-|x^3|-x^2||" and rowText(g, 4) == "||x^2|-2x|+5" and rowText(g, #g.rows) == "||||4", "long division subtract rows")
  ok(g and g.rules[3] and g.rules[5] and #g.rows == 8, "long division rules under subtracted rows")
  r = run("simplify (x^2-4)/(x^2-5x+6)")
  local hit
  for _, st in ipairs(r.variants[1].steps) do if st.strike then hit = st.strike[1] end end
  ok(hit == "(x - 2)", "rational simplify strikes the cancelled factor")
end

---------------------------------------------------------------- linear regression
local function lsq(xs, ys)
  local n = #xs
  local mx, my = 0, 0
  for i = 1, n do mx, my = mx + xs[i], my + ys[i] end
  mx, my = mx / n, my / n
  local sxy, sxx, syy = 0, 0, 0
  for i = 1, n do
    sxy = sxy + (xs[i] - mx) * (ys[i] - my)
    sxx = sxx + (xs[i] - mx) ^ 2
    syy = syy + (ys[i] - my) ^ 2
  end
  return sxy / sxx, my - sxy / sxx * mx, syy > 0 and sxy / math.sqrt(sxx * syy) or nil
end
local function regErr(t) local good, e = pcall(C.byId("linreg").solve, I.read(t)); return not good and tostring(e) end
do
  local r = run("reg (1,2) (2,4) (3,7)")
  ok(r and ans(r) == "y = 2.5x - 0.6667", "reg fixed -> " .. tostring(r and ans(r)))
  ok(r and r.key == "r = 0.9934,  r^2 = 0.9868" and r.note:find("strong positive"), "reg r and note")
  ok(r and #r.variants == 3 and r.variants[2].steps[1].grid and r.variants[3].steps[2].grid, "reg variants and tables")
  r = run("line of best fit (1,5) (2,3) (3,1)")
  ok(r and ans(r) == "y = -2x + 7" and r.note:find("perfect negative"), "reg perfect negative")
  r = run("regression (1,2) (2,2) (3,2)")
  ok(r and ans(r) == "y = 2" and r.key == "r = undefined", "reg flat line")
  r = run("reg (0,0) (1,2) (2,1) (3,3) (4,2) predict 5 find 4")
  ok(r and #r.variants == 4 and r.default == 4 and r.variants[4].answer:find("y(5) = ", 1, true) and r.variants[4].answer:find("x(4) = ", 1, true), "reg predictions")
  F.places = 2
  r = run("reg (1,2) (2,4) (3,7)")
  ok(r and ans(r) == "y = 2.5x - 0.67", "reg uses the decimal places")
  F.places = nil
  ok(regErr("reg (1,2)"):find("at least 2"), "reg needs 2 points")
  ok(regErr("reg (2,1) (2,5)"):find("x values are the same"), "reg all x equal")
  ok(regErr("reg (1,2) (2,4) predict 1 find x"):find("can't read"), "reg bad predict")
  r = run("reg (0,3) (0,3) (1,3) find 2")
  ok(r and r.variants[4].steps[1].check == "bad" and r.variants[4].answer:find("m = 0", 1, true), "reg find x with m = 0")
  local bt = C.byId("linreg").form.build
  ok(bt({ rows = "1,2;2,4;3,7", px = "5", py = "" }) == "reg (1,2) (2,4) (3,7) predict 5", "reg form build")
  ok(bt({ rows = "1,2;;3,7" }) == "reg (1,2) (3,7)", "reg form skips blank rows")
  ok(not pcall(bt, { rows = "1,2;3," }) and not pcall(bt, { rows = "1,2" }), "reg form errors")
  for case = 1, 60 do
    local n = rint(2, 12)
    local xs, ys, pts, used = {}, {}, {}, {}
    for i = 1, n do
      local x
      repeat x = rint(-20, 20) / (case % 3 == 0 and 2 or 1) until not used[x]
      used[x] = true
      xs[i], ys[i] = x, rint(-30, 30) / (case % 4 == 0 and 4 or 1)
      pts[i] = "(" .. string.format("%g", x) .. "," .. string.format("%g", ys[i]) .. ")"
    end
    local text = "reg " .. table.concat(pts, " ")
    local rs = run(text)
    ok(rs, text .. " solved")
    if rs then
      local m, b, rv = lsq(xs, ys)
      local f = rs.graph.curves[1].f
      ok(math.abs(f(0) - b) < 1e-9 and math.abs(f(1) - f(0) - m) < 1e-9, text .. " m, b")
      ok(not rv or rs.key:find(string.format("r = %.4g", rv), 1, true), text .. " r " .. rs.key .. " want " .. string.format("%.4g", rv or 0))
    end
  end
end

---------------------------------------------------------------- curve regressions
do
  local r = run("quadreg (1,2) (2,3) (3,6) (4,11)")
  ok(r and ans(r) == "y = x^2 - 2x + 3" and r.key == "R^2 = 1" and r.note:find("perfect"), "quadreg exact -> " .. tostring(r and ans(r)))
  r = run("quadratic regression (0,3) (1,2) (2,3) (3,6) find 6")
  ok(r and r.default == 3 and r.variants[3].answer:find("x(6) = ", 1, true) and r.variants[3].answer:find(" or ", 1, true), "quadreg find x two answers")
  ok(not pcall(C.byId("quadreg").solve, I.read("quadreg (1,2) (1,3) (2,5)")), "quadreg needs 3 x values")
  ok(not pcall(C.byId("quadreg").solve, I.read("quadreg (1,2) (2,3)")), "quadreg needs 3 points")
  r = run("expreg (0,3) (1,6) (2,12) (3,24) predict 4")
  ok(r and ans(r):find("^y = 3%*2%^x"), "expreg exact -> " .. tostring(r and ans(r)))
  ok(r and r.variants[#r.variants].answer:find("y(4) = 48", 1, true), "expreg predict")
  ok(select(3, run("expreg (0,3) (1,-6)")) ~= nil and not run("expreg (0,3) (1,-6)"), "expreg rejects y <= 0")
  r = run("exponential regression (0,3) (1,6) (2,12) find -1")
  ok(r and r.variants[#r.variants].steps[1].check == "bad", "expreg find x with y not above 0")
  r = run("powreg (1,2) (2,16) (3,54) (4,128)")
  ok(r and ans(r) == "y = 2*x^3", "powreg exact -> " .. tostring(r and ans(r)))
  ok(not run("powreg (0,1) (1,2)"), "powreg rejects x = 0")
  r = run("lnreg (1,1) (2,2.386294) (4,3.772589) (8,5.158883)")
  ok(r and ans(r) == "y = 1 + 2*ln(x)", "lnreg exact -> " .. tostring(r and ans(r)))
  r = run("log regression (1,1) (2,2.386294) (4,3.772589) find 3")
  ok(r and r.variants[#r.variants].answer:find("x(3) = 2.71", 1, true), "lnreg find x")
  ok(run("reg (1,2) (2,4) (3,7)").title == "Linear regression", "plain reg stays linear")
  local bt = C.byId("quadreg").form.build
  ok(bt({ rows = "1,2;2,5;3,12", px = "4" }) == "quadreg (1,2) (2,5) (3,12) predict 4", "quadreg form build")
  -- random: normal equations hold; transformed fits match an independent line fit
  for case = 1, 60 do
    local n = rint(3, 10)
    local xs, ys, pts, used = {}, {}, {}, {}
    for i = 1, n do
      local x
      repeat x = rint(1, 30) / (case % 3 == 0 and 2 or 1) until not used[x]
      used[x] = true
      xs[i], ys[i] = x, rint(1, 60) / (case % 4 == 0 and 4 or 1)
      pts[i] = "(" .. string.format("%g", x) .. "," .. string.format("%g", ys[i]) .. ")"
    end
    local body = table.concat(pts, " ")
    local rs = run("quadreg " .. body)
    ok(rs, "quadreg " .. body .. " solved")
    if rs then
      local f = rs.graph.curves[1].f
      local g0, g1, g2 = 0, 0, 0
      for i = 1, n do local e = ys[i] - f(xs[i]); g0, g1, g2 = g0 + e, g1 + e * xs[i], g2 + e * xs[i] ^ 2 end
      local sc = 1e-6 * (1 + n * 3600)
      ok(math.abs(g0) < sc and math.abs(g1) < sc * 30 and math.abs(g2) < sc * 900, "quadreg normal equations " .. body)
    end
    for kind, cmd in pairs({ exp = "expreg", pow = "powreg", log = "lnreg" }) do
      local lx, ly = {}, {}
      for i = 1, n do
        lx[i] = (kind == "exp") and xs[i] or math.log(xs[i])
        ly[i] = (kind == "log") and ys[i] or math.log(ys[i])
      end
      local m, b = lsq(lx, ly)
      local rt = run(cmd .. " " .. body)
      ok(rt, cmd .. " " .. body .. " solved")
      if rt then
        local f = rt.graph.curves[1].f
        for _, x in ipairs({ xs[1], xs[n], 2.5 }) do
          local want
          if kind == "exp" then want = math.exp(b + m * x) elseif kind == "pow" then want = math.exp(b + m * math.log(x)) else want = b + m * math.log(x) end
          ok(math.abs(f(x) - want) < 1e-8 * (1 + math.abs(want)), cmd .. " value " .. body)
        end
      end
    end
  end
end

---------------------------------------------------------------- exponential equations, different bases
do
  local r = run("3^x=20")
  ok(r and ans(r) == "x \226\137\136 2.72683" and r.variants[1].steps[3][2] == "x*ln(3) = ln(20)", "expEq 3^x=20 -> " .. tostring(r and ans(r)))
  r = run("2^(x+1)=5^x")
  ok(r and ans(r) == "x \226\137\136 0.756471", "expEq 2^(x+1)=5^x -> " .. tostring(r and ans(r)))
  r = run("20=3^(2x-1)")
  ok(r and ans(r) == "x \226\137\136 1.86342", "expEq plain number on the left")
  r = run("(1/2)^x=3")
  ok(r and ans(r) == "x \226\137\136 -1.58496", "expEq fraction base")
  r = run("2^x=3^x")
  ok(r and ans(r) == "x \226\137\136 0", "expEq 2^x=3^x gives 0")
  local bases = { 2, 3, 5, 7, 11 }
  for case = 1, 60 do
    local b1 = bases[rint(1, 5)]
    local b2
    repeat b2 = bases[rint(1, 5)] until b2 ~= b1
    local a1, c1, a2, c2 = nz(-3, 3), rint(-4, 4), nz(-3, 3), rint(-4, 4)
    local function ex(a, c) return "(" .. a .. "x" .. (c < 0 and "-" or "+") .. math.abs(c) .. ")" end
    local text = b1 .. "^" .. ex(a1, c1) .. "=" .. b2 .. "^" .. ex(a2, c2)
    local rs = run(text)
    ok(rs, text .. " solved")
    if rs then
      local a = ans(rs)
      if a == "No solution" then
        ok(math.abs(a1 * math.log(b1) - a2 * math.log(b2)) < 1e-9, text .. " no solution")
      else
        local x = tonumber(a:match("^x \226\137\136 (.*)$"))
        ok(x and math.abs((a1 * x + c1) * math.log(b1) - (a2 * x + c2) * math.log(b2)) < 1e-4 * (1 + math.abs(x)), text .. " x = " .. tostring(x))
      end
    end
    local k = rint(2, 500)
    local t2 = b1 .. "^" .. ex(a1, c1) .. "=" .. k
    local r2 = run(t2)
    ok(r2, t2 .. " solved")
    if r2 and ans(r2):find("\226\137\136") then
      local x = tonumber(ans(r2):match("^x \226\137\136 (.*)$"))
      ok(x and math.abs(b1 ^ (a1 * x + c1) - k) < 1e-4 * k, t2 .. " x = " .. tostring(x))
    end
  end
end

---------------------------------------------------------------- graphs: |x|, exponential, rational
do
  local r = run("graph y=|x-2|+1")
  ok(r and ans(r) == "Vertex (2, 1), opens up" and r.graph.points[1][1] == 2, "graph abs fixed -> " .. tostring(r and ans(r)))
  r = run("graph f(x)=2*3^(x-1)-4")
  ok(r and ans(r):find("Horizontal asymptote y = -4", 1, true) and r.graph.asym.h[1] == -4 and r.graph.win, "graph exp fixed -> " .. tostring(r and ans(r)))
  r = run("y=1/(x-2)+3")
  ok(r and ans(r) == "Vertical asymptote x = 2; horizontal y = 3" and r.graph.asym.v[1] == 2, "graph rational no keyword -> " .. tostring(r and ans(r)))
  r = run("graph y=(x^2-1)/(x-1)")
  ok(r and ans(r):find("hole (1, 2)", 1, true) and r.graph.holes[1][2] == 2, "graph rational hole")
  r = run("graph y=(x^2+1)/x")
  ok(r and ans(r):find("slant y = x", 1, true) and r.graph.curves[2].dash, "graph slant asymptote")
  r = run("graph y=|x|+x")
  ok(r and ans(r) == "See the graph", "graph abs odd shape falls back to a table")
  r = run("graph y=2^(x^2)")
  ok(r and ans(r) == "See the graph", "graph unusual exponent falls back")
  local bt = C.byId("graphFn").form.build
  ok(bt({ f = "2^x" }) == "graph y=2^x", "graph form build")
  ok(run("graph y=x^2") == nil or run("graph y=x^2").title ~= nil, "graph y=x^2 still handled elsewhere")
  for case = 1, 60 do
    local a, h, k = nz(-4, 4), rint(-6, 6), rint(-6, 6)
    local text = string.format("graph y=%d|x%s%d|%s%d", a, h <= 0 and "+" or "-", math.abs(h), k < 0 and "-" or "+", math.abs(k))
    local rs = run(text)
    ok(rs and ans(rs):find("Vertex (" .. h .. ", " .. k .. ")", 1, true) and ans(rs):find(a > 0 and "opens up" or "opens down"), text .. " -> " .. tostring(rs and ans(rs)))
    local b = ({ 2, 3, 5, 10 })[rint(1, 4)]
    local ea, eb = nz(-3, 3), rint(-3, 3)
    text = string.format("graph y=%d*%d^(x%s%d)%s%d", ea, b, eb < 0 and "-" or "+", math.abs(eb), k < 0 and "-" or "+", math.abs(k))
    rs = run(text)
    ok(rs and rs.graph.asym.h[1] == k, text .. " asymptote -> " .. tostring(rs and rs.graph.asym.h and rs.graph.asym.h[1]))
    local p, q = rint(-5, 5), rint(-5, 5)
    if p ~= q then
      text = string.format("graph y=(x%s%d)/(x%s%d)", p <= 0 and "+" or "-", math.abs(p), q <= 0 and "+" or "-", math.abs(q))
      rs = run(text)
      ok(rs and rs.graph.asym.v and rs.graph.asym.v[1] == q and rs.graph.asym.h[1] == 1, text .. " asymptotes")
    end
  end
end

---------------------------------------------------------------- study stats
do
  local ST = require("study")
  for _, c in ipairs({ { 1797685200, "2026-W51" }, { 1798808400, "2026-W53" }, { 1735563600, "2025-W01" }, { 1609678800, "2020-W53" }, { 1767272400, "2026-W01" }, { 1582981200, "2020-W09" }, { 1546261200, "2019-W01" }, { 1672578000, "2022-W52" }, { 4107589200, "2100-W09" } }) do
    ok(ST.weekKey(c[1]) == c[2], "weekKey " .. c[2] .. " got " .. tostring(ST.weekKey(c[1])))
  end
  ok(ST.weekKey(nil) == nil, "weekKey without a clock")
  local st = ST.new()
  local t0 = 1766145600 -- 2025-12-19
  for i = 0, 11 do ST.count(st, i % 2 == 0 and "quadratic" or "linreg", i % 2 == 0 and "Quadratics" or "Stats", t0 + i * 7 * 86400) end
  ST.count(st, "quadratic", "Quadratics", nil)
  ok(st.n == 13 and st.s.quadratic == 7 and st.s.linreg == 6 and st.g.Quadratics == 7, "stats counts")
  local nw = 0
  for _ in pairs(st.w) do nw = nw + 1 end
  ok(nw == 8, "stats keep 8 weeks, got " .. nw)
  local weeks = ST.weeks(st)
  ok(weeks[1][1] > weeks[#weeks][1] and weeks[1][2] == 1, "stats weeks newest first")
  ok(ST.ranked(st.s)[1][1] == "quadratic", "stats ranked")
  local c = ST.clean({ n = 5, s = { a = 2, b = "x", [3] = 4 }, g = { G = 3 }, w = { ["2026-W01"] = { a = 1 }, junk = { a = 1 } } })
  ok(c.n == 5 and c.s.a == 2 and c.s.b == nil and c.g.G == 3 and c.w["2026-W01"].a == 1 and c.w.junk == nil, "stats clean drops bad entries")
  ok(ST.clean(nil).n == 0 and ST.clean("x").n == 0, "stats clean of nothing")
end

-- science tests: one file per solver file, each gets the shared helpers
for _, f in ipairs({ "science", "chem", "chemsol", "bio", "physics" }) do
  local chunk = assert(loadfile(root .. "/test/science/" .. f .. ".lua"))
  chunk({ ok = ok, run = run, ans = ans, stepsHold = stepsHold, C = C, I = I, X = require("sci"), CD = require("chemdata") })
end

print(string.format("%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
