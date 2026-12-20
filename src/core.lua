-- Solver registry and the step helpers every solver shares.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = { solvers = {}, groups = {}, VERSION = "3.1.0" }

-- Subjects on the home screen: name, accent color, groups. A group is: digit key, name, accent color.
-- C.groups stays one flat list (and name lookup) over every subject; group.subject is its subject's index.
local SUBJECTS = {
  { name = "Math", color = { 78, 161, 255 }, groups = {
    { key = "1", name = "Lines", color = { 78, 161, 255 } },
    { key = "2", name = "Equations", color = { 76, 208, 138 } },
    { key = "3", name = "Inequalities", color = { 60, 198, 198 } },
    { key = "4", name = "Systems", color = { 255, 159, 67 } },
    { key = "5", name = "Quadratics", color = { 183, 132, 247 } },
    { key = "6", name = "Polynomials", color = { 255, 111, 174 } },
    { key = "7", name = "Rational", color = { 245, 197, 66 } },
    { key = "8", name = "Exponents & radicals", color = { 255, 107, 107 } },
    { key = "9", name = "Functions", color = { 163, 214, 92 } },
    { key = "0", name = "Statistics", color = { 120, 200, 230 } },
    { key = "", name = "Word problems", color = { 217, 179, 140 } }, -- menu only
  } },
  { name = "Science", color = { 76, 208, 138 }, groups = {
    { key = "1", name = "Chem", color = { 76, 208, 138 } },
    { key = "2", name = "Bio", color = { 163, 214, 92 } },
    { key = "3", name = "Physics", color = { 60, 198, 198 } },
  } },
  { name = "Earth", color = { 255, 159, 67 }, groups = {} },
  { name = "Computer", color = { 183, 132, 247 }, groups = {} },
  { name = "Notes", color = { 245, 197, 66 }, groups = {} }, -- drawn by screens.notes_home
}
C.subjects = SUBJECTS
for si, sub in ipairs(SUBJECTS) do
  for _, g in ipairs(sub.groups) do
    g.list, g.subject = {}, si
    C.groups[#C.groups + 1] = g
    C.groups[g.name] = g
  end
end

-- Register a solver:
-- { id, group, name, detect(ctx) -> score|nil, solve(ctx) -> result,
--   form? = { fields = { {k, label, kind = "num"|"expr"|"sign"|"choice", options?, hint?} }, build(v) -> text },
--   formula? = { "rule", ... }, teach? = { spot = "...", plan = { "...", ... } } }
-- result = { title, key?, variants = { { label, answer, steps } }, default?, hinted?, graph?, formula? }
-- step = { label, math, why?, change?, section?, key?, check? = "ok"|"bad", calc?, detail? }
-- detail = true: small arithmetic (long division rounds, multiply-add); hidden unless "Arithmetic steps: Show".
function C.add(s)
  local g = C.groups[s.group]
  if not g then error("unknown group " .. tostring(s.group)) end
  C.solvers[#C.solvers + 1] = s
  g.list[#g.list + 1] = s
  -- also = { "group", ... }: listed in more groups (s.group stays its home)
  for _, n in ipairs(s.also or {}) do
    if not C.groups[n] then error("unknown group " .. tostring(n)) end
    table.insert(C.groups[n].list, s)
  end
end

-- Reference card (a look-up, not a solver): { id, group, name, body }. Body is note text
-- (# headings, - lists, **bold**, [label](solvr:id) links). Cards sit in their group's list
-- and open in the notes reader, read-only.
C.cards = {}
function C.card(c)
  local g = C.groups[c.group]
  if not g then error("unknown group " .. tostring(c.group)) end
  c.card, c.t, c.b = true, c.name, c.body
  C.cards[#C.cards + 1] = c
  g.list[#g.list + 1] = c
end
function C.cardById(id) for _, c in ipairs(C.cards) do if c.id == id then return c end end end

function C.groupOf(s) return C.groups[s.group] end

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
-- recent (optional): id -> weight; recently used solvers rank higher in a pick list.
function C.choose(ctx, recent)
  if ctx.unsupported then return {} end -- the CAS fallback answers these
  local l = C.candidates(ctx)
  if #l == 0 then return {} end
  if #l == 1 or (l[1].score >= 100 and l[2].score < l[1].score) then return { auto = l[1].s } end
  if recent then
    for _, c in ipairs(l) do c.rank = c.score + math.min(20, recent[c.s.id] or 0) end
    table.sort(l, function(a, b)
      if a.rank ~= b.rank then return a.rank > b.rank end
      return a.i < b.i
    end)
  end
  local out = {}
  for i = 1, math.min(#l, 6) do out[i] = l[i].s end
  return { list = out }
end

---------------------------------------------------------------- step helpers
function C.steps() return {} end
-- Add a step; returns it so callers can set change/key/check/calc.
function C.step(st, label, math, why)
  local s = { label, math, why = why }
  if st._sec then s.section, st._sec = st._sec, nil end
  st[#st + 1] = s
  return s
end
-- Start a headed section at the next step.
function C.sec(st, title) st._sec = title end
-- Copy a step with a new label (keeps why/change/etc).
function C.relabel(s, label)
  local o = {}
  for k, v in pairs(s) do o[k] = v end
  o[1] = label
  return o
end

-- Distribute / combine like terms on an equation as typed. Returns L, R polys.
function C.prepEq(e, st)
  if P.hasGroups(e.la) or P.hasGroups(e.ra) then
    C.step(st, "Distribute", fmt.terms(P.rawTerms(e.la)) .. " = " .. fmt.terms(P.rawTerms(e.ra)),
      "Multiply the number outside by each term inside the parentheses.")
  end
  local rawL, rawR = fmt.terms(P.rawTerms(e.la)), fmt.terms(P.rawTerms(e.ra))
  if rawL ~= fmt.poly(e.L) or rawR ~= fmt.poly(e.R) then
    C.step(st, "Combine like terms", fmt.eq(e.L, e.R), "Add up terms with the same letter part on each side.")
  end
  return e.L, e.R
end

local function moveLabel(t)
  if F.neg(t.c) then return "Add " .. fmt.terms({ { c = -t.c, v = t.v } }), "+" .. fmt.terms({ { c = -t.c, v = t.v } }) end
  return "Subtract " .. fmt.terms({ t }), "-" .. fmt.terms({ t })
end
C.moveLabel = moveLabel

-- Solve a linear equation L = R for var, adding steps. Returns L, R with L = var.
-- Raises an error when var's coefficient is not a number or var cancels out.
function C.isolate(L, R, var, st)
  if P.isZero(P.split(L, var)) and not P.isZero(P.split(R, var)) then
    L, R = R, L
    C.step(st, "Swap sides", fmt.eq(L, R), "Flip the sides so " .. var .. " is on the left. Both sides are still equal.")
  end
  -- var terms to the left
  local Rv = P.split(R, var)
  if not P.isZero(Rv) then
    for _, t in ipairs(P.sorted(Rv)) do
      local tp = P.term(t.c, t.v)
      L, R = P.sub(L, tp), P.sub(R, tp)
      local lbl, ch = moveLabel(t)
      C.step(st, lbl, fmt.eq(L, R), lbl .. " on both sides to get all the " .. var .. " terms on the left.").change = ch
    end
  end
  -- everything else to the right
  local _, Lo = P.split(L, var)
  for _, t in ipairs(P.sorted(Lo)) do
    local tp = P.term(t.c, t.v)
    L, R = P.sub(L, tp), P.sub(R, tp)
    local lbl, ch = moveLabel(t)
    C.step(st, lbl, fmt.eq(L, R), lbl .. " on both sides so " .. var .. " is left by itself.").change = ch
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
    local lbl, ch, why
    if F.eqn(a, -1) then lbl, ch, why = "Divide by -1", "/(-1)", "Divide both sides by -1 to make " .. var .. " positive."
    elseif not F.isInt(a) then
      local r = F.new(1) / a
      lbl, ch = "Multiply by " .. tostring(r), "*" .. fmt.paren(r)
      why = "Multiply both sides by " .. tostring(r) .. " (the flip of " .. tostring(a) .. ") to get " .. var .. " alone."
    else
      lbl, ch = "Divide by " .. tostring(a), "/" .. fmt.paren(a)
      why = var .. " is multiplied by " .. tostring(a) .. ", so divide both sides by " .. tostring(a) .. "."
    end
    C.step(st, lbl, fmt.eq(L, R), why).change = ch
  end
  return L, R
end

-- Replace a variable in an AST with a number (negatives and fractions in parentheses).
function C.subAst(a, var, val)
  if a[1] == "var" and a[2] == var then
    local n = { "num", val }
    if F.neg(val) or not F.isInt(val) then return { "paren", n } end
    return n
  end
  if a[1] == "num" or a[1] == "var" then return a end
  local o = { a[1] }
  for i = 2, #a do o[i] = type(a[i]) == "table" and a[i][1] and C.subAst(a[i], var, val) or a[i] end
  return o
end

local function exactOrFloat(a)
  local ok, p = pcall(P.fromAst, a)
  if ok then
    local c = P.constVal(p)
    if c then return F.num(c), tostring(c) end
  end
  local ok2, v = pcall(P.evalAst, a, {})
  if ok2 and v == v then
    local s = F.round(v)
    return v, s
  end
  return nil, "?"
end

-- "Check" step: put var = val into the equation la = ra. Returns true when it works.
function C.check(st, la, ra, var, val)
  local L, R = C.subAst(la, var, val), C.subAst(ra, var, val)
  local lv, ls = exactOrFloat(L)
  local rv, rs = exactOrFloat(R)
  local good = lv and rv and math.abs(lv - rv) < 1e-9 * math.max(1, math.abs(lv))
  local s = C.step(st, "Check " .. var .. " = " .. tostring(val), P.astText(L) .. " = " .. P.astText(R),
    good and ("Put " .. var .. " = " .. tostring(val) .. " back in: both sides are " .. ls .. ". It works.")
      or ("Put " .. var .. " = " .. tostring(val) .. " back in: " .. ls .. " is not " .. rs .. ", so this answer doesn't work."))
  s.check = good and "ok" or "bad"
  return good
end

-- Equation/inequality sides with one |E|: k|E| + c = d form, written with Q for |E|.
-- Returns { L = poly in Q, R = const poly, E = ast, Et = text, Ep = poly } or nil.
function C.absForm(la, ra)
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
  local okA, L = pcall(P.fromAst, A)
  local okB, R = pcall(P.fromAst, B)
  local okE, Ep = pcall(P.fromAst, found)
  if not (okA and okB and okE) then return nil end
  if P.isZero(P.split(L, "Q")) then L, R = R, L end
  if #P.vars(R) > 0 or P.degree(L, "Q") ~= 1 then return nil end
  for _, v in ipairs(P.vars(L)) do if v ~= "Q" then return nil end end
  local vars = P.vars(Ep)
  if #vars ~= 1 or vars[1] == "Q" or P.degree(Ep) ~= 1 then return nil end
  return { L = L, R = R, E = found, Ep = Ep, Et = fmt.poly(Ep), var = vars[1] }
end

-- Replace Q with |E| in step text added since index n.
function C.unQ(st, n, Et)
  for i = n, #st do
    st[i][2] = st[i][2]:gsub("(%d?)Q", function(k) return (k ~= "" and k or "") .. "|" .. Et .. "|" end)
    if st[i][1] then st[i][1] = st[i][1]:gsub("Q", "|" .. Et .. "|") end
    if st[i].why then st[i].why = st[i].why:gsub("Q", "|" .. Et .. "|") end
    if st[i].change then st[i].change = st[i].change:gsub("Q", "|" .. Et .. "|") end
  end
end

-- Interval text for a piece {lo, hi, loIn, hiIn} (nil = infinite).
function C.interval(p)
  local lo = p[1] and tostring(p[1]) or "-inf"
  local hi = p[2] and tostring(p[2]) or "inf"
  return ((p[1] and p[3]) and "[" or "(") .. lo .. ", " .. hi .. ((p[2] and p[4]) and "]" or ")")
end

-- Graph data for intervals.
function C.numline(pieces)
  local out = {}
  for _, p in ipairs(pieces) do
    out[#out + 1] = { p[1] and F.num(p[1]) or -math.huge, p[2] and F.num(p[2]) or math.huge, p[3], p[4] }
  end
  return { numline = { pieces = out } }
end

-- Result with a single variant.
function C.one(title, key, answer, st)
  return { title = title, key = key, variants = { { label = "", answer = answer, steps = st } } }
end

return C
