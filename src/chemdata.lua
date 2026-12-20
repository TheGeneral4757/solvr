-- Element data and chemical formulas.
-- CD.el[z] = { z, sym, name, mass, group, period, cat, en, radius, ie, mp, bp, state, ox } (nil where unknown).
-- cat: alkali alkaline transition post metalloid nonmetal halogen noble lanthanide actinide unknown.
-- en Pauling; radius pm (noble gases: calculated); ie first ionization kJ/mol; mp, bp K (C, As: sublimation); state "s" "l" "g"
-- at room temperature; ox common oxidation states "+2 +3". CD.config(z, charge) -> full, noble-gas form, shells.
-- CD.bySym["Fe"], CD.byName["iron"]. CD.parse("Ca(OH)2*2H2O") -> counts { Ca = 1, O = 4, H = 6 }, order { "Ca", "O", "H" }.
local CD = { el = {}, bySym = {}, byName = {} }

local SYM = "H He Li Be B C N O F Ne Na Mg Al Si P S Cl Ar K Ca Sc Ti V Cr Mn Fe Co Ni Cu Zn Ga Ge As Se Br Kr " ..
  "Rb Sr Y Zr Nb Mo Tc Ru Rh Pd Ag Cd In Sn Sb Te I Xe Cs Ba La Ce Pr Nd Pm Sm Eu Gd Tb Dy Ho Er Tm Yb Lu " ..
  "Hf Ta W Re Os Ir Pt Au Hg Tl Pb Bi Po At Rn Fr Ra Ac Th Pa U Np Pu Am Cm Bk Cf Es Fm Md No Lr " ..
  "Rf Db Sg Bh Hs Mt Ds Rg Cn Nh Fl Mc Lv Ts Og"
local NAME = "hydrogen helium lithium beryllium boron carbon nitrogen oxygen fluorine neon sodium magnesium aluminum silicon " ..
  "phosphorus sulfur chlorine argon potassium calcium scandium titanium vanadium chromium manganese iron cobalt nickel copper " ..
  "zinc gallium germanium arsenic selenium bromine krypton rubidium strontium yttrium zirconium niobium molybdenum technetium " ..
  "ruthenium rhodium palladium silver cadmium indium tin antimony tellurium iodine xenon cesium barium lanthanum cerium " ..
  "praseodymium neodymium promethium samarium europium gadolinium terbium dysprosium holmium erbium thulium ytterbium lutetium " ..
  "hafnium tantalum tungsten rhenium osmium iridium platinum gold mercury thallium lead bismuth polonium astatine radon " ..
  "francium radium actinium thorium protactinium uranium neptunium plutonium americium curium berkelium californium " ..
  "einsteinium fermium mendelevium nobelium lawrencium rutherfordium dubnium seaborgium bohrium hassium meitnerium " ..
  "darmstadtium roentgenium copernicium nihonium flerovium moscovium livermorium tennessine oganesson"
-- Standard atomic weights (school table values; mass number of the longest-lived isotope for radioactive ones).
local MASS = "1.008 4.0026 6.94 9.0122 10.81 12.011 14.007 15.999 18.998 20.180 22.990 24.305 26.982 28.085 30.974 32.06 " ..
  "35.45 39.948 39.098 40.078 44.956 47.867 50.942 51.996 54.938 55.845 58.933 58.693 63.546 65.38 69.723 72.630 74.922 " ..
  "78.971 79.904 83.798 85.468 87.62 88.906 91.224 92.906 95.95 98 101.07 102.91 106.42 107.87 112.41 114.82 118.71 121.76 " ..
  "127.60 126.90 131.29 132.91 137.33 138.91 140.12 140.91 144.24 145 150.36 151.96 157.25 158.93 162.50 164.93 167.26 " ..
  "168.93 173.05 174.97 178.49 180.95 183.84 186.21 190.23 192.22 195.08 196.97 200.59 204.38 207.2 208.98 209 210 222 " ..
  "223 226 227 232.04 231.04 238.03 237 244 243 247 247 251 252 257 258 259 266 267 268 269 270 277 278 281 282 285 286 " ..
  "289 290 293 294 294"

do
  local syms, names, masses = {}, {}, {}
  for w in SYM:gmatch("%S+") do syms[#syms + 1] = w end
  for w in NAME:gmatch("%S+") do names[#names + 1] = w end
  for w in MASS:gmatch("%S+") do masses[#masses + 1] = tonumber(w) end
  for z, s in ipairs(syms) do
    local e = { z = z, sym = s, name = names[z], mass = masses[z] }
    CD.el[z], CD.bySym[s], CD.byName[names[z]] = e, e, e
  end
  CD.byName.aluminium, CD.byName.sulphur, CD.byName.caesium = CD.bySym.Al, CD.bySym.S, CD.bySym.Cs
end

-- Group (1-18, nil for the f-block) and period of element z, from its place in the table.
function CD.place(z)
  local starts = { 1, 3, 11, 19, 37, 55, 87, 119 }
  local p = 1
  while z >= starts[p + 1] do p = p + 1 end
  local i = z - starts[p] + 1 -- position in the period
  if p == 1 then return i == 1 and 1 or 18, 1 end
  if p <= 3 then return i <= 2 and i or i + 10, p end
  if p <= 5 then return i, p end
  if i <= 2 then return i, p end
  if i <= 16 then return nil, p end -- lanthanides / actinides (La..Yb, Ac..No)
  return i - 14, p
end
for z, e in ipairs(CD.el) do e.group, e.period = CD.place(z) end

-- Per-element properties, one list per property (index = Z, "-" = no reliable value).
do
  local CATN = { a = "alkali", k = "alkaline", t = "transition", p = "post", m = "metalloid", n = "nonmetal", h = "halogen",
    g = "noble", l = "lanthanide", c = "actinide", u = "unknown" }
  local function rep(c, n) return string.rep(c, n) end
  local CAT = "ng" .. "akmnnnhg" .. "akpmnnhg" .. "ak" .. rep("t", 10) .. "pmmnhg" .. "ak" .. rep("t", 10) .. "ppmmhg" ..
    "ak" .. rep("l", 15) .. rep("t", 9) .. "ppppRg" .. "ak" .. rep("c", 15) .. rep("t", 5) .. "uuutuuuuuu"
  CAT = CAT:gsub("R", "h")
  assert(#CAT == 118, "cat " .. #CAT)
  local EN = "2.20 - 0.98 1.57 2.04 2.55 3.04 3.44 3.98 - 0.93 1.31 1.61 1.90 2.19 2.58 3.16 - " ..
    "0.82 1.00 1.36 1.54 1.63 1.66 1.55 1.83 1.88 1.91 1.90 1.65 1.81 2.01 2.18 2.55 2.96 3.00 " ..
    "0.82 0.95 1.22 1.33 1.6 2.16 1.9 2.2 2.28 2.20 1.93 1.69 1.78 1.96 2.05 2.1 2.66 2.6 " ..
    "0.79 0.89 1.10 1.12 1.13 1.14 1.13 1.17 1.2 1.2 1.1 1.22 1.23 1.24 1.25 1.1 1.27 " ..
    "1.3 1.5 2.36 1.9 2.2 2.20 2.28 2.54 2.00 1.62 1.87 2.02 2.0 2.2 2.2 " ..
    "0.7 0.9 1.1 1.3 1.5 1.38 1.36 1.28 1.13 1.28 1.3 1.3 1.3 1.3 1.3 1.3 - " .. rep("- ", 14) .. "-"
  local RAD = "25 31 145 105 85 70 65 60 50 38 180 150 125 110 100 100 100 71 " ..
    "220 180 160 140 135 140 140 140 135 135 135 135 130 125 115 115 115 88 " ..
    "235 200 180 155 145 145 135 130 135 140 160 155 155 145 145 140 140 108 " ..
    "260 215 195 185 185 185 185 185 185 180 175 175 175 175 175 175 175 " ..
    "155 145 135 135 130 135 135 135 150 190 180 160 190 - 120 " ..
    "- 215 195 180 180 175 175 175 175 " .. rep("- ", 22) .. "-"
  local IE = "1312 2372 520 900 801 1086 1402 1314 1681 2081 496 738 578 787 1012 1000 1251 1521 " ..
    "419 590 633 659 651 653 717 763 760 737 745 906 579 762 947 941 1140 1351 " ..
    "403 550 600 640 652 684 702 710 720 804 731 868 558 709 834 869 1008 1170 " ..
    "376 503 538 534 527 533 539 545 547 593 566 573 581 589 597 603 524 " ..
    "659 761 770 760 840 880 870 890 1007 589 716 703 812 899 1037 " ..
    "393 509 499 587 568 598 605 585 578 581 601 608 619 627 635 642 478 " .. rep("- ", 14) .. "-"
  local MP = "14.0 - 453.7 1560 2349 3823 63.2 54.4 53.5 24.6 371 923 933 1687 317 388 171.6 83.8 " ..
    "336.5 1115 1814 1941 2183 2180 1519 1811 1768 1728 1358 692.7 302.9 1211 - 494 265.8 115.8 " ..
    "312.5 1050 1799 2128 2750 2896 2430 2607 2237 1828 1235 594.2 429.7 505 903.8 722.7 386.9 161.4 " ..
    "301.6 1000 1193 1068 1208 1297 1315 1345 1099 1585 1629 1680 1734 1802 1818 1097 1925 " ..
    "2506 3290 3695 3459 3306 2719 2041 1337 234.3 577 600.6 544.7 527 - 202 " ..
    "- 973 1323 2115 1841 1405 917 913 1449 1613 1259 1173 1133 - - - - " .. rep("- ", 14) .. "-"
  local BP = "20.3 4.2 1615 2742 4200 4098 77.4 90.2 85.0 27.1 1156 1363 2792 3538 553 718 239.1 87.3 " ..
    "1032 1757 3109 3560 3680 2944 2334 3134 3200 3186 2835 1180 2477 3106 887 958 332 119.9 " ..
    "961 1655 3609 4682 5017 4912 4538 4423 3968 3236 2435 1040 2345 2875 1860 1261 457.4 165.1 " ..
    "944 2170 3737 3716 3793 3347 3273 2067 1802 3546 3503 2840 2993 3141 2223 1469 3675 " ..
    "4876 5731 5828 5869 5285 4701 4098 3129 629.9 1746 2022 1837 1235 - 211.5 " ..
    "- 2010 3471 5061 4300 4404 4273 3501 2880 3383 " .. rep("- ", 17) .. "-"
  local OX = "-1 +1|-|+1|+2|+3|-4 +2 +4|-3 +3 +5|-2|-1|-|+1|+2|+3|-4 +4|-3 +3 +5|-2 +4 +6|-1 +1 +3 +5 +7|-|" ..
    "+1|+2|+3|+2 +3 +4|+2 +3 +4 +5|+2 +3 +6|+2 +3 +4 +7|+2 +3|+2 +3|+2|+1 +2|+2|+3|+2 +4|-3 +3 +5|-2 +4 +6|-1 +1 +5|-|" ..
    "+1|+2|+3|+4|+3 +5|+4 +6|+4 +7|+3 +4|+3|+2 +4|+1|+2|+3|+2 +4|-3 +3 +5|-2 +4 +6|-1 +1 +5 +7|-|" ..
    "+1|+2|+3|+3 +4|+3|+3|+3|+2 +3|+2 +3|+3|+3|+3|+3|+3|+3|+2 +3|+3|" ..
    "+4|+5|+6|+4 +7|+4 +8|+3 +4|+2 +4|+1 +3|+1 +2|+1 +3|+2 +4|+3|+2 +4|-|-|" ..
    "+1|+2|+3|+4|+4 +5|+3 +4 +5 +6|+3 +4 +5 +6|+3 +4 +5 +6|+3|+3|+3 +4|+3|+3|+3|+2 +3|+2 +3|+3"
  local function list(s, sep)
    local t = {}
    for w in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do t[#t + 1] = w end
    return t
  end
  local function num(w) return w ~= "-" and tonumber(w) or nil end
  local en, rad, ie, mp, bp = list(EN, " "), list(RAD, " "), list(IE, " "), list(MP, " "), list(BP, " ")
  local ox = list(OX, "|")
  local gas, liq = " 1 2 7 8 9 10 17 18 36 54 86 ", " 35 80 "
  for z, e in ipairs(CD.el) do
    e.cat = CATN[CAT:sub(z, z)]
    e.en, e.radius, e.ie, e.mp, e.bp = num(en[z]), num(rad[z]), num(ie[z]), num(mp[z]), num(bp[z])
    e.ox = ox[z] and ox[z] ~= "-" and ox[z] or nil
    local k = " " .. z .. " "
    if not (z >= 100 or z == 85 or z == 87) then e.state = gas:find(k, 1, true) and "g" or liq:find(k, 1, true) and "l" or "s" end
  end
end

-- Electron configurations. Aufbau order with the real exceptions: "z from to n" moves n electrons.
local ORDER = { "1s", "2s", "2p", "3s", "3p", "4s", "3d", "4p", "5s", "4d", "5p", "6s", "4f", "5d", "6p", "7s", "5f", "6d", "7p" }
local CAP = { s = 2, p = 6, d = 10, f = 14 }
local ORBS = { s = 1, p = 3, d = 5, f = 7 }
local EXC = {}
for z, a, b, n in ("24 4s 3d 1 29 4s 3d 1 41 5s 4d 1 42 5s 4d 1 44 5s 4d 1 45 5s 4d 1 46 5s 4d 2 47 5s 4d 1 57 4f 5d 1 58 4f 5d 1 " ..
  "64 4f 5d 1 78 6s 5d 1 79 6s 5d 1 89 5f 6d 1 90 5f 6d 2 91 5f 6d 1 92 5f 6d 1 93 5f 6d 1 96 5f 6d 1 103 6d 7p 1 "):gmatch("(%d+) (%w+) (%w+) (%d+)") do
  EXC[tonumber(z)] = { a, b, tonumber(n) }
end
-- { from, to, n } when element z breaks the filling order, else nil.
function CD.exception(z) return EXC[z] end

local function fill(e, exc)
  local c, left = {}, e
  for _, s in ipairs(ORDER) do
    local n = math.min(left, CAP[s:sub(2)])
    if n > 0 then c[s] = n end
    left = left - n
  end
  if exc then c[exc[1]] = c[exc[1]] - exc[3]; c[exc[2]] = (c[exc[2]] or 0) + exc[3]; if c[exc[1]] == 0 then c[exc[1]] = nil end end
  return c
end

local function text(c, byN)
  local l = {}
  for i, s in ipairs(ORDER) do if c[s] then l[#l + 1] = { s, i } end end
  if byN then table.sort(l, function(a, b)
    local na, nb = tonumber(a[1]:sub(1, 1)), tonumber(b[1]:sub(1, 1))
    if na ~= nb then return na < nb end
    return a[2] < b[2]
  end) end
  for i, x in ipairs(l) do l[i] = x[1] .. c[x[1]] end
  return table.concat(l, " ")
end

-- Configuration of element z (optional ion charge: +2 removes outer electrons, -1 adds one).
-- Returns full ("1s2 2s2 2p6 3s2 3p6 3d6 4s2"), noble-gas form ("[Ar] 3d6 4s2"), shells (filling order: { name, n, l, c }),
-- core (noble gas symbol or nil), the counts table and the counts outside the core. plain = true ignores the exceptions.
function CD.config(z, charge, plain)
  charge = charge or 0
  local e = z - charge
  local c = fill(e, charge == 0 and not plain and EXC[z] or nil)
  if charge > 0 then
    c = fill(z, not plain and EXC[z] or nil)
    for _ = 1, charge do
      local best
      for i, s in ipairs(ORDER) do
        if c[s] then
          local n, l = tonumber(s:sub(1, 1)), i
          if not best or n > best.n or (n == best.n and l > best.l) then best = { s = s, n = n, l = l } end
        end
      end
      c[best.s] = c[best.s] - 1
      if c[best.s] == 0 then c[best.s] = nil end
    end
  end
  local shells = {}
  for _, s in ipairs(ORDER) do if c[s] then shells[#shells + 1] = { name = s, n = tonumber(s:sub(1, 1)), l = s:sub(2), c = c[s] } end end
  local full, noble, core, rest = text(c, true), nil, nil, c
  for _, zc in ipairs({ 86, 54, 36, 18, 10, 2 }) do
    if zc < e or (charge ~= 0 and zc == e) then
      local cc, good = fill(zc), true
      for s, n in pairs(cc) do if (c[s] or 0) < n then good = false end end
      if good then
        local r = {}
        for s, n in pairs(c) do if n > (cc[s] or 0) then r[s] = n - (cc[s] or 0) end end
        core, rest = CD.el[zc].sym, r
        local t = text(r, true)
        noble = "[" .. core .. "]" .. (t ~= "" and " " .. t or "")
        break
      end
    end
  end
  return full, noble or full, shells, core, c, rest
end

-- Orbital cells of one subshell with c electrons: { "^v", "^ ", "  ", ... } (Hund's rule: singles first).
function CD.orbitals(l, c)
  local n, out = ORBS[l], {}
  local up = math.min(c, n)
  for i = 1, n do out[i] = i <= c - up and "^v" or i <= up and "^ " or "  " end
  return out
end

-- Valence electrons of a main-group element (nil for the d and f blocks).
function CD.valence(z)
  local g = CD.el[z].group
  if z == 2 then return 2 end
  if not g or (g > 2 and g < 13) then return nil end
  return g <= 2 and g or g - 10
end

-- Formula -> counts, order of first appearance. Handles (), [], hydrates "CuSO4*5H2O" or "CuSO4.5H2O";
-- a charge at the end ("SO4^2-", "NH4+") is ignored. Errors on unknown symbols.
function CD.parse(f)
  f = f:gsub("%s+", ""):gsub("\194\183", "*"):gsub("%^?%d*[%+%-]$", "")
  local counts, order = {}, {}
  local body, pos
  local function group(stop)
    local c, o = {}, {}
    local function put(s, n)
      if c[s] == nil then o[#o + 1] = s end
      c[s] = (c[s] or 0) + n
    end
    while pos <= #body do
      local ch = body:sub(pos, pos)
      if ch == "(" or ch == "[" then
        pos = pos + 1
        local ic, io = group(ch == "(" and ")" or "]")
        local n = body:match("^%d+", pos)
        pos = pos + (n and #n or 0)
        for _, s in ipairs(io) do put(s, ic[s] * (tonumber(n) or 1)) end
      elseif ch == ")" or ch == "]" then
        if ch ~= stop then error("brackets don't match in " .. f, 0) end
        pos = pos + 1
        return c, o
      else
        local s = body:match("^%u%l?", pos)
        if not s then error("can't read " .. ch .. " in " .. f, 0) end
        if not CD.bySym[s] then error(s .. " isn't an element", 0) end
        pos = pos + #s
        local n = body:match("^%d+", pos)
        pos = pos + (n and #n or 0)
        put(s, tonumber(n) or 1)
      end
    end
    if stop then error("missing " .. stop .. " in " .. f, 0) end
    return c, o
  end
  for part in (f .. "*"):gmatch("([^%*%.]*)[%*%.]") do
    if part ~= "" then
      local k = tonumber(part:match("^%d+")) or 1
      body, pos = part:gsub("^%d+", ""), 1
      local c, o = group(nil)
      for _, s in ipairs(o) do
        if counts[s] == nil then order[#order + 1] = s end
        counts[s] = (counts[s] or 0) + c[s] * k
      end
    end
  end
  if #order == 0 then error("type a formula like H2O", 0) end
  return counts, order
end

-- Molar mass in g/mol from counts.
function CD.mass(counts)
  local m = 0
  for s, n in pairs(counts) do m = m + CD.bySym[s].mass * n end
  return m
end

-- True when text looks like a formula (capital letter first, only symbols, digits, () [] * .) and parses.
function CD.isFormula(t)
  if not t or not t:match("^%s*%d*[%(%[]?%u") or t:find("[^%w%(%)%[%]%*%.%s%^%+%-\194\183]") then return false end
  return (pcall(CD.parse, t))
end

return CD
