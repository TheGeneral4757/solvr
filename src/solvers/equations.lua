-- One-variable equations: linear, absolute value, and literal equations (solve for a letter).
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Equations"

local function oneEq(ctx)
  if #ctx.eqs ~= 1 or I.count(ctx) ~= 1 then return nil end
  return ctx.eqs[1]
end

-- The single variable of an equation, or nil.
local function soleVar(e)
  local v = I.eqVars(e)
  if #v == 1 then return v[1] end
end

local function finish(var, how, R)
  if how == "all" then return "All real numbers" end
  if how == "none" then return "No solution" end
  return var .. " = " .. fmt.poly(R)
end

local EQ = { k = "eq", label = "Equation", kind = "expr", hint = "like 3(x-2)=x+4" }

C.add {
  id = "linear1", verbs = { "Solve" }, group = G, name = "Solve a linear equation", example = "3(x-2)=x+4",
  form = { fill = I.one("eq"), fields = { EQ }, build = function(v) return v.eq end },
  formula = { "Do the same thing to both sides", "Undo + and - first, then * and /" },
  teach = { spot = "One letter, no powers: get the letter alone on one side.",
    plan = { "Distribute and combine like terms on each side.", "Move the letter terms to one side.", "Move the numbers to the other side.", "Divide by the number in front of the letter.", "Check by putting the answer back in." } },
  detect = function(ctx)
    local e = oneEq(ctx)
    if not e then return nil end
    local v = soleVar(e)
    if not v or P.degree(I.side0(e), v) > 1 or P.degree(e.L, v) > 1 or P.degree(e.R, v) > 1 then return nil end
    return 90
  end,
  solve = function(ctx)
    local e = ctx.eqs[1]
    local v = soleVar(e)
    local st = C.steps()
    local L, R = C.prepEq(e, st)
    local _, R2, how = C.isolate(L, R, v, st)
    if how == "all" then C.step(st, "Always true", "0 = 0", "The letters cancelled and what's left is always true, so every number works.") end
    if how == "none" then C.step(st, "Never true", "no value works", "The letters cancelled and what's left is false, so no number works.") end
    if not how then
      local val = P.constVal(R2)
      if val then C.check(st, e.la, e.ra, v, val) end
    end
    return C.one("Linear equation in " .. v, nil, finish(v, how, R2), st)
  end,
}

C.add {
  id = "absEq", verbs = { "Solve" }, group = G, name = "Absolute value equation", example = "|2x-3|=7",
  form = { fill = I.one("eq"), fields = { { k = "eq", label = "Equation", kind = "expr", hint = "like abs(2x-3)=7" } }, build = function(v) return v.eq end },
  formula = { "If |A| = c and c > 0: A = c or A = -c", "If |A| = 0: A = 0", "If |A| = a negative: no solution" },
  teach = { spot = "There are absolute value bars |...| with a letter inside.",
    plan = { "Get the |...| part alone.", "Split into two equations: inside = number, inside = -number.", "Solve both.", "Check both answers." },
    warn = { "An absolute value can't be negative. If |...| equals a negative number, there is no solution." } },
  detect = function(ctx)
    if #ctx.aeqs ~= 1 or I.count(ctx) ~= 1 then return nil end
    if C.absForm(ctx.aeqs[1].la, ctx.aeqs[1].ra) then return 100 end
  end,
  solve = function(ctx)
    local e = ctx.aeqs[1]
    local a = C.absForm(e.la, e.ra)
    local st = C.steps()
    local v = a.var
    local L, R = a.L, a.R
    if fmt.poly(L) ~= "Q" then
      C.sec(st, "Get |" .. a.Et .. "| alone")
      local n = #st + 1
      C.step(st, "Start", fmt.eq(L, R))
      local _, R2 = C.isolate(L, R, "Q", st)
      R = R2
      C.unQ(st, n, a.Et)
    end
    local c = P.constVal(R)
    local title = "Absolute value equation"
    if F.neg(c) then
      C.step(st, "Can't be negative", "|" .. a.Et .. "| = " .. tostring(c), "Absolute value is a distance, so it is never negative. No number works.").check = "bad"
      return C.one(title, nil, "No solution", st)
    end
    local cases = F.isZero(c) and { c } or { c, -c }
    if #cases == 2 then
      C.step(st, "Split", a.Et .. " = " .. tostring(c) .. " or " .. a.Et .. " = " .. tostring(-c),
        "The inside is " .. tostring(c) .. " away from 0, so it is " .. tostring(c) .. " or " .. tostring(-c) .. ".")
    end
    local answers, vals = {}, {}
    for i, k in ipairs(cases) do
      C.sec(st, #cases == 2 and ("Case " .. i .. ": " .. a.Et .. " = " .. tostring(k)) or ("Solve " .. a.Et .. " = 0"))
      C.step(st, "Set up", a.Et .. " = " .. tostring(k))
      local _, R3 = C.isolate(a.Ep, P.const(k), v, st)
      local val = P.constVal(R3)
      vals[#vals + 1] = val
      answers[#answers + 1] = v .. " = " .. tostring(val)
    end
    C.sec(st, "Check")
    for _, val in ipairs(vals) do C.check(st, e.la, e.ra, v, val) end
    local r = C.one(title, nil, table.concat(answers, " or "), st)
    local Lf, Rf = e.la, e.ra
    r.graph = { curves = { { f = function(x) return P.evalAst(Lf, { [v] = x }) end }, { f = function(x) return P.evalAst(Rf, { [v] = x }) end } }, points = {} }
    for _, val in ipairs(vals) do r.graph.points[#r.graph.points + 1] = { F.num(val), P.evalAst(Rf, { [v] = F.num(val) }) } end
    return r
  end,
}

-- |E| with the letter outside the bars too: L(Q, x) = R(x), linear in Q.
local function absGeneral(la, ra)
  local found, count = nil, 0
  local function rep(a)
    if a[1] == "abs" then count = count + 1; found = a[2]; return { "var", "Q" } end
    if a[1] == "num" or a[1] == "var" then return a end
    local o = { a[1] }
    for i = 2, #a do o[i] = type(a[i]) == "table" and a[i][1] and rep(a[i]) or a[i] end
    return o
  end
  local A, B = rep(la), rep(ra)
  if count ~= 1 then return nil end
  local ok1, L = pcall(P.fromAst, A)
  local ok2, R = pcall(P.fromAst, B)
  local ok3, Ep = pcall(P.fromAst, found)
  if not (ok1 and ok2 and ok3) then return nil end
  local v
  for _, p in ipairs({ L, R, Ep }) do
    for _, x in ipairs(P.vars(p)) do if x ~= "Q" then if v and v ~= x then return nil end v = x end end
  end
  if not v or P.degree(P.sub(L, R), "Q") ~= 1 or P.degree(Ep, v) ~= 1 or P.degree(P.sub(L, R), v) > 1 then return nil end
  return { L = L, R = R, Ep = Ep, Et = fmt.poly(Ep), var = v }
end

C.add {
  id = "absEqVar", verbs = { "Solve" }, group = G, name = "Absolute value equation (letter on both sides)", example = "|2x-1|=x+4",
  form = { fill = I.one("eq"), fields = { { k = "eq", label = "Equation", kind = "expr", hint = "like abs(2x-1)=x+4" } }, build = function(v) return v.eq end },
  formula = { "|A| = B  ->  A = B or A = -B", "Check every answer: B can't be negative" },
  teach = { spot = "Absolute value bars, and the letter is also outside the bars.",
    plan = { "Get the |...| part alone.", "Split: inside = other side, or inside = -(other side).", "Solve both.", "Check both in the original. Throw out any that don't work." },
    warn = { "Put the other side in parentheses when you make it negative: -(x + 4) = -x - 4." } },
  detect = function(ctx)
    if #ctx.aeqs ~= 1 or I.count(ctx) ~= 1 then return nil end
    local e = ctx.aeqs[1]
    if C.absForm(e.la, e.ra) then return nil end
    if absGeneral(e.la, e.ra) then return 100 end
  end,
  solve = function(ctx)
    local e = ctx.aeqs[1]
    local a = absGeneral(e.la, e.ra)
    local v = a.var
    local st = C.steps()
    local E = "|" .. a.Et .. "|"
    C.sec(st, "Get " .. E .. " alone")
    local n = #st + 1
    C.step(st, "Start", fmt.eq(a.L, a.R))
    local _, R = C.isolate(a.L, a.R, "Q", st)
    C.unQ(st, n, a.Et)
    local Rt = fmt.poly(R)
    local negR = P.neg(R)
    C.step(st, "Split", a.Et .. " = " .. Rt .. " or " .. a.Et .. " = " .. (P.nterms(R) > 1 and ("-(" .. Rt .. ")") or fmt.poly(negR)),
      "The inside equals the other side, or the opposite of it.")
    local vals = {}
    for i, side in ipairs({ R, negR }) do
      C.sec(st, "Case " .. i .. ": " .. a.Et .. " = " .. fmt.poly(side))
      C.step(st, "Set up", a.Et .. " = " .. fmt.poly(side))
      local tmp = {}
      local ok, _, R3, how = pcall(C.isolate, a.Ep, side, v, tmp)
      for _, s2 in ipairs(tmp) do st[#st + 1] = s2 end
      if ok and not how then vals[#vals + 1] = P.constVal(R3) end
      if ok and how == "none" then C.step(st, "No answer here", "no value works") end
      if ok and how == "all" then
        -- true for every x where the other side isn't negative
        local k = P.coef(R, { [v] = 1 })
        local b = P.coef(R, {})
        if F.isZero(k) then
          C.step(st, "Always true", "0 = 0")
          return C.one("Absolute value equation", nil, F.neg(b) and "No solution" or "All real numbers", st)
        end
        local x0 = -b / k
        local ans = v .. " " .. (F.neg(k) and "\226\137\164" or "\226\137\165") .. " " .. tostring(x0)
        C.step(st, "Always true here", ans, "Both sides match for every " .. v .. ", as long as " .. Rt .. " isn't negative (an absolute value can't be).").key = true
        local r = C.one("Absolute value equation", nil, ans, st)
        r.ineq = true
        return r
      end
    end
    C.sec(st, "Check")
    local good, seen = {}, {}
    for _, x in ipairs(vals) do
      if not seen[tostring(x)] then
        seen[tostring(x)] = true
        local l, r = P.evalAst(e.la, { [v] = F.num(x) }), P.evalAst(e.ra, { [v] = F.num(x) })
        if math.abs(l - r) < 1e-9 then good[#good + 1] = v .. " = " .. tostring(x); C.check(st, e.la, e.ra, v, x)
        else
          local s3 = C.step(st, "Extraneous " .. v .. " = " .. tostring(x), "doesn't check", "Putting it back in makes the sides different, so cross it out.")
          s3.check = "bad"
        end
      end
    end
    return C.one("Absolute value equation", nil, #good == 0 and "No solution" or table.concat(good, " or "), st)
  end,
}

C.add {
  id = "literal", verbs = { "Solve" }, group = G, name = "Solve for a letter", example = "solve for h A=1/2bh",
  form = { fill = I.all(I.one("eq"), I.solvefor), fields = { { k = "eq", label = "Equation", kind = "expr", hint = "like A=1/2bh" }, { k = "v", label = "Solve for", kind = "expr", hint = "one letter, like h" } },
    build = function(v) return "solve for " .. v.v .. " " .. v.eq end },
  formula = { "Treat the other letters like numbers" },
  teach = { spot = "A formula with several letters, and you need one letter by itself.",
    plan = { "Move every term without that letter to the other side.", "If the letter is in more than one term, factor it out.", "Divide by what is multiplied by the letter." } },
  detect = function(ctx)
    local e = oneEq(ctx)
    local v = ctx.solvefor
    if not e or not v or #I.eqVars(e) < 2 then return nil end
    local found = false
    for _, x in ipairs(I.eqVars(e)) do if x == v then found = true end end
    if not found or P.degree(I.side0(e), v) ~= 1 then return nil end
    if v == "y" and I.linearIn(I.side0(e), { "x", "y" }) then return nil end -- slope-intercept form handles it
    return 100
  end,
  solve = function(ctx)
    local e, v = ctx.eqs[1], ctx.solvefor
    local st = C.steps()
    local L, R = C.prepEq(e, st)
    local tmp = {}
    local ok, _, R2, how = pcall(C.isolate, L, R, v, tmp)
    for _, s in ipairs(tmp) do if ok then st[#st + 1] = s end end
    if ok then return C.one("Solve for " .. v, nil, finish(v, how, R2), st) end
    -- the coefficient of v has letters: clear fractions/signs, then divide by it
    if P.isZero(P.split(L, v)) then
      L, R = R, L
      C.step(st, "Swap sides", fmt.eq(L, R), "Put the side with " .. v .. " on the left.")
    end
    local Rv = P.split(R, v)
    if not P.isZero(Rv) then
      L, R = P.sub(L, Rv), P.sub(R, Rv)
      C.step(st, "Move " .. v .. " terms left", fmt.eq(L, R), "Get every term with " .. v .. " on the left side.")
    end
    local _, Lo = P.split(L, v)
    if not P.isZero(Lo) then
      L, R = P.sub(L, Lo), P.sub(R, Lo)
      C.step(st, "Move other terms right", fmt.eq(L, R), "Terms without " .. v .. " go to the right side (change their signs).")
    end
    local coef = P.subst(L, v, P.const(1))
    if P.degree(L, v) ~= 1 or P.nterms(L) ~= P.nterms(coef) then error("can't isolate " .. v, 0) end
    if P.nterms(coef) == 1 then
      local c = P.lead(coef).c
      local mult = F.new(c.d) * (F.neg(c) and -1 or 1)
      if not F.isOne(mult) then
        L, R, coef = P.scale(L, mult), P.scale(R, mult), P.scale(coef, mult)
        C.step(st, "Multiply by " .. tostring(mult), fmt.eq(L, R), "Clear the fraction by multiplying both sides by " .. tostring(mult) .. ".").change = "*" .. fmt.paren(mult)
      end
    end
    local function grp(p) return P.nterms(p) > 1 and ("(" .. fmt.poly(p) .. ")") or fmt.poly(p) end
    local ans = v .. " = " .. grp(R) .. "/" .. grp(coef)
    if P.nterms(coef) > 1 then C.step(st, "Factor out " .. v, grp(coef) .. v .. " = " .. fmt.poly(R), v .. " is in more than one term, so pull it out.") end
    C.step(st, "Divide by " .. grp(coef), ans, v .. " is multiplied by " .. grp(coef) .. ", so divide both sides by it.").change = "/" .. grp(coef)
    return C.one("Solve for " .. v, nil, ans, st)
  end,
}

return true
