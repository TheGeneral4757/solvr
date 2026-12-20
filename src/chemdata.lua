-- Element data and chemical formulas.
-- CD.el[z] = { z, sym, name, mass } plus properties (see PROPS below, filled per element).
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
