-- Science number system shared by every science solver: numbers with sig figs, scientific
-- notation, units and conversions, constants, and "name = value unit" reading from the raw text.
-- Values are plain Lua floats. Units are SI factors plus a dimension vector.
local X = {}

---------------------------------------------------------------- numbers
local EE = "\225\180\135" -- the Nspire EE key types U+1D07
-- Clean a number as typed: "3.0x10^8", "3.0*10^-8", "3.0e8", "3.0ᴇ8", "6.02 × 10^23" -> "3.0e8".
function X.clean(s)
  s = s:gsub("\226\136\146", "-"):gsub(EE, "e"):gsub("\195\151", "x"):gsub("\194\183", "x")
  s = s:gsub("%s*[x%*]%s*10%s*%^%s*%(?%s*([%+%-]?%d+)%s*%)?", "e%1")
  s = s:gsub("^10%s*%^%s*%(?%s*([%+%-]?%d+)%s*%)?", "1e%1")
  return (s:gsub("E", "e"):gsub("%s+", ""))
end

-- Pattern for a number inside text (after X.clean).
X.NUMPAT = "[%+%-]?%d*%.?%d+e[%+%-]?%d+"
-- One number from text: value, sig figs, decimal places (nil when not a number).
function X.num(s)
  s = X.clean(s)
  local v = tonumber(s)
  if not v or not s:match("^[%+%-]?%d*%.?%d*e?[%+%-]?%d*$") then return nil end
  local n, places = X.sigfigs(s)
  return v, n, places
end

-- Sig figs and decimal places of a number string.
-- Leading zeros never count. Trailing zeros count only with a decimal point ("100" has 1, "100." has 3).
function X.sigfigs(s)
  s = X.clean(s):gsub("^[%+%-]", "")
  local mant, ex = s:match("^([^e]*)e([%+%-]?%d+)$")
  mant, ex = mant or s, tonumber(ex) or 0
  local digits = mant:gsub("%.", "")
  local core = digits:gsub("^0+", "")
  local n
  if mant:find("%.") then n = #core
  else n = #(core:gsub("0+$", "")) end
  if n == 0 then n = 1 end -- "0" or "0.0"
  local dp = mant:match("%.(%d*)$")
  if dp then return n, #dp - ex end
  local tz = #(core:match("0*$"))
  if tz == #core then tz = 0 end
  return n, -tz - ex
end

-- Which digit positions of a number string are significant (for steps): string with ^ under each.
function X.sigMarks(s)
  local out, seenNZ = {}, false
  local hasDot = s:find("%.") ~= nil
  local mant = s:match("^[%+%-]?[%d%.]*")
  local lastNZ = 0
  for i = 1, #mant do if mant:sub(i, i):match("[1-9]") then lastNZ = i end end
  for i = 1, #s do
    local c = s:sub(i, i)
    local sig = false
    if i <= #mant and c:match("%d") then
      if c ~= "0" then sig, seenNZ = true, true
      elseif seenNZ and (hasDot or i < lastNZ) then sig = true end
    end
    out[i] = sig and "^" or " "
  end
  return table.concat(out)
end

local function trimz(m) return (m:gsub("(%..-)0+$", "%1"):gsub("%.$", "")) end

-- v rounded to n sig figs: text in plain or scientific form ("1.20 * 10^5").
function X.round(v, n)
  n = math.max(1, math.min(15, n))
  if v == 0 then return n > 1 and ("0." .. string.rep("0", n - 1)) or "0" end
  v = v * (1 + 4e-15) -- printf rounds exact halves to even; school rounds 5 up
  local m, e = string.format("%." .. (n - 1) .. "e", v):match("^(.-)e(.*)$")
  e = tonumber(e)
  if e >= -3 and e < 6 then
    if e >= n - 1 then
      local p = string.format("%.0f", tonumber(m) * 10 ^ e)
      -- whole numbers: trailing zeros don't count, so a kept 0 needs a "." or scientific form
      if m:match("0$") or (n == 1 and m == "0") then
        if e == n - 1 then return p .. "." end
        return m .. " * 10^" .. e
      end
      return p
    end
    return string.format("%." .. (n - 1 - e) .. "f", v)
  end
  return m .. " * 10^" .. e
end

-- v rounded to d decimal places (d may be negative: tens, hundreds).
function X.roundPlaces(v, d)
  if d >= 0 then return string.format("%." .. d .. "f", math.floor(v * 10 ^ d + 0.5) / 10 ^ d) end
  local f = 10 ^ (-d)
  local r = math.floor(v / f + 0.5) * f
  local sf = #string.format("%.0f", math.abs(r)) + d
  if r == 0 or sf < 1 then return "0" end
  return X.round(r, sf)
end

-- Readable number with no fixed sig figs (for intermediate steps): up to 4 sig figs.
function X.show(v, n)
  if v ~= v then return "?" end
  if v == math.floor(v) and math.abs(v) < 1e6 then return string.format("%d", v) end
  local r = X.round(v, n or 4)
  if r:find("%.") and not r:find("%*") then r = trimz(r) end
  return r
end

-- Scientific notation text with n sig figs (or all needed digits): "4.5 * 10^4".
function X.sci(v, n)
  if v == 0 then return "0" end
  local m, e
  if n then m, e = string.format("%." .. (n - 1) .. "e", v):match("^(.-)e(.*)$")
  else m, e = string.format("%.10e", v):match("^(.-)e(.*)$"); m = trimz(m) end
  return m .. " * 10^" .. tonumber(e), tonumber(m), tonumber(e)
end

-- Sig figs of a result from the inputs' sig figs (the fewest).
function X.minsf(...)
  local n
  for _, k in ipairs({ ... }) do if k and (not n or k < n) then n = k end end
  return n or 3
end

---------------------------------------------------------------- units
-- dims: length L, mass M, time T, current I, temperature K, amount N
local U = {}
local function def(sym, f, d, prefix, off) U[sym] = { f = f, d = d, p = prefix, off = off } end
def("m", 1, "L", true); def("in", 0.0254, "L"); def("ft", 0.3048, "L"); def("yd", 0.9144, "L"); def("mi", 1609.344, "L")
def("g", 1e-3, "M", true); def("lb", 0.45359237, "M"); def("oz", 0.028349523, "M"); def("amu", 1.66054e-27, "M")
def("s", 1, "T", true); def("min", 60, "T"); def("h", 3600, "T"); def("hr", 3600, "T"); def("day", 86400, "T"); def("yr", 3.15576e7, "T")
def("L", 1e-3, "L3", true); def("l", 1e-3, "L3"); def("gal", 3.785411784e-3, "L3"); def("qt", 9.46352946e-4, "L3"); def("cc", 1e-6, "L3")
def("mol", 1, "N", true); def("M", 1000, "N L-3", true) -- molar: mol/L
def("K", 1, "K"); def("C", 1, "K", false, 273.15); def("F", 5 / 9, "K", false, 459.67)
def("Pa", 1, "M L-1 T-2", true); def("atm", 101325, "M L-1 T-2"); def("mmHg", 101325 / 760, "M L-1 T-2"); def("torr", 101325 / 760, "M L-1 T-2")
def("psi", 6894.757, "M L-1 T-2"); def("bar", 1e5, "M L-1 T-2", true)
def("J", 1, "M L2 T-2", true); def("cal", 4.184, "M L2 T-2", true); def("Cal", 4184, "M L2 T-2"); def("eV", 1.602176634e-19, "M L2 T-2", true)
def("Wh", 3600, "M L2 T-2", true); def("W", 1, "M L2 T-3", true); def("hp", 745.7, "M L2 T-3")
def("N", 1, "M L T-2", true); def("lbf", 4.448222, "M L T-2")
def("A", 1, "I", true); def("V", 1, "M L2 T-3 I-1", true); def("ohm", 1, "M L2 T-3 I-2", true); def("\206\169", 1, "M L2 T-3 I-2", true)
def("coulomb", 1, "T I"); def("Hz", 1, "T-1", true); def("mph", 0.44704, "L T-1")
X.units = U

local PRE = { G = 1e9, M = 1e6, k = 1e3, h = 100, d = 0.1, c = 0.01, m = 1e-3, u = 1e-6, ["\194\181"] = 1e-6, ["\206\188"] = 1e-6, n = 1e-9, p = 1e-12 }

local function dimOf(spec)
  local d = {}
  for b, p in spec:gmatch("(%a)(%-?%d*)") do d[b] = (d[b] or 0) + (tonumber(p) or 1) end
  return d
end
for _, u in pairs(U) do u.dim = dimOf(u.d) end

-- One unit symbol, with a prefix when allowed: f, dim, offset.
local function one(sym)
  sym = sym:gsub("^\194\176", "") -- degree sign before C/F
  if sym == "degC" or sym == "deg C" then sym = "C" elseif sym == "degF" then sym = "F" end
  local u = U[sym]
  if u then return u.f, u.dim, u.off end
  for pre, f in pairs(PRE) do
    if sym:sub(1, #pre) == pre then
      local b = U[sym:sub(#pre + 1)]
      if b and b.p then return f * b.f, b.dim end
    end
  end
end

local function keyOf(d)
  local t = {}
  for _, b in ipairs({ "L", "M", "T", "I", "K", "N" }) do if (d[b] or 0) ~= 0 then t[#t + 1] = b .. d[b] end end
  return table.concat(t, " ")
end
X.dimKey = keyOf

-- Parse a unit: "km/h", "m/s^2", "J/(g*C)", "L*atm/(mol*K)", "g/mol".
-- Returns { f = SI factor, dim = {...}, key = "L1 T-1", off = temperature offset, text } or nil.
function X.unit(text)
  local t = text:gsub("%s+", ""):gsub("\194\183", "*"):gsub("\194\178", "^2"):gsub("\194\179", "^3"):gsub("[%(%)]", "")
  if t == "" then return nil end
  local f, dim, off, n = 1, {}, nil, 0
  local den = false
  for sep, sym, pw in (("*" .. t)):gmatch("([%*/])([^%*/%^]+)%^?(%-?%d*)") do
    if sep == "/" then den = true end
    local uf, ud, uo = one(sym)
    if not uf then return nil end
    local p = (tonumber(pw) or 1) * (den and -1 or 1)
    f = f * uf ^ p
    for b, k in pairs(ud) do dim[b] = (dim[b] or 0) + k * p end
    n = n + 1
    off = uo
  end
  if n ~= 1 then off = nil end
  return { f = f, dim = dim, key = keyOf(dim), off = off, text = text }
end

-- Convert v from unit text a to unit text b. Returns value or nil, error.
function X.convert(v, a, b)
  local ua, ub = type(a) == "table" and a or X.unit(a), type(b) == "table" and b or X.unit(b)
  if not ua then return nil, "unknown unit " .. tostring(a) end
  if not ub then return nil, "unknown unit " .. tostring(b) end
  if ua.key ~= ub.key then return nil, "can't change " .. ua.text .. " into " .. ub.text end
  if ua.off or ub.off then
    local kv = (v + (ua.off or 0)) * ua.f
    return kv / ub.f - (ub.off or 0)
  end
  return v * ua.f / ub.f
end

-- Value in SI base units (temperatures to kelvin).
function X.toSI(v, u)
  u = type(u) == "table" and u or X.unit(u)
  return (v + (u.off or 0)) * u.f
end

---------------------------------------------------------------- constants
-- name -> { value, unit text, label }
X.const = {
  c = { 2.998e8, "m/s", "speed of light" },
  g = { 9.8, "m/s^2", "gravity at Earth's surface" },
  G = { 6.674e-11, "N*m^2/kg^2", "gravitational constant" },
  h = { 6.626e-34, "J*s", "Planck's constant" },
  NA = { 6.022e23, "1/mol", "Avogadro's number" },
  R = { 0.08206, "L*atm/(mol*K)", "gas constant" },
  RJ = { 8.314, "J/(mol*K)", "gas constant (energy)" },
  kB = { 1.381e-23, "J/K", "Boltzmann constant" },
  e = { 1.602e-19, "coulomb", "elementary charge" },
  ke = { 8.99e9, "N*m^2/coulomb^2", "Coulomb constant" },
  me = { 9.109e-31, "kg", "electron mass" },
  mp = { 1.673e-27, "kg", "proton mass" },
  Kw = { 1.0e-14, "", "water ion product at 25 C" },
  Vm = { 22.4, "L/mol", "molar volume at STP" },
  vs = { 343, "m/s", "speed of sound in air (20 C)" },
}

---------------------------------------------------------------- reading the raw text
-- Number (any form) then an optional unit, from raw text. Each: { v, sf, places, text, unit = parsed|nil, ut = unit text, a, b }.
-- A unit is the run of non-space characters right after the number (or after one space).
local UNITCH = "[%a\194\176\206\169\194\181\206\188/%*%^%-%d%(%)]"
function X.quantities(raw)
  local s = raw:gsub("\226\136\146", "-"):gsub(EE, "e"):gsub("\195\151", "x")
  s = s:gsub("(%d)%s*[x%*]%s*10%s*%^%s*%(%s*([%+%-]?%d+)%s*%)", "%1e%2"):gsub("(%d)%s*[x%*]%s*10%s*%^%s*([%+%-]?%d+)", "%1e%2")
  s = s:gsub("(%d)E([%+%-]?%d)", "%1e%2")
  local out, pos = {}, 1
  while true do
    local a, b = s:find("[%+%-]?%d*%.?%d+", pos)
    if not a then break end
    if a > 1 and s:sub(a - 1, a - 1):match("[%a_]") and not s:sub(a - 1, a - 1):match("[%s=]") then
      pos = b + 1 -- digits inside a name (v0, H2O) are not numbers
    else
      if s:sub(b + 1, b + 1) == "." and not s:sub(b + 2, b + 2):match("%d") then b = b + 1 end -- "300." has 3 sig figs
      local e2 = select(2, s:find("^e[%+%-]?%d+", b + 1))
      if e2 then b = e2 end
      if s:sub(a, a) == "+" then a = a + 1 end
      local text = s:sub(a, b)
      local q = { v = tonumber(text), text = text, a = a, b = b }
      q.sf, q.places = X.sigfigs(text)
      local ua, ut = s:match("^%s?()(" .. UNITCH .. "+)", b + 1)
      if ut then
        ut = ut:gsub("[%.,;]$", "")
        local u = X.unit(ut)
        -- "to" words aren't units; a trailing ")" belongs to the text, not the unit
        if not u and ut:match("%)$") then ut = ut:sub(1, -2); u = X.unit(ut) end
        if u then q.unit, q.ut, q.b = u, ut, ua + #ut - 1 end
      end
      if q.v then out[#out + 1] = q end
      pos = q.b + 1
    end
  end
  return out
end

-- "name = value unit" pairs: { name = q } (names keep case: V and v differ). Also "name: value".
function X.assigns(raw)
  local out = {}
  local s = raw:gsub("\226\136\146", "-")
  for name, pos in s:gmatch("%f[%w_]([%a][%w_]*)%s*[=:]%s*()") do
    local qs = X.quantities(s:sub(pos))
    if qs[1] and qs[1].a <= 2 then out[name] = qs[1] end
  end
  return out
end

-- Lowercase raw text padded with spaces, for word checks.
function X.low(ctx) return " " .. ctx.raw:lower() .. " " end
function X.has(ctx, ...)
  local s = X.low(ctx)
  for _, w in ipairs({ ... }) do if s:find(w) then return true end end
  return false
end

return X
