-- Exact rational numbers (numerator/denominator as Lua numbers).
local F = {}
F.__index = F

local function gcd(a, b)
  a, b = math.abs(a), math.abs(b)
  while b ~= 0 do a, b = b, a % b end
  return a
end
F.gcd = gcd

local LIMIT = 2 ^ 50
local function new(n, d)
  d = d or 1
  if d == 0 then error("division by zero", 0) end
  if math.abs(n) > LIMIT or math.abs(d) > LIMIT then error("numbers too big", 0) end
  if d < 0 then n, d = -n, -d end
  local g = gcd(n, d)
  if g > 1 then n, d = n / g, d / g end
  return setmetatable({ n = n, d = d }, F)
end
F.new = new

local function lift(x)
  if type(x) == "number" then return new(x, 1) end
  return x
end
F.lift = lift

-- "2.5" -> 5/2, "-3" -> -3
function F.parse(s)
  local int, dec = s:match("^(%d*)%.(%d*)$")
  if int then
    local d = 10 ^ #dec
    return new(tonumber((int ~= "" and int or "0") .. dec), d)
  end
  return new(tonumber(s), 1)
end

F.__add = function(a, b) a, b = lift(a), lift(b); return new(a.n * b.d + b.n * a.d, a.d * b.d) end
F.__sub = function(a, b) a, b = lift(a), lift(b); return new(a.n * b.d - b.n * a.d, a.d * b.d) end
F.__mul = function(a, b) a, b = lift(a), lift(b); return new(a.n * b.n, a.d * b.d) end
F.__div = function(a, b) a, b = lift(a), lift(b); return new(a.n * b.d, a.d * b.n) end
F.__unm = function(a) return new(-a.n, a.d) end
F.__eq = function(a, b) return a.n == b.n and a.d == b.d end
F.__lt = function(a, b) a, b = lift(a), lift(b); return a.n * b.d < b.n * a.d end
F.__le = function(a, b) a, b = lift(a), lift(b); return a.n * b.d <= b.n * a.d end

function F.pow(a, k)
  local r = new(1)
  local base = a
  if k < 0 then base, k = new(a.d, a.n), -k end
  for _ = 1, k do r = r * base end
  return r
end

function F.isZero(a) return a.n == 0 end
function F.isOne(a) return a.n == 1 and a.d == 1 end
function F.isInt(a) return a.d == 1 end
function F.neg(a) return a.n < 0 end
function F.abs(a) return new(math.abs(a.n), a.d) end
function F.num(a) return a.n / a.d end
function F.eqn(a, n) return a.n == n and a.d == 1 end

local function istr(n) return string.format("%d", n) end
F.istr = istr

F.__tostring = function(a)
  if a.d == 1 then return istr(a.n) end
  return istr(a.n) .. "/" .. istr(a.d)
end

-- Decimal places for every decimal shown: nil = auto, else 0-6 (app.lua sets it before solving).
F.places = nil

-- A float as text: rounded to F.places, or with the auto format (default "%.4g").
function F.round(v, auto)
  if v ~= v or v == math.huge or v == -math.huge then return tostring(v) end
  local s
  if F.places then
    s = string.format("%." .. F.places .. "f", v)
    if F.places > 0 then s = s:gsub("0+$", ""):gsub("%.$", "") end
  else
    s = string.format(auto or "%.4g", v)
  end
  if s:match("^%-0%.?0*$") then s = s:sub(2) end
  return s
end

function F.dec(a)
  if a.d == 1 then return istr(a.n) end
  if F.places then return F.round(a.n / a.d) end
  local s = string.format("%.6f", a.n / a.d):gsub("0+$", ""):gsub("%.$", "")
  return s
end

return F
