-- Inequalities: linear, compound (and / or, a < x < b), absolute value.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Inequalities"

local SYM = { ["<"] = "<", [">"] = ">", ["<="] = "\226\137\164", [">="] = "\226\137\165" }
local FLIP = { ["<"] = ">", [">"] = "<", ["<="] = ">=", [">="] = "<=" }
local function sym(op) return SYM[op] or op end

-- Pieces {lo, hi, loIn, hiIn} (nil end = infinite) for "v op k".
local function piece(op, k)
  if op == "<" then return { nil, k, false, false } end
  if op == "<=" then return { nil, k, false, true } end
  if op == ">" then return { k, nil, false, false } end
  return { k, nil, true, false }
end
local function lt(a, b) return F.num(a) < F.num(b) end
local function eq(a, b) return F.num(a) == F.num(b) end

local function intersect(p, q)
  local lo, loIn, hi, hiIn = p[1], p[3], p[2], p[4]
  if q[1] and (not lo or lt(lo, q[1]) or (eq(lo, q[1]) and not q[3])) then lo, loIn = q[1], q[3] end
  if q[2] and (not hi or lt(q[2], hi) or (eq(hi, q[2]) and not q[4])) then hi, hiIn = q[2], q[4] end
  if lo and hi and (lt(hi, lo) or (eq(lo, hi) and not (loIn and hiIn))) then return nil end
  return { lo, hi, loIn, hiIn }
end
local function intersectAll(a, b)
  local out = {}
  for _, p in ipairs(a) do for _, q in ipairs(b) do out[#out + 1] = intersect(p, q) end end
  return out
end
-- Sorted, merged union.
local function union(list)
  table.sort(list, function(p, q)
    if not p[1] then return q[1] ~= nil end
    if not q[1] then return false end
    return lt(p[1], q[1])
  end)
  local out = {}
  for _, p in ipairs(list) do
    local last = out[#out]
    if last and (not last[2] or not p[1] or lt(p[1], last[2]) or (eq(p[1], last[2]) and (last[4] or p[3]))) then
      if not last[2] then -- already to infinity
      elseif not p[2] or lt(last[2], p[2]) then last[2], last[4] = p[2], p[4]
      elseif eq(last[2], p[2]) then last[4] = last[4] or p[4] end
    else
      out[#out + 1] = { p[1], p[2], p[3], p[4] }
    end
  end
  return out
end

local function pieceText(v, p)
  if not p[1] and not p[2] then return "All real numbers" end
  if not p[1] then return v .. " " .. sym(p[4] and "<=" or "<") .. " " .. tostring(p[2]) end
  if not p[2] then return v .. " " .. sym(p[3] and ">=" or ">") .. " " .. tostring(p[1]) end
  if eq(p[1], p[2]) then return v .. " = " .. tostring(p[1]) end
  return tostring(p[1]) .. " " .. sym(p[3] and "<=" or "<") .. " " .. v .. " " .. sym(p[4] and "<=" or "<") .. " " .. tostring(p[2])
end

-- Result with inequality / interval / set-builder answers and a number line.
local function answer(title, v, pieces, st, note)
  local vs
  if #pieces == 0 then
    vs = { { label = "Inequality", answer = "No solution", steps = st }, { label = "Interval", answer = "{ } (empty set)", steps = st } }
  else
    local ineq, iv = {}, {}
    for _, p in ipairs(pieces) do ineq[#ineq + 1] = pieceText(v, p); iv[#iv + 1] = C.interval(p) end
    local it = table.concat(ineq, " or ")
    vs = { { label = "Inequality", answer = it, steps = st }, { label = "Interval", answer = table.concat(iv, " U "), steps = st } }
    if it ~= "All real numbers" then vs[3] = { label = "Set-builder", answer = "{" .. v .. " | " .. it .. "}", steps = st } end
  end
  local r = { title = title, variants = vs, ineq = true, note = note }
  if #pieces > 0 then r.graph = C.numline(pieces) end
  return r
end

-- Solve L op R (linear in v), adding steps. Returns a list of pieces.
local function solveLin(L, R, op, v, st)
  local d = P.sub(L, R)
  local a = P.constVal(P.subst(P.split(d, v), v, P.const(1)))
  if P.isZero(P.split(d, v)) then
    local c = P.constVal(d)
    local holds = (op == "<" and F.neg(c)) or (op == "<=" and (F.neg(c) or F.isZero(c)))
      or (op == ">" and not F.neg(c) and not F.isZero(c)) or (op == ">=" and not F.neg(c))
    C.step(st, holds and "Always true" or "Never true", tostring(c) .. " " .. sym(op) .. " 0",
      "The " .. v .. " terms cancelled. What's left is " .. (holds and "true, so every number works." or "false, so no number works."))
    return holds and { { nil, nil } } or {}
  end
  if not a then error("can't solve for " .. v, 0) end
  local tmp = {}
  local swapped = P.isZero(P.split(L, v))
  local _, R2 = C.isolate(L, R, v, tmp)
  local cur = op
  local final = swapped and -a or a
  for i, s in ipairs(tmp) do
    if s[1] == "Swap sides" then
      cur = FLIP[cur]
      s.why = "Flip the sides so " .. v .. " is on the left. The sign turns around with them."
    end
    if i == #tmp and F.neg(final) and (s.change or ""):match("^[/*]") then
      cur = FLIP[cur]
      s[1] = s[1] .. ", flip the sign"
      s.why = (s.why or "") .. " Dividing or multiplying by a negative flips the sign."
      s.warn = true
    end
    s[2] = s[2]:gsub(" = ", " " .. sym(cur) .. " ", 1)
    st[#st + 1] = s
  end
  local k = P.constVal(R2)
  st[#st].key = true
  return { piece(cur, k) }
end

-- Linear one-variable inequality chunk? Returns v.
local function linVar(q)
  if q.nonpoly or q.ops[1] == "!=" then return nil end
  local vars = {}
  for _, p in ipairs(q.polys) do for _, x in ipairs(P.vars(p)) do vars[x] = true end end
  local v = next(vars)
  if not v or next(vars, v) then return nil end
  for _, p in ipairs(q.polys) do if P.degree(p, v) > 1 then return nil end end
  return v
end

local function solveChunk(q, v, st)
  if #q.parts == 2 then
    C.step(st, "Start", fmt.poly(q.polys[1]) .. " " .. sym(q.ops[1]) .. " " .. fmt.poly(q.polys[2]))
    return solveLin(q.polys[1], q.polys[2], q.ops[1], v, st)
  end
  -- a op E op b: do the same thing to all three parts
  local A, E, B = q.polys[1], q.polys[2], q.polys[3]
  local o1, o2 = q.ops[1], q.ops[2]
  local function show(lbl, why) return C.step(st, lbl, fmt.poly(A) .. " " .. sym(o1) .. " " .. fmt.poly(E) .. " " .. sym(o2) .. " " .. fmt.poly(B), why) end
  show("Start")
  if o1 == ">" or o1 == ">=" then
    if o2 ~= ">" and o2 ~= ">=" then error("both signs must point the same way", 0) end
    A, B, o1, o2 = B, A, FLIP[o2], FLIP[o1]
    show("Write it small to big", "Same meaning, turned around so the signs are < or <=.")
  elseif o2 == ">" or o2 == ">=" then
    error("both signs must point the same way", 0)
  end
  if P.degree(A, v) > 0 or P.degree(B, v) > 0 then error("put " .. v .. " only in the middle", 0) end
  local _, c = P.split(E, v)
  if not P.isZero(c) then
    A, E, B = P.sub(A, c), P.sub(E, c), P.sub(B, c)
    local lbl, ch = C.moveLabel(P.sorted(c)[1])
    show(lbl, lbl .. " on all three parts so the " .. v .. " term is alone in the middle.").change = ch
  end
  local a = P.constVal(P.subst(E, v, P.const(1)))
  if not F.isOne(a) then
    local r = F.new(1) / a
    A, E, B = P.scale(A, r), P.scale(E, r), P.scale(B, r)
    local s
    if F.neg(a) then
      A, B = B, A
      o1, o2 = o2, o1
      s = show("Divide by " .. tostring(a) .. ", flip", "Divide all three parts by " .. tostring(a) .. ". It's negative, so both signs flip (written the other way around).")
      s.warn = true
    else
      s = show("Divide by " .. tostring(a), "Divide all three parts by " .. tostring(a) .. ".")
    end
    s.change = "/" .. fmt.paren(a)
  end
  st[#st].key = true
  return { intersect({ nil, P.constVal(B), false, o2 == "<=" }, { P.constVal(A), nil, o1 == "<=", false }) or nil }
end

local LIN = { { k = "eq", label = "Inequality", kind = "expr", hint = "like -3x+4>=10" } }

C.add {
  id = "ineq", verbs = { "Solve", "Graph" }, group = G, name = "Solve a linear inequality", example = "-3x+4>=10",
  form = { fill = I.one("eq"), fields = LIN, build = function(v) return v.eq end },
  formula = { "Solve it like an equation", "Multiply or divide by a negative: flip the sign", "< > : open circle.  <= >= : closed circle" },
  teach = { spot = "One letter, no powers, and <, >, <= or >= instead of =.",
    plan = { "Solve it like an equation: get the letter alone.", "If you multiply or divide by a negative, flip the sign.", "Graph: open circle for < >, closed for <= >=, shade the side that works." },
    warn = { "Dividing by a negative flips the sign: -2x > 6 becomes x < -3." } },
  detect = function(ctx)
    if #ctx.ineqs ~= 1 or I.count(ctx) ~= 1 then return nil end
    local q = ctx.ineqs[1]
    if #q.parts == 2 and linVar(q) then return 100 end
  end,
  solve = function(ctx)
    local q = ctx.ineqs[1]
    local v = linVar(q)
    local st = C.steps()
    return answer("Linear inequality", v, solveChunk(q, v, st), st)
  end,
}

C.add {
  id = "compound", verbs = { "Solve", "Graph" }, group = G, name = "Compound inequality (and / or)", example = "-3<2x+1<=7",
  form = { fill = I.one("eq"), fields = { { k = "eq", label = "Inequality", kind = "expr", hint = "like -3<2x+1<=7 or x+1<2 or 3x>9" } }, build = function(v) return v.eq end },
  formula = { "and: both must be true (overlap)", "or: either one can be true (both parts)", "a < x < b means x > a and x < b" },
  teach = { spot = "Two inequalities joined by and / or, or a 3-part one like -3 < 2x + 1 < 7.",
    plan = { "Solve each part (for 3 parts, do the same thing to all three).", "and: keep where they overlap. or: keep both.", "Graph and write the answer." } },
  detect = function(ctx)
    if I.count(ctx) ~= #ctx.ineqs then return nil end
    if #ctx.ineqs == 1 and #ctx.ineqs[1].parts == 3 and linVar(ctx.ineqs[1]) then return 100 end
    if #ctx.ineqs == 2 and linVar(ctx.ineqs[1]) and linVar(ctx.ineqs[1]) == linVar(ctx.ineqs[2]) then return 100 end
  end,
  solve = function(ctx)
    local st = C.steps()
    local v = linVar(ctx.ineqs[1])
    if #ctx.ineqs == 1 then return answer("Compound inequality", v, solveChunk(ctx.ineqs[1], v, st), st) end
    local sets = {}
    for i, q in ipairs(ctx.ineqs) do
      C.sec(st, "Part " .. i .. ": " .. fmt.poly(q.polys[1]) .. " " .. sym(q.ops[1]) .. " " .. fmt.poly(q.polys[2]))
      sets[i] = solveChunk(q, v, st)
    end
    local res
    C.sec(st, ctx.orJoin and "Combine (or)" or "Combine (and)")
    if ctx.orJoin then
      local all = {}
      for _, s in ipairs(sets) do for _, p in ipairs(s) do all[#all + 1] = p end end
      res = union(all)
    else
      res = union(intersectAll(sets[1], sets[2]))
    end
    local t = {}
    for _, p in ipairs(res) do t[#t + 1] = pieceText(v, p) end
    C.step(st, ctx.orJoin and "Keep both" or "Keep the overlap", #t > 0 and table.concat(t, " or ") or "no overlap",
      ctx.orJoin and "With or, a number works if it makes either part true." or "With and, a number has to make both parts true.").key = true
    return answer("Compound inequality", v, res, st)
  end,
}

C.add {
  id = "absIneq", verbs = { "Solve", "Graph" }, group = G, name = "Absolute value inequality", example = "|2x-1|<5",
  form = { fill = I.one("eq"), fields = { { k = "eq", label = "Inequality", kind = "expr", hint = "like abs(2x-1)<5" } }, build = function(v) return v.eq end },
  formula = { "|A| < c  ->  -c < A < c  (and)", "|A| > c  ->  A < -c or A > c", "Less thAND, greatOR" },
  teach = { spot = "Absolute value bars |...| with <, >, <= or >=.",
    plan = { "Get the |...| part alone.", "Less than: write -c < inside < c. Greater than: inside < -c or inside > c.", "Solve, then graph." },
    warn = { "If |...| < a negative, there's no solution. If |...| > a negative, every number works." } },
  detect = function(ctx)
    if #ctx.ineqs ~= 1 or I.count(ctx) ~= 1 then return nil end
    local q = ctx.ineqs[1]
    if #q.parts ~= 2 or q.ops[1] == "!=" then return nil end
    if C.absForm(q.asts[1], q.asts[2]) then return 100 end
  end,
  solve = function(ctx)
    local q = ctx.ineqs[1]
    local a = C.absForm(q.asts[1], q.asts[2])
    local v, op = a.var, q.ops[1]
    local st = C.steps()
    local L, R = a.L, a.R
    local title = "Absolute value inequality"
    if fmt.poly(L) ~= "Q" then
      C.sec(st, "Get |" .. a.Et .. "| alone")
      local n = #st + 1
      local pcs = solveLin(L, R, op, "Q", st)
      local p = pcs[1]
      op = p[1] and (p[3] and ">=" or ">") or (p[4] and "<=" or "<")
      R = P.const(p[1] or p[2])
      C.unQ(st, n, a.Et)
      st[#st].key = nil
    end
    local c = P.constVal(R)
    local E = "|" .. a.Et .. "|"
    local less = op == "<" or op == "<="
    if F.neg(c) or (F.isZero(c) and op == "<") or (F.isZero(c) and op == ">=") then
      local all = not less
      C.step(st, all and "Always true" or "Never true", E .. " " .. sym(op) .. " " .. tostring(c),
        "Absolute value is never negative, so " .. (all and "every number works." or "no number works.")).check = all and "ok" or "bad"
      return answer(title, v, all and { { nil, nil } } or {}, st)
    end
    local pieces
    if less then
      C.step(st, "Rewrite (and)", tostring(-c) .. " " .. sym(op) .. " " .. a.Et .. " " .. sym(op) .. " " .. tostring(c),
        "Less than: the inside is within " .. tostring(c) .. " of 0, so it's between " .. tostring(-c) .. " and " .. tostring(c) .. ".")
      C.sec(st, "Solve all three parts")
      pieces = solveChunk({ polys = { P.const(-c), a.Ep, P.const(c) }, ops = { op, op }, parts = { 1, 2, 3 } }, v, st)
    else
      C.step(st, "Split (or)", a.Et .. " " .. sym(FLIP[op]) .. " " .. tostring(-c) .. " or " .. a.Et .. " " .. sym(op) .. " " .. tostring(c),
        "Greater than: the inside is more than " .. tostring(c) .. " away from 0, on either side.")
      local all = {}
      C.sec(st, "Case 1: " .. a.Et .. " " .. sym(FLIP[op]) .. " " .. tostring(-c))
      for _, p in ipairs(solveLin(a.Ep, P.const(-c), FLIP[op], v, st)) do all[#all + 1] = p end
      C.sec(st, "Case 2: " .. a.Et .. " " .. sym(op) .. " " .. tostring(c))
      for _, p in ipairs(solveLin(a.Ep, P.const(c), op, v, st)) do all[#all + 1] = p end
      pieces = union(all)
    end
    return answer(title, v, pieces, st)
  end,
}

return true
