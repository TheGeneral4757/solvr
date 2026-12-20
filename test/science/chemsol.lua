-- Tests for src/solvers/chemsol.lua. h = { ok, run, ans, stepsHold, C, I, X, CD }
local h = ...
local ok, run, ans, X, CD = h.ok, h.run, h.ans, h.X, h.CD
local mine = { balance = 1, stoich = 1, limiting = 1, pyield = 1, idealgas = 1, gaslaw = 1, molarity = 1, dilution = 1, ph = 1, lewis = 1, vsepr = 1 }

local function a(t)
  local r, _, e = run(t)
  return r and ans(r) or ("no result: " .. tostring(e and (e.list and "pick list" or e) or ""))
end
local function fixed(list)
  for _, c in ipairs(list) do
    local got = a(c[1])
    ok(got == c[2], c[1] .. " -> " .. got .. " (want " .. c[2] .. ")")
  end
end
-- value of "n = 0.29 mol" or "V2 = 2.0 * 10^2 mL (x)"
local function val(s)
  local t = s:match("= (.*)$") or s
  return X.num(t:match("^%-?[%d%.]+ %* 10%^%-?%d+") or t:match("^%-?[%d%.]+") or "")
end
local function near(x, y, tol) return x and math.abs(x - y) <= tol * math.max(math.abs(y), 1e-300) end

-- balancing
fixed({
  { "balance H2 + O2 -> H2O", "2H2 + O2 -> 2H2O" },
  { "balance Fe + O2 = Fe2O3", "4Fe + 3O2 -> 2Fe2O3" },
  { "C3H8 + O2 \226\134\146 CO2 + H2O", "C3H8 + 5O2 -> 3CO2 + 4H2O" },
  { "balance Al + HCl => AlCl3 + H2", "2Al + 6HCl -> 2AlCl3 + 3H2" },
  { "balance KMnO4 + HCl -> KCl + MnCl2 + H2O + Cl2", "2KMnO4 + 16HCl -> 2KCl + 2MnCl2 + 8H2O + 5Cl2" },
  { "balance Ca(OH)2 + H3PO4 -> Ca3(PO4)2 + H2O", "3Ca(OH)2 + 2H3PO4 -> Ca3(PO4)2 + 6H2O" },
  { "balance 2H2 + O2 -> 2H2O", "2H2 + O2 -> 2H2O" },
  { "balance CuSO4*5H2O -> CuSO4 + H2O", "CuSO4*5H2O -> CuSO4 + 5H2O" },
  { "balance H2(g) + O2(g) -> H2O(l)", "2H2 + O2 -> 2H2O" },
})
local rx = { "H2 + N2 -> NH3", "CH4 + O2 -> CO2 + H2O", "C2H6 + O2 -> CO2 + H2O", "C6H12O6 + O2 -> CO2 + H2O", "Na + Cl2 -> NaCl",
  "Mg + O2 -> MgO", "Fe + HCl -> FeCl2 + H2", "Al + O2 -> Al2O3", "KClO3 -> KCl + O2", "H2O2 -> H2O + O2", "NaOH + H2SO4 -> Na2SO4 + H2O",
  "Zn + HCl -> ZnCl2 + H2", "CaCO3 + HCl -> CaCl2 + H2O + CO2", "NH3 + O2 -> NO + H2O", "SO2 + O2 -> SO3", "P4 + O2 -> P4O10",
  "C4H10 + O2 -> CO2 + H2O", "Fe2O3 + CO -> Fe + CO2", "Pb(NO3)2 + KI -> PbI2 + KNO3", "AgNO3 + CaCl2 -> AgCl + Ca(NO3)2",
  "Al + CuSO4 -> Al2(SO4)3 + Cu", "NaHCO3 -> Na2CO3 + H2O + CO2", "Cu + HNO3 -> Cu(NO3)2 + NO + H2O", "C2H5OH + O2 -> CO2 + H2O",
  "Li + N2 -> Li3N", "BaCl2 + Na2SO4 -> BaSO4 + NaCl", "Fe + H2O -> Fe3O4 + H2", "(NH4)2SO4 + NaOH -> Na2SO4 + NH3 + H2O",
  "Ca3(PO4)2 + SiO2 + C -> CaSiO3 + CO + P4", "K + H2O -> KOH + H2", "C3H8 + O2 -> CO2 + H2O", "H3PO4 + NaOH -> Na3PO4 + H2O",
  "Al(OH)3 + H2SO4 -> Al2(SO4)3 + H2O", "NO2 + H2O -> HNO3 + NO" }
local function atoms(side)
  local t = {}
  for term in (side .. " + "):gmatch("(.-) %+ ") do
    local co, f = term:match("^(%d*)(.+)$")
    local counts = CD.parse(f)
    for el, n in pairs(counts) do t[el] = (t[el] or 0) + (tonumber(co) or 1) * n end
  end
  return t
end
for _, e in ipairs(rx) do
  local out = a("balance " .. e)
  local l, r = out:match("^(.-) %-> (.-)$")
  if not l then ok(false, e .. " -> " .. out) else
    local A, B = atoms(l), atoms(r)
    local same = true
    for el, n in pairs(A) do if B[el] ~= n then same = false end end
    for el, n in pairs(B) do if A[el] ~= n then same = false end end
    ok(same, e .. " not balanced: " .. out)
    local g = 0
    for term in (out:gsub(" %-> ", " + ") .. " + "):gmatch("(.-) %+ ") do
      local c = tonumber(term:match("^%d+")) or 1
      local x, y = g, c
      while y ~= 0 do x, y = y, x % y end
      g = x
    end
    ok(g == 1, e .. " coefficients not smallest: " .. out)
  end
end
ok(a("balance H2 + O2 -> H2O + Na"):find("balanced") ~= nil, "unbalanceable is an error")
ok(a("balance H2 + O2 + N2 -> H2O + NH3 + HNO3"):find("ore than one") ~= nil, "two ways is an error")

-- stoichiometry, limiting reagent, percent yield
fixed({
  { "2H2 + O2 -> 2H2O 4.0 g H2 to g H2O", "36 g H2O" },
  { "2H2 + O2 -> 2H2O 36.03 g H2O to mol O2", "1.000 mol O2" },
  { "H2 + O2 -> H2O 4.0 g H2 to g O2", "32 g O2" },
  { "CH4 + 2O2 -> CO2 + 2H2O 16.0 g CH4 to g CO2", "43.9 g CO2" },
  { "N2 + 3H2 -> 2NH3 2.50 mol N2 to mol NH3", "5.00 mol NH3" },
  { "2H2 + O2 -> 2H2O 4.0 g H2 40.0 g O2 limiting", "H2 limits: 36 g H2O, 8.3 g O2 left" },
  { "2H2 + O2 -> 2H2O 2.0 g H2 32.0 g O2 limiting", "H2 limits: 18 g H2O, 16 g O2 left" },
  { "N2 + H2 -> NH3 28.0 g N2 3.0 g H2 limiting", "H2 limits: 17 g NH3, 14 g N2 left" },
  { "percent yield actual 30.0 g theoretical 36.0 g", "83.3%" },
  { "percent yield 85% theoretical 40.0 g", "34 g" },
  { "yield 80.0% actual 12.0 g", "15.0 g" },
})
ok(a("2H2 + O2 -> 2H2O 5.0 g Na to g H2O"):find("isn't in the equation") ~= nil, "unknown formula is an error")
-- stoichiometry random: mass A -> mass B matches the direct ratio
math.randomseed(11)
for _ = 1, 40 do
  local g = math.random(10, 999) / 10
  local out = a(string.format("2H2 + O2 -> 2H2O %.1f g H2 to g H2O", g))
  local want = g / CD.mass({ H = 2 }) * CD.mass({ H = 2, O = 1 })
  ok(near(val(out), want, 0.06), "stoich " .. g .. " -> " .. out)
end

-- gas laws
fixed({
  { "P = 2.0 atm V = 3.50 L T = 25 C find n", "n = 0.29 mol" },
  { "P = 1.00 atm n = 1.00 mol T = 273 K find V", "V = 22.4 L" },
  { "P = 1.00 atm V = 22.4 L n = 1.00 mol find T", "T = 273 K" },
  { "V = 5.00 L n = 0.250 mol T = 300. K find P", "P = 1.23 atm" },
  { "P = 760 mmHg V = 500 mL n = 0.0200 mol find T", "T = 300 K" },
  { "P1 = 1.0 atm V1 = 2.0 L P2 = 0.50 atm find V2", "V2 = 4.0 L" },
  { "V1 = 2.00 L T1 = 300. K T2 = 350. K find V2", "V2 = 2.33 L" },
  { "P1 = 1.00 atm T1 = 300. K T2 = 600. K find P2", "P2 = 2.00 atm" },
  { "P1 = 1.00 atm V1 = 2.00 L T1 = 300. K P2 = 2.00 atm V2 = 1.50 L find T2", "T2 = 450. K" },
  { "P1 = 1.00 atm V1 = 2.00 L P2 = 380. mmHg find V2", "V2 = 4.00 L" },
  { "V1 = 2.0 L T1 = 27 C T2 = 127 C find V2", "V2 = 2.7 L" },
})
ok(a("P = 2.0 atm V = 3.50 L find n"):find("no result") ~= nil, "two gas values is not enough")
-- PV = nRT holds for every variable
local R = X.const.R[1]
local function sf4(v) return X.round(v, 4) end
for _ = 1, 150 do
  local P = math.random(50, 400) / 100
  local V = math.random(100, 900) / 100
  local T = math.random(2500, 4500) / 10
  local n = P * V / (R * T)
  local Ps, Vs, Ts, ns = sf4(P) .. " atm", sf4(V) .. " L", sf4(T) .. " K", sf4(n) .. " mol"
  local pv, vv, tv, nv = tonumber((Ps:gsub(" atm", ""))), tonumber((Vs:gsub(" L", ""))), tonumber((Ts:gsub(" K", ""))), val("x = " .. ns)
  local function chk(t, which, x)
    local out = a(t)
    local g = val(out)
    ok(near(g, x, 0.003), t .. " -> " .. out .. " (want about " .. x .. ")")
    ok(out:find("^" .. which .. " = ") ~= nil, t .. " names " .. which)
  end
  chk("P = " .. Ps .. " V = " .. Vs .. " T = " .. Ts .. " find n", "n", pv * vv / (R * tv))
  chk("n = " .. ns .. " V = " .. Vs .. " T = " .. Ts .. " find P", "P", nv * R * tv / vv)
  chk("P = " .. Ps .. " n = " .. ns .. " T = " .. Ts .. " find V", "V", nv * R * tv / pv)
  chk("P = " .. Ps .. " V = " .. Vs .. " n = " .. ns .. " find T", "T", pv * vv / (nv * R))
end
-- combined gas law: P1V1/T1 = P2V2/T2
for _ = 1, 80 do
  local p1, v1, t1, p2, v2 = sf4(math.random(50, 300) / 100), sf4(math.random(100, 900) / 10), sf4(math.random(2500, 4500) / 10), sf4(math.random(50, 300) / 100), sf4(math.random(100, 900) / 10)
  local P1, V1, T1, P2, V2 = tonumber(p1), tonumber(v1), tonumber(t1), tonumber(p2), tonumber(v2)
  local t2 = P2 * V2 * T1 / (P1 * V1)
  local base = "P1 = " .. p1 .. " atm V1 = " .. v1 .. " L T1 = " .. t1 .. " K P2 = " .. p2 .. " atm"
  local out = a(base .. " V2 = " .. v2 .. " L find T2")
  ok(near(val(out), t2, 0.002), "combined T2 " .. out .. " want " .. t2)
  local out2 = a(base .. " T2 = " .. sf4(t2) .. " K find V2")
  ok(near(val(out2), V2, 0.003), "combined V2 " .. out2 .. " want " .. V2)
end

-- solutions
fixed({
  { "molarity 5.0 g NaCl in 250 mL", "M = 0.34 mol/L" },
  { "molarity 0.50 mol 2.0 L", "M = 0.25 mol/L" },
  { "molarity 0.25 M 2.0 L find mol", "n = 0.50 mol" },
  { "molarity 0.50 M 250 mL find grams NaCl", "m = 7.3 g NaCl" },
  { "molarity 0.50 mol 0.25 M find volume", "V = 2.0 L" },
  { "M1 = 2.0 M V1 = 50 mL M2 = 0.50 M find V2", "V2 = 200 mL" },
  { "M1 = 6.00 M V1 = 25.0 mL V2 = 150. mL find M2", "M2 = 1.00 mol/L" },
  { "M1 = 12.0 M M2 = 3.00 M V2 = 100. mL find V1", "V1 = 25.0 mL" },
  { "pH = 3.50", "[H+] = 3.2 * 10^-4 M (acidic)" },
  { "pH = 7.00", "[H+] = 1.0 * 10^-7 M (neutral)" },
  { "[H+] = 3.2x10^-4 M", "pH = 3.49 (acidic)" },
  { "[OH-] = 1.0e-3 M", "pH = 11.00 (basic)" },
  { "pOH = 4.20", "pH = 9.80 (basic)" },
  { "pH = 3.50 find pOH", "pOH = 10.50 (acidic)" },
  { "[H+] = 1.0e-3 M find [OH-]", "[OH-] = 1.0 * 10^-11 M (acidic)" },
})
for _ = 1, 60 do
  local n, V = math.random(100, 900) / 100, math.random(100, 900) / 100
  local M = n / V
  local ms = sf4(M)
  local o1 = a(string.format("molarity %.2f mol %.2f L", n, V))
  ok(near(val(o1), M, 0.03), "molarity " .. o1)
  local o2 = a(string.format("molarity %s M %.2f L find mol", ms, V))
  ok(near(val(o2), tonumber(ms) * V, 0.03), "molarity back " .. o2)
  local m1, v1, m2 = math.random(100, 900) / 100, math.random(100, 900) / 10, math.random(10, 99) / 100
  local o3 = a(string.format("M1 = %.2f M V1 = %.1f mL M2 = %.2f M find V2", m1, v1, m2))
  ok(near(m1 * v1, m2 * val(o3), 0.12), "dilution " .. o3)
end
-- pH + pOH = 14
for _ = 1, 100 do
  local p = math.random(50, 1350) / 100
  local t = string.format("pH = %.2f", p)
  local o1, o2 = a(t .. " find pH"), a(t .. " find pOH")
  ok(o1:find("^pH = ") and o2:find("^pOH = ") and near(val(o1) + val(o2), 14, 1e-9), t .. " sums to 14: " .. o1 .. " / " .. o2)
  local c = X.round(10 ^ -p, 2)
  local q1, q2 = a("[H+] = " .. c .. " M find pH"), a("[H+] = " .. c .. " M find pOH")
  ok(near(val(q1) + val(q2), 14, 1e-9), "[H+] = " .. c .. ": " .. q1 .. " / " .. q2)
  local r1, r2 = a("[OH-] = " .. c .. " M find pH"), a("[OH-] = " .. c .. " M find pOH")
  ok(near(val(r1) + val(r2), 14, 1e-9), "[OH-] = " .. c .. ": " .. r1 .. " / " .. r2)
end

-- Lewis structure and VSEPR
for _, c in ipairs({ { "CO2", "linear" }, { "H2O", "bent" }, { "NH3", "trigonal pyramidal" }, { "CH4", "tetrahedral" }, { "BF3", "trigonal planar" },
  { "SF6", "octahedral" }, { "XeF4", "square planar" }, { "PCl5", "trigonal bipyramidal" }, { "SF4", "seesaw" }, { "ClF3", "T-shaped" },
  { "NO3-", "trigonal planar" }, { "NH4+", "tetrahedral" }, { "SO4^2-", "tetrahedral" }, { "SO2", "bent" }, { "SO3", "trigonal planar" },
  { "XeF2", "linear" }, { "IF5", "square pyramidal" }, { "H3O+", "trigonal pyramidal" }, { "CCl4", "tetrahedral" }, { "HCN", "linear" },
  { "COCl2", "trigonal planar" }, { "BeCl2", "linear" }, { "ClO3-", "trigonal pyramidal" } }) do
  local out = a("vsepr " .. c[1])
  ok(out:sub(1, #c[2] + 1) == c[2] .. ",", "vsepr " .. c[1] .. " -> " .. out .. " (want " .. c[2] .. ")")
end
fixed({
  { "lewis CO2", "O=C=O" }, { "lewis H2O", "H-O-H" }, { "lewis HCN", "N#C-H" }, { "lewis SO2", "O=S-O" },
  { "lewis NO3-", "N(=O)(-O)(-O) (1-)" }, { "lewis CH4", "C(-H)(-H)(-H)(-H)" }, { "shape CH4", "tetrahedral, 109.5\194\176, nonpolar" },
  { "vsepr CH3Cl", "tetrahedral, 109.5\194\176, polar" }, { "vsepr NH3", "trigonal pyramidal, less than 109.5\194\176, polar" },
})
ok(a("lewis H2SO4"):find("isn't supported") ~= nil, "oxoacid refused")
ok(a("lewis O3"):find("central atom") ~= nil, "no single center refused")
-- the drawing has a grid and the formal charges add up
do
  local r = run("lewis NH3")
  local grid, fc = false, false
  for _, s in ipairs(r.variants[1].steps) do
    if s.grid and #s.grid.rows >= 1 then grid = true end
    if s[1] == "Total" and s.check == "ok" then fc = true end
  end
  ok(grid and fc, "lewis NH3 has a drawing and a formal charge check")
end

-- math and plain inputs are not taken
for _, t in ipairs({ "v = 5", "2x+5=17", "x^2+2x=3", "y=2x+1", "P = 2", "H = 2", "n = 3", "T = 5", "M = 2", "V = 3", "x = 2 + 3", "C = 5",
  "5 + 3", "3x+2y=12", "pH", "volume of a cube 3", "5 kg to g" }) do
  local ch = h.C.choose(h.I.read(t))
  local id = ch.auto and ch.auto.id or (ch.list and ch.list[1].id)
  ok(not mine[id], t .. " taken by " .. tostring(id))
end
