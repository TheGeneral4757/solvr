-- Tests for src/chemdata.lua and src/solvers/chem.lua. h = { ok, run, ans, stepsHold, C, I, X, CD }
local h = ...
local ok, run, ans, X, CD, C, I = h.ok, h.run, h.ans, h.X, h.CD, h.C, h.I

local function try(text, id)
  local r, _, e = run(text, id)
  return r and ans(r) or nil, e
end
local function pn(a) -- leading number of an answer, "1.2 * 10^24 atoms" too
  local m, e = a:match("^([%d%.]+) %* 10%^(%-?%d+)")
  if m then return tonumber(m) * 10 ^ tonumber(e) end
  return tonumber(a:match("^[%d%.]+"))
end

---------------------------------------------------------------- data sanity
local CATS = { alkali = 1, alkaline = 1, transition = 1, post = 1, metalloid = 1, nonmetal = 1, halogen = 1, noble = 1, lanthanide = 1, actinide = 1, unknown = 1 }
ok(#CD.el == 118, "118 elements")
for z, e in ipairs(CD.el) do
  local w = e.sym .. " (" .. z .. ")"
  ok(e.mass and e.mass > 0 and e.period and (e.group or e.cat == "lanthanide" or e.cat == "actinide"), w .. " mass, period, group")
  ok(CATS[e.cat], w .. " category " .. tostring(e.cat))
  ok(e.en == nil or (e.en >= 0.7 and e.en <= 4.0), w .. " electronegativity")
  ok(e.radius == nil or (e.radius >= 20 and e.radius <= 300), w .. " radius")
  ok(e.ie == nil or (e.ie >= 300 and e.ie <= 2400), w .. " ionization energy")
  ok(e.mp == nil or e.bp == nil or e.mp < e.bp, w .. " mp < bp")
  ok(e.state == nil or e.state == "s" or e.state == "l" or e.state == "g", w .. " state")
  ok(e.ox == nil or e.ox:match("^[%+%-]%d[%+%-%d ]*$"), w .. " oxidation states " .. tostring(e.ox))
  -- states agree with the melting and boiling points at 298 K
  if e.state and e.mp and e.bp then
    local want = e.mp > 298 and "s" or (e.bp > 298 and "l" or "g")
    ok(e.state == want, w .. " state " .. e.state .. " vs mp/bp (want " .. want .. ")")
  end
  local full, noble, shells, core = CD.config(z)
  local n = 0
  for _, s in ipairs(shells) do n = n + s.c end
  ok(n == z, w .. " config electrons " .. n)
  local tot = 0
  for c in full:gmatch("%a(%d+)") do tot = tot + tonumber(c) end
  ok(tot == z, w .. " full config text sums to Z")
  tot = 0
  for c in (noble:gsub("%[.-%]", "")):gmatch("%a(%d+)") do tot = tot + tonumber(c) end
  ok(tot + (core and CD.bySym[core].z or 0) == z, w .. " noble config text sums to Z (" .. noble .. ")")
  ok(CD.bySym[e.sym] == e and CD.byName[e.name] == e, w .. " look-up")
end
-- configurations and the real exceptions
for _, c in ipairs({ { "H", "1s1", "1s1" }, { "He", "1s2", "1s2" }, { "Ne", "1s2 2s2 2p6", "[He] 2s2 2p6" }, { "Fe", nil, "[Ar] 3d6 4s2" },
  { "Cr", nil, "[Ar] 3d5 4s1" }, { "Cu", nil, "[Ar] 3d10 4s1" }, { "Nb", nil, "[Kr] 4d4 5s1" }, { "Mo", nil, "[Kr] 4d5 5s1" },
  { "Ru", nil, "[Kr] 4d7 5s1" }, { "Rh", nil, "[Kr] 4d8 5s1" }, { "Pd", nil, "[Kr] 4d10" }, { "Ag", nil, "[Kr] 4d10 5s1" },
  { "Pt", nil, "[Xe] 4f14 5d9 6s1" }, { "Au", nil, "[Xe] 4f14 5d10 6s1" }, { "La", nil, "[Xe] 5d1 6s2" }, { "Ce", nil, "[Xe] 4f1 5d1 6s2" },
  { "Gd", nil, "[Xe] 4f7 5d1 6s2" }, { "Ac", nil, "[Rn] 6d1 7s2" }, { "Th", nil, "[Rn] 6d2 7s2" }, { "Pa", nil, "[Rn] 5f2 6d1 7s2" },
  { "U", nil, "[Rn] 5f3 6d1 7s2" }, { "Np", nil, "[Rn] 5f4 6d1 7s2" }, { "Cm", nil, "[Rn] 5f7 6d1 7s2" }, { "Zn", nil, "[Ar] 3d10 4s2" },
  { "Mn", nil, "[Ar] 3d5 4s2" }, { "Br", nil, "[Ar] 3d10 4s2 4p5" }, { "Pb", nil, "[Xe] 4f14 5d10 6s2 6p2" }, { "Lu", nil, "[Xe] 4f14 5d1 6s2" } }) do
  local full, noble = CD.config(CD.bySym[c[1]].z)
  ok(noble == c[3], c[1] .. " noble config " .. noble .. " (want " .. c[3] .. ")")
  ok(not c[2] or full == c[2], c[1] .. " full config " .. full)
end
ok(CD.config(26) == "1s2 2s2 2p6 3s2 3p6 3d6 4s2", "Fe full config in n order")
ok(select(2, CD.config(26, 3)) == "[Ar] 3d5" and select(2, CD.config(26, 2)) == "[Ar] 3d6" and select(2, CD.config(29, 1)) == "[Ar] 3d10", "ions: 4s leaves first")
ok(select(2, CD.config(11, 1)) == "[Ne]" and select(2, CD.config(17, -1)) == "[Ar]" and select(2, CD.config(8, -2)) == "[Ne]", "ions: noble gas shells")
ok(select(2, CD.config(50, 2)) == "[Kr] 4d10 5s2", "Sn2+ loses 5p first")
ok(CD.exception(24) and CD.exception(29) and not CD.exception(26), "exception flags")
ok(CD.valence(11) == 1 and CD.valence(16) == 6 and CD.valence(2) == 2 and CD.valence(1) == 1 and CD.valence(26) == nil and CD.valence(35) == 7, "valence electrons")
ok(table.concat(CD.orbitals("p", 4), "|") == "^v|^ |^ " and table.concat(CD.orbitals("d", 5), "|") == "^ |^ |^ |^ |^ " and table.concat(CD.orbitals("s", 2), "|") == "^v", "orbital cells")
ok(CD.bySym.Fe.cat == "transition" and CD.bySym.Na.cat == "alkali" and CD.bySym.Cl.cat == "halogen" and CD.bySym.Ar.cat == "noble" and CD.bySym.Si.cat == "metalloid"
  and CD.bySym.Ce.cat == "lanthanide" and CD.bySym.U.cat == "actinide" and CD.bySym.Ca.cat == "alkaline" and CD.bySym.Al.cat == "post" and CD.bySym.O.cat == "nonmetal", "categories")
ok(CD.bySym.F.en == 3.98 and CD.bySym.Cs.en == 0.79 and CD.bySym.He.ie == 2372 and CD.bySym.Hg.state == "l" and CD.bySym.Br.state == "l" and CD.bySym.H.state == "g"
  and CD.bySym.Fe.mp == 1811 and CD.bySym.Fe.ox == "+2 +3" and CD.bySym.Og.en == nil, "spot values")

---------------------------------------------------------------- fixed solver cases
local fixed = {
  { "element Fe", "Fe: iron, Z = 26, 55.845 g/mol" }, { "iron", "Fe: iron, Z = 26, 55.845 g/mol" }, { "element 26", "Fe: iron, Z = 26, 55.845 g/mol" },
  { "Fe", "Fe: iron, Z = 26, 55.845 g/mol" }, { "C", "C: carbon, Z = 6, 12.011 g/mol" }, { "V", "V: vanadium, Z = 23, 50.942 g/mol" },
  { "element oganesson", "Og: oganesson, Z = 118, 294 g/mol" }, { "Element au", "Au: gold, Z = 79, 196.97 g/mol" },
  { "config Fe", "Fe: [Ar] 3d^6 4s^2" }, { "config Cr", "Cr: [Ar] 3d^5 4s^1" }, { "electron configuration of S", "S: [Ne] 3s^2 3p^4" },
  { "config Cu", "Cu: [Ar] 3d^10 4s^1" }, { "config Fe3+", "Fe^(3+): [Ar] 3d^5" }, { "config Cl-", "Cl^(-): [Ar]" }, { "config Ne", "Ne: [He] 2s^2 2p^6" },
  { "config H", "H: 1s^1" }, { "orbital diagram N", "N: [He] 2s^2 2p^3" }, { "config Mg^2+", "Mg^(2+): [Ne]" }, { "config 26", "Fe: [Ar] 3d^6 4s^2" },
  { "molar mass H2O", "18.02 g/mol" }, { "molar mass Ca(OH)2", "74.09 g/mol" }, { "molar mass NaCl", "58.44 g/mol" },
  { "molar mass CuSO4*5H2O", "249.68 g/mol" }, { "molar mass Al2(SO4)3", "342.13 g/mol" }, { "molecular weight of C6H12O6", "180.16 g/mol" },
  { "percent composition H2O", "H 11.19%, O 88.81%" }, { "percent composition NaCl", "Na 39.34%, Cl 60.66%" },
  { "36.0 g H2O to mol", "2.00 mol" }, { "2.50 mol CO2 to g", "110. g" }, { "3.01x10^23 molecules H2O to mol", "0.500 mol" },
  { "2.0 mol Fe to atoms", "1.2 * 10^24 atoms Fe" }, { "5.00 g NaCl to mol", "0.0856 mol" }, { "2.5 kg NaCl to mol", "43 mol" },
  { "36.0 g H2O to molecules", "1.20 * 10^24 molecules H2O" }, { "6.02 x 10^23 atoms Fe to g", "55.8 g" }, { "0.50 mol O2 to g", "16 g" },
  { "name FeCl3", "iron(III) chloride" }, { "name N2O4", "dinitrogen tetroxide" }, { "name Ca(NO3)2", "calcium nitrate" },
  { "name NaOH", "sodium hydroxide" }, { "name CO2", "carbon dioxide" }, { "name PCl5", "phosphorus pentachloride" },
  { "name (NH4)2SO4", "ammonium sulfate" }, { "name CuO", "copper(II) oxide" }, { "name Cu2O", "copper(I) oxide" }, { "name Fe2O3", "iron(III) oxide" },
  { "name H2O", "water" }, { "name SF6", "sulfur hexafluoride" }, { "name Mg3(PO4)2", "magnesium phosphate" }, { "name Hg2Cl2", "mercury(I) chloride" },
  { "name NO", "nitrogen monoxide" }, { "name Al2O3", "aluminum oxide" }, { "name PbO2", "lead(IV) oxide" }, { "name Na2O2", "sodium peroxide" },
  { "name Mn2O7", "manganese(VII) oxide" }, { "name KMnO4", "potassium permanganate" }, { "name NaHCO3", "sodium hydrogen carbonate" },
  { "name CCl4", "carbon tetrachloride" }, { "name Zn(OH)2", "zinc hydroxide" }, { "name Na2Cr2O7", "sodium dichromate" },
  { "formula aluminum sulfate", "Al2(SO4)3" }, { "formula iron(III) oxide", "Fe2O3" }, { "formula calcium hydroxide", "Ca(OH)2" },
  { "formula magnesium oxide", "MgO" }, { "formula dinitrogen tetroxide", "N2O4" }, { "formula sodium sulfate", "Na2SO4" },
  { "formula ammonium phosphate", "(NH4)3PO4" }, { "formula carbon monoxide", "CO" }, { "formula lead(IV) oxide", "PbO2" },
  { "formula water", "H2O" }, { "formula copper(II) nitrate", "Cu(NO3)2" }, { "formula tin(II) chloride", "SnCl2" },
  { "formula calcium phosphate", "Ca3(PO4)2" }, { "write the formula for iron (III) chloride", "FeCl3" }, { "formula sulfur hexafluoride", "SF6" },
  { "formula mercury(I) chloride", "Hg2Cl2" }, { "formula dihydrogen monoxide", "H2O" },
}
for _, c in ipairs(fixed) do
  local a, e = try(c[1])
  ok(a == c[2], c[1] .. " -> " .. tostring(a or ("no result: " .. tostring(type(e) == "table" and (e.list and "pick list" or e.id) or e))) .. " (want " .. c[2] .. ")")
end
-- each solver by id, with its example
for _, id in ipairs({ "element", "config", "molarmass", "pcomp", "mole", "chemName", "chemFormula" }) do
  local s = C.byId(id)
  ok(s and s.example and run(s.example, id), id .. " runs its example")
  local ch = C.choose(I.read(s.example))
  ok(ch.auto and ch.auto.id == id, id .. " example is picked automatically")
end
-- errors the user should see
for _, t in ipairs({ { "formula iron chloride", "chemFormula" }, { "formula iron(IV) chloride", "chemFormula" }, { "config Fe99", "config" }, { "molar mass Xx2", "molarmass" } }) do
  local good, err = pcall(function() return C.byId(t[2]).solve(I.read(t[1])) end)
  ok(not good and type(err) == "string" and #err < 80, t[1] .. " gives a short message")
end
-- the orbital diagram is a grid with one cell per orbital
do
  local r = run("config Fe")
  local grid
  for _, s in ipairs(r.variants[1].steps) do if s.grid then grid = s.grid end end
  ok(grid and #grid.rows == 3 and grid.rows[1][1] == "[Ar]" and table.concat(grid.rows[2], "|") == "3d|^v|^ |^ |^ |^ " and table.concat(grid.rows[3], "|") == "4s|^v", "Fe orbital diagram")
  r = run("config O")
  for _, s in ipairs(r.variants[1].steps) do if s.grid then grid = s.grid end end
  ok(table.concat(grid.rows[3], "|") == "2p|^v|^ |^ ", "O orbital diagram")
  r = run("config Cr")
  local ex
  for _, s in ipairs(r.variants[1].steps) do if s[1]:find("exception") then ex = s end end
  ok(ex and ex[2] == "4s^2 3d^4 -> 4s^1 3d^5", "Cr exception step")
end
-- cards
for _, id in ipairs({ "card-polyatomic", "card-ioncharges" }) do
  local c = C.cardById(id)
  ok(c and #c.body < 2500 and c.group == "Chem", id .. " exists and is short")
end
ok(C.cardById("card-polyatomic").body:find("sulfate") and C.cardById("card-polyatomic").body:find("NH4"), "polyatomic card lists ions")

---------------------------------------------------------------- math and other science stay put
for _, t in ipairs({ "2x+5=17", "x^2+2x=3", "y=2x+1", "v = 5", "3x - 4 = 11", "x/2 = 6", "5.0 km to m", "sig figs 0.0040", "sci 45000", "(x+1)(x-2)", "2(x+3)" }) do
  local ch = C.choose(I.read(t))
  local id = ch.auto and ch.auto.id or (ch.list and ch.list[1] and ch.list[1].id)
  ok(id ~= "element" and id ~= "config" and id ~= "molarmass" and id ~= "pcomp" and id ~= "mole" and id ~= "chemName" and id ~= "chemFormula", t .. " not taken by chem (" .. tostring(id) .. ")")
end
for _, t in ipairs({ "x", "y", "CO", "5 g to kg", "10 mol to mmol", "mass of x" }) do
  local ch = C.choose(I.read(t))
  local id = ch.auto and ch.auto.id
  ok(id ~= "element" and id ~= "mole", t .. " is not an element or mole conversion")
end

---------------------------------------------------------------- random: molar mass is the direct sum
math.randomseed(2026)
local SYMS = {}
for z = 1, 92 do if CD.el[z].cat ~= "noble" then SYMS[#SYMS + 1] = CD.el[z].sym end end
for _ = 1, 300 do
  local parts, sum, text = {}, 0, ""
  for i = 1, math.random(1, 4) do
    local s, n = SYMS[math.random(#SYMS)], math.random(1, 9)
    if math.random(4) == 1 then
      local s2, k = SYMS[math.random(#SYMS)], math.random(2, 4)
      text = text .. "(" .. s .. s2 .. ")" .. k
      sum = sum + k * (CD.bySym[s].mass + CD.bySym[s2].mass)
    else
      text = text .. s .. (n > 1 and n or "")
      sum = sum + n * CD.bySym[s].mass
    end
    local _ = i
  end
  local a = try("molar mass " .. text)
  ok(a and math.abs(pn(a) - sum) <= 0.0051, "molar mass " .. text .. " = " .. tostring(a) .. " (direct " .. sum .. ")")
  local c, o = CD.parse(text)
  ok(math.abs(CD.mass(c) - sum) < 1e-9, "CD.mass " .. text)
  -- percents add to about 100
  local p = try("percent composition " .. text)
  local tot = 0
  for v in (p or ""):gmatch("([%d%.]+)%%") do tot = tot + tonumber(v) end
  ok(p and math.abs(tot - 100) <= 0.006 * #o, "percent composition " .. text .. " adds to " .. tot)
end

---------------------------------------------------------------- random: mole conversions round-trip
local FORMS = { "H2O", "CO2", "NaCl", "C6H12O6", "Ca(OH)2", "Fe2O3", "NH3", "CuSO4*5H2O", "Fe", "Al2(SO4)3", "O2" }
for _ = 1, 200 do
  local f = FORMS[math.random(#FORMS)]
  local v = string.format("%.6f", math.random(100, 99999) / 37)
  local sv = tonumber(v)
  local c = CD.parse(f)
  local M = CD.mass(c)
  local g2m = try(v .. " g " .. f .. " to mol")
  ok(g2m and math.abs(pn(g2m) - sv / M) <= 1e-5 * sv / M, "g to mol " .. v .. " " .. f .. " = " .. tostring(g2m))
  local back = try(g2m:match("^[^m]*") .. " mol " .. f .. " to g")
  ok(back and math.abs(pn(back) - sv) <= 1.2e-5 * sv, "mol back to g " .. tostring(back) .. " vs " .. v)
  local p = try(v .. " g " .. f .. " to molecules")
  ok(p and math.abs(pn(p) - sv / M * 6.022e23) <= 1e-5 * pn(p), "g to molecules " .. tostring(p))
  local m2 = try(p:gsub(" molecules.*", "") .. " molecules " .. f .. " to g")
  ok(m2 and math.abs(pn(m2) - sv) <= 2e-5 * sv, "molecules back to g " .. tostring(m2) .. " vs " .. v)
  local kg = try(v .. " mg " .. f .. " to mol")
  ok(kg and math.abs(pn(kg) - sv / 1000 / M) <= 1e-5 * sv / 1000 / M, "mg to mol " .. tostring(kg))
end

---------------------------------------------------------------- random: name -> formula -> name over cations x anions
local CATS2 = { "sodium", "potassium", "lithium", "calcium", "magnesium", "barium", "aluminum", "zinc", "silver", "ammonium", "iron(II)", "iron(III)",
  "copper(I)", "copper(II)", "lead(II)", "lead(IV)", "tin(II)", "tin(IV)", "cobalt(II)", "nickel(II)", "chromium(III)", "manganese(II)", "manganese(IV)",
  "mercury(I)", "mercury(II)", "gold(III)", "titanium(IV)", "gallium", "strontium", "cadmium" }
local ANS = { "chloride", "bromide", "iodide", "fluoride", "oxide", "sulfide", "nitride", "phosphide", "hydroxide", "nitrate", "nitrite", "sulfate",
  "sulfite", "carbonate", "hydrogen carbonate", "phosphate", "hydrogen sulfate", "cyanide", "acetate", "permanganate", "chromate", "dichromate",
  "chlorate", "perchlorate", "hypochlorite", "oxalate", "thiosulfate", "thiocyanate", "hydrogen phosphate", "dihydrogen phosphate" }
local n = 0
for _, c in ipairs(CATS2) do
  for _, a in ipairs(ANS) do
    local name = c .. " " .. a
    local f = try("formula " .. name)
    ok(f ~= nil, "formula " .. name .. " gives " .. tostring(f))
    -- the input reader takes "CoS..." for the cos function (input.lua), so a Co + S formula can't be typed
    if f and not f:find("CoS") then
      local back = try("name " .. f)
      ok(back == name, name .. " -> " .. f .. " -> " .. tostring(back))
      local cnt = CD.parse(f)
      ok(cnt, f .. " parses")
      n = n + 1
    end
  end
end
ok(n > 800, "round trips ran: " .. n)
-- binary covalent round trip
for _, p in ipairs({ { "N", 2, "O", 1 }, { "N", 1, "O", 2 }, { "N", 2, "O", 5 }, { "C", 1, "O", 2 }, { "C", 1, "S", 2 }, { "P", 4, "O", 10 }, { "S", 1, "O", 3 },
  { "S", 1, "F", 6 }, { "P", 1, "Cl", 5 }, { "C", 1, "Cl", 4 }, { "Si", 1, "O", 2 }, { "I", 1, "F", 7 }, { "Cl", 1, "O", 2 }, { "N", 1, "H", 3 }, { "B", 1, "Cl", 3 },
  { "H", 1, "Br", 1 }, { "P", 2, "S", 5 }, { "Cl", 2, "O", 7 }, { "Xe", 1, "F", 4 } }) do
  local f = p[1] .. (p[2] > 1 and p[2] or "") .. p[3] .. (p[4] > 1 and p[4] or "")
  local name = try("name " .. f)
  if p[1] == "Xe" then ok(name == nil, "noble gas compound is not named")
  elseif f ~= "NH3" then
    ok(name, "name " .. f)
    local back = name and try("formula " .. name)
    ok(back == f, f .. " -> " .. tostring(name) .. " -> " .. tostring(back))
  end
end
