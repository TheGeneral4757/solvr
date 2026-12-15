-- Lines: slope, line forms, parallel/perpendicular, intercepts.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Lines"

local ZERO, ONE = F.new(0), F.new(1)

---------------------------------------------------------------- helpers
-- One equation linear in x and/or y: returns a, b, c with a*x + b*y + c = 0.
local function lineOf(e)
  local p = I.side0(e)
  if not I.linearIn(p, { "x", "y" }) or P.isZero(p) then return nil end
  local a, b = P.coef(p, { x = 1 }), P.coef(p, { y = 1 })
  if F.isZero(a) and F.isZero(b) then return nil end
  return a, b, P.coef(p, {})
end

local LINEY = { "slope", "line", "par", "perp", "si", "std", "ps", "int", "xint", "yint" }
local function oneLine(ctx)
  if #ctx.eqs ~= 1 or #ctx.exprs > 0 then return nil end
  local hasY = false
  for _, v in ipairs(I.eqVars(ctx.eqs[1])) do if v == "y" then hasY = true end end
  if not hasY then -- "2x+5=17" is an equation, not a line, unless the problem says line-ish words
    local any = false
    for _, k in ipairs(LINEY) do if ctx.hints[k] then any = true end end
    if not any then return nil end
  end
  return lineOf(ctx.eqs[1])
end

local function slopeSteps(p1, p2, st)
  C.step(st, "Slope formula", "m = (y2 - y1)/(x2 - x1)")
  C.step(st, "Substitute", "m = (" .. tostring(p2.y) .. " - " .. fmt.paren(p1.y) .. ")/(" ..
    tostring(p2.x) .. " - " .. fmt.paren(p1.x) .. ")")
  local dy, dx = p2.y - p1.y, p2.x - p1.x
  if F.isZero(dx) then
    C.step(st, "Simplify", "m = " .. tostring(dy) .. "/0  (undefined)")
    return nil
  end
  local m = dy / dx
  local raw = tostring(dy) .. "/" .. tostring(dx)
  if F.isInt(dy) and F.isInt(dx) and raw ~= tostring(m) then
    C.step(st, "Simplify", "m = " .. raw .. " = " .. tostring(m))
  else
    C.step(st, "Simplify", "m = " .. tostring(m))
  end
  return m
end

local function pointSlopeText(m, p)
  local left = fmt.minus("y", p.y)
  local right
  if F.isZero(m) then right = "0"
  elseif F.isZero(p.x) then right = fmt.coef(m) .. "x"
  else right = fmt.coef(m) .. "(" .. fmt.minus("x", p.x) .. ")" end
  return left .. " = " .. right
end

local function siPoly(m, b) return P.add(P.scale(P.var("x"), m), P.const(b)) end
local function siText(m, b) return "y = " .. fmt.poly(siPoly(m, b)) end

-- Point-slope -> slope-intercept steps. Returns b.
local function psToSI(m, p, st)
  C.step(st, "Point-slope", pointSlopeText(m, p))
  local rhs = P.sub(P.scale(P.var("x"), m), P.const(m * p.x))
  if not F.isZero(m) and not F.isZero(p.x) then
    C.step(st, "Distribute", fmt.minus("y", p.y) .. " = " .. fmt.poly(rhs))
  end
  local b = m * (-p.x) + p.y
  if not F.isZero(p.y) then
    local lbl = F.neg(p.y) and ("Subtract " .. tostring(-p.y)) or ("Add " .. tostring(p.y))
    C.step(st, lbl, siText(m, b))
  end
  return b
end

local function copy(st)
  local o = {}
  for i, s in ipairs(st) do o[i] = s end
  return o
end

-- Standard form Ax + By = C steps starting from y = mx + b.
local function standardSteps(m, b, st)
  local A, B, Cc = -m, ONE, b
  if not F.isZero(m) then
    local t = { c = m, v = { x = 1 } }
    local lbl = F.neg(m) and ("Add " .. fmt.terms({ { c = -m, v = t.v } })) or ("Subtract " .. fmt.terms({ t }))
    C.step(st, lbl, fmt.poly(P.add(P.scale(P.var("x"), A), P.var("y"))) .. " = " .. tostring(Cc))
  end
  local lcd = 1
  for _, q in ipairs({ A, B, Cc }) do lcd = lcd * q.d / F.gcd(lcd, q.d) end
  local mult = F.new(lcd)
  if F.neg(A) or (F.isZero(A) and F.neg(B)) then mult = -mult end
  if not F.isOne(mult) then
    A, B, Cc = A * mult, B * mult, Cc * mult
    C.step(st, "Multiply by " .. tostring(mult), fmt.poly(P.add(P.scale(P.var("x"), A), P.scale(P.var("y"), B))) .. " = " .. tostring(Cc))
  end
  return fmt.poly(P.add(P.scale(P.var("x"), A), P.scale(P.var("y"), B))) .. " = " .. tostring(Cc)
end

-- Variants for a non-vertical line, steps so far in st, optional point for point-slope.
local function lineResult(ctx, title, m, b, st, p, psStepsLen)
  local vs = {}
  local si = { label = "Slope-intercept", answer = siText(m, b), steps = st }
  local stdSt = copy(st)
  local std = { label = "Standard", answer = standardSteps(m, b, stdSt), steps = stdSt }
  local dec = { label = "Decimal", answer = "y = " .. fmt.polyDec(siPoly(m, b)), steps = st }
  vs[#vs + 1] = si
  vs[#vs + 1] = std
  if p then
    local psSt = {}
    for i = 1, psStepsLen do psSt[i] = st[i] end
    vs[#vs + 1] = { label = "Point-slope", answer = pointSlopeText(m, p), steps = psSt }
  end
  if not (F.isInt(m) and F.isInt(b)) then vs[#vs + 1] = dec end
  local def = 1
  if ctx.hints.std then def = 2 elseif ctx.hints.ps and p then def = 3 end
  return { title = title, key = "m = " .. tostring(m), variants = vs, default = def }
end

local function vertical(title, x, st)
  C.step(st, "Vertical line", "x = " .. tostring(x))
  return C.one(title, "slope undefined", "x = " .. tostring(x), st)
end

-- Solve the given line for y with steps. Returns m, b (or nil, xconst for vertical).
local function solveForY(e, st)
  local L, R = C.prepEq(e, st)
  local a, b, c = lineOf({ L = L, R = R })
  if F.isZero(b) then return nil, -c / a end
  if fmt.poly(L) == "y" then return P.coef(R, { x = 1 }), P.coef(R, {}) end
  local _, R2 = C.isolate(L, R, "y", st)
  return P.coef(R2, { x = 1 }), P.coef(R2, {})
end

local function twoPts(ctx) return #ctx.points == 2 and #ctx.eqs == 0 and #ctx.exprs == 0 end
local h = function(ctx, k) return ctx.hints[k] end

---------------------------------------------------------------- solvers
C.add {
  id = "slope2", group = G, name = "Slope from 2 points",
  detect = function(ctx)
    if not twoPts(ctx) then return nil end
    return h(ctx, "slope") and 100 or 50
  end,
  solve = function(ctx)
    local p1, p2 = ctx.points[1], ctx.points[2]
    local st = C.steps()
    local m = slopeSteps(p1, p2, st)
    if not m then return C.one("Slope from 2 points", nil, "Undefined (vertical line)", st) end
    return C.one("Slope from 2 points", nil, "m = " .. tostring(m), st)
  end,
}

C.add {
  id = "line2", group = G, name = "Line through 2 points",
  detect = function(ctx)
    if not twoPts(ctx) then return nil end
    if (h(ctx, "line") and not h(ctx, "slope")) or h(ctx, "si") or h(ctx, "std") or h(ctx, "ps") then return 100 end
    return 50
  end,
  solve = function(ctx)
    local p1, p2 = ctx.points[1], ctx.points[2]
    local st = C.steps()
    local m = slopeSteps(p1, p2, st)
    local t = "Line through 2 points"
    if not m then return vertical(t, p1.x, st) end
    local n = #st + 1
    local b = psToSI(m, p1, st)
    return lineResult(ctx, t, m, b, st, p1, n)
  end,
}

C.add {
  id = "pointslope", group = G, name = "Line from slope + point",
  detect = function(ctx)
    if ctx.slope and #ctx.points == 1 and #ctx.eqs == 0 then return 100 end
  end,
  solve = function(ctx)
    local m, p = ctx.slope, ctx.points[1]
    local st = C.steps()
    C.step(st, "Given", "m = " .. tostring(m) .. ", point " .. fmt.point(p.x, p.y))
    local n = #st + 1
    local b = psToSI(m, p, st)
    return lineResult(ctx, "Line from slope + point", m, b, st, p, n)
  end,
}

C.add {
  id = "slopeEq", group = G, name = "Slope of a line (equation)",
  detect = function(ctx)
    if not oneLine(ctx) then return nil end
    if #ctx.points > 0 then return 20 end
    if h(ctx, "par") or h(ctx, "perp") then return 40 end
    return h(ctx, "slope") and 100 or 50
  end,
  solve = function(ctx)
    local st = C.steps()
    local m = solveForY(ctx.eqs[1], st)
    if not m then return C.one("Slope of a line", nil, "Undefined (vertical line)", st) end
    C.step(st, "Slope is the x coefficient", "m = " .. tostring(m))
    return C.one("Slope of a line", nil, "m = " .. tostring(m), st)
  end,
}

local function parPerpSlope(perp)
  return {
    id = perp and "perpSlope" or "parSlope", group = G,
    name = perp and "Perpendicular slope" or "Parallel slope",
    detect = function(ctx)
      if not oneLine(ctx) or #ctx.points > 0 then return nil end
      if h(ctx, perp and "perp" or "par") then return 110 end
    end,
    solve = function(ctx)
      local st = C.steps()
      local m = solveForY(ctx.eqs[1], st)
      local t = perp and "Perpendicular slope" or "Parallel slope"
      if not m then
        return C.one(t, nil, perp and "m = 0" or "Undefined (vertical line)", st)
      end
      C.step(st, "Given slope", "m = " .. tostring(m))
      if not perp then
        C.step(st, "Parallel: same slope", "m = " .. tostring(m))
        return C.one(t, nil, "m = " .. tostring(m), st)
      end
      if F.isZero(m) then
        C.step(st, "Perpendicular to flat", "undefined (vertical)")
        return C.one(t, nil, "Undefined (vertical line)", st)
      end
      local pm = F.new(-1) / m
      C.step(st, "Negative reciprocal", "m = -1/" .. fmt.paren(m) .. " = " .. tostring(pm))
      return C.one(t, nil, "m = " .. tostring(pm), st)
    end,
  }
end
C.add(parPerpSlope(false))
C.add(parPerpSlope(true))

local function parPerpLine(perp)
  local word = perp and "Perpendicular" or "Parallel"
  return {
    id = perp and "perpLine" or "parLine", group = G, name = word .. " line through a point",
    detect = function(ctx)
      if not oneLine(ctx) or #ctx.points ~= 1 then return nil end
      if h(ctx, perp and "perp" or "par") then return 100 end
      if h(ctx, perp and "par" or "perp") then return nil end
      return 50
    end,
    solve = function(ctx)
      local p = ctx.points[1]
      local st = C.steps()
      local t = word .. " line through " .. fmt.point(p.x, p.y)
      local m = solveForY(ctx.eqs[1], st)
      if not m then -- given line vertical
        if perp then
          C.step(st, "Perpendicular to vertical", "horizontal line")
          C.step(st, "Through the point", "y = " .. tostring(p.y))
          return C.one(t, "m = 0", "y = " .. tostring(p.y), st)
        end
        return vertical(t, p.x, st)
      end
      C.step(st, "Given slope", "m = " .. tostring(m))
      local nm = m
      if perp then
        if F.isZero(m) then
          C.step(st, "Perpendicular to flat", "vertical line")
          return vertical(t, p.x, st)
        end
        nm = F.new(-1) / m
        C.step(st, "Negative reciprocal", "m = -1/" .. fmt.paren(m) .. " = " .. tostring(nm))
      else
        C.step(st, "Parallel: same slope", "m = " .. tostring(nm))
      end
      local n = #st + 1
      local b = psToSI(nm, p, st)
      return lineResult(ctx, t, nm, b, st, p, n)
    end,
  }
end
C.add(parPerpLine(false))
C.add(parPerpLine(true))

C.add {
  id = "siForm", group = G, name = "Slope-intercept form (y = mx + b)",
  detect = function(ctx)
    if not oneLine(ctx) then return nil end
    if #ctx.points > 0 then return 20 end
    if h(ctx, "si") or ctx.solvefor == "y" then return 100 end
    if h(ctx, "std") or h(ctx, "slope") or h(ctx, "par") or h(ctx, "perp") then return 30 end
    return 50
  end,
  solve = function(ctx)
    local st = C.steps()
    local m, b = solveForY(ctx.eqs[1], st)
    local t = "Slope-intercept form"
    if not m then return C.one(t, "slope undefined", "x = " .. tostring(b), st) end
    local r = lineResult(ctx, t, m, b, st, nil, 0)
    r.default = 1
    return r
  end,
}

C.add {
  id = "stdForm", group = G, name = "Standard form (Ax + By = C)",
  detect = function(ctx)
    if not oneLine(ctx) or #ctx.points > 0 then return nil end
    return h(ctx, "std") and 100 or 30
  end,
  solve = function(ctx)
    local st = C.steps()
    local m, b = solveForY(ctx.eqs[1], st)
    local t = "Standard form"
    if not m then return C.one(t, "slope undefined", "x = " .. tostring(b), st) end
    local r = lineResult(ctx, t, m, b, st, nil, 0)
    r.default = 2
    return r
  end,
}

C.add {
  id = "intercepts", group = G, name = "x- and y-intercepts",
  detect = function(ctx)
    if not oneLine(ctx) or #ctx.points > 0 then return nil end
    if h(ctx, "int") or h(ctx, "xint") or h(ctx, "yint") then return 100 end
    return 30
  end,
  solve = function(ctx)
    local e = ctx.eqs[1]
    local st = C.steps()
    local L, R = C.prepEq(e, st)
    local out = {}
    for _, pair in ipairs({ { "x", "y" }, { "y", "x" } }) do
      local v, zero = pair[1], pair[2]
      local L2, R2 = P.subst(L, zero, P.const(0)), P.subst(R, zero, P.const(0))
      C.step(st, v .. "-intercept: let " .. zero .. " = 0", fmt.eq(L2, R2))
      local ok, l3, r3, how = pcall(C.isolate, L2, R2, v, st)
      if ok and l3 then
        local val = P.constVal(r3)
        local pt = v == "x" and fmt.point(val, ZERO) or fmt.point(ZERO, val)
        C.step(st, v .. "-intercept", pt)
        out[#out + 1] = v .. "-int " .. pt
      else
        out[#out + 1] = (how == "all") and (v .. "-int: every point") or (v .. "-int: none")
      end
    end
    return C.one("Intercepts", nil, table.concat(out, ", "), st)
  end,
}

return true
