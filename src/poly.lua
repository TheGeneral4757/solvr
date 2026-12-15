-- Polynomials with exact rational coefficients, plus the expression parser.
local F = req("frac")
local P = {}
P.__index = P

-- Monomials: { x = 2, y = 1 }; key "x^2*y" (vars sorted).
local function mkey(v)
  local names = {}
  for n, e in pairs(v) do if e ~= 0 then names[#names + 1] = n end end
  table.sort(names)
  local parts = {}
  for _, n in ipairs(names) do parts[#parts + 1] = v[n] == 1 and n or (n .. "^" .. v[n]) end
  return table.concat(parts, "*")
end
P.mkey = mkey

local function mmul(a, b)
  local r = {}
  for n, e in pairs(a) do r[n] = e end
  for n, e in pairs(b) do r[n] = (r[n] or 0) + e end
  return r
end

local function deg(v)
  local d = 0
  for _, e in pairs(v) do d = d + e end
  return d
end
P.mdeg = deg

local function new() return setmetatable({ t = {} }, P) end

function P.term(c, v)
  local p = new()
  if not F.isZero(c) then p.t[mkey(v)] = { c = c, v = v } end
  return p
end
function P.const(c) return P.term(F.lift(c), {}) end
function P.var(n) return P.term(F.new(1), { [n] = 1 }) end

local function addTerm(p, c, v)
  local k = mkey(v)
  local old = p.t[k]
  local nc = old and (old.c + c) or c
  if F.isZero(nc) then p.t[k] = nil else p.t[k] = { c = nc, v = v } end
end

function P.add(a, b)
  local r = new()
  for _, t in pairs(a.t) do addTerm(r, t.c, t.v) end
  for _, t in pairs(b.t) do addTerm(r, t.c, t.v) end
  return r
end
function P.scale(a, c)
  local r = new()
  c = F.lift(c)
  for _, t in pairs(a.t) do addTerm(r, t.c * c, t.v) end
  return r
end
function P.neg(a) return P.scale(a, F.new(-1)) end
function P.sub(a, b) return P.add(a, P.neg(b)) end
function P.mul(a, b)
  local r = new()
  for _, s in pairs(a.t) do
    for _, t in pairs(b.t) do addTerm(r, s.c * t.c, mmul(s.v, t.v)) end
  end
  return r
end
function P.powi(a, k)
  local r = P.const(1)
  for _ = 1, k do r = P.mul(r, a) end
  return r
end

function P.isZero(a) return next(a.t) == nil end
-- Constant value or nil.
function P.constVal(a)
  local n = 0
  for k, t in pairs(a.t) do
    if k ~= "" then return nil end
    n = n + 1
  end
  if n == 0 then return F.new(0) end
  return a.t[""].c
end
function P.eq(a, b) return P.isZero(P.sub(a, b)) end

function P.vars(a)
  local s, l = {}, {}
  for _, t in pairs(a.t) do for n in pairs(t.v) do s[n] = true end end
  for n in pairs(s) do l[#l + 1] = n end
  table.sort(l)
  return l
end
function P.degree(a, var)
  local d = 0
  for _, t in pairs(a.t) do
    local e = var and (t.v[var] or 0) or deg(t.v)
    if e > d then d = e end
  end
  return d
end
-- Coefficient of an exact monomial (e.g. {x=1}).
function P.coef(a, v)
  local t = a.t[mkey(v or {})]
  return t and t.c or F.new(0)
end
-- Split into (part containing var, rest).
function P.split(a, var)
  local w, o = new(), new()
  for _, t in pairs(a.t) do addTerm((t.v[var] or 0) > 0 and w or o, t.c, t.v) end
  return w, o
end
function P.nterms(a)
  local n = 0
  for _ in pairs(a.t) do n = n + 1 end
  return n
end
-- Substitute var := poly.
function P.subst(a, var, q)
  local r = new()
  for _, t in pairs(a.t) do
    local v = {}
    for n, e in pairs(t.v) do if n ~= var then v[n] = e end end
    r = P.add(r, P.mul(P.term(t.c, v), P.powi(q, t.v[var] or 0)))
  end
  return r
end
function P.evalAt(a, env)
  local s = 0
  for _, t in pairs(a.t) do
    local x = F.num(t.c)
    for n, e in pairs(t.v) do x = x * (env[n] or 0) ^ e end
    s = s + x
  end
  return s
end

-- Display order: higher total degree first, then alphabetical var with higher power first.
local function tless(a, b)
  local da, db = deg(a.v), deg(b.v)
  if da ~= db then return da > db end
  local names = {}
  for n in pairs(a.v) do names[n] = true end
  for n in pairs(b.v) do names[n] = true end
  local l = {}
  for n in pairs(names) do l[#l + 1] = n end
  table.sort(l)
  for _, n in ipairs(l) do
    local ea, eb = a.v[n] or 0, b.v[n] or 0
    if ea ~= eb then return ea > eb end
  end
  return false
end
P.tless = tless
function P.sorted(a)
  local l = {}
  for _, t in pairs(a.t) do l[#l + 1] = t end
  table.sort(l, tless)
  return l
end
function P.fromTerms(list)
  local r = new()
  for _, t in ipairs(list) do addTerm(r, t.c, t.v) end
  return r
end
-- Leading term.
function P.lead(a) return P.sorted(a)[1] end

---------------------------------------------------------------- parser
local SQRT = "\226\136\154"
-- Character position of the last parse error (for highlighting), or nil.
P.errPos = nil

local function tokenize(s)
  local toks, i = {}, 1
  while i <= #s do
    local c = s:sub(i, i)
    if c:match("%s") then
      i = i + 1
    elseif s:sub(i, i + 2) == SQRT then
      toks[#toks + 1] = { k = "sqrt", at = i }
      i = i + 3
    else
      local num = s:match("^%d*%.?%d+", i)
      if num and num ~= "" then
        toks[#toks + 1] = { k = "num", v = num, at = i }
        i = i + #num
      elseif c:match("%a") then
        toks[#toks + 1] = { k = "var", v = c, at = i }
        i = i + 1
      elseif c:match("[%+%-%*/%^%(%)|]") then
        toks[#toks + 1] = { k = c, at = i }
        i = i + 1
      else
        P.errPos = i
        error("unexpected '" .. c .. "'", 0)
      end
    end
  end
  return toks
end

function P.parse(s)
  P.errPos = nil
  local toks, pos = tokenize(s), 1
  local absDepth = 0
  local function peek() return toks[pos] and toks[pos].k end
  local function take() pos = pos + 1; return toks[pos - 1] end
  local function fail(msg, t)
    P.errPos = t and t.at or #s + 1
    error(msg, 0)
  end
  local expr, unary, power
  local function atom()
    local t = take()
    if not t then fail("expression ends early") end
    if t.k == "num" then return { "num", F.parse(t.v) } end
    if t.k == "var" then return { "var", t.v } end
    if t.k == "(" then
      local e = expr()
      if peek() ~= ")" then fail("missing )", t) end
      take()
      return { "paren", e }
    end
    if t.k == "sqrt" then return { "sqrt", atom() } end
    if t.k == "|" then
      absDepth = absDepth + 1
      local e = expr()
      if peek() ~= "|" then fail("missing closing |", t) end
      take()
      absDepth = absDepth - 1
      return { "abs", e }
    end
    fail("unexpected '" .. t.k .. "'", t)
  end
  power = function()
    local a = atom()
    if peek() == "^" then
      take()
      return { "pow", a, unary() }
    end
    return a
  end
  unary = function()
    if peek() == "-" then take(); return { "neg", unary() } end
    if peek() == "+" then take(); return unary() end
    return power()
  end
  local function term()
    local a = unary()
    while true do
      local k = peek()
      if k == "*" or k == "/" then
        take()
        a = { k == "*" and "mul" or "div", a, unary() }
      elseif k == "num" or k == "var" or k == "(" or k == "sqrt" or (k == "|" and absDepth == 0) then
        a = { "mul", a, power() }
      else
        return a
      end
    end
  end
  expr = function()
    local a = term()
    while peek() == "+" or peek() == "-" do
      local k = take().k
      a = { k == "+" and "add" or "sub", a, term() }
    end
    return a
  end
  if #toks == 0 then fail("nothing to read") end
  local e = expr()
  if pos <= #toks then fail("unexpected '" .. toks[pos].k .. "'", toks[pos]) end
  return e
end

-- Numeric value of an AST (sqrt of a negative gives nan).
function P.evalAst(e, env)
  local k = e[1]
  if k == "num" then return F.num(e[2]) end
  if k == "var" then
    local v = env and env[e[2]]
    if v == nil then error("no value for " .. e[2], 0) end
    return v
  end
  if k == "paren" then return P.evalAst(e[2], env) end
  if k == "neg" then return -P.evalAst(e[2], env) end
  if k == "sqrt" then local v = P.evalAst(e[2], env); return v < 0 and 0 / 0 or math.sqrt(v) end
  if k == "abs" then return math.abs(P.evalAst(e[2], env)) end
  local a, b = P.evalAst(e[2], env), P.evalAst(e[3], env)
  if k == "add" then return a + b end
  if k == "sub" then return a - b end
  if k == "mul" then return a * b end
  if k == "div" then return a / b end
  if k == "pow" then return a ^ b end
end

-- Variables used in an AST, sorted.
function P.astVars(e, s)
  local top = not s
  s = s or {}
  if e[1] == "var" then s[e[2]] = true
  else for i = 2, #e do if type(e[i]) == "table" and e[i][1] then P.astVars(e[i], s) end end end
  if not top then return s end
  local l = {}
  for n in pairs(s) do l[#l + 1] = n end
  table.sort(l)
  return l
end

-- Plain text of an AST, written the way it was typed.
function P.astText(e)
  local k = e[1]
  if k == "num" then return tostring(e[2]) end
  if k == "var" then return e[2] end
  if k == "paren" then return "(" .. P.astText(e[2]) .. ")" end
  if k == "neg" then return "-" .. P.astText(e[2]) end
  if k == "sqrt" then return SQRT .. P.astText(e[2]) end
  if k == "abs" then return "|" .. P.astText(e[2]) .. "|" end
  if k == "add" then return P.astText(e[2]) .. " + " .. P.astText(e[3]) end
  if k == "sub" then return P.astText(e[2]) .. " - " .. P.astText(e[3]) end
  if k == "mul" then
    local a, b = P.astText(e[2]), P.astText(e[3])
    return a .. (b:match("^[%d%-]") and "*" or "") .. b
  end
  if k == "div" then return P.astText(e[2]) .. "/" .. P.astText(e[3]) end
  if k == "pow" then return P.astText(e[2]) .. "^" .. P.astText(e[3]) end
end

-- Long division of one-variable polynomials: q, r with a = b*q + r.
-- Also returns the rows a worked long division shows: { {qterm, product, remainder}, ... }.
function P.divmod(a, b, var)
  local bl = P.lead(b)
  if not bl then error("division by zero", 0) end
  local db = bl.v[var] or 0
  local q, r, rows = new(), a, {}
  local guard = 0
  while not P.isZero(r) and P.degree(r, var) >= db and guard < 40 do
    guard = guard + 1
    local rl = P.lead(r)
    local d = (rl.v[var] or 0) - db
    local t = P.term(rl.c / bl.c, d > 0 and { [var] = d } or {})
    local prod = P.mul(t, b)
    q = P.add(q, t)
    r = P.sub(r, prod)
    rows[#rows + 1] = { t, prod, r }
  end
  return q, r, rows
end

local function constOf(p, what)
  local c = P.constVal(p)
  if not c then error("can't " .. what .. " by an expression", 0) end
  return c
end
local function expOf(p)
  local c = constOf(p, "raise to a power")
  if not F.isInt(c) or c.n < 0 or c.n > 12 then error("exponent must be a whole number", 0) end
  return c.n
end

function P.fromAst(e)
  local k = e[1]
  if k == "num" then return P.const(e[2]) end
  if k == "var" then return P.var(e[2]) end
  if k == "paren" then return P.fromAst(e[2]) end
  if k == "neg" then return P.neg(P.fromAst(e[2])) end
  if k == "add" then return P.add(P.fromAst(e[2]), P.fromAst(e[3])) end
  if k == "sub" then return P.sub(P.fromAst(e[2]), P.fromAst(e[3])) end
  if k == "mul" then return P.mul(P.fromAst(e[2]), P.fromAst(e[3])) end
  if k == "div" then
    local c = constOf(P.fromAst(e[3]), "divide")
    if F.isZero(c) then error("division by zero", 0) end
    return P.scale(P.fromAst(e[2]), F.new(1) / c)
  end
  if k == "pow" then return P.powi(P.fromAst(e[2]), expOf(P.fromAst(e[3]))) end
  if k == "sqrt" then error("can't simplify a square root here", 0) end
  if k == "abs" then error("can't simplify |...| here", 0) end
end

-- Distribute without combining like terms: list of {c, v} in written order.
function P.rawTerms(e)
  local k = e[1]
  if k == "num" or k == "var" then
    local p = P.fromAst(e)
    return P.isZero(p) and { { c = F.new(0), v = {} } } or P.sorted(p)
  end
  if k == "paren" then return P.rawTerms(e[2]) end
  if k == "neg" or k == "sub" or k == "add" then
    local out = {}
    if k == "neg" then
      for _, t in ipairs(P.rawTerms(e[2])) do out[#out + 1] = { c = -t.c, v = t.v } end
      return out
    end
    for _, t in ipairs(P.rawTerms(e[2])) do out[#out + 1] = t end
    for _, t in ipairs(P.rawTerms(e[3])) do
      out[#out + 1] = k == "sub" and { c = -t.c, v = t.v } or t
    end
    return out
  end
  if k == "mul" then
    local out = {}
    for _, a in ipairs(P.rawTerms(e[2])) do
      for _, b in ipairs(P.rawTerms(e[3])) do
        out[#out + 1] = { c = a.c * b.c, v = mmul(a.v, b.v) }
      end
    end
    return out
  end
  if k == "div" then
    local c = constOf(P.fromAst(e[3]), "divide")
    local out = {}
    for _, t in ipairs(P.rawTerms(e[2])) do out[#out + 1] = { c = t.c / c, v = t.v } end
    return out
  end
  if k == "pow" then
    local n = expOf(P.fromAst(e[3]))
    local base = P.rawTerms(e[2])
    if #base == 1 then return P.sorted(P.fromAst(e)) end
    local out = { { c = F.new(1), v = {} } }
    for _ = 1, n do
      local nxt = {}
      for _, a in ipairs(out) do
        for _, b in ipairs(base) do nxt[#nxt + 1] = { c = a.c * b.c, v = mmul(a.v, b.v) } end
      end
      out = nxt
    end
    return out
  end
end

-- True if the AST has a product/power/quotient involving a sum (needs distributing).
function P.hasGroups(e)
  local k = e[1]
  if k == "num" or k == "var" then return false end
  if k == "paren" then return P.hasGroups(e[2]) end
  if k == "mul" or k == "div" or k == "pow" then
    local function sumish(x)
      while x[1] == "paren" do x = x[2] end
      return x[1] == "add" or x[1] == "sub"
    end
    if sumish(e[2]) or (k == "mul" and sumish(e[3])) then return true end
  end
  for i = 2, #e do
    if type(e[i]) == "table" and e[i][1] and P.hasGroups(e[i]) then return true end
  end
  return false
end

return P
