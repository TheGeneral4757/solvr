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
  id = "linear1", group = G, name = "Solve a linear equation", example = "3(x-2)=x+4",
  form = { fields = { EQ }, build = function(v) return v.eq end },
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
  id = "absEq", group = G, name = "Absolute value equation", example = "|2x-3|=7",
  form = { fields = { { k = "eq", label = "Equation", kind = "expr", hint = "like abs(2x-3)=7" } }, build = function(v) return v.eq end },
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

C.add {
  id = "literal", group = G, name = "Solve for a letter", example = "solve for h A=1/2bh",
  form = { fields = { { k = "eq", label = "Equation", kind = "expr", hint = "like A=1/2bh" }, { k = "v", label = "Solve for", kind = "expr", hint = "one letter, like h" } },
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
