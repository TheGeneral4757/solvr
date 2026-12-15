-- One-variable equations (linear, quadratic) and literal equations (solve for a letter).
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Equations"

local function oneEq(ctx)
  if #ctx.eqs ~= 1 or #ctx.points > 0 or #ctx.exprs > 0 then return nil end
  return ctx.eqs[1]
end

-- The single variable of an equation, or nil.
local function soleVar(e)
  local v = I.eqVars(e)
  if #v == 1 then return v[1] end
end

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

local function finish(var, how, R)
  if how == "all" then return "All real numbers" end
  if how == "none" then return "No solution" end
  return var .. " = " .. fmt.poly(R)
end

C.add {
  id = "linear1", group = G, name = "Solve a linear equation",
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
    if how == "all" then C.step(st, "Always true", "0 = 0") end
    if how == "none" then C.step(st, "Never true", "no value works") end
    return C.one("Linear equation in " .. v, nil, finish(v, how, R2), st)
  end,
}

C.add {
  id = "literal", group = G, name = "Solve for a letter",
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
      C.step(st, "Swap sides", fmt.eq(L, R))
    end
    local Rv = P.split(R, v)
    if not P.isZero(Rv) then
      L, R = P.sub(L, Rv), P.sub(R, Rv)
      C.step(st, "Move " .. v .. " terms left", fmt.eq(L, R))
    end
    local _, Lo = P.split(L, v)
    if not P.isZero(Lo) then
      L, R = P.sub(L, Lo), P.sub(R, Lo)
      C.step(st, "Move other terms right", fmt.eq(L, R))
    end
    local coef = P.subst(L, v, P.const(1))
    if P.degree(L, v) ~= 1 or P.nterms(L) ~= P.nterms(coef) then error("can't isolate " .. v, 0) end
    if P.nterms(coef) == 1 then
      local c = P.lead(coef).c
      local mult = F.new(c.d) * (F.neg(c) and -1 or 1)
      if not F.isOne(mult) then
        L, R, coef = P.scale(L, mult), P.scale(R, mult), P.scale(coef, mult)
        C.step(st, "Multiply by " .. tostring(mult), fmt.eq(L, R))
      end
    end
    local function grp(p) return P.nterms(p) > 1 and ("(" .. fmt.poly(p) .. ")") or fmt.poly(p) end
    local ans = v .. " = " .. grp(R) .. "/" .. grp(coef)
    if P.nterms(coef) > 1 then C.step(st, "Factor out " .. v, grp(coef) .. v .. " = " .. fmt.poly(R)) end
    C.step(st, "Divide by " .. grp(coef), ans)
    return C.one("Solve for " .. v, nil, ans, st)
  end,
}

-- (q*v - p) as text for a root p/q.
local function linFactor(v, r)
  local q, p = F.new(r.d), F.new(r.n)
  local lead = F.isOne(q) and v or (tostring(q) .. v)
  if F.isZero(p) then return lead end
  return "(" .. lead .. (F.neg(p) and " + " or " - ") .. tostring(F.abs(p)) .. ")"
end

C.add {
  id = "quadratic", group = G, name = "Solve a quadratic equation",
  detect = function(ctx)
    local e = oneEq(ctx)
    if not e then return nil end
    local v = soleVar(e)
    if not v or P.degree(I.side0(e), v) ~= 2 then return nil end
    return 90
  end,
  solve = function(ctx)
    local e = ctx.eqs[1]
    local v = soleVar(e)
    local st = C.steps()
    local L, R = C.prepEq(e, st)
    local p = P.sub(L, R)
    if not P.isZero(R) then C.step(st, "Set equal to 0", fmt.poly(p) .. " = 0") end
    local lcd = 1
    for _, t in pairs(p.t) do lcd = lcd * t.c.d / F.gcd(lcd, t.c.d) end
    local mult = F.new(lcd)
    if F.neg(P.coef(p, { [v] = 2 })) then mult = -mult end
    if not F.isOne(mult) then
      p = P.scale(p, mult)
      C.step(st, "Multiply by " .. tostring(mult), fmt.poly(p) .. " = 0")
    end
    local a, b, c = P.coef(p, { [v] = 2 }).n, P.coef(p, { [v] = 1 }).n, P.coef(p, {}).n
    local disc = b * b - 4 * a * c
    local s = isqrt(disc)
    local title = "Quadratic equation in " .. v
    if s then
      local r1, r2 = F.new(-b - s, 2 * a), F.new(-b + s, 2 * a)
      local f1, f2 = linFactor(v, r1), linFactor(v, r2)
      local k = F.new(a) / (F.new(r1.d) * F.new(r2.d))
      local kt = fmt.coef(k)
      if r1 == r2 then
        C.step(st, "Factor", kt .. f1 .. "^2 = 0")
        C.step(st, "Zero product property", (f1:gsub("^%((.*)%)$", "%1")) .. " = 0")
        C.step(st, "Solve", v .. " = " .. tostring(r1))
        return C.one(title, nil, v .. " = " .. tostring(r1), st)
      end
      C.step(st, "Factor", kt .. f1 .. f2 .. " = 0")
      C.step(st, "Zero product property", (f1:gsub("^%((.*)%)$", "%1")) .. " = 0 or " .. (f2:gsub("^%((.*)%)$", "%1")) .. " = 0")
      local ans = v .. " = " .. tostring(r1) .. " or " .. v .. " = " .. tostring(r2)
      C.step(st, "Solve each", ans)
      return C.one(title, nil, ans, st)
    end
    if b == 0 then -- square root property: v^2 = k
      local k = F.new(-c, a)
      C.step(st, "Isolate " .. v .. "^2", v .. "^2 = " .. tostring(k))
      if F.neg(k) then
        C.step(st, "Square can't be negative", "no real solutions")
        return C.one(title, nil, "No real solutions", st)
      end
      if F.isInt(k) then
        local m, r = splitRoot(k.n)
        C.step(st, "Square root both sides", v .. " = " .. fmt.PM .. fmt.SQRT .. k.n)
        local ans = v .. " = " .. fmt.PM .. (r == 1 and tostring(m) or ((m == 1 and "" or tostring(m)) .. fmt.SQRT .. r))
        if m > 1 then C.step(st, "Simplify the root", ans) end
        if r > 1 then C.step(st, "Decimals", string.format("%s %s %s%.4g", v, fmt.APPROX, fmt.PM, math.sqrt(k.n))) end
        return C.one(title, nil, ans, st)
      end
    end
    local function n(x) return x < 0 and ("(" .. x .. ")") or tostring(x) end
    C.step(st, "Quadratic formula", v .. " = (-b " .. fmt.PM .. " " .. fmt.SQRT .. "(b^2 - 4ac))/(2a)")
    C.step(st, "a = " .. a .. ", b = " .. b .. ", c = " .. c,
      v .. " = (" .. (b == 0 and "0" or ("-" .. n(b))) .. " " .. fmt.PM .. " " .. fmt.SQRT .. "(" .. n(b) .. "^2 - 4(" .. a .. ")(" .. n(c) .. ")))/(2(" .. a .. "))")
    C.step(st, "Simplify", v .. " = (" .. (-b) .. " " .. fmt.PM .. " " .. fmt.SQRT .. n(disc) .. ")/" .. (2 * a))
    if disc < 0 then
      C.step(st, "Negative under " .. fmt.SQRT, "no real solutions")
      return C.one(title, "discriminant = " .. disc, "No real solutions", st)
    end
    local k, r = splitRoot(disc)
    local g = F.gcd(F.gcd(b, k), 2 * a)
    local nb, nk, den = -b / g, k / g, 2 * a / g
    local rad = (nk == 1 and "" or tostring(nk)) .. fmt.SQRT .. r
    local top = (nb == 0) and ((den == 1 and "" or "") .. rad) or (nb .. " " .. fmt.PM .. " " .. rad)
    local ans
    if den == 1 then ans = v .. " = " .. (nb == 0 and (fmt.PM .. rad) or top)
    elseif nb == 0 then ans = v .. " = " .. fmt.PM .. rad .. "/" .. den
    else ans = v .. " = (" .. top .. ")/" .. den end
    if k > 1 or g > 1 then C.step(st, "Simplify the root", ans) end
    local x1 = (-b + math.sqrt(disc)) / (2 * a)
    local x2 = (-b - math.sqrt(disc)) / (2 * a)
    C.step(st, "Decimals", string.format("%s %s %.4g or %.4g", v, fmt.APPROX, x1, x2))
    return C.one(title, "discriminant = " .. disc, ans, st)
  end,
}

return true
