-- Solver registry and the step helpers every solver shares.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = { solvers = {}, groups = {} }

-- Register a solver: { id, group, name, detect(ctx) -> score|nil, solve(ctx) -> result }
-- result = { title, key?, variants = { { label, answer, steps = { {label, math} } } }, default? }
function C.add(s)
  C.solvers[#C.solvers + 1] = s
  local g = C.groups[s.group]
  if not g then
    g = { name = s.group, list = {} }
    C.groups[s.group] = g
    C.groups[#C.groups + 1] = g
  end
  g.list[#g.list + 1] = s
end

function C.byId(id)
  for _, s in ipairs(C.solvers) do if s.id == id then return s end end
end

-- Candidates sorted by score (ties keep registration order).
function C.candidates(ctx)
  local l = {}
  for i, s in ipairs(C.solvers) do
    local ok, sc = pcall(s.detect, ctx)
    if ok and sc and sc > 0 then l[#l + 1] = { s = s, score = sc, i = i } end
  end
  table.sort(l, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    return a.i < b.i
  end)
  return l
end

-- Either { auto = solver } or { list = {solvers} } or {} when nothing fits.
function C.choose(ctx)
  local l = C.candidates(ctx)
  if #l == 0 then return {} end
  if #l == 1 or (l[1].score >= 100 and l[2].score < l[1].score) then return { auto = l[1].s } end
  local out = {}
  for i = 1, math.min(#l, 6) do out[i] = l[i].s end
  return { list = out }
end

---------------------------------------------------------------- step helpers
function C.steps() return {} end
function C.step(st, label, math) st[#st + 1] = { label, math } end

-- Distribute / combine like terms on an equation as typed. Returns L, R polys.
function C.prepEq(e, st)
  if P.hasGroups(e.la) or P.hasGroups(e.ra) then
    C.step(st, "Distribute", fmt.terms(P.rawTerms(e.la)) .. " = " .. fmt.terms(P.rawTerms(e.ra)))
  end
  local rawL, rawR = fmt.terms(P.rawTerms(e.la)), fmt.terms(P.rawTerms(e.ra))
  if rawL ~= fmt.poly(e.L) or rawR ~= fmt.poly(e.R) then
    C.step(st, "Combine like terms", fmt.eq(e.L, e.R))
  end
  return e.L, e.R
end

local function moveLabel(t)
  if F.neg(t.c) then return "Add " .. fmt.terms({ { c = -t.c, v = t.v } }) end
  return "Subtract " .. fmt.terms({ t })
end

-- Solve a linear equation L = R for var, adding steps. Returns L, R with L = var.
-- Raises an error when var's coefficient is not a number or var cancels out.
function C.isolate(L, R, var, st)
  if P.isZero(P.split(L, var)) and not P.isZero(P.split(R, var)) then
    L, R = R, L
    C.step(st, "Swap sides", fmt.eq(L, R))
  end
  -- var terms to the left
  local Rv = P.split(R, var)
  if not P.isZero(Rv) then
    for _, t in ipairs(P.sorted(Rv)) do
      local tp = P.term(t.c, t.v)
      L, R = P.sub(L, tp), P.sub(R, tp)
      C.step(st, moveLabel(t), fmt.eq(L, R))
    end
  end
  -- everything else to the right
  local _, Lo = P.split(L, var)
  for _, t in ipairs(P.sorted(Lo)) do
    local tp = P.term(t.c, t.v)
    L, R = P.sub(L, tp), P.sub(R, tp)
    C.step(st, moveLabel(t), fmt.eq(L, R))
  end
  if P.isZero(L) then
    local c = P.constVal(R)
    if c and F.isZero(c) then return nil, nil, "all" end
    return nil, nil, "none"
  end
  local a = P.constVal(P.subst(L, var, P.const(1)))
  if not a or P.nterms(L) ~= 1 or P.degree(L, var) ~= 1 then error("can't isolate " .. var, 0) end
  if not F.isOne(a) then
    R = P.scale(R, F.new(1) / a)
    L = P.var(var)
    local lbl
    if F.eqn(a, -1) then lbl = "Divide by -1"
    elseif not F.isInt(a) then lbl = "Multiply by " .. tostring(F.new(1) / a)
    else lbl = "Divide by " .. tostring(a) end
    C.step(st, lbl, fmt.eq(L, R))
  end
  return L, R
end

-- Result with a single variant.
function C.one(title, key, answer, st)
  return { title = title, key = key, variants = { { label = "", answer = answer, steps = st } } }
end

return C
