-- chemsol solvers: equation balancing, stoichiometry, gas laws, solutions, pH, Lewis structures and VSEPR.
-- Run with the bank: lua5.1 test/bank.lua
local C, I, X = req("core"), req("input"), req("sci")
local CD, F = req("chemdata"), req("frac")
local G = "Chem"
local APPROX, DEG = "\226\137\136", "\194\176"

local function K(u) return X.unit(u).key end
local KM, KN, KP, KV, KT, KC = K("g"), K("mol"), K("atm"), K("L"), K("K"), K("M")
local function trim(s) return (s:match("^%s*(.-)%s*$")) end
local function esc(s) return (s:gsub("%p", "%%%0")) end
local function join(t, sep) return table.concat(t, sep or " * ") end
local function rnd(v, sf, u) return X.round(v, sf) .. (u and u ~= "" and (" " .. u) or "") end
local function am(n) return n == 1 and "" or string.format("%d", n) end
local function frame(t) return #t > 1 and ("(" .. join(t) .. ")") or t[1] end
local function ratio(num, den) return #den == 0 and join(num) or (frame(num) .. "/" .. frame(den)) end
local function fail(msg) error(msg, 0) end

---------------------------------------------------------------- equations
local FTOK = "[%u%(%[][%w%(%)%[%]%*%.]*"

-- "2H2 + O2" -> terms { co, f, counts, order }, tail text, end position
local function readTerms(s, rest)
  s = s:gsub("%(aq%)", ""):gsub("%(([slg])%)", "")
  local out, pos = {}, 1
  while true do
    local co, f, e = s:match("^%s*(%d*)%s*(" .. FTOK .. ")()", pos)
    if not f then return nil, "can't read the equation near " .. s:sub(pos, pos + 8) end
    local ok, counts, order = pcall(CD.parse, f)
    if not ok then return nil, counts end
    out[#out + 1] = { co = tonumber(co), f = f, counts = counts, order = order }
    pos = e
    local p2 = s:match("^%s*%+()", pos)
    if not p2 then break end
    pos = p2
  end
  local tail = trim(s:sub(pos))
  if tail ~= "" and not rest then return nil, "can't read the equation near " .. tail:sub(1, 8) end
  return out, tail, pos
end

-- Equation from raw text: { L, R, all, nL, rest = text after it, text = equation alone, els }
local function readEq(raw)
  local s = raw:gsub("%f[%a][Bb]alance%f[%A]", " "):gsub("%f[%a][Tt]he equation%f[%A]", " ")
  local at, bt
  for _, a in ipairs({ "=>", "->", "\226\134\146", "=" }) do
    local i, j = s:find(a, 1, true)
    if i and (not at or i < at) then at, bt = i, j end
  end
  if not at then return nil end
  local L, err = readTerms(s:sub(1, at - 1), false)
  if not L then return nil, err end
  local rs = s:sub(bt + 1)
  local R, tail, e = readTerms(rs, true)
  if not R then return nil, tail end
  local all, chem = {}, s:sub(at, at) ~= "=" or raw:lower():find("balance") ~= nil
  for _, side in ipairs({ L, R }) do
    for _, t in ipairs(side) do
      all[#all + 1] = t; t.i = #all
      if t.f:find("[%d%(%[]") then chem = true end
    end
  end
  if not chem then return nil end
  local els, seen = {}, {}
  for _, t in ipairs(all) do
    for _, el in ipairs(t.order) do if not seen[el] then seen[el] = true; els[#els + 1] = el end end
  end
  local lt = {}
  for i, t in ipairs(L) do lt[i] = (t.co and tostring(t.co) or "") .. t.f end
  local rt = {}
  for i, t in ipairs(R) do rt[i] = (t.co and tostring(t.co) or "") .. t.f end
  return { L = L, R = R, all = all, nL = #L, rest = tail, els = els, text = join(lt, " + ") .. " -> " .. join(rt, " + ") }
end

local function side(eq, co, a, b)
  local t = {}
  for i = a, b do t[#t + 1] = am(co[i]) .. eq.all[i].f end
  return join(t, " + ")
end
local function eqText(eq, co) return side(eq, co, 1, eq.nL) .. " -> " .. side(eq, co, eq.nL + 1, #eq.all) end

local function tally(eq, co, el, a, b)
  local n = 0
  for i = a, b do n = n + co[i] * (eq.all[i].counts[el] or 0) end
  return n
end

local function tallyGrid(eq, co)
  local rows, same = {}, true
  for i, el in ipairs(eq.els) do
    local l, r = tally(eq, co, el, 1, eq.nL), tally(eq, co, el, eq.nL + 1, #eq.all)
    rows[i] = { el, string.format("%d", l), string.format("%d", r) }
    if l ~= r then same = false end
  end
  return { head = { "Element", "Left", "Right" }, rows = rows, rules = { [0] = true } }, same
end

-- Smallest whole coefficients: null space of the element matrix with exact fractions.
local function balance(eq)
  local n = #eq.all
  if n > 10 then fail("too many formulas to balance") end
  local rows = {}
  for r, el in ipairs(eq.els) do
    rows[r] = {}
    for j, t in ipairs(eq.all) do rows[r][j] = F.new((j <= eq.nL and 1 or -1) * (t.counts[el] or 0)) end
  end
  local piv, r = {}, 1
  for c = 1, n do
    local p
    for i = r, #rows do if not F.isZero(rows[i][c]) then p = i; break end end
    if p then
      rows[r], rows[p] = rows[p], rows[r]
      local d = rows[r][c]
      for j = 1, n do rows[r][j] = rows[r][j] / d end
      for i = 1, #rows do
        if i ~= r and not F.isZero(rows[i][c]) then
          local f = rows[i][c]
          for j = 1, n do rows[i][j] = rows[i][j] - f * rows[r][j] end
        end
      end
      piv[c] = r; r = r + 1
    end
  end
  local free = {}
  for c = 1, n do if not piv[c] then free[#free + 1] = c end end
  if #free == 0 then fail("This can't be balanced: no whole numbers make the atoms match. Check the formulas.") end
  if #free > 1 then fail("More than one way to balance this. Split it into separate reactions.") end
  local x, fc = {}, free[1]
  x[fc] = F.new(1)
  for c, row in pairs(piv) do x[c] = -rows[row][fc] end
  local l = 1
  for j = 1, n do l = l / F.gcd(l, x[j].d) * x[j].d end
  local co, g = {}, 0
  for j = 1, n do
    if x[j].n <= 0 then fail("This can't be balanced with positive numbers. Check which side each formula is on.") end
    co[j] = x[j].n * l / x[j].d
    g = F.gcd(g, co[j])
  end
  for j = 1, n do co[j] = co[j] / g end
  return co, { x = x, l = l, fc = fc }
end

local LET = "abcdefghij"
local function typedCo(eq)
  local co = {}
  for i, t in ipairs(eq.all) do co[i] = t.co or 1 end
  return co
end

-- Steps that give a balanced equation; returns coefficients.
local function balanceSteps(st, eq, quiet)
  local co = typedCo(eq)
  local grid, same = tallyGrid(eq, co)
  C.sec(st, quiet and "Balanced equation" or "Count the atoms")
  if same then
    C.step(st, "Atoms on each side", "", "Coefficient times subscript, for each element. Both sides match.").grid = grid
    C.step(st, "Balanced equation", eqText(eq, co), "Nothing to change.").key = true
    return co
  end
  C.step(st, "Atoms on each side as written", "", "Coefficient times subscript. Left and right differ, so balance it.").grid = grid
  local sol, info = balance(eq)
  C.sec(st, "Solve for the coefficients")
  local ul, ur = {}, {}
  for i, t in ipairs(eq.all) do
    local u = LET:sub(i, i) .. " " .. t.f
    if i <= eq.nL then ul[#ul + 1] = u else ur[#ur + 1] = u end
  end
  C.step(st, "Letters for the unknown coefficients", join(ul, " + ") .. " -> " .. join(ur, " + "), "Each letter is the number in front of a formula.")
  for _, el in ipairs(eq.els) do
    local l, r = {}, {}
    for i, t in ipairs(eq.all) do
      local n = t.counts[el]
      if n then local s = am(n) .. LET:sub(i, i); if i <= eq.nL then l[#l + 1] = s else r[#r + 1] = s end end
    end
    C.step(st, el .. " atoms match", el .. ": " .. (#l > 0 and join(l, " + ") or "0") .. " = " .. (#r > 0 and join(r, " + ") or "0"),
      "The same number of " .. el .. " atoms on each side.")
  end
  local fr, ints = {}, {}
  for i = 1, #eq.all do
    fr[i] = LET:sub(i, i) .. " = " .. tostring(info.x[i])
    ints[i] = LET:sub(i, i) .. " = " .. string.format("%d", info.x[i].n * info.l / info.x[i].d)
  end
  C.step(st, "Set " .. LET:sub(info.fc, info.fc) .. " = 1 and solve", join(fr, ", "), "Put one letter to 1; the equations give the others.")
  if info.l > 1 then C.step(st, "Multiply by " .. info.l + 0 .. " to clear fractions", join(ints, ", "), "Coefficients must be whole numbers.") end
  C.sec(st, "Check")
  local g2 = tallyGrid(eq, sol)
  C.step(st, "Atoms with the new coefficients", "", "Left and right now match.").grid = g2
  C.step(st, "Balanced equation", eqText(eq, sol), "Smallest whole numbers.").key = true
  return sol
end

local function findTerm(eq, f)
  f = trim(f):gsub("%(aq%)", ""):gsub("%(([slg])%)", "")
  for _, t in ipairs(eq.all) do if t.f == f then return t end end
end

-- Amounts in the text after the equation: { q, t, mass, text }
local function readAmounts(eq)
  local s = eq.rest:gsub("%f[%a]grams?%f[%A]", "g"):gsub("%f[%a]moles?%f[%A]", "mol"):gsub("%f[%a]of%s+", "")
  local out = {}
  for _, q in ipairs(X.quantities(s)) do
    if q.unit and (q.unit.key == KM or q.unit.key == KN) then
      local f, e = s:match("^%s*(" .. FTOK .. ")()", q.b + 1)
      if f then
        local t = findTerm(eq, f)
        if not t then fail(f .. " isn't in the equation") end
        out[#out + 1] = { q = q, t = t, mass = q.unit.key == KM, text = s:sub(q.a, e - 1) }
      end
    end
  end
  return out, s
end

local function molar(st, t)
  if not t.M then
    t.M = CD.mass(t.counts)
    local p = {}
    for _, el in ipairs(t.order) do
      local m = X.show(CD.bySym[el].mass, 6)
      p[#p + 1] = t.counts[el] == 1 and m or (t.counts[el] .. "(" .. m .. ")")
    end
    C.step(st, "Molar mass of " .. t.f, "M = " .. join(p, " + ") .. " = " .. X.show(t.M, 6) .. " g/mol", "Add the atomic masses from the periodic table.")
  end
  return t.M
end

-- Moles of an amount (steps added).
local function toMol(st, a)
  local q, t = a.q, a.t
  if not a.mass then
    local n = X.convert(q.v, q.unit, "mol")
    if q.ut ~= "mol" then C.step(st, "Change to mol", q.text .. " " .. q.ut .. " = " .. X.show(n, 6) .. " mol", "Same amount, in moles.") end
    return n
  end
  local g = X.convert(q.v, q.unit, "g")
  if q.ut ~= "g" then C.step(st, "Change to grams", q.text .. " " .. q.ut .. " = " .. X.show(g, 6) .. " g", "Same mass, in grams.") end
  local M = molar(st, t)
  local n = g / M
  C.step(st, "Grams to moles of " .. t.f, "n = " .. (q.ut == "g" and q.text or X.show(g, 6)) .. "/" .. X.show(M, 6) .. " = " .. X.show(n, 6) .. " mol", "Divide the mass by the molar mass.")
  return n
end

local function target(eq, s)
  for _, kw in ipairs({ "to", "find", "calculate", "many" }) do
    local u, f = s:match("%f[%a]" .. kw .. "%s+(%a+)%s+(" .. FTOK .. ")")
    if u and (u == "g" or u == "mol" or u == "kg" or u == "mg") then
      local t = findTerm(eq, f)
      if not t then fail(f .. " isn't in the equation") end
      return { u = u, t = t }
    end
  end
end

local function getCoefs(st, eq)
  local co = typedCo(eq)
  local _, same = tallyGrid(eq, co)
  if same then
    C.sec(st, "Equation")
    C.step(st, "Balanced equation", eqText(eq, co), "The coefficients already balance every element.")
    return co
  end
  return balanceSteps(st, eq, true)
end

local EQFORM = { { k = "eq", label = "Equation", kind = "expr", hint = "like 2H2 + O2 -> 2H2O" } }

C.add {
  id = "balance", verbs = { "Solve" }, group = G, name = "Balance equation",
  example = "balance H2 + O2 -> H2O",
  form = { fields = EQFORM, build = function(v) return "balance " .. v.eq end,
    fill = function(ctx) local e = readEq(ctx.raw); return e and { eq = e.text } end },
  formula = { "Same atoms of each element on both sides", "Change coefficients (numbers in front), never subscripts",
    "Use the smallest whole numbers", "Arrow: ->  or  =" },
  teach = { spot = "A reaction with an arrow and no amounts.",
    plan = { "Count each element on both sides.", "Set up an equation for each element and solve.", "Clear fractions and check the atoms." },
    warn = { "Never change a subscript: that changes the substance.", "Put each formula on the right side of the arrow." } },
  detect = function(ctx)
    local eq = readEq(ctx.raw)
    if eq and not eq.rest:find("%d") then return 150 end
  end,
  solve = function(ctx)
    local eq, err = readEq(ctx.raw)
    if not eq then fail(err or "type it like H2 + O2 -> H2O") end
    local st = C.steps()
    local co = balanceSteps(st, eq)
    return C.one("Balance", nil, eqText(eq, co), st)
  end,
}

-- one stoichiometry setup: equation, coefficients and amounts
local function setup(ctx, st)
  local eq, err = readEq(ctx.raw)
  if not eq then fail(err or "type the equation first, like 2H2 + O2 -> 2H2O") end
  local am_, s = readAmounts(eq)
  local co = getCoefs(st, eq)
  return eq, am_, s, co
end

local function sfOf(list)
  local t = {}
  for i, a in ipairs(list) do t[i] = a.q.sf end
  return X.minsf(unpack(t))
end

local function limWord(eq) return (" " .. eq.rest:lower() .. " "):find("limit") or (" " .. eq.rest:lower() .. " "):find("excess") end

C.add {
  id = "stoich", verbs = { "Find" }, group = G, name = "Stoichiometry",
  example = "2H2 + O2 -> 2H2O 4.0 g H2 to g H2O",
  form = { fields = { EQFORM[1], { k = "a", label = "Given amount", kind = "expr", hint = "like 4.0 g H2" },
    { k = "t", label = "Find", kind = "expr", hint = "like g H2O or mol O2" } },
    build = function(v) return v.eq .. " " .. v.a .. " to " .. v.t end,
    fill = function(ctx)
      local eq = readEq(ctx.raw)
      if not eq then return nil end
      local a, t = eq.rest:match("^(.-)%s+to%s+(.-)$")
      return { eq = eq.text, a = a or eq.rest, t = t or "" }
    end },
  formula = { "grams -> moles: divide by molar mass", "moles A -> moles B: multiply by (coefficient B)/(coefficient A)",
    "moles -> grams: multiply by molar mass" },
  teach = { spot = "A reaction, one amount of one substance, and the amount of another to find.",
    plan = { "Balance the equation.", "Change the given amount to moles.", "Use the coefficients as the mole ratio.", "Change moles to the unit asked for." },
    warn = { "The mole ratio comes from coefficients, not from grams.", "Use the balanced equation." } },
  detect = function(ctx)
    local eq = readEq(ctx.raw)
    if not eq or not eq.rest:find("%d") or limWord(eq) then return end
    local ok, a = pcall(readAmounts, eq)
    if not ok or #a == 1 then return 150 end
  end,
  solve = function(ctx)
    local st = C.steps()
    local eq0 = readEq(ctx.raw)
    if not eq0 then fail("type the equation first, like 2H2 + O2 -> 2H2O") end
    local a, s = readAmounts(eq0)
    if #a ~= 1 then fail("give one amount, like 4.0 g H2") end
    local tg = target(eq0, s)
    if not tg then fail("say what to find, like to g H2O") end
    local co = getCoefs(st, eq0)
    local g, sf = a[1], a[1].q.sf
    C.sec(st, "Moles of " .. g.t.f)
    local n = toMol(st, g)
    C.sec(st, "Mole ratio")
    local cg, ct = co[g.t.i], co[tg.t.i]
    local nt = n * ct / cg
    C.step(st, "Use the coefficients", "mol " .. tg.t.f .. " = " .. X.show(n, 6) .. " * " .. ct .. "/" .. cg .. " = " .. X.show(nt, 6) .. " mol",
      "The equation says " .. ct .. " mol " .. tg.t.f .. " for every " .. cg .. " mol " .. g.t.f .. ".")
    local out, full
    if tg.u == "mol" then
      out, full = rnd(nt, sf, "mol " .. tg.t.f), X.show(nt, 6) .. " mol"
    else
      C.sec(st, "Moles to grams")
      local M = molar(st, tg.t)
      local m = nt * M
      C.step(st, "Moles to grams of " .. tg.t.f, "m = " .. X.show(nt, 6) .. " * " .. X.show(M, 6) .. " = " .. X.show(m, 6) .. " g", "Multiply by the molar mass.")
      if tg.u ~= "g" then m = X.convert(m, "g", tg.u) end
      out, full = rnd(m, sf, tg.u .. " " .. tg.t.f), X.show(m, 6) .. " " .. tg.u
    end
    C.step(st, "Round to " .. sf .. " sig fig" .. (sf == 1 and "" or "s"), full .. " " .. APPROX .. " " .. out,
      "The fewest sig figs in the given amount.").key = true
    return C.one("Stoichiometry", nil, out, st)
  end,
}

C.add {
  id = "limiting", verbs = { "Find" }, group = G, name = "Limiting reagent",
  example = "2H2 + O2 -> 2H2O 4.0 g H2 40.0 g O2 limiting",
  form = { fields = { EQFORM[1], { k = "a", label = "First amount", kind = "expr", hint = "like 4.0 g H2" },
    { k = "b", label = "Second amount", kind = "expr", hint = "like 40.0 g O2" } },
    build = function(v) return v.eq .. " " .. v.a .. " " .. v.b .. " limiting" end,
    fill = function(ctx)
      local eq = readEq(ctx.raw)
      if not eq then return nil end
      local a = readAmounts(eq)
      return a[2] and { eq = eq.text, a = a[1].text, b = a[2].text }
    end },
  formula = { "Moles of each reactant: n = m/M", "Divide each n by its coefficient: the smaller one runs out first",
    "Theoretical yield = from the limiting reactant only", "Excess left = start - used" },
  teach = { spot = "A reaction with an amount of two reactants, or the words limiting or excess.",
    plan = { "Balance and change both amounts to moles.", "Divide each by its coefficient; the smallest is limiting.", "Find the product from the limiting reactant.", "Subtract what the limiting one used from the other." },
    warn = { "The smaller number of grams is not always the limiting one.", "Always compare moles divided by coefficient." } },
  detect = function(ctx)
    local eq = readEq(ctx.raw)
    if not eq or not eq.rest:find("%d") then return end
    local ok, a = pcall(readAmounts, eq)
    if limWord(eq) or (ok and #a >= 2) then return 150 end
  end,
  solve = function(ctx)
    local st = C.steps()
    local eq = readEq(ctx.raw)
    if not eq then fail("type the equation first, like 2H2 + O2 -> 2H2O") end
    local a = readAmounts(eq)
    if #a < 2 then fail("give an amount of each reactant, like 4.0 g H2 40.0 g O2") end
    for _, x in ipairs(a) do if x.t.i > eq.nL then fail(x.t.f .. " is a product. Give amounts of the reactants.") end end
    local co = getCoefs(st, eq)
    local sf = sfOf(a)
    local best, rows = nil, {}
    for _, x in ipairs(a) do
      C.sec(st, "Moles of " .. x.t.f)
      x.n = toMol(st, x)
      x.r = x.n / co[x.t.i]
      rows[#rows + 1] = { x.t.f, X.show(x.n, 4), string.format("%d", co[x.t.i]), X.show(x.r, 4) }
      if not best or x.r < best.r - 1e-12 then best = x end
    end
    C.sec(st, "Which one runs out")
    C.step(st, "Divide each by its coefficient", "", "The smaller number runs out first.").grid = {
      head = { "Reactant", "mol", "coef", "mol/coef" }, rows = rows, rules = { [0] = true } }
    C.step(st, "Limiting reactant", best.t.f, best.t.f .. " has the smallest mol/coef, so it is used up.").key = true
    local prod
    local low = " " .. eq.rest .. " "
    for i = eq.nL + 1, #eq.all do
      if not prod and low:find("%f[%w]" .. esc(eq.all[i].f) .. "%f[%W]") then prod = eq.all[i] end
    end
    prod = prod or eq.all[eq.nL + 1]
    C.sec(st, "Theoretical yield of " .. prod.f)
    local np = best.r * co[prod.i]
    C.step(st, "Moles of product", "mol " .. prod.f .. " = " .. X.show(best.r, 6) .. " * " .. co[prod.i] .. " = " .. X.show(np, 6) .. " mol",
      "Use the limiting reactant only.")
    local M = molar(st, prod)
    local y = np * M
    C.step(st, "Grams of product", "m = " .. X.show(np, 6) .. " * " .. X.show(M, 6) .. " = " .. X.show(y, 6) .. " g", "Multiply by the molar mass.")
    local out = best.t.f .. " limits: " .. rnd(y, sf, "g " .. prod.f)
    for _, x in ipairs(a) do
      if x ~= best then
        C.sec(st, "Excess " .. x.t.f .. " left")
        local used = best.r * co[x.t.i]
        local left = x.n - used
        C.step(st, "Moles used", "used = " .. X.show(best.r, 6) .. " * " .. co[x.t.i] .. " = " .. X.show(used, 6) .. " mol", "The limiting reactant needs this much " .. x.t.f .. ".")
        local Mx = molar(st, x.t)
        local lg = math.max(0, left * Mx)
        C.step(st, "Left over", "left = " .. X.show(x.n, 6) .. " - " .. X.show(used, 6) .. " = " .. X.show(left, 6) .. " mol = " .. X.show(lg, 6) .. " g",
          "Start minus used, then times the molar mass.").key = true
        out = out .. ", " .. (lg < 1e-9 and ("no " .. x.t.f .. " left") or (rnd(lg, sf, "g " .. x.t.f) .. " left"))
      end
    end
    C.sec(st, "Round")
    C.step(st, "Round to " .. sf .. " sig fig" .. (sf == 1 and "" or "s"), out, "The fewest sig figs in the given amounts.").key = true
    return C.one("Limiting reagent", nil, out, st)
  end,
}

---------------------------------------------------------------- percent yield
local function pyRead(raw)
  local low = raw:lower()
  low = low:gsub("actual%s+yield", "actual"):gsub("theoretical%s+yield", "theoretical"):gsub("percent%s+yield", "pyield")
  low = low:gsub("%%%s*yield", "pyield"):gsub("%f[%a]yield%f[%A]", "pyield"):gsub("pypyield", "pyield")
  low = low:gsub("%f[%a]is%f[%A]", " "):gsub("%f[%a]of%f[%A]", " ")
  local v, n = {}, 0
  for _, lab in ipairs({ "actual", "theoretical", "pyield" }) do
    local _, e = low:find(lab .. "%s*[=:]?%s*")
    if e then
      local q = X.quantities(low:sub(e + 1))[1]
      if q and q.a == 1 then v[lab] = q; n = n + 1 end
    end
  end
  return v, n, low
end

local function pyField(q) return q and (q.text .. (q.ut and (" " .. q.ut) or "")) end

C.add {
  id = "pyield", verbs = { "Find" }, group = G, name = "Percent yield",
  example = "percent yield actual 30.0 g theoretical 36.0 g",
  form = { fields = { { k = "a", label = "Actual yield", kind = "expr", optional = true, hint = "like 30.0 g" },
    { k = "t", label = "Theoretical yield", kind = "expr", optional = true, hint = "like 36.0 g" },
    { k = "p", label = "Percent yield", kind = "expr", optional = true, hint = "like 85%; blank to find it" } },
    build = function(v)
      local t = { "percent yield" }
      if v.a and v.a ~= "" then t[#t + 1] = "actual " .. v.a end
      if v.t and v.t ~= "" then t[#t + 1] = "theoretical " .. v.t end
      if v.p and v.p ~= "" then t[#t + 1] = "yield " .. v.p end
      return join(t, " ")
    end,
    fill = function(ctx)
      local v = pyRead(ctx.raw)
      return { a = pyField(v.actual), t = pyField(v.theoretical), p = v.pyield and (v.pyield.text .. "%") }
    end },
  formula = { "percent yield = actual/theoretical * 100", "actual = (percent/100) * theoretical", "theoretical = actual/(percent/100)",
    "Theoretical yield comes from the limiting reactant" },
  teach = { spot = "Actual and theoretical yield, or a percent yield with one of them.",
    plan = { "Use the same unit for actual and theoretical.", "Divide actual by theoretical and multiply by 100." },
    warn = { "Actual yield is what you measured, never calculated.", "Over 100% usually means the product was wet or impure." } },
  detect = function(ctx)
    if readEq(ctx.raw) then return end
    local v, n, low = pyRead(ctx.raw)
    if low:find("pyield") and (v.actual or v.theoretical or low:find("actual") or low:find("theoretical")) then return 150 end
  end,
  solve = function(ctx)
    local v, n = pyRead(ctx.raw)
    if n ~= 2 then fail("give two of: actual, theoretical, yield (like yield 85%)") end
    local A, T, Y = v.actual, v.theoretical, v.pyield
    local sfl = {}
    for _, q in ipairs({ A or false, T or false, Y or false }) do if q then sfl[#sfl + 1] = q.sf end end
    local sf = X.minsf(unpack(sfl))
    local st = C.steps()
    local u = (T and T.ut) or (A and A.ut) or ""
    local av = A and A.v
    if A and T and A.unit and T.unit and A.ut ~= T.ut then
      av = X.convert(A.v, A.unit, T.unit)
      if not av then fail("actual and theoretical need the same kind of unit") end
      C.step(st, "Use the same unit", A.text .. " " .. A.ut .. " = " .. X.show(av, 6) .. " " .. T.ut, "Compare in one unit.")
    end
    local out, full
    if not Y then
      C.step(st, "Formula", "percent yield = actual/theoretical * 100", "How much you got compared with the most you could get.")
      local p = av / T.v * 100
      C.step(st, "Substitute", "percent yield = " .. X.show(av, 6) .. "/" .. T.text .. " * 100 = " .. X.show(p, 6) .. "%")
      out, full = rnd(p, sf) .. "%", X.show(p, 6) .. "%"
      if p > 100 then C.step(st, "Check", "over 100%", "More than 100% means an error or an impure product.").check = "bad" end
    elseif not A then
      C.step(st, "Formula", "actual = (percent yield/100) * theoretical", "Percent yield is a share of the theoretical yield.")
      local a = Y.v / 100 * T.v
      C.step(st, "Substitute", "actual = (" .. Y.text .. "/100) * " .. T.text .. " = " .. X.show(a, 6) .. " " .. u)
      out, full = rnd(a, sf, u), X.show(a, 6) .. " " .. u
    else
      C.step(st, "Formula", "theoretical = actual/(percent yield/100)", "Actual is the percent yield share of theoretical.")
      local t = av / (Y.v / 100)
      C.step(st, "Substitute", "theoretical = " .. X.show(av, 6) .. "/(" .. Y.text .. "/100) = " .. X.show(t, 6) .. " " .. (A.ut or ""))
      out, full = rnd(t, sf, A.ut), X.show(t, 6) .. " " .. (A.ut or "")
    end
    C.step(st, "Round to " .. sf .. " sig fig" .. (sf == 1 and "" or "s"), full .. " " .. APPROX .. " " .. out, "The fewest sig figs in the numbers given.").key = true
    return C.one("Percent yield", nil, out, st)
  end,
}

---------------------------------------------------------------- gas laws
local GAS = { P = { KP, "atm", "pressure" }, V = { KV, "L", "volume" }, n = { KN, "mol", "moles" }, T = { KT, "K", "temperature" } }

-- Variables typed as "P = 2.0 atm": { key = q } (keys P V n T P1 V2 ...), the "find" key, and names with a wrong unit.
local function gasRead(raw)
  local v, bad = {}, {}
  for name, q in pairs(X.assigns(raw)) do
    local b, i = name:match("^([PpVvTtNn])([12]?)$")
    if b then
      b = (b == "n" or b == "N") and "n" or b:upper()
      if q.unit and q.unit.key == GAS[b][1] then v[b .. i] = q else bad[#bad + 1] = name end
    end
  end
  local t = raw:match("%f[%a][Ff]ind%s+(%a%d?)%f[%W]") or raw:match("[Ss]olve%s+for%s+(%a%d?)%f[%W]") or raw:match("%f[%a][Ff]or%s+(%a%d?)%f[%W]")
  local tk
  if t then
    local b, i = t:match("^([PpVvTtNn])(%d?)$")
    if b then tk = ((b == "n" or b == "N") and "n" or b:upper()) .. i end
  end
  return v, bad, tk
end

local function idealRead(raw)
  local v, bad, tk = gasRead(raw)
  for k in pairs(v) do if #k > 1 or (tk and #tk > 1) then return nil end end
  local given = {}
  for _, k in ipairs({ "P", "V", "n", "T" }) do if v[k] and k ~= tk then given[#given + 1] = k end end
  if #given ~= 3 then return nil, #bad > 0 and ("check the unit of " .. join(bad, ", ")) or nil end
  local t = tk
  if not t then for _, k in ipairs({ "P", "V", "n", "T" }) do if not v[k] then t = k end end end
  return { v = v, t = t, given = given }
end

local function gform(keys, hint)
  local f = {}
  for _, k in ipairs(keys) do f[#f + 1] = { k = k, label = k, kind = "expr", optional = true, hint = hint[k] } end
  return f
end

local function gfill(keys)
  return function(ctx)
    local v = gasRead(ctx.raw)
    local o = {}
    for _, k in ipairs(keys) do o[k] = v[k] and (v[k].text .. " " .. v[k].ut) end
    return o
  end
end
local function gbuild(keys)
  return function(v)
    local t = {}
    for _, k in ipairs(keys) do if v[k] and v[k] ~= "" then t[#t + 1] = k .. " = " .. v[k] end end
    return join(t, " ")
  end
end
local IK = { "P", "V", "n", "T" }

C.add {
  id = "idealgas", verbs = { "Find" }, group = G, name = "Ideal gas law",
  example = "P = 2.0 atm V = 3.50 L T = 25 C find n",
  form = { fields = gform(IK, { P = "like 2.0 atm", V = "like 3.50 L", n = "like 0.25 mol", T = "like 25 C" }),
    build = gbuild(IK), fill = gfill(IK) },
  formula = { "PV = nRT", "R = 0.08206 L*atm/(mol*K)", "P in atm, V in L, n in mol, T in K", "K = C + 273.15" },
  teach = { spot = "Pressure, volume, moles and temperature of one gas, with one missing.",
    plan = { "Change units to atm, L, mol and K.", "Solve PV = nRT for the missing one.", "Round to the fewest sig figs." },
    warn = { "Temperature must be in kelvin.", "R = 0.08206 only works with atm and L." } },
  detect = function(ctx) if idealRead(ctx.raw) then return 150 end end,
  solve = function(ctx)
    local r, err = idealRead(ctx.raw)
    if not r then fail(err or "give three of P, V, n, T with units, like P = 2.0 atm V = 3.5 L T = 25 C find n") end
    local st = C.steps()
    local val, txt, sfs = { R = X.const.R[1] }, { R = "0.08206" }, {}
    local first = true
    for _, k in ipairs(r.given) do
      local q, want = r.v[k], GAS[k][2]
      val[k] = X.convert(q.v, q.unit, want)
      sfs[#sfs + 1] = q.sf
      if q.ut == want then txt[k] = q.text
      else
        if first then C.sec(st, "Change the units"); first = false end
        txt[k] = X.show(val[k], 5)
        C.step(st, "Change " .. k .. " to " .. want, k .. " = " .. q.text .. " " .. q.ut .. " = " .. txt[k] .. " " .. want, "The gas constant R uses atm, L, mol and K.")
      end
    end
    local num, den
    local t = r.t
    if t == "P" then num, den = { "n", "R", "T" }, { "V" }
    elseif t == "V" then num, den = { "n", "R", "T" }, { "P" }
    elseif t == "n" then num, den = { "P", "V" }, { "R", "T" }
    else num, den = { "P", "V" }, { "n", "R" } end
    local function build(map)
      local a, b = {}, {}
      for i, k in ipairs(num) do a[i] = map[k] or k end
      for i, k in ipairs(den) do b[i] = map[k] or k end
      return ratio(a, b)
    end
    local x = 1
    for _, k in ipairs(num) do x = x * val[k] end
    for _, k in ipairs(den) do x = x / val[k] end
    C.sec(st, "Solve PV = nRT")
    C.step(st, "Formula", "PV = nRT", "The ideal gas law.")
    C.step(st, "R", "R = 0.08206 L*atm/(mol*K)", "The gas constant.")
    C.step(st, "Solve for " .. t, t .. " = " .. build({}), "Get " .. t .. " alone.")
    C.step(st, "Substitute", t .. " = " .. build(txt), "Put in the numbers.")
    local sf = X.minsf(unpack(sfs))
    local u = GAS[t][2]
    C.step(st, "Calculate", t .. " = " .. X.show(x, 6) .. " " .. u)
    local out = t .. " = " .. rnd(x, sf, u)
    C.step(st, "Round to " .. sf .. " sig fig" .. (sf == 1 and "" or "s"), t .. " = " .. X.show(x, 6) .. " " .. APPROX .. " " .. rnd(x, sf, u), "The fewest sig figs in the numbers given.").key = true
    return C.one("Ideal gas law", nil, out, st)
  end,
}

local LAWS = { { "PV", "Boyle's law" }, { "VT", "Charles's law" }, { "PT", "Gay-Lussac's law" }, { "PVT", "combined gas law" } }
local function lawRead(raw)
  local v, bad, tk = gasRead(raw)
  local n = 0
  for k in pairs(v) do if #k ~= 2 then return nil end; n = n + 1 end
  if n < 3 or (tk and #tk ~= 2) then return nil end
  for _, L in ipairs(LAWS) do
    local req, ok, miss = {}, true, {}
    for b in L[1]:gmatch(".") do req[#req + 1] = b .. "1"; req[#req + 1] = b .. "2" end
    local inreq = {}
    for _, k in ipairs(req) do inreq[k] = true; if not v[k] or k == tk then miss[#miss + 1] = k end end
    for k in pairs(v) do if k ~= tk and not inreq[k] then ok = false end end
    if ok and #miss == 1 and (not tk or miss[1] == tk) then return { law = L, v = v, t = miss[1], req = req } end
  end
end

local LK = { "P1", "V1", "T1", "P2", "V2", "T2" }
C.add {
  id = "gaslaw", verbs = { "Find" }, group = G, name = "Gas laws (Boyle, Charles)",
  example = "P1 = 1.0 atm V1 = 2.0 L P2 = 0.50 atm find V2",
  form = { fields = gform(LK, { P1 = "like 1.0 atm", V1 = "like 2.0 L", T1 = "like 300 K", P2 = "like 0.50 atm", V2 = "like 4.0 L", T2 = "like 350 K" }),
    build = gbuild(LK), fill = gfill(LK) },
  formula = { "Boyle (T, n fixed): P1V1 = P2V2", "Charles (P, n fixed): V1/T1 = V2/T2", "Gay-Lussac (V, n fixed): P1/T1 = P2/T2",
    "Combined: P1V1/T1 = P2V2/T2", "T in kelvin" },
  teach = { spot = "A gas before and after a change, with numbers 1 and 2.",
    plan = { "Note what stays the same to pick the law.", "Change T to kelvin.", "Solve for the missing value." },
    warn = { "Temperatures must be in kelvin.", "Both states need matching units." } },
  detect = function(ctx) if lawRead(ctx.raw) then return 150 end end,
  solve = function(ctx)
    local r = lawRead(ctx.raw)
    if not r then fail("give P1 V1 T1 P2 V2 T2 with units, all but one, like P1 = 1.0 atm V1 = 2.0 L P2 = 0.5 atm find V2") end
    local st = C.steps()
    local B = r.law[1]
    local tb, ti = r.t:sub(1, 1), tonumber(r.t:sub(2))
    local f = {}
    for i = 1, 2 do
      local nm = {}
      for b in B:gmatch("[PV]") do nm[#nm + 1] = b .. i end
      f[i] = B:find("T") and ratio(nm, { "T" .. i }) or join(nm)
    end
    C.sec(st, "Pick the law")
    C.step(st, r.law[2], f[1] .. " = " .. f[2], r.law[2] == "combined gas law" and "Pressure, volume and temperature all change." or
      ((B == "PV" and "Temperature and moles stay the same." ) or (B == "VT" and "Pressure and moles stay the same.") or "Volume and moles stay the same."))
    local ref, val, txt, sfs, first = {}, {}, {}, {}, true
    for _, k in ipairs(r.req) do
      local q = r.v[k]
      if q and k ~= r.t then
        local b = k:sub(1, 1)
        sfs[#sfs + 1] = q.sf
        if b == "T" then
          val[k] = X.toSI(q.v, q.unit)
          if q.ut == "K" then txt[k] = q.text else
            if first then C.sec(st, "Change the units"); first = false end
            txt[k] = X.show(val[k], 5)
            C.step(st, "Change " .. k .. " to K", k .. " = " .. q.text .. " " .. q.ut .. " = " .. txt[k] .. " K", "Gas law temperatures are in kelvin.")
          end
        else
          ref[b] = ref[b] or q
          local u = ref[b]
          val[k] = X.convert(q.v, q.unit, u.unit)
          if q.ut == u.ut then txt[k] = q.text else
            if first then C.sec(st, "Change the units"); first = false end
            txt[k] = X.show(val[k], 5)
            C.step(st, "Change " .. k .. " to " .. u.ut, k .. " = " .. q.text .. " " .. q.ut .. " = " .. txt[k] .. " " .. u.ut, "Both states use the same unit.")
          end
        end
      end
    end
    local o = 3 - ti
    local num, den = {}, {}
    if tb == "T" then
      for b in B:gmatch("[PV]") do num[#num + 1] = b .. ti; den[#den + 1] = b .. o end
      num[#num + 1] = "T" .. o
    else
      for b in B:gmatch("[PV]") do
        num[#num + 1] = b .. o
        if b ~= tb then den[#den + 1] = b .. ti end
      end
      if B:find("T") then num[#num + 1] = "T" .. ti; den[#den + 1] = "T" .. o end
    end
    local function build(map)
      local a, b = {}, {}
      for i, k in ipairs(num) do a[i] = map[k] or k end
      for i, k in ipairs(den) do b[i] = map[k] or k end
      return ratio(a, b)
    end
    local x = 1
    for _, k in ipairs(num) do x = x * val[k] end
    for _, k in ipairs(den) do x = x / val[k] end
    C.sec(st, "Solve for " .. r.t)
    C.step(st, "Solve for " .. r.t, r.t .. " = " .. build({}), "Get " .. r.t .. " alone.")
    C.step(st, "Substitute", r.t .. " = " .. build(txt), "Put in the numbers.")
    local sf = X.minsf(unpack(sfs))
    local out, full
    if tb == "T" then
      local sib = r.v["T" .. o]
      C.step(st, "Calculate", r.t .. " = " .. X.show(x, 6) .. " K")
      if sib.unit.off then
        local c = X.convert(x, "K", sib.unit)
        C.step(st, "Back to " .. sib.ut, r.t .. " = " .. X.show(x, 6) .. " K = " .. X.show(c, 6) .. " " .. sib.ut, "Give the answer in the unit you were given.")
        x, out = c, sib.ut
      else out = "K" end
    else
      out = ref[tb].ut
      C.step(st, "Calculate", r.t .. " = " .. X.show(x, 6) .. " " .. out)
    end
    full = X.show(x, 6) .. " " .. out
    local ans = r.t .. " = " .. rnd(x, sf, out)
    C.step(st, "Round to " .. sf .. " sig fig" .. (sf == 1 and "" or "s"), r.t .. " = " .. full .. " " .. APPROX .. " " .. rnd(x, sf, out), "The fewest sig figs in the numbers given.").key = true
    return C.one(r.law[2]:gsub("^%l", string.upper), nil, ans, st)
  end,
}

---------------------------------------------------------------- solutions
-- A formula token right after a mass, or the first likely formula (2+ capitals or a digit) in the text.
local function formulaIn(s, from)
  local f = s:match("^%s*(" .. FTOK .. ")", from or 1)
  if f and CD.isFormula(f) then return f end
  for w in s:gmatch(FTOK) do
    if (w:find("%d") or w:find("%u.*%u")) and CD.isFormula(w) then return w end
  end
end

local function molRead(raw)
  local s = raw:gsub("%f[%a]grams?%f[%A]", "g"):gsub("%f[%a]moles?%f[%A]", "mol"):gsub("%f[%a]lit[er]+s?%f[%A]", "L")
  local m = {}
  for _, q in ipairs(X.quantities(s)) do
    local k = q.unit and ({ [KC] = "c", [KN] = "n", [KM] = "m", [KV] = "v" })[q.unit.key]
    if k then
      if m[k] then return nil end
      m[k] = q
      if k == "m" then m.f = formulaIn(s, q.b + 1) end
    end
  end
  if m.m and m.n then return nil end
  local cats = (m.c and 1 or 0) + ((m.m or m.n) and 1 or 0) + (m.v and 1 or 0)
  local low = " " .. raw:lower() .. " "
  if cats < 2 or not (m.c or low:find("molarity") or low:find("molar") or low:find("concentration")) then return nil end
  local w = low:match("find%s+(%a+)") or low:match("calculate%s+(%a+)") or low:match("for%s+(%a+)")
  m.want = w
  m.s = s
  return m
end

local function qtext(q) return q and (q.text .. " " .. q.ut) end

C.add {
  id = "molarity", verbs = { "Find" }, group = G, name = "Molarity",
  example = "molarity 5.0 g NaCl in 250 mL",
  form = { fields = { { k = "a", label = "Amount", kind = "expr", optional = true, hint = "like 5.0 g NaCl or 0.25 mol" },
    { k = "v", label = "Volume", kind = "expr", optional = true, hint = "like 250 mL" },
    { k = "c", label = "Molarity", kind = "expr", optional = true, hint = "like 0.34 M; blank to find it" } },
    build = function(v)
      local t = { "molarity" }
      for _, k in ipairs({ "a", "v", "c" }) do if v[k] and v[k] ~= "" then t[#t + 1] = v[k] end end
      return join(t, " ")
    end,
    fill = function(ctx)
      local m = molRead(ctx.raw)
      if not m then return nil end
      return { a = m.m and (qtext(m.m) .. " " .. (m.f or "")) or qtext(m.n), v = qtext(m.v), c = qtext(m.c) }
    end },
  formula = { "M = n/V", "n = M * V", "V = n/M", "n = grams / molar mass", "M in mol/L, V in L" },
  teach = { spot = "Moles or grams of a solute, a volume of solution, and a concentration in M.",
    plan = { "Change grams to moles with the molar mass.", "Change the volume to liters.", "Use M = n/V (or rearrange)." },
    warn = { "Volume is liters of solution, not of solvent.", "Change mL to L first." } },
  detect = function(ctx) if not readEq(ctx.raw) and molRead(ctx.raw) then return 150 end end,
  solve = function(ctx)
    local m = molRead(ctx.raw)
    if not m then fail("give two of: amount (g with formula, or mol), volume, molarity") end
    if m.c and (m.m or m.n) and m.v then fail("leave one of amount, volume, molarity out to find it") end
    local st = C.steps()
    local sfs = {}
    for _, k in ipairs({ "c", "m", "n", "v" }) do if m[k] then sfs[#sfs + 1] = m[k].sf end end
    local sf = X.minsf(unpack(sfs))
    local t = {}
    local n, V, Mc
    C.sec(st, "Get n, V and M")
    local term
    if m.f then
      local ok, counts, order = pcall(CD.parse, m.f)
      if ok then term = { f = m.f, counts = counts, order = order } end
    end
    if m.m then
      if not term then fail("type the formula after the grams, like 5.0 g NaCl") end
      local g = X.convert(m.m.v, m.m.unit, "g")
      if m.m.ut ~= "g" then C.step(st, "Change to grams", qtext(m.m) .. " = " .. X.show(g, 6) .. " g") end
      local M = molar(st, term)
      n = g / M
      C.step(st, "Grams to moles", "n = " .. X.show(g, 6) .. "/" .. X.show(M, 6) .. " = " .. X.show(n, 6) .. " mol", "Divide the mass by the molar mass.")
    elseif m.n then
      n = X.convert(m.n.v, m.n.unit, "mol")
      if m.n.ut ~= "mol" then C.step(st, "Change to mol", qtext(m.n) .. " = " .. X.show(n, 6) .. " mol") end
    end
    if m.v then
      V = X.convert(m.v.v, m.v.unit, "L")
      if m.v.ut ~= "L" then C.step(st, "Change to liters", "V = " .. qtext(m.v) .. " = " .. X.show(V, 6) .. " L", "Molarity uses liters.") end
    end
    if m.c then
      Mc = X.convert(m.c.v, m.c.unit, "M")
      if m.c.ut ~= "M" and m.c.ut ~= "mol/L" then C.step(st, "Change to M", "M = " .. qtext(m.c) .. " = " .. X.show(Mc, 6) .. " M") end
    end
    local out, full
    C.sec(st, "Solve")
    if not Mc then
      C.step(st, "Formula", "M = n/V", "Molarity is moles per liter.")
      Mc = n / V
      C.step(st, "Substitute", "M = " .. X.show(n, 6) .. "/" .. X.show(V, 6) .. " = " .. X.show(Mc, 6) .. " mol/L")
      out, full = "M = " .. rnd(Mc, sf, "mol/L"), "M = " .. X.show(Mc, 6) .. " mol/L"
    elseif not V then
      C.step(st, "Formula", "V = n/M", "Rearrange M = n/V.")
      V = n / Mc
      C.step(st, "Substitute", "V = " .. X.show(n, 6) .. "/" .. X.show(Mc, 6) .. " = " .. X.show(V, 6) .. " L")
      out, full = "V = " .. rnd(V, sf, "L"), "V = " .. X.show(V, 6) .. " L"
    else
      C.step(st, "Formula", "n = M * V", "Rearrange M = n/V.")
      n = Mc * V
      C.step(st, "Substitute", "n = " .. X.show(Mc, 6) .. " * " .. X.show(V, 6) .. " = " .. X.show(n, 6) .. " mol")
      out, full = "n = " .. rnd(n, sf, "mol"), "n = " .. X.show(n, 6) .. " mol"
      local w = m.want or ""
      if w:find("^g") or w:find("^mass") then
        if not term then
          local f = formulaIn(m.s)
          if f then local c, o = CD.parse(f); term = { f = f, counts = c, order = o } end
        end
        if not term then fail("type the formula of the solute, like find grams NaCl") end
        local M = molar(st, term)
        local g = n * M
        C.step(st, "Moles to grams", "m = " .. X.show(n, 6) .. " * " .. X.show(M, 6) .. " = " .. X.show(g, 6) .. " g", "Multiply by the molar mass.")
        out, full = "m = " .. rnd(g, sf, "g " .. term.f), "m = " .. X.show(g, 6) .. " g " .. term.f
      end
    end
    C.step(st, "Round to " .. sf .. " sig fig" .. (sf == 1 and "" or "s"), full .. " " .. APPROX .. " " .. out:gsub("^%a+ = ", ""), "The fewest sig figs in the numbers given.").key = true
    return C.one("Molarity", nil, out, st)
  end,
}

local DK = { "M1", "V1", "M2", "V2" }
local function dilRead(raw)
  local v, tk = {}, nil
  for name, q in pairs(X.assigns(raw)) do
    local b, i = name:match("^([MmCcVv])([12])$")
    if b then
      b = b:upper() == "V" and "V" or "M"
      if q.unit and q.unit.key == (b == "V" and KV or KC) then v[b .. i] = q end
    end
  end
  local t = raw:match("%f[%a][Ff]ind%s+(%a%d)%f[%W]") or raw:match("[Ss]olve%s+for%s+(%a%d)%f[%W]")
  if t then
    local b, i = t:match("^([MmCcVv])([12])$")
    if b then tk = (b:upper() == "V" and "V" or "M") .. i end
  end
  local given = {}
  for _, k in ipairs(DK) do if v[k] and k ~= tk then given[#given + 1] = k end end
  if #given ~= 3 then return nil end
  if not tk then for _, k in ipairs(DK) do if not v[k] then tk = k end end end
  return { v = v, t = tk, given = given }
end

C.add {
  id = "dilution", verbs = { "Find" }, group = G, name = "Dilution",
  example = "M1 = 2.0 M V1 = 50 mL M2 = 0.50 M find V2",
  form = { fields = gform(DK, { M1 = "like 2.0 M", V1 = "like 50 mL", M2 = "like 0.50 M", V2 = "like 200 mL" }),
    build = gbuild(DK),
    fill = function(ctx)
      local r = dilRead(ctx.raw)
      if not r then return nil end
      local o = {}
      for _, k in ipairs(DK) do o[k] = r.v[k] and (r.v[k].text .. " " .. r.v[k].ut) end
      return o
    end },
  formula = { "M1 V1 = M2 V2", "M2 = M1 V1/V2", "V2 = M1 V1/M2", "Moles of solute stay the same" },
  teach = { spot = "A solution made weaker by adding water: a concentration and volume before and after.",
    plan = { "Moles before = moles after, so M1 V1 = M2 V2.", "Both volumes in the same unit.", "Solve for the missing one." },
    warn = { "V2 is the total volume, not the water added.", "Concentration always drops when you dilute." } },
  detect = function(ctx) if dilRead(ctx.raw) then return 150 end end,
  solve = function(ctx)
    local r = dilRead(ctx.raw)
    if not r then fail("give three of M1, V1, M2, V2 with units, like M1 = 2.0 M V1 = 50 mL M2 = 0.50 M find V2") end
    local st = C.steps()
    local val, txt, sfs, ref = {}, {}, {}, nil
    local first = true
    for _, k in ipairs(r.given) do
      local q = r.v[k]
      sfs[#sfs + 1] = q.sf
      if k:sub(1, 1) == "V" then
        ref = ref or q
        val[k] = X.convert(q.v, q.unit, ref.unit)
        if q.ut == ref.ut then txt[k] = q.text else
          if first then C.sec(st, "Change the units"); first = false end
          txt[k] = X.show(val[k], 5)
          C.step(st, "Change " .. k .. " to " .. ref.ut, k .. " = " .. q.text .. " " .. q.ut .. " = " .. txt[k] .. " " .. ref.ut, "Both volumes in one unit.")
        end
      else
        val[k] = X.convert(q.v, q.unit, "M")
        if q.ut == "M" or q.ut == "mol/L" then txt[k] = q.text else
          if first then C.sec(st, "Change the units"); first = false end
          txt[k] = X.show(val[k], 5)
          C.step(st, "Change " .. k .. " to M", k .. " = " .. q.text .. " " .. q.ut .. " = " .. txt[k] .. " M", "Use mol/L.")
        end
      end
    end
    local t = r.t
    local num, den
    local o = t:sub(2) == "1" and "2" or "1"
    local b = t:sub(1, 1)
    -- M1 V1 = M2 V2: the other state's M and V on top, the known one of this state below
    num = { "M" .. o, "V" .. o }
    den = { (b == "M" and "V" or "M") .. t:sub(2) }
    local function build(map)
      local a, d = {}, {}
      for i, k in ipairs(num) do a[i] = map[k] or k end
      for i, k in ipairs(den) do d[i] = map[k] or k end
      return ratio(a, d)
    end
    local x = 1
    for _, k in ipairs(num) do x = x * val[k] end
    for _, k in ipairs(den) do x = x / val[k] end
    C.sec(st, "Solve")
    C.step(st, "Formula", "M1 * V1 = M2 * V2", "The moles of solute don't change when you add water.")
    C.step(st, "Solve for " .. t, t .. " = " .. build({}), "Get " .. t .. " alone.")
    C.step(st, "Substitute", t .. " = " .. build(txt), "Put in the numbers.")
    local sf = X.minsf(unpack(sfs))
    local u = b == "M" and "mol/L" or ref.ut
    C.step(st, "Calculate", t .. " = " .. X.show(x, 6) .. " " .. u)
    local out = t .. " = " .. rnd(x, sf, u)
    C.step(st, "Round to " .. sf .. " sig fig" .. (sf == 1 and "" or "s"), t .. " = " .. X.show(x, 6) .. " " .. u .. " " .. APPROX .. " " .. rnd(x, sf, u), "The fewest sig figs in the numbers given.").key = true
    if b == "V" and t == "V2" and x < val.V1 then C.step(st, "Check", "V2 < V1", "A dilution should make more volume.").check = "bad" end
    return C.one("Dilution", nil, out, st)
  end,
}

---------------------------------------------------------------- pH
local PHK = {
  { "poh", "pOH", "poh%s*[=:]?%s*()" },
  { "ph", "pH", "%f[%a]ph%f[%A]%s*[=:]?%s*()" },
  { "h", "[H+]", "%[h3?o?%+?%]%s*[=:]?%s*()" },
  { "oh", "[OH-]", "%[oh%-?%]%s*[=:]?%s*()" },
}
local function phRead(raw)
  local s = raw:gsub("\226\136\146", "-")
  local low = s:lower()
  local found
  for _, k in ipairs(PHK) do
    local _, _, pos = low:find(k[3])
    if pos then
      local q = X.quantities(s:sub(pos))[1]
      if q and q.a == 1 then
        if found then return nil end
        found = { k = k[1], q = q }
      end
    end
  end
  if not found then return nil end
  for _, k in ipairs(PHK) do
    if low:find("find%s+" .. k[1]:gsub("^h$", "%%[h"):gsub("^oh$", "%%[oh")) or low:find("calculate%s+" .. k[1]:gsub("^h$", "%%[h"):gsub("^oh$", "%%[oh")) then found.want = k[1] end
  end
  return found
end

C.add {
  id = "ph", verbs = { "Find" }, group = G, name = "pH and pOH",
  example = "[H+] = 3.2x10^-4 M",
  form = { fields = { { k = "a", label = "Value", kind = "expr", hint = "like pH = 3.50 or [OH-] = 2.5e-4 M" } },
    build = function(v) return v.a end,
    fill = function(ctx) return phRead(ctx.raw) and { a = ctx.raw } end },
  formula = { "pH = -log[H+]", "pOH = -log[OH-]", "pH + pOH = 14", "[H+] * [OH-] = 1.0e-14", "pH < 7 acid, 7 neutral, > 7 base",
    "pH decimal places = sig figs in [H+]" },
  teach = { spot = "A pH, pOH, [H+] or [OH-] value.",
    plan = { "Get pH or pOH with -log, or the concentration with 10^-x.", "Use pH + pOH = 14 for the other one.", "Round: decimals in pH = sig figs in the concentration." },
    warn = { "Only the digits after the decimal point of a pH are significant.", "pH 7 is neutral at 25 C." } },
  detect = function(ctx) if phRead(ctx.raw) then return 150 end end,
  solve = function(ctx)
    local r = phRead(ctx.raw)
    if not r then fail("type one value, like pH = 3.5 or [H+] = 1.0e-3 M") end
    local q = r.q
    local st = C.steps()
    local ph, poh, h, oh, sf
    C.sec(st, "Work it out")
    if r.k == "h" or r.k == "oh" then
      if q.v <= 0 then fail("a concentration must be more than 0") end
      sf = q.sf
      if r.k == "h" then
        h = q.v; ph = -math.log10(h); poh = 14 - ph; oh = 1e-14 / h
        C.step(st, "pH from [H+]", "pH = -log(" .. q.text .. ") = " .. X.show(ph, 6), "pH is minus the log of [H+].")
        C.step(st, "pOH", "pOH = 14 - " .. X.show(ph, 6) .. " = " .. X.show(poh, 6), "pH + pOH = 14.")
        C.step(st, "[OH-]", "[OH-] = 10^-" .. X.show(poh, 6) .. " = " .. X.sci(oh, 4) .. " M", "Same as 1.0e-14/[H+].")
      else
        oh = q.v; poh = -math.log10(oh); ph = 14 - poh; h = 1e-14 / oh
        C.step(st, "pOH from [OH-]", "pOH = -log(" .. q.text .. ") = " .. X.show(poh, 6), "pOH is minus the log of [OH-].")
        C.step(st, "pH", "pH = 14 - " .. X.show(poh, 6) .. " = " .. X.show(ph, 6), "pH + pOH = 14.")
        C.step(st, "[H+]", "[H+] = 10^-" .. X.show(ph, 6) .. " = " .. X.sci(h, 4) .. " M", "Same as 1.0e-14/[OH-].")
      end
    else
      sf = math.max(1, q.places)
      if r.k == "ph" then
        ph = q.v; poh = 14 - ph
        C.step(st, "pOH", "pOH = 14 - " .. q.text .. " = " .. X.show(poh, 6), "pH + pOH = 14.")
      else
        poh = q.v; ph = 14 - poh
        C.step(st, "pH", "pH = 14 - " .. q.text .. " = " .. X.show(ph, 6), "pH + pOH = 14.")
      end
      h, oh = 10 ^ -ph, 10 ^ -poh
      C.step(st, "[H+]", "[H+] = 10^-" .. X.show(ph, 6) .. " = " .. X.sci(h, 4) .. " M", "Undo the log with 10 to the minus pH.")
      C.step(st, "[OH-]", "[OH-] = 10^-" .. X.show(poh, 6) .. " = " .. X.sci(oh, 4) .. " M", "Same for pOH.")
    end
    local kind = math.abs(ph - 7) < 1e-9 and "neutral" or (ph < 7 and "acidic" or "basic")
    local places = (r.k == "h" or r.k == "oh") and sf or q.places
    local function P(v) return X.roundPlaces(v, places) end
    local function Cc(v) return X.sci(v, sf) .. " M" end
    local ans = { ph = "pH = " .. P(ph), poh = "pOH = " .. P(poh), h = "[H+] = " .. Cc(h), oh = "[OH-] = " .. Cc(oh) }
    C.sec(st, "Round and classify")
    C.step(st, "Round", "", (r.k == "h" or r.k == "oh") and ("pH gets " .. places .. " decimal place" .. (places == 1 and "" or "s") .. ", like the sig figs in the concentration.")
      or ("Concentrations get " .. sf .. " sig fig" .. (sf == 1 and "" or "s") .. ", like the decimals in the pH.")).grid = {
      rows = { { "pH", P(ph) }, { "pOH", P(poh) }, { "[H+]", Cc(h) }, { "[OH-]", Cc(oh) } } }
    C.step(st, "Acid or base", kind, kind == "neutral" and "pH 7: [H+] equals [OH-]." or (kind == "acidic" and "pH below 7: more H+ than OH-." or "pH above 7: more OH- than H+.")).key = true
    local want = r.want or ({ h = "ph", oh = "ph", ph = "h", poh = "ph" })[r.k]
    if want == r.k then want = "ph" end
    local out = ans[want] .. " (" .. kind .. ")"
    return C.one("pH", nil, out, st)
  end,
}

---------------------------------------------------------------- Lewis structures and VSEPR
local EN = { H = 2.20, B = 2.04, C = 2.55, N = 3.04, O = 3.44, F = 3.98, Si = 1.90, P = 2.19, S = 2.58, Cl = 3.16, Br = 2.96, I = 2.66,
  Se = 2.55, As = 2.18, Xe = 2.60, Be = 1.57, Al = 1.61 }
local HAL = { F = true, Cl = true, Br = true, I = true }
local SHORT = { B = true, Be = true, Al = true }

local function valence(sym)
  if sym == "He" then return 2 end
  local e = CD.bySym[sym]
  local g = e.group
  if g == 1 or g == 2 then return g end
  if g and g >= 13 then return g - 10 end
  fail("can't draw " .. sym .. ": only main-group elements")
end

local SHAPES = {
  ["2:0"] = { "linear", "linear", "180" .. DEG }, ["3:0"] = { "trigonal planar", "trigonal planar", "120" .. DEG },
  ["3:1"] = { "trigonal planar", "bent", "less than 120" .. DEG }, ["4:0"] = { "tetrahedral", "tetrahedral", "109.5" .. DEG },
  ["4:1"] = { "tetrahedral", "trigonal pyramidal", "less than 109.5" .. DEG }, ["4:2"] = { "tetrahedral", "bent", "less than 109.5" .. DEG },
  ["5:0"] = { "trigonal bipyramidal", "trigonal bipyramidal", "90" .. DEG .. " and 120" .. DEG },
  ["5:1"] = { "trigonal bipyramidal", "seesaw", "less than 90" .. DEG .. " and 120" .. DEG },
  ["5:2"] = { "trigonal bipyramidal", "T-shaped", "less than 90" .. DEG }, ["5:3"] = { "trigonal bipyramidal", "linear", "180" .. DEG },
  ["6:0"] = { "octahedral", "octahedral", "90" .. DEG }, ["6:1"] = { "octahedral", "square pyramidal", "less than 90" .. DEG },
  ["6:2"] = { "octahedral", "square planar", "90" .. DEG },
}
local SYMM = { ["2:0"] = 1, ["3:0"] = 1, ["4:0"] = 1, ["5:0"] = 1, ["5:3"] = 1, ["6:0"] = 1, ["6:2"] = 1 }

local SKIP = { lewis = 1, dot = 1, structure = 1, structures = 1, vsepr = 1, shape = 1, shapes = 1, geometry = 1, molecular = 1, ["of"] = 1,
  ["for"] = 1, the = 1, molecule = 1, ion = 1, draw = 1, ["and"] = 1, electron = 1, domain = 1, domains = 1 }
local function fRead(raw)
  local t = {}
  for w in raw:gmatch("%S+") do if not SKIP[w:lower()] then t[#t + 1] = w end end
  local f = join(t, " ")
  if f == "" then return nil end
  local b, d, sg = f:match("^(.-)%^(%d*)([%+%-])$")
  if not b then b, d, sg = f:match("^(.-)%s+(%d*)([%+%-])$") end
  if not b then b, sg = f:match("^(.*[%w%)%]])([%+%-])$"); d = "" end
  if not b then return f, 0 end
  return b, (d == "" and 1 or tonumber(d)) * (sg == "+" and 1 or -1)
end

local function lewis(body, charge)
  local counts, order = CD.parse(body)
  local best
  for _, s in ipairs(order) do
    if counts[s] == 1 and s ~= "H" then
      if not EN[s] then fail("no electronegativity stored for " .. s) end
      if not best or EN[s] < EN[best] then best = s end
    end
  end
  if not best then fail("needs one central atom (not H) that appears once, like CO2 or NH3") end
  local outers, tot = {}, 0
  for _, s in ipairs(order) do
    tot = tot + valence(s) * counts[s]
    if s ~= "H" and not EN[s] then fail("no electronegativity stored for " .. s) end
    for _ = 1, counts[s] - (s == best and 1 or 0) do outers[#outers + 1] = { sym = s, bond = 1 } end
  end
  if counts.H and counts.H > 0 and best ~= "C" then
    for _, o in ipairs(outers) do if o.sym == "O" and best ~= "O" then fail("H on oxygen (an acid) isn't supported: one central atom only") end end
  end
  local n = #outers
  if n < 2 then fail("needs at least two atoms around the center, like CO2 or H2O") end
  local total0, nonH = tot, 0
  tot = tot - charge
  for _, o in ipairs(outers) do if o.sym ~= "H" then nonH = nonH + 1 end end
  local r = tot - 2 * n - 6 * nonH
  if r < 0 then fail("can't give every outer atom an octet: this isn't a single-center structure") end
  if r % 2 ~= 0 then fail("odd number of electrons (a radical) isn't supported") end
  local period = CD.bySym[best].period
  local c0 = 2 * n + r
  local conv = 0
  if c0 > 8 and period == 2 then fail(best .. " can't hold more than 8 electrons") end
  if c0 < 8 and not SHORT[best] then
    local need = (8 - c0) / 2
    for _ = 1, need do
      local pick
      for _, o in ipairs(outers) do
        if o.sym ~= "H" and not HAL[o.sym] and o.bond < 3 and (not pick or o.bond < pick.bond) then pick = o end
      end
      if not pick then fail("can't complete the octet of " .. best) end
      pick.bond = pick.bond + 1; conv = conv + 1
    end
  end
  table.sort(outers, function(a, b) return a.bond > b.bond end)
  for _, o in ipairs(outers) do o.lone = o.sym == "H" and 0 or (8 - 2 * o.bond) / 2 end
  return { center = best, outers = outers, n = n, counts = counts, order = order, charge = charge, total0 = total0, total = tot, r = r, lp = r / 2,
    conv = conv, c0 = c0, period = period, domains = n + r / 2, nonH = nonH }
end

local function marks(k) return string.rep(":", k) end
local SLOTS = { { 3, 1, 3, 2, "-" }, { 3, 5, 3, 4, "-" }, { 1, 3, 2, 3, "|" }, { 5, 3, 4, 3, "|" }, { 1, 1, 2, 2, "\\" }, { 5, 5, 4, 4, "\\" } }
local function lewisGrid(L)
  local g = {}
  for r = 1, 5 do g[r] = { "", "", "", "", "" } end
  g[3][3] = L.center .. marks(L.lp)
  for i, o in ipairs(L.outers) do
    local s = SLOTS[i]
    if not s then fail("more than 6 outer atoms isn't supported") end
    g[s[1]][s[2]] = i == 1 and (marks(o.lone) .. o.sym) or (o.sym .. marks(o.lone))
    g[s[3]][s[4]] = s[5] == "-" and ({ "-", "=", "#" })[o.bond] or (s[5] == "|" and ({ "|", "||", "|||" })[o.bond] or "\\")
  end
  local function empty(rows, i, byCol)
    for j = 1, #rows do if (byCol and rows[j][i] or rows[i][j]) ~= "" then return false end end
    return true
  end
  local a, b = 1, 5
  while empty(g, a) do a = a + 1 end
  while empty(g, b) do b = b - 1 end
  local c, d = 1, 5
  while empty(g, c, true) do c = c + 1 end
  while empty(g, d, true) do d = d - 1 end
  local rows = {}
  for r = a, b do
    local row = {}
    for k = c, d do row[#row + 1] = g[r][k] end
    rows[#rows + 1] = row
  end
  return { rows = rows }
end

local function lewisText(L)
  local sym = { "-", "=", "#" }
  local o = L.outers
  local t
  if #o == 2 then t = o[1].sym .. sym[o[1].bond] .. L.center .. sym[o[2].bond] .. o[2].sym
  else
    local p = {}
    for i, x in ipairs(o) do p[i] = "(" .. sym[x.bond] .. x.sym .. ")" end
    t = L.center .. join(p, "")
  end
  if L.charge ~= 0 then t = t .. " (" .. math.abs(L.charge) .. (L.charge > 0 and "+" or "-") .. ")" end
  return t
end

local function polarity(L, sh, key)
  if L.charge ~= 0 then return "ion" end
  local same = true
  for _, o in ipairs(L.outers) do if o.sym ~= L.outers[1].sym then same = false end end
  return (same and SYMM[key]) and "nonpolar" or "polar"
end

local function lewisSteps(f, charge)
  local L = lewis(f, charge)
  local st = C.steps()
  C.sec(st, "Count the valence electrons")
  local p, w = {}, {}
  for _, s in ipairs(L.order) do
    p[#p + 1] = L.counts[s] == 1 and tostring(valence(s)) or (L.counts[s] .. "(" .. valence(s) .. ")")
    w[#w + 1] = s .. " " .. valence(s)
  end
  C.step(st, "Add the valence electrons", join(p, " + ") .. " = " .. L.total0, "From each group number: " .. join(w, ", ") .. ".")
  if charge ~= 0 then
    C.step(st, "Adjust for the charge", L.total0 .. (charge < 0 and " + " or " - ") .. math.abs(charge) .. " = " .. L.total,
      charge < 0 and "Each extra minus charge adds an electron." or "Each plus charge removes an electron.")
  end
  C.sec(st, "Skeleton and bonds")
  C.step(st, "Center atom", L.center, "The least electronegative atom goes in the middle. H never does.")
  C.step(st, "Single bonds to each outer atom", L.n .. " bonds * 2 = " .. 2 * L.n .. " e, left " .. L.total - 2 * L.n, "Each bond is a shared pair (2 electrons).")
  C.sec(st, "Lone pairs")
  C.step(st, "Fill the outer atoms to 8 (H to 2)", L.nonH .. " * 6 = " .. 6 * L.nonH .. " e, left " .. L.r,
    "Each outer atom except H gets 3 lone pairs.")
  if L.r > 0 then C.step(st, "Leftover go on the center", L.r .. " e = " .. L.lp .. " lone pair" .. (L.lp == 1 and "" or "s"), "Put what is left on the center atom.") end
  if L.conv > 0 then
    local kinds = {}
    for _, o in ipairs(L.outers) do if o.bond > 1 then kinds[#kinds + 1] = L.center .. ({ "", "=", "#" })[o.bond] .. o.sym end end
    C.step(st, L.center .. " has only " .. L.c0 .. " e: share more", "bonds: " .. join(kinds, ", "),
      "Turn an outer lone pair into a bond until " .. L.center .. " has 8. The multiple bond could sit on any equal outer atom (resonance).")
  elseif L.c0 > 8 then
    C.step(st, "Expanded octet", L.center .. " has " .. L.c0 .. " e", "Period 3 and below can hold more than 8 electrons.")
  elseif L.c0 < 8 then
    C.step(st, "Incomplete octet", L.center .. " has " .. L.c0 .. " e", L.center .. " can be stable with fewer than 8.")
  end
  C.sec(st, "Formal charge check")
  local bonds = L.n + L.conv
  local sum = valence(L.center) - L.r - bonds
  C.step(st, "Formal charge = valence - lone electrons - bonds", L.center .. ": " .. valence(L.center) .. " - " .. L.r .. " - " .. bonds .. " = " .. sum,
    "A good structure has formal charges near 0.")
  local seen = {}
  for _, o in ipairs(L.outers) do
    local key = o.sym .. o.bond
    if not seen[key] then
      seen[key] = true
      local fc = valence(o.sym) - 2 * o.lone - o.bond
      C.step(st, "Formal charge of " .. o.sym .. " (" .. ({ "single", "double", "triple" })[o.bond] .. " bond)", o.sym .. ": " .. valence(o.sym) .. " - " .. 2 * o.lone .. " - " .. o.bond .. " = " .. fc)
    end
  end
  local tot = sum
  for _, o in ipairs(L.outers) do tot = tot + valence(o.sym) - 2 * o.lone - o.bond end
  C.step(st, "Total", "sum = " .. tot .. ", charge = " .. charge, tot == charge and "The formal charges add up to the charge." or "Doesn't match the charge.").check = tot == charge and "ok" or "bad"
  C.sec(st, "Structure")
  C.step(st, "Draw it", "", "Each : is a lone pair. - single, = double, # triple bond.").grid = lewisGrid(L)
  st[#st].key = true
  local key = L.domains .. ":" .. L.lp
  local sh = SHAPES[key]
  if not sh then fail("shape for " .. L.domains .. " domains and " .. L.lp .. " lone pairs isn't in the table") end
  C.sec(st, "VSEPR shape")
  C.step(st, "Electron domains on " .. L.center, L.n .. " + " .. L.lp .. " = " .. L.domains, "A bond (single, double or triple) counts as one domain, and so does a lone pair.")
  C.step(st, "Bonding groups and lone pairs", L.n .. " bonding, " .. L.lp .. " lone", "Domains spread out as far apart as they can.")
  C.step(st, "Electron geometry", sh[1], L.domains .. " domains give " .. sh[1] .. ".")
  C.step(st, "Molecular shape", sh[2], "Name the shape by the atoms only; lone pairs are invisible.").key = true
  C.step(st, "Bond angle", sh[3], L.lp > 0 and "Lone pairs push harder than bonds, so angles shrink." or "All the domains are bonds.")
  local pol = polarity(L, sh, key)
  C.step(st, "Polar or nonpolar", pol, pol == "ion" and "A charged ion is not called polar or nonpolar." or (pol == "nonpolar"
    and "Same outer atoms in a symmetric shape: the pulls cancel." or "The pulls don't cancel (different outer atoms or lone pairs)."))
  return L, st, sh, pol
end

local function formOf(word)
  return { fields = { { k = "f", label = "Formula", kind = "expr", hint = "like CO2, NH3, SO4^2-" } },
    build = function(v) return word .. " " .. v.f end,
    fill = function(ctx) local f, c = fRead(ctx.raw); return f and { f = ctx.raw:gsub("^%s*%a+%s+", "") } end }
end

local function lewisOk(ctx, ...)
  if not X.has(ctx, ...) then return end
  local ok, b, c = pcall(fRead, ctx.raw)
  if ok and b and pcall(CD.parse, b) then return 150 end
end

local function lewisSolve(ctx, mode)
  local f, charge = fRead(ctx.raw)
  if not f then fail("type a formula, like lewis CO2") end
  local L, st, sh, pol = lewisSteps(f, charge)
  if mode == "lewis" then return C.one("Lewis structure", nil, lewisText(L), st) end
  return C.one("VSEPR shape", nil, sh[2] .. ", " .. sh[3] .. ", " .. pol, st)
end

C.add {
  id = "lewis", verbs = { "Find", "Write" }, group = G, name = "Lewis structure",
  example = "lewis CO2", form = formOf("lewis"),
  formula = { "Valence electrons from the group number", "Charge: add e for -, remove e for +", "Single bonds first, then fill octets",
    "Short of 8? make double or triple bonds", "Formal charge = valence - lone e - bonds" },
  teach = { spot = "A molecule or ion with one central atom and the words lewis or dot structure.",
    plan = { "Add up the valence electrons.", "Put the least electronegative atom in the middle and bond the others.", "Fill the outer octets, then the center.", "Make multiple bonds if the center is short." },
    warn = { "H only ever makes one bond.", "Period 3 and below may have more than 8 electrons." } },
  detect = function(ctx) return lewisOk(ctx, "lewis", "dot structure") end,
  solve = function(ctx) return lewisSolve(ctx, "lewis") end,
}

C.add {
  id = "vsepr", verbs = { "Find" }, group = G, name = "VSEPR shape",
  example = "vsepr NH3", form = formOf("vsepr"),
  formula = { "Count electron domains (bonds + lone pairs)", "2 linear, 3 trigonal planar, 4 tetrahedral",
    "5 trigonal bipyramidal, 6 octahedral", "Lone pairs shrink bond angles", "Symmetric with equal outer atoms: nonpolar" },
  teach = { spot = "A molecule or ion and the words vsepr, shape or geometry.",
    plan = { "Draw the Lewis structure.", "Count electron domains on the center.", "Subtract lone pairs to name the molecular shape." },
    warn = { "A double bond is still one domain.", "Shape ignores lone pairs; electron geometry counts them." } },
  detect = function(ctx) return lewisOk(ctx, "vsepr", "shape", "geometry") end,
  solve = function(ctx) return lewisSolve(ctx, "vsepr") end,
}

---------------------------------------------------------------- cards
C.card { id = "card-vsepr", group = G, name = "VSEPR shapes", body = [[
# VSEPR shapes
Domains = bonds + lone pairs on the center.

## 2 domains
- 0 lone: **linear** 180 deg (CO2)

## 3 domains
- 0 lone: **trigonal planar** 120 deg (BF3)
- 1 lone: **bent** under 120 deg (SO2)

## 4 domains
- 0 lone: **tetrahedral** 109.5 deg (CH4)
- 1 lone: **trigonal pyramidal** (NH3)
- 2 lone: **bent** (H2O)

## 5 domains
- 0 lone: **trigonal bipyramidal** 90 and 120 deg (PCl5)
- 1 lone: **seesaw** (SF4)
- 2 lone: **T-shaped** (ClF3)
- 3 lone: **linear** (XeF2)

## 6 domains
- 0 lone: **octahedral** 90 deg (SF6)
- 1 lone: **square pyramidal** (BrF5)
- 2 lone: **square planar** (XeF4)

Equal outer atoms in a symmetric shape: nonpolar.
[Lewis structure](solvr:lewis)  [VSEPR shape](solvr:vsepr)
]] }

C.card { id = "card-gassol", group = G, name = "Gas laws and solutions", body = [[
# Gas laws
- **PV = nRT**, R = 0.08206 L*atm/(mol*K)
- **Boyle** P1V1 = P2V2
- **Charles** V1/T1 = V2/T2
- **Gay-Lussac** P1/T1 = P2/T2
- **Combined** P1V1/T1 = P2V2/T2
- T in kelvin: K = C + 273.15
- 1 atm = 101.325 kPa = 760 mmHg

# Solutions
- **Molarity** M = mol/L
- **Dilution** M1V1 = M2V2
- Moles = grams / molar mass

# pH
- pH = -log[H+], pOH = -log[OH-]
- pH + pOH = 14, [H+][OH-] = 1.0e-14
- Below 7 acid, 7 neutral, above 7 base
- Decimals in pH = sig figs in the concentration

# Reactions
- Percent yield = actual/theoretical * 100
- Limiting reactant: smallest mol/coefficient
[Ideal gas law](solvr:idealgas)  [Molarity](solvr:molarity)  [pH](solvr:ph)
]] }
