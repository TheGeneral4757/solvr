-- Systems of two linear equations: substitution or elimination.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Systems"

local function sysVars(ctx)
  if #ctx.eqs ~= 2 or #ctx.points > 0 or #ctx.exprs > 0 then return nil end
  local s = {}
  for _, e in ipairs(ctx.eqs) do for _, v in ipairs(I.eqVars(e)) do s[v] = true end end
  local l = {}
  for v in pairs(s) do l[#l + 1] = v end
  table.sort(l)
  if #l ~= 2 then return nil end
  for _, e in ipairs(ctx.eqs) do
    if not I.linearIn(I.side0(e), l) or P.isZero(I.side0(e)) then return nil end
  end
  return l
end

-- Polynomial text with var replaced by a written value, e.g. 3x + (2x + 1).
local function fmtSub(p, var, val)
  local s = ""
  for i, t in ipairs(P.sorted(p)) do
    local neg = F.neg(t.c)
    local body
    if (t.v[var] or 0) > 0 then
      local a = F.abs(t.c)
      body = (F.isOne(a) and "" or tostring(a)) .. "(" .. val .. ")"
      local rest = {}
      for n, e in pairs(t.v) do if n ~= var then rest[n] = e end end
      body = body .. fmt.mono(rest)
    else
      body = fmt.terms({ { c = F.abs(t.c), v = t.v } })
    end
    if i == 1 then s = (neg and "-" or "") .. body else s = s .. (neg and " - " or " + ") .. body end
  end
  return s == "" and "0" or s
end

local function tagged(st, tag, list)
  for _, s in ipairs(list) do st[#st + 1] = C.relabel(s, tag .. s[1]) end
end

local function prep(ctx, st)
  local out = {}
  for i, e in ipairs(ctx.eqs) do
    local tmp = {}
    local L, R = C.prepEq(e, tmp)
    tagged(st, "(" .. i .. ") ", tmp)
    out[i] = { L = L, R = R }
  end
  return out
end

local function answer(vars, vals)
  return "(" .. tostring(vals[vars[1]]) .. ", " .. tostring(vals[vars[2]]) .. ")",
    vars[1] .. " = " .. tostring(vals[vars[1]]) .. ", " .. vars[2] .. " = " .. tostring(vals[vars[2]])
end

local function special(how)
  if how == "all" then return "Infinitely many solutions (same line)" end
  return "No solution (parallel lines)"
end

-- Already solved for a var? (one side is exactly the var, other side free of it)
local function solvedFor(e, vars)
  for _, v in ipairs(vars) do
    if fmt.poly(e.L) == v and P.degree(e.R, v) == 0 then return v, e.R end
    if fmt.poly(e.R) == v and P.degree(e.L, v) == 0 then return v, e.L end
  end
end

local function substitution(ctx, vars)
  local st = {}
  local eqs = prep(ctx, st)
  -- choose the equation/var to solve for
  local bi, bv, E
  for i, e in ipairs(eqs) do
    local v, rhs = solvedFor(e, vars)
    if v then bi, bv, E = i, v, rhs; break end
  end
  if not bi then
    local best
    for i, e in ipairs(eqs) do
      local p = P.sub(e.L, e.R)
      for _, v in ipairs(vars) do
        local c = F.abs(P.coef(p, { [v] = 1 }))
        if not F.isZero(c) then
          local score = F.isOne(c) and 0 or (F.isInt(c) and F.num(c) or 1000)
          if not best or score < best then best, bi, bv = score, i, v end
        end
      end
    end
    local tmp = {}
    C.sec(st, "Solve (" .. bi .. ") for " .. bv)
    local _, R = C.isolate(eqs[bi].L, eqs[bi].R, bv, tmp)
    tagged(st, "(" .. bi .. ") ", tmp)
    E = R
  end
  local oi = 3 - bi
  local o = eqs[oi]
  local u = bv == vars[1] and vars[2] or vars[1]
  local et = fmt.poly(E)
  C.sec(st, "Substitute")
  C.step(st, "Substitute into (" .. oi .. ")", fmtSub(o.L, bv, et) .. " = " .. fmtSub(o.R, bv, et),
    bv .. " = " .. et .. ", so replace " .. bv .. " in equation (" .. oi .. ") with (" .. et .. "). Now there is only one letter.")
  local L2, R2 = P.subst(o.L, bv, E), P.subst(o.R, bv, E)
  C.step(st, "Simplify", fmt.eq(L2, R2), "Distribute and combine like terms.")
  local _, R3, how = C.isolate(L2, R2, u, st)
  if how then
    C.step(st, how == "all" and "Always true" or "Never true", how == "all" and "0 = 0" or "contradiction")
    return { answer = special(how), steps = st }
  end
  local uval = P.constVal(R3)
  st[#st].key = true
  C.sec(st, "Find " .. bv)
  C.step(st, "Back-substitute", bv .. " = " .. fmtSub(E, u, tostring(uval)), "Put " .. u .. " = " .. tostring(uval) .. " into " .. bv .. " = " .. et .. ".")
  local vval = P.constVal(P.subst(E, u, P.const(uval)))
  C.step(st, "Simplify", bv .. " = " .. tostring(vval)).key = true
  local vals = { [u] = uval, [bv] = vval }
  local a, k = answer(vars, vals)
  return { answer = a, key = k, steps = st }
end

local function stdText(a, b, c, vars)
  return fmt.poly(P.add(P.scale(P.var(vars[1]), a), P.scale(P.var(vars[2]), b))) .. " = " .. tostring(c)
end

local function elimination(ctx, vars)
  local st = {}
  local eqs = prep(ctx, st)
  local rows = {}
  for i, e in ipairs(eqs) do
    local p = P.sub(e.L, e.R)
    local r = { a = P.coef(p, { [vars[1]] = 1 }), b = P.coef(p, { [vars[2]] = 1 }), c = -P.coef(p, {}) }
    -- clear fractions so multipliers stay whole
    local lcd = r.a.d * r.b.d / F.gcd(r.a.d, r.b.d)
    lcd = lcd * r.c.d / F.gcd(lcd, r.c.d)
    local text = stdText(r.a, r.b, r.c, vars)
    if i == 1 then C.sec(st, "Line them up") end
    if text ~= fmt.eq(e.L, e.R) then C.step(st, "(" .. i .. ") Standard form", text, "Write it as ax + by = c so the letters line up.") end
    if lcd ~= 1 then
      r.a, r.b, r.c = r.a * lcd, r.b * lcd, r.c * lcd
      C.step(st, "(" .. i .. ") Multiply by " .. lcd, stdText(r.a, r.b, r.c, vars))
    end
    rows[i] = r
  end
  -- eliminate the var needing the smallest multipliers
  local best
  for k, key in ipairs({ "a", "b" }) do
    local x1, x2 = rows[1][key], rows[2][key]
    if not F.isZero(x1) and not F.isZero(x2) then
      local n1, n2 = math.abs(x1.n), math.abs(x2.n)
      local l = n1 * n2 / F.gcd(n1, n2)
      local cost = l / n1 + l / n2
      if not best or cost < best.cost then best = { cost = cost, key = key, idx = k, m1 = l / n1, m2 = l / n2 } end
    end
  end
  if not best then error("can't eliminate", 0) end
  local r1, r2 = rows[1], rows[2]
  local function mul(r, m, i)
    if m == 1 then return r end
    local n = { a = r.a * m, b = r.b * m, c = r.c * m }
    C.step(st, "Multiply (" .. i .. ") by " .. m, stdText(n.a, n.b, n.c, vars), "Make the " .. (best.key == "a" and vars[1] or vars[2]) .. " numbers match so they cancel.")
    return n
  end
  C.sec(st, "Eliminate " .. (best.key == "a" and vars[1] or vars[2]))
  r1, r2 = mul(r1, best.m1, 1), mul(r2, best.m2, 2)
  local same = F.neg(r1[best.key]) == F.neg(r2[best.key])
  local sum
  if same then sum = { a = r1.a - r2.a, b = r1.b - r2.b, c = r1.c - r2.c }
  else sum = { a = r1.a + r2.a, b = r1.b + r2.b, c = r1.c + r2.c } end
  C.step(st, same and "Subtract the equations" or "Add the equations", stdText(sum.a, sum.b, sum.c, vars),
    same and "The numbers have the same sign, so subtract to cancel them." or "The numbers have opposite signs, so add to cancel them.")
  local keep = best.key == "a" and vars[2] or vars[1]
  local gone = best.key == "a" and vars[1] or vars[2]
  local L = P.add(P.scale(P.var(vars[1]), sum.a), P.scale(P.var(vars[2]), sum.b))
  local _, R3, how = C.isolate(L, P.const(sum.c), keep, st)
  if how then
    C.step(st, how == "all" and "Always true" or "Never true", how == "all" and "0 = 0" or "0 = " .. tostring(sum.c))
    return { answer = special(how), steps = st }
  end
  local kval = P.constVal(R3)
  st[#st].key = true
  -- back into equation (1) as typed
  local e1 = eqs[1]
  C.sec(st, "Find " .. gone)
  C.step(st, "Substitute into (1)", fmtSub(e1.L, keep, tostring(kval)) .. " = " .. fmtSub(e1.R, keep, tostring(kval)), "Put " .. keep .. " = " .. tostring(kval) .. " back into equation (1).")
  local L4, R4 = P.subst(e1.L, keep, P.const(kval)), P.subst(e1.R, keep, P.const(kval))
  C.step(st, "Simplify", fmt.eq(L4, R4))
  local _, R5 = C.isolate(L4, R4, gone, st)
  st[#st].key = true
  local vals = { [keep] = kval, [gone] = P.constVal(R5) }
  local a, k = answer(vars, vals)
  return { answer = a, key = k, steps = st }
end

-- Both lines and the crossing point (x/y systems only).
local function graphOf(ctx, vars, s)
  if vars[1] ~= "x" or vars[2] ~= "y" then return nil end
  local g = { curves = {}, vlines = {}, points = {} }
  for _, e in ipairs(ctx.eqs) do
    local p = I.side0(e)
    local a, b, c = F.num(P.coef(p, { x = 1 })), F.num(P.coef(p, { y = 1 })), F.num(P.coef(p, {}))
    if b ~= 0 then g.curves[#g.curves + 1] = { f = function(x) return -(a * x + c) / b end }
    elseif a ~= 0 then g.vlines[#g.vlines + 1] = -c / a end
  end
  local x, y = (s.answer or ""):match("^%((%S+), (%S+)%)$")
  if x then
    local px, py = I.num(x), I.num(y)
    g.points[1] = { F.num(px), F.num(py) }
  end
  return g
end

C.add {
  id = "system", group = G, name = "System of 2 equations", example = "y=2x+1, 3x+y=11",
  form = { fields = { { k = "e1", label = "(1)", kind = "expr", hint = "like y=2x+1" }, { k = "e2", label = "(2)", kind = "expr", hint = "like 3x+y=11" } },
    build = function(v) return v.e1 .. ", " .. v.e2 end },
  formula = { "Substitution: solve one for a letter, plug into the other", "Elimination: add or subtract to cancel a letter" },
  teach = { spot = "Two equations with two letters: find the point that works in both.",
    plan = { "Pick a method: substitution if a letter is already alone, otherwise elimination.", "Get one equation with only one letter and solve it.", "Put that value back in to find the other letter.", "Write the answer as a point (x, y)." } },
  detect = function(ctx) return sysVars(ctx) and 100 or nil end,
  solve = function(ctx)
    local vars = sysVars(ctx)
    local s = substitution(ctx, vars)
    local e = elimination(ctx, vars)
    local useSub = false
    for _, eq in ipairs(ctx.eqs) do if solvedFor(eq, vars) then useSub = true end end
    if ctx.hints.subs then useSub = true elseif ctx.hints.elim then useSub = false end
    return {
      title = "System of equations",
      key = s.key,
      variants = {
        { label = "Substitution", answer = s.answer, steps = s.steps },
        { label = "Elimination", answer = e.answer, steps = e.steps },
      },
      default = useSub and 1 or 2,
      hinted = ctx.hints.subs or ctx.hints.elim,
      graph = graphOf(ctx, vars, s),
    }
  end,
}

return true
