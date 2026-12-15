-- Turning numbers and polynomials into paper-style text.
local F = req("frac")
local P = req("poly")
local M = { PM = "\194\177", SQRT = "\226\136\154", APPROX = "\226\137\136" } -- ± √ ≈

local function mono(v)
  local names = {}
  for n, e in pairs(v) do if e ~= 0 then names[#names + 1] = n end end
  table.sort(names)
  local s = ""
  for _, n in ipairs(names) do s = s .. (v[n] == 1 and n or (n .. "^" .. v[n])) end
  return s
end
M.mono = mono

-- One term without its sign.
local function body(c, v)
  local m = mono(v)
  local a = F.abs(c)
  if m == "" then return tostring(a) end
  if F.isOne(a) then return m end
  return tostring(a) .. m
end

function M.terms(list)
  if #list == 0 then return "0" end
  local s = ""
  for i, t in ipairs(list) do
    local neg = F.neg(t.c)
    if i == 1 then
      s = (neg and "-" or "") .. body(t.c, t.v)
    else
      s = s .. (neg and " - " or " + ") .. body(t.c, t.v)
    end
  end
  return s
end

function M.poly(p) return M.terms(P.sorted(p)) end
function M.eq(l, r) return M.poly(l) .. " = " .. M.poly(r) end
function M.num(c) return tostring(c) end
-- Number to substitute into a formula: negatives in parentheses.
function M.paren(c) return F.neg(c) and ("(" .. tostring(c) .. ")") or tostring(c) end
function M.point(x, y) return "(" .. tostring(x) .. ", " .. tostring(y) .. ")" end

-- Decimal version of a polynomial.
function M.polyDec(p)
  local s = ""
  for i, t in ipairs(P.sorted(p)) do
    local m = mono(t.v)
    local a = F.abs(t.c)
    local cs = (F.isOne(a) and m ~= "") and "" or F.dec(a)
    local b = cs .. m
    if i == 1 then s = (F.neg(t.c) and "-" or "") .. b
    else s = s .. (F.neg(t.c) and " - " or " + ") .. b end
  end
  return s == "" and "0" or s
end

-- "x - a" style: var minus a number, written simply ("x + 8", "x").
function M.minus(var, a)
  if F.isZero(a) then return var end
  if F.neg(a) then return var .. " + " .. tostring(-a) end
  return var .. " - " .. tostring(a)
end

-- Coefficient in front of something: 1 -> "", -1 -> "-", else the number.
function M.coef(c)
  if F.isOne(c) then return "" end
  if F.eqn(c, -1) then return "-" end
  return tostring(c)
end

return M
