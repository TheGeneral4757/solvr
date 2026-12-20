-- chem solvers: elements, electron configuration, molar mass, percent composition, mole conversions, naming.
-- Run with the bank: lua5.1 test/bank.lua
local C, I, X, CD = req("core"), req("input"), req("sci"), req("chemdata")
local G = "Chem"
local APPROX = "\226\137\136"

local function set(s) local t = {} for w in s:gmatch("%S+") do t[w] = true end return t end
-- Raw text without the stop words, split into words (case kept).
local function toks(raw, stop)
  local out = {}
  for w in raw:gmatch("%S+") do if not stop[w:lower()] then out[#out + 1] = w end end
  return out
end
local function sup(s) return (s:gsub("(%l)(%d+)", "%1^%2")) end
local function cap(s) return s:sub(1, 1):upper() .. s:sub(2):lower() end
local function plural(n, w) return n .. " " .. w .. (n == 1 and "" or "s") end
local function chg(n) return "^(" .. (math.abs(n) > 1 and math.abs(n) or "") .. (n > 0 and "+" or "-") .. ")" end
local function num(v, n) return X.show(v, n or 8) end

---------------------------------------------------------------- element look-up
local function elRead(raw)
  local s = raw:match("^%s*(.-)%s*$")
  local t = s:match("^[Ee]lement%s+(.+)$") or s:match("^(.+)%s+[Ee]lement$")
  local w = t or s
  local e = CD.bySym[w] or CD.byName[w:lower()]
  if not e and t then
    local z = w:match("^%d+$") and tonumber(w)
    e = (z and CD.el[z]) or CD.bySym[cap(w)]
  end
  return e, t ~= nil
end

local SOLID = { s = "solid", l = "liquid", g = "gas" }
C.add {
  id = "element", verbs = { "Find" }, group = G, name = "Element look-up",
  example = "element Fe",
  form = { fields = { { k = "e", label = "Element", kind = "expr", hint = "symbol, name or number: Fe, iron, 26" } },
    build = function(v) return "element " .. v.e end,
    fill = function(ctx) local e = elRead(ctx.raw); return e and { e = e.sym } end },
  formula = { "Z = protons = electrons (neutral)", "Molar mass = g per mol of atoms", "Group = column, period = row" },
  teach = { spot = "An element symbol, name or number, with the word element (a symbol or name alone works too).",
    plan = { "Find it on the periodic table.", "Read the number, mass, group and period.", "Use the trends for the rest." },
    warn = { "A lone C or V is read as the element, not as math.", "Use a capital first letter in a symbol: Co is cobalt, CO is a molecule." } },
  detect = function(ctx)
    local e, kw = elRead(ctx.raw)
    if e then return kw and 150 or 120 end
  end,
  solve = function(ctx)
    local e = elRead(ctx.raw)
    if not e then error("type an element like element Fe", 0) end
    local st = C.steps()
    local m = tostring(e.mass)
    C.step(st, "Name and symbol", e.name .. ", " .. e.sym, "The symbol is one or two letters; the first is a capital.")
    C.step(st, "Atomic number", "Z = " .. e.z, "Protons in the nucleus. A neutral atom has the same number of electrons.")
    C.step(st, "Molar mass", m .. " g/mol", "Mass of one mole of atoms, from the periodic table.").key = true
    C.step(st, "Place in the table", (e.group and ("group " .. e.group) or "f-block") .. ", period " .. e.period,
      "Period = row (outer shell number). Group = column.")
    C.step(st, "Category", e.cat)
    local _, noble = CD.config(e.z)
    C.step(st, "Electron configuration", sup(noble), CD.exception(e.z) and "This one breaks the filling order." or "Filled in the usual order.")
    local v = CD.valence(e.z)
    if v then C.step(st, "Valence electrons", tostring(v), "Electrons in the outer shell.") end
    if e.en then C.step(st, "Electronegativity", tostring(e.en), "Pauling scale: 4.0 is the strongest pull on bonding electrons.") end
    if e.radius then C.step(st, "Atomic radius", e.radius .. " pm") end
    if e.ie then C.step(st, "First ionization energy", e.ie .. " kJ/mol", "Energy to remove the outermost electron.") end
    if e.mp then C.step(st, "Melting point", num(e.mp) .. " K (" .. string.format("%.0f", e.mp - 273.15) .. " C)") end
    if e.bp then C.step(st, "Boiling point", num(e.bp) .. " K (" .. string.format("%.0f", e.bp - 273.15) .. " C)") end
    if e.state then C.step(st, "At room temperature", SOLID[e.state]) end
    if e.ox then C.step(st, "Common oxidation states", e.ox) end
    return C.one("Element " .. e.sym, nil, e.sym .. ": " .. e.name .. ", Z = " .. e.z .. ", " .. m .. " g/mol", st)
  end,
}

---------------------------------------------------------------- electron configuration
local CSTOP = set("electron electrons configuration config of for the orbital diagram ground state show write")
local ORB = { s = 1, p = 3, d = 5, f = 7 }
local function cfgRead(raw)
  local t = toks(raw, CSTOP)
  if #t == 0 then return nil end
  local s = table.concat(t)
  local base = s:match("^%a+")
  local e, rest
  if base then
    e, rest = CD.bySym[base] or CD.bySym[cap(base)] or CD.byName[base:lower()], s:sub(#base + 1)
  else
    local z = s:match("^%d+$") and tonumber(s)
    e, rest = z and CD.el[z], ""
  end
  if not e then return nil end
  rest = rest:gsub("[%^%(%)]", "")
  local ch = 0
  if rest ~= "" then
    local d, sg = rest:match("^(%d*)([%+%-])$")
    if not d then sg, d = rest:match("^([%+%-])(%d+)$") end
    if not sg then return nil end
    ch = (tonumber(d) or 1) * (sg == "+" and 1 or -1)
  end
  if ch >= e.z or e.z - ch > 118 then return nil end
  return { e = e, ch = ch }
end

C.add {
  id = "config", verbs = { "Write", "Find" }, group = G, name = "Electron configuration",
  example = "config Fe",
  form = { fields = { { k = "e", label = "Element or ion", kind = "expr", hint = "like Fe, S, Fe3+, Cl-" } },
    build = function(v) return "config " .. v.e end,
    fill = function(ctx) local r = cfgRead(ctx.raw); return r and { e = r.e.sym } end },
  formula = { "Order: 1s 2s 2p 3s 3p 4s 3d 4p 5s 4d 5p 6s 4f 5d 6p 7s 5f 6d 7p", "s holds 2, p 6, d 10, f 14", "Hund: one electron per orbital first",
    "Cations lose the highest shell first" },
  teach = { spot = "Electron configuration, orbital diagram, or config of an element or ion.",
    plan = { "Count the electrons.", "Fill the subshells in order, up to their limit.", "Use the noble gas before it as a short form.", "Draw the orbitals: singles first, then pair up." },
    warn = { "Cr, Cu, Ag, Au and a few more break the order.", "For ions, remove from the highest shell (4s before 3d)." } },
  detect = function(ctx)
    if X.has(ctx, "config", "orbital") and cfgRead(ctx.raw) then return 150 end
  end,
  solve = function(ctx)
    local r = cfgRead(ctx.raw)
    if not r then error("type it like config Fe", 0) end
    local el, ch = r.e, r.ch
    local z, e = el.z, el.z - ch
    local st = C.steps()
    local label = el.sym .. (ch ~= 0 and chg(ch) or "")
    C.sec(st, "Electrons")
    if ch == 0 then C.step(st, "Neutral atom: electrons = Z", el.sym .. ": " .. z .. " electrons", "Z is the atomic number.")
    else C.step(st, ch > 0 and "Cation: lose electrons" or "Anion: gain electrons",
      label .. ": " .. z .. (ch > 0 and " - " or " + ") .. math.abs(ch) .. " = " .. e .. " electrons", "A charge of " .. (ch > 0 and "+" or "-") .. math.abs(ch) .. " is " .. math.abs(ch) .. " electron" .. (math.abs(ch) == 1 and "" or "s") .. " " .. (ch > 0 and "fewer" or "more") .. ".") end
    C.sec(st, "Fill in order")
    C.step(st, "Filling order", "1s 2s 2p 3s 3p 4s 3d 4p 5s 4d ...", "Lowest energy first. s holds 2, p holds 6, d holds 10, f holds 14.")
    local _, _, plain = CD.config(z, ch > 0 and 0 or ch, true)
    local left = ch > 0 and z or e
    for _, s in ipairs(plain) do
      left = left - s.c
      C.step(st, "Fill " .. s.name, sup(s.name .. s.c), left > 0 and (left .. " electron" .. (left == 1 and "" or "s") .. " left.") or "All placed.")
    end
    local ex = ch >= 0 and CD.exception(z)
    if ex then
      local pc, ac = select(5, CD.config(z, 0, true)), select(5, CD.config(z))
      local function two(c) return sup(ex[1] .. (c[ex[1]] or 0) .. " " .. ex[2] .. (c[ex[2]] or 0)) end
      C.step(st, cap(el.name) .. " is an exception", two(pc) .. " -> " .. two(ac),
        "Half-full and full subshells are extra stable, and these two are close in energy, so " .. plural(ex[3], "electron") .. " move" .. (ex[3] == 1 and "s" or "") .. ".").key = true
    end
    if ch > 0 then
      local _, n0 = CD.config(z)
      local _, n1 = CD.config(z, ch)
      C.step(st, "Remove " .. plural(ch, "electron") .. " from the highest shell", sup(n0) .. " -> " .. sup(n1),
        "Outer electrons leave first: highest n, so 4s goes before 3d.")
    end
    local full, noble, _, core, _, rest = CD.config(z, ch)
    C.sec(st, "Result")
    C.step(st, "Full configuration", sup(full)).key = true
    if core then C.step(st, "Noble gas short form", sup(noble), "[" .. core .. "] stands for the filled inner shells.").key = true end
    C.sec(st, "Orbital diagram")
    local rows, un = {}, 0
    if core then rows[1] = { "[" .. core .. "]" } end
    local list = {}
    for n = 1, 7 do
      for _, o in ipairs({ "s", "p", "d", "f" }) do if rest[n .. o] then list[#list + 1] = { n .. o, o } end end
    end
    for _, s in ipairs(list) do
      local c = rest[s[1]]
      local row = { s[1] }
      for _, cell in ipairs(CD.orbitals(s[2], c)) do row[#row + 1] = cell end
      rows[#rows + 1] = row
      un = un + (c <= ORB[s[2]] and c or 2 * ORB[s[2]] - c)
    end
    C.step(st, "One cell per orbital: ^ is an electron, ^v is a pair", "").grid = { rows = rows }
    C.step(st, "Hund's rule", "unpaired electrons: " .. un, "Each orbital in a subshell gets one electron before any pairs up.")
    local v = ch == 0 and CD.valence(z)
    if v then C.step(st, "Valence electrons", tostring(v), "Electrons in the outer shell (the highest n).") end
    return C.one("Electron configuration", nil, label .. ": " .. sup(noble), st)
  end,
}

---------------------------------------------------------------- molar mass and percent composition
local MSTOP = set("molar molecular formula weight mass of the percent percentage composition by find calculate for what is")
local function fRead(raw)
  local t = toks(raw:gsub("%%", " "), MSTOP)
  local f = table.concat(t)
  if f ~= "" and CD.isFormula(f) then
    local c, o = CD.parse(f)
    return f, c, o
  end
end

-- "2 * 1.008 + 1 * 15.999" and the total, with a step per element.
local function massSteps(st, c, o, f)
  local parts = {}
  local cnt = {}
  for _, s in ipairs(o) do cnt[#cnt + 1] = s .. " " .. c[s] end
  C.step(st, "Count the atoms in " .. f, table.concat(cnt, ", "), f:find("[%(%[]") and "A number after ) multiplies everything inside." or nil)
  if f:find("[%*%.\194]") then st[#st].why = "A hydrate counts every atom, including the water." end
  local tot = 0
  for _, s in ipairs(o) do
    local m = CD.bySym[s].mass
    tot = tot + c[s] * m
    parts[#parts + 1] = num(c[s] * m)
    C.step(st, s .. " (" .. CD.bySym[s].name .. ")", c[s] .. " * " .. m .. " = " .. num(c[s] * m), "Atoms times the molar mass of " .. s .. ".")
  end
  return tot, parts
end

C.add {
  id = "molarmass", verbs = { "Find", "Evaluate" }, group = G, name = "Molar mass",
  example = "molar mass Ca(OH)2",
  form = { fields = { { k = "f", label = "Formula", kind = "expr", hint = "like H2O, Ca(OH)2, CuSO4*5H2O" } },
    build = function(v) return "molar mass " .. v.f end,
    fill = function(ctx) local f = fRead(ctx.raw); return f and { f = f } end },
  formula = { "M = sum of (count x atomic mass)", "Units: g/mol", "Hydrate: add the water too" },
  teach = { spot = "Molar mass, molecular mass or formula mass of a formula.",
    plan = { "Count each element's atoms (brackets multiply).", "Multiply each count by its atomic mass.", "Add them up." },
    warn = { "A number after ) multiplies every atom inside.", "Use capital letters exactly: Co is cobalt, CO is carbon monoxide." } },
  detect = function(ctx)
    if X.has(ctx, "molar mass", "molecular mass", "molecular weight", "formula mass", "formula weight", "molar weight")
      and not X.has(ctx, "percent", "%%", "composition") and fRead(ctx.raw) then return 150 end
  end,
  solve = function(ctx)
    local f, c, o = fRead(ctx.raw)
    if not f then error("type it like molar mass H2O", 0) end
    local st = C.steps()
    local tot, parts = massSteps(st, c, o, f)
    C.step(st, "Add them up", "M = " .. table.concat(parts, " + ") .. " = " .. num(tot) .. " g/mol", "The sum is the mass of one mole.")
    local out = X.roundPlaces(tot, 2) .. " g/mol"
    C.step(st, "Round to 2 decimals", num(tot) .. " " .. APPROX .. " " .. out, "Atomic masses are given to about 2 to 3 decimals.").key = true
    return C.one("Molar mass of " .. f, nil, out, st)
  end,
}

C.add {
  id = "pcomp", verbs = { "Find" }, group = G, name = "Percent composition",
  example = "percent composition H2O",
  form = { fields = { { k = "f", label = "Formula", kind = "expr", hint = "like H2O, Fe2O3" } },
    build = function(v) return "percent composition " .. v.f end,
    fill = function(ctx) local f = fRead(ctx.raw); return f and { f = f } end },
  formula = { "% of element = (count x mass)/M x 100", "The percents add to 100" },
  teach = { spot = "Percent composition or mass percent of a compound.",
    plan = { "Find the molar mass.", "For each element: (count x mass) / M.", "Times 100 for percent.", "Check they add to 100." },
    warn = { "Use the whole molar mass on the bottom.", "Rounding can make the sum 99.99 or 100.01." } },
  detect = function(ctx)
    if X.has(ctx, "percent", "%%", "composition") and fRead(ctx.raw) then return 150 end
  end,
  solve = function(ctx)
    local f, c, o = fRead(ctx.raw)
    if not f then error("type it like percent composition H2O", 0) end
    local st = C.steps()
    C.sec(st, "Molar mass")
    local tot, parts = massSteps(st, c, o, f)
    C.step(st, "Add them up", "M = " .. table.concat(parts, " + ") .. " = " .. num(tot) .. " g/mol")
    C.sec(st, "Percent of each element")
    local out, ps = {}, {}
    for _, s in ipairs(o) do
      local m = c[s] * CD.bySym[s].mass
      local p = X.roundPlaces(m / tot * 100, 2)
      ps[#ps + 1] = p
      out[#out + 1] = s .. " " .. p .. "%"
      C.step(st, "% " .. s, "% " .. s .. " = " .. num(m) .. "/" .. num(tot) .. " * 100 = " .. p .. "%", "Mass of " .. s .. " in one mole, over the whole mole.").key = true
    end
    C.step(st, "Check", table.concat(ps, " + ") .. " " .. APPROX .. " 100%", "The parts add up to the whole.")
    return C.one("Percent composition of " .. f, nil, table.concat(out, ", "), st)
  end,
}

---------------------------------------------------------------- mole conversions
local NA = X.const.NA[1]
local NAT = "6.022 * 10^23"
local ALIAS = { gram = "g", grams = "g", kilogram = "kg", kilograms = "kg", milligram = "mg", milligrams = "mg", mole = "mol", moles = "mol" }
local PART = { atom = "atoms", atoms = "atoms", molecule = "molecules", molecules = "molecules", particle = "particles", particles = "particles",
  ion = "ions", ions = "ions", fu = "formula units" }
local function kindOf(u)
  u = ALIAS[u:lower()] or u
  if PART[u:lower()] then return "p", PART[u:lower()] end
  local x = X.unit(u)
  if x and x.key == "M1" then return "m", u end
  if x and x.key == "N1" then return "n", u end
end

local function mRead(raw)
  local s = raw:gsub("\195\151", "x"):gsub("\226\136\146", "-"):gsub("[Ff]ormula%s+[Uu]nits?", "fu")
  s = s:gsub("%s*%->%s*", " to "):gsub("%s+into%s+", " to "):gsub("%s+in%s+", " to ")
  s = s:gsub("(%d)%s*[x%*]%s*10%s*%^%s*%(?%s*([%+%-]?%d+)%)?", "%1e%2"):gsub("(%d)E([%+%-]?%d)", "%1e%2")
  local nt, rest = s:match("^%s*(%S+)%s+(.-)%s*$")
  local v, sf = nt and X.num(nt)
  if not v then return nil end
  sf = select(2, X.num(nt))
  local a, b = rest:match("^(.-)%s+to%s+(.-)$")
  if not a then return nil end
  local u1, f = a:match("^(%S+)%s*(.-)$")
  local u2, f2 = b:match("^(%S+)%s*(.-)$")
  if not u1 or not u2 then return nil end
  f = (f:gsub("^of%s+", ""))
  if f == "" then f = (f2:gsub("^of%s+", "")) end
  local k1, w1 = kindOf(u1)
  local k2, w2 = kindOf(u2)
  if not k1 or not k2 or k1 == k2 then return nil end
  if f == "" then f = nil elseif not CD.isFormula(f) then return nil end
  if (k1 == "m" or k2 == "m") and not f then return nil end
  return { v = v, sf = sf, u1 = u1, k1 = k1, w1 = w1, u2 = u2, k2 = k2, w2 = w2, f = f }
end

C.add {
  id = "mole", verbs = { "Find", "Evaluate" }, group = G, name = "Mole conversions",
  example = "36.0 g H2O to mol",
  form = { fields = { { k = "v", label = "Amount", kind = "expr", hint = "like 36.0 g H2O or 2.50 mol CO2" },
    { k = "to", label = "Convert to", kind = "expr", hint = "g, mol, molecules or atoms" } },
    build = function(v) return v.v .. " to " .. v.to end,
    fill = function(ctx)
      local a, b = ctx.raw:match("^(.-)%s+to%s+(.-)$")
      return mRead(ctx.raw) and { v = a, to = b } or nil
    end },
  formula = { "n = m / M (mol = g / molar mass)", "N = n * 6.022 * 10^23", "Go through moles: g <-> mol <-> particles" },
  teach = { spot = "An amount in grams, moles or particles, with \"to\" another of these.",
    plan = { "Find the molar mass if grams are involved.", "Change the start to moles.", "Change moles to the answer unit.", "Round to the sig figs of the start." },
    warn = { "Moles are always in the middle.", "Molecules and atoms are different: H2O has 3 atoms per molecule." } },
  detect = function(ctx)
    if mRead(ctx.raw) then return 150 end
  end,
  solve = function(ctx)
    local r = mRead(ctx.raw)
    if not r then error("type it like 36.0 g H2O to mol", 0) end
    local st = C.steps()
    local M
    local fl = r.f and (" " .. r.f) or ""
    if r.k1 == "m" or r.k2 == "m" then
      local c, o = CD.parse(r.f)
      M = CD.mass(c)
      local t = {}
      for _, s in ipairs(o) do t[#t + 1] = (c[s] > 1 and (c[s] .. " * ") or "") .. CD.bySym[s].mass end
      C.step(st, "Molar mass of " .. r.f, "M = " .. table.concat(t, " + ") .. " = " .. num(M) .. " g/mol", "Add up the atoms in one formula.")
    end
    local v = r.v
    local start = X.round(v, r.sf) .. " " .. r.u1 .. fl
    local n
    if r.k1 == "m" then
      local g = X.convert(v, r.u1, "g")
      if r.u1 ~= "g" then C.step(st, "Change to grams", X.round(v, r.sf) .. " " .. r.u1 .. " = " .. num(g) .. " g") end
      n = g / M
      C.step(st, "Grams to moles", num(g) .. " g * (1 mol)/(" .. num(M) .. " g) = " .. num(n) .. " mol", "1 mol weighs " .. num(M) .. " g, so the grams cancel.")
    elseif r.k1 == "n" then
      n = X.convert(v, r.u1, "mol")
      if r.u1 ~= "mol" then C.step(st, "Change to moles", X.round(v, r.sf) .. " " .. r.u1 .. " = " .. num(n) .. " mol") end
    else
      n = v / NA
      C.step(st, "Particles to moles", X.round(v, r.sf) .. " " .. r.w1 .. " * (1 mol)/(" .. NAT .. " " .. r.w1 .. ") = " .. num(n) .. " mol",
        "1 mol is 6.022 * 10^23 particles, so the particles cancel.")
    end
    local out, unit
    if r.k2 == "n" then
      out, unit = X.convert(n, "mol", r.u2), r.u2
      if r.k1 ~= "n" and r.u2 ~= "mol" then C.step(st, "Change to " .. r.u2, num(n) .. " mol = " .. num(out) .. " " .. r.u2) end
    elseif r.k2 == "m" then
      local g = n * M
      C.step(st, "Moles to grams", num(n) .. " mol * (" .. num(M) .. " g)/(1 mol) = " .. num(g) .. " g", "1 mol weighs " .. num(M) .. " g, so the moles cancel.")
      out, unit = X.convert(g, "g", r.u2), r.u2
      if r.u2 ~= "g" then C.step(st, "Change to " .. r.u2, num(g) .. " g = " .. num(out) .. " " .. r.u2) end
    else
      out, unit = n * NA, r.w2 .. fl
      C.step(st, "Moles to particles", num(n) .. " mol * (" .. NAT .. " " .. r.w2 .. ")/(1 mol) = " .. num(out) .. " " .. r.w2,
        "1 mol is 6.022 * 10^23 particles, so the moles cancel.")
    end
    local ans = X.round(out, r.sf) .. " " .. unit
    C.step(st, "Round to " .. r.sf .. " sig fig" .. (r.sf == 1 and "" or "s"), num(out) .. " " .. APPROX .. " " .. ans, "Same sig figs as the start (" .. start .. "); the molar mass and 6.022 * 10^23 are precise.").key = true
    return C.one("Mole conversion", nil, ans, st)
  end,
}

---------------------------------------------------------------- naming compounds
local ROM = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII" }
local ROMV = {}
for i, r in ipairs(ROM) do ROMV[r:lower()] = i end
local function atoms(core) local n = 0 for _, k in pairs(CD.parse(core)) do n = n + k end return n end

local CATC, CATN, ANC, ANN = {}, {}, {}, {} -- cations by formula / name, anions by formula / name
local function cation(core, ch, name, var, fixedName)
  local c = { core = core, ch = ch, name = name, var = var, poly = atoms(core) > 1, fixed = fixedName }
  CATC[core] = c
  if not fixedName then CATN[name] = c end
  return c
end
for s, q in ("Li 1 Na 1 K 1 Rb 1 Cs 1 Fr 1 Ag 1 Be 2 Mg 2 Ca 2 Sr 2 Ba 2 Ra 2 Zn 2 Cd 2 Al 3 Ga 3 Sc 3 Y 3 La 3 Zr 4"):gmatch("(%a+) (%d)") do
  cation(s, { tonumber(q) }, CD.bySym[s].name)
end
for s, l in ("Fe:2,3 Cu:1,2 Co:2,3 Ni:2,3 Mn:2,3,4,7 Cr:2,3,6 Hg:2 Sn:2,4 Pb:2,4 Au:1,3 Ti:2,3,4 V:2,3,4,5 Pt:2,4 Pd:2,4 Tl:1,3 Bi:3,5"):gmatch("(%a+):([%d,]+)") do
  local ch = {}
  for d in l:gmatch("%d") do ch[#ch + 1] = tonumber(d) end
  cation(s, ch, CD.bySym[s].name, true)
end
cation("NH4", { 1 }, "ammonium"); cation("H3O", { 1 }, "hydronium")
cation("Hg2", { 2 }, "mercury", false, "mercury(I)")

for core, q, name in ("F 1 fluoride|Cl 1 chloride|Br 1 bromide|I 1 iodide|O 2 oxide|S 2 sulfide|N 3 nitride|P 3 phosphide|Se 2 selenide|H 1 hydride|" ..
  "OH 1 hydroxide|NO3 1 nitrate|NO2 1 nitrite|SO4 2 sulfate|SO3 2 sulfite|CO3 2 carbonate|HCO3 1 hydrogen carbonate|PO4 3 phosphate|" ..
  "PO3 3 phosphite|HPO4 2 hydrogen phosphate|H2PO4 1 dihydrogen phosphate|HSO4 1 hydrogen sulfate|HSO3 1 hydrogen sulfite|CN 1 cyanide|" ..
  "SCN 1 thiocyanate|ClO 1 hypochlorite|ClO2 1 chlorite|ClO3 1 chlorate|ClO4 1 perchlorate|BrO3 1 bromate|IO3 1 iodate|C2H3O2 1 acetate|" ..
  "MnO4 1 permanganate|CrO4 2 chromate|Cr2O7 2 dichromate|O2 2 peroxide|C2O4 2 oxalate|S2O3 2 thiosulfate|BO3 3 borate"):gmatch("(%w+) (%d) ([^|]+)") do
  local a = { core = core, ch = tonumber(q), name = name, poly = atoms(core) > 1 }
  ANC[core], ANN[name] = a, a
end
ANC.CH3COO, ANN.bicarbonate = ANC.C2H3O2, ANC.HCO3

-- Binary covalent: prefixes, -ide stems, common names.
local PRE = { "mono", "di", "tri", "tetra", "penta", "hexa", "hepta", "octa", "nona", "deca" }
local IDE = { H = "hydride", B = "boride", C = "carbide", N = "nitride", O = "oxide", F = "fluoride", Si = "silicide", P = "phosphide",
  S = "sulfide", Cl = "chloride", As = "arsenide", Se = "selenide", Br = "bromide", Te = "telluride", I = "iodide" }
local FIRST, SECOND = {}, {} -- word -> { sym, n }
for s in pairs(IDE) do
  FIRST[CD.bySym[s].name] = { s, 1 }
  for n, p in ipairs(PRE) do
    FIRST[p .. CD.bySym[s].name] = { s, n }
    local stem = IDE[s]
    SECOND[((p:match("[ao]$") and stem:match("^[aeiou]")) and p:sub(1, -2) or p) .. stem] = { s, n }
  end
  SECOND[IDE[s]] = { s, 1 }
end
local SPEC = { H2O = "water", NH3 = "ammonia", CH4 = "methane", H2O2 = "hydrogen peroxide", HCl = "hydrochloric acid",
  HNO3 = "nitric acid", H2SO4 = "sulfuric acid", H3PO4 = "phosphoric acid", H2CO3 = "carbonic acid", HC2H3O2 = "acetic acid" }
local SPECN = {}
for f, n in pairs(SPEC) do SPECN[n] = f end

-- Readings of a piece of formula as { ion formula, count }: "(SO4)3", "Cl2" (a lone atom times 2 comes before the ion O2), "SO4".
local function cands(p)
  local inner, n = p:match("^%((.+)%)(%d*)$")
  if inner then return { { inner, tonumber(n) or 1 } } end
  local out = {}
  local c, d = p:match("^(%u%l?)(%d+)$")
  if c then out[1] = { c, tonumber(d) } end
  out[#out + 1] = { p, 1 }
  return out
end

-- Formula text -> cation, count, charge, anion, count (ionic), or nil.
local function ionic(f)
  for i = 1, #f - 1 do
    local A, B = f:sub(1, i), f:sub(i + 1)
    if B:match("^[%u%(]") then
      for _, ca in ipairs(cands(A)) do
        local cat = CATC[ca[1]]
        if cat then
          for _, an in ipairs(cands(B)) do
            local ani = ANC[an[1]]
            if ani then
              for _, q in ipairs(cat.ch) do
                if ca[2] * q == an[2] * ani.ch then return cat, ca[2], q, ani, an[2] end
              end
            end
          end
        end
      end
    end
  end
end
local function catName(cat, q) return cat.fixed or (cat.name .. (cat.var and ("(" .. ROM[q] .. ")") or "")) end
local function pw(core, n, poly) return (poly and ("(" .. core .. ")") or core) .. n end
local function part(core, n, poly) return n == 1 and core or ((poly and ("(" .. core .. ")") or core) .. n) end
local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end

local NSTOP = set("name naming nomenclature the compound of for")
local function nameRead(raw)
  if not X.has({ raw = raw }, "%f[%a]nam", "nomenclature") then return nil end
  local f = table.concat(toks(raw, NSTOP))
  if f == "" then return nil end
  if SPEC[f] or f == "CH3COOH" then return SPEC[f] and f or "HC2H3O2" end
  if not CD.isFormula(f) then return nil end
  local c, o = CD.parse(f)
  if f:find("[%*%.]") or f:find("%^") then return nil end
  if ionic(f) then return f end
  if #o == 2 and IDE[o[2]] and FIRST[CD.bySym[o[1]].name] then return f end
end

C.add {
  id = "chemName", verbs = { "Write", "Find" }, group = G, name = "Name a compound",
  example = "name FeCl3",
  form = { fields = { { k = "f", label = "Formula", kind = "expr", hint = "like FeCl3, N2O4, Ca(NO3)2" } },
    build = function(v) return "name " .. v.f end,
    fill = function(ctx) local f = nameRead(ctx.raw); return f and { f = f } end },
  formula = { "Ionic: metal name + anion name", "Metals with several charges get a Roman numeral", "Covalent: prefixes mono di tri tetra penta hexa hepta octa nona deca", "No mono on the first element" },
  teach = { spot = "The word name and a formula.",
    plan = { "Metal + nonmetal (or ion): ionic. Two nonmetals: covalent.", "Ionic: find the anion's charge, balance, name the metal (Roman numeral if needed).", "Covalent: prefixes for the counts, -ide on the second." },
    warn = { "Roman numeral = the metal's charge, not the subscript.", "Use capital letters exactly: Co is cobalt, CO is carbon monoxide." } },
  detect = function(ctx)
    if nameRead(ctx.raw) then return 150 end
  end,
  solve = function(ctx)
    local f = nameRead(ctx.raw)
    if not f then error("type it like name FeCl3 (ionic or two nonmetals)", 0) end
    local st = C.steps()
    if SPEC[f] then
      C.step(st, "Common name", f .. " = " .. SPEC[f], "These are named by habit, not by the prefix rules.").key = true
      return C.one("Name " .. f, nil, SPEC[f], st)
    end
    local cat, nc, q, ani, na = ionic(f)
    if cat then
      C.step(st, "Ionic: a metal (or NH4) with an anion", part(cat.core, nc, cat.poly) .. " + " .. part(ani.core, na, ani.poly),
        "Metal first, then the nonmetal or polyatomic ion.")
      C.step(st, "Anion and its charge", ani.core .. chg(-ani.ch) .. " = " .. ani.name, "Look the anion up: the charge comes from its group or the ion list.")
      C.step(st, "Balance the charges", na .. " * (-" .. ani.ch .. ") = -" .. na * ani.ch .. ", so " .. nc .. " * " .. cat.core .. " = +" .. na * ani.ch,
        "The compound is neutral, so the cation's total charge cancels the anion's.")
      C.step(st, "Charge of one " .. cat.core, cat.core .. chg(q) .. " = " .. (na * ani.ch) .. "/" .. nc,
        cat.var and (cat.core .. " can be +" .. table.concat(cat.ch, ", +") .. ", so the name needs a Roman numeral.") or "It has only one common charge, so no numeral.")
      local name = catName(cat, q) .. " " .. ani.name
      C.step(st, "Write the name", name, "Cation name first, then the anion.").key = true
      return C.one("Name " .. f, nil, name, st)
    end
    local c, o = CD.parse(f)
    local a, b = CD.bySym[o[1]], CD.bySym[o[2]]
    C.step(st, "Two nonmetals: covalent", a.sym .. " and " .. b.sym, "Covalent compounds use prefixes for the number of atoms.")
    C.step(st, "Count the atoms", a.sym .. ": " .. c[o[1]] .. ", " .. b.sym .. ": " .. c[o[2]])
    local function pre(n) return PRE[n] or "?" end
    local first = (c[o[1]] > 1 and pre(c[o[1]]) or "") .. a.name
    local p2 = pre(c[o[2]])
    local second = ((p2:match("[ao]$") and IDE[o[2]]:match("^[aeiou]")) and p2:sub(1, -2) or p2) .. IDE[o[2]]
    C.step(st, "Prefixes", c[o[1]] .. " = " .. (c[o[1]] > 1 and pre(c[o[1]]) or "(none)") .. ", " .. c[o[2]] .. " = " .. p2,
      "Leave off mono on the first element. Drop the a or o of the prefix before an oxide.")
    C.step(st, "Second element ends in -ide", b.name .. " -> " .. IDE[o[2]])
    C.step(st, "Write the name", first .. " " .. second).key = true
    return C.one("Name " .. f, nil, first .. " " .. second, st)
  end,
}

-- Name text -> { kind = "ionic", cat, q, ani } | { kind = "cov", a, na, b, nb } | { kind = "spec", f }, or nil, error.
local function fromName(s)
  s = s:lower():gsub("%s+%(", "("):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
  if SPECN[s] then return { kind = "spec", f = SPECN[s] } end
  local w1, rest = s:match("^(%S+) (.+)$")
  if not w1 then return nil, "type two words, like aluminum sulfate" end
  local base, rom = w1:match("^(%a+)%((%a+)%)$")
  base = base or w1
  local cat = CATN[base]
  local ani = ANN[rest]
  if cat and ani then
    local q
    if base == "mercury" and rom == "i" then cat, q = CATC.Hg2, 2
    elseif rom then
      q = ROMV[rom]
      local okq
      for _, x in ipairs(cat.ch) do if x == q then okq = true end end
      if not okq then error(cat.name .. " can't be " .. rom:upper() .. " here", 0) end
    elseif cat.var then error(cat.name .. " needs a Roman numeral, like " .. cat.name .. "(" .. ROM[cat.ch[1]] .. ")", 0)
    else q = cat.ch[1] end
    return { kind = "ionic", cat = cat, q = q, ani = ani }
  end
  if cat and not ani then error("don't know the anion \"" .. rest .. "\" (see the Polyatomic ions card)", 0) end
  local x, y = FIRST[w1], SECOND[rest]
  if x and y then return { kind = "cov", a = x[1], na = x[2], b = y[1], nb = y[2] } end
  return nil, "can't read that name"
end

local FSTOP = set("formula write the for of chemical compound")
C.add {
  id = "chemFormula", verbs = { "Write", "Find" }, group = G, name = "Write a formula",
  example = "formula aluminum sulfate",
  form = { fields = { { k = "n", label = "Name", kind = "expr", hint = "like iron(III) chloride, dinitrogen tetroxide" } },
    build = function(v) return "formula " .. v.n end,
    fill = function(ctx) return X.has(ctx, "formula") and { n = table.concat(toks(ctx.raw, FSTOP), " ") } or nil end },
  formula = { "Cation charge -> anion subscript, anion charge -> cation subscript", "Reduce to the smallest whole numbers", "Brackets around a polyatomic ion that needs a subscript" },
  teach = { spot = "The word formula and a compound's name.",
    plan = { "Write each ion with its charge.", "Cross the charges to make subscripts.", "Reduce, and bracket polyatomic ions." },
    warn = { "Roman numeral = the metal's charge.", "Prefixes (di, tri...) give covalent subscripts directly." } },
  detect = function(ctx)
    if X.has(ctx, "formula") then
      local nm = table.concat(toks(ctx.raw, FSTOP), " "):lower()
      local w = nm:match("^(%a+)")
      if SPECN[nm] or (w and (CATN[w] or FIRST[w])) then return 150 end
    end
  end,
  solve = function(ctx)
    local nm = table.concat(toks(ctx.raw, FSTOP), " ")
    local r, err = fromName(nm)
    if not r then error(err or "type it like formula aluminum sulfate", 0) end
    local st = C.steps()
    if r.kind == "spec" then
      C.step(st, "Common name", nm .. " = " .. r.f).key = true
      return C.one("Formula", nil, r.f, st)
    end
    if r.kind == "cov" then
      local a, b = CD.bySym[r.a], CD.bySym[r.b]
      C.step(st, "Prefixes are the subscripts", a.sym .. ": " .. r.na .. ", " .. b.sym .. ": " .. r.nb, "No prefix on the first element means 1.")
      local f = r.a .. (r.na > 1 and r.na or "") .. r.b .. (r.nb > 1 and r.nb or "")
      C.step(st, "Write the formula", f).key = true
      return C.one("Formula", nil, f, st)
    end
    local cat, q, ani = r.cat, r.q, r.ani
    C.step(st, "Write each ion with its charge", cat.core .. chg(q) .. " and " .. ani.core .. chg(-ani.ch),
      cat.var and "The Roman numeral is the metal's charge." or "The anion's charge comes from its name or group.")
    local g = gcd(q, ani.ch)
    local nc, na = ani.ch / g, q / g
    C.step(st, "Cross the charges", pw(cat.core, ani.ch, cat.poly) .. " " .. pw(ani.core, q, ani.poly), "The cation's charge becomes the anion's subscript, and the other way round.")
    if g > 1 then C.step(st, "Reduce", pw(cat.core, nc, cat.poly) .. " " .. pw(ani.core, na, ani.poly), "Divide both by " .. g .. ". 1 is not written.") end
    local f = part(cat.core, nc, cat.poly) .. part(ani.core, na, ani.poly)
    C.step(st, "Write the formula", f, ((nc > 1 and cat.poly) or (na > 1 and ani.poly)) and "A polyatomic ion with a subscript goes in brackets." or "Check: " .. nc * q .. " - " .. na * ani.ch .. " = 0.").key = true
    return C.one("Formula", nil, f, st)
  end,
}

---------------------------------------------------------------- cards
do
  local by = {}
  for _, a in pairs(ANN) do
    if a.poly then by[a.ch] = by[a.ch] or {}; by[a.ch][a.core] = a end
  end
  local lines = { "# Polyatomic ions", "" }
  local function sign(n, plus) return (n > 1 and n or "") .. (plus and "+" or "-") end
  for ch = 1, 3 do
    local l = {}
    for _, a in pairs(by[ch] or {}) do l[#l + 1] = a end
    table.sort(l, function(x, y) return x.core < y.core end)
    lines[#lines + 1] = "## Charge " .. sign(ch)
    for _, a in ipairs(l) do lines[#lines + 1] = "- **" .. a.core .. "** " .. a.name end
    if ch == 1 then lines[#lines + 1] = "- **NH4** ammonium (+)"; lines[#lines + 1] = "- **H3O** hydronium (+)" end
    lines[#lines + 1] = ""
  end
  lines[#lines + 1] = "Naming: [Name a compound](solvr:chemName), [Write a formula](solvr:chemFormula)"
  C.card { id = "card-polyatomic", group = G, name = "Polyatomic ions", body = table.concat(lines, "\n") }
end

C.card { id = "card-ioncharges", group = G, name = "Ion charges", body = table.concat({
  "# Ion charges", "",
  "## Metals: fixed charge",
  "- Group 1 (Li Na K Rb Cs): +1",
  "- Group 2 (Be Mg Ca Sr Ba): +2",
  "- Al, Ga, Sc, Y, La: +3",
  "- Zn, Cd: +2   Ag: +1",
  "", "## Metals: Roman numeral needed",
  "- Fe: +2, +3",
  "- Cu: +1, +2",
  "- Co, Ni: +2, +3",
  "- Mn: +2, +3, +4, +7",
  "- Cr: +2, +3, +6",
  "- Sn, Pb: +2, +4",
  "- Au: +1, +3   Hg: +1 (Hg2), +2",
  "- Ti, V, Pt, Pd, Tl, Bi: several",
  "", "## Nonmetals",
  "- Group 15 (N, P): -3",
  "- Group 16 (O, S, Se): -2",
  "- Group 17 (F, Cl, Br, I): -1",
  "- H: -1 with a metal",
  "", "## Rule",
  "- Metals lose electrons, nonmetals gain them, until they match a noble gas.",
  "- Roman numeral = the charge, not the subscript.",
  "", "[Name a compound](solvr:chemName)",
}, "\n") }
