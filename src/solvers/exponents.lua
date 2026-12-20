-- Exponents & radicals: exponent rules, simplify radicals, rational exponents,
-- radical equations, exponential equations.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Exponents & radicals"
local SQ = fmt.SQRT

local function strip(e) while e[1] == "paren" do e = e[2] end return e end
local function has(e, kind)
  if e[1] == kind then return true end
  for i = 2, #e do if type(e[i]) == "table" and e[i][1] and has(e[i], kind) then return true end end
  return false
end
local function constOf(e)
  local ok, p = pcall(P.fromAst, e)
  return ok and P.constVal(p) or nil
end
-- n = k^2 * m, m square-free
local function splitSquare(n)
  local k, m, f = 1, n, 2
  while f * f <= m do
    while m % (f * f) == 0 do m = m / (f * f); k = k * f end
    f = f + 1
  end
  return k, m
end

---------------------------------------------------------------- exponent rules (monomials)
-- {c = F, v = {x = int}}; negative exponents allowed.
local function mono(e)
  local k = e[1]
  if k == "num" then return { c = e[2], v = {} } end
  if k == "var" then return { c = F.new(1), v = { [e[2]] = 1 } } end
  if k == "paren" then return mono(e[2]) end
  if k == "neg" then local m = mono(e[2]); m.c = -m.c; return m end
  if k == "mul" or k == "div" then
    local a, b = mono(e[2]), mono(e[3])
    local s = k == "mul" and 1 or -1
    if k == "div" and F.isZero(b.c) then error("division by zero", 0) end
    local v = {}
    for x, n in pairs(a.v) do v[x] = n end
    for x, n in pairs(b.v) do v[x] = (v[x] or 0) + s * n end
    for x, n in pairs(v) do if n == 0 then v[x] = nil end end
    return { c = k == "mul" and a.c * b.c or a.c / b.c, v = v }
  end
  if k == "pow" then
    local n = constOf(e[3])
    if not n or not F.isInt(n) or math.abs(n.n) > 20 then error("exponent must be a whole number", 0) end
    local a = mono(e[2])
    local v = {}
    for x, m in pairs(a.v) do v[x] = m * n.n end
    if F.isZero(a.c) and n.n < 0 then error("division by zero", 0) end
    return { c = F.pow(a.c, n.n), v = v }
  end
  error("not a single term", 0)
end

local function varsText(v, sign)
  local names = {}
  for x, n in pairs(v) do if n * sign > 0 then names[#names + 1] = x end end
  table.sort(names)
  local t = ""
  for _, x in ipairs(names) do
    local n = v[x] * sign
    t = t .. x .. (n == 1 and "" or ("^" .. n))
  end
  return t
end
-- With negative exponents shown as they are.
local function monoRaw(m)
  local names = {}
  for x in pairs(m.v) do names[#names + 1] = x end
  table.sort(names)
  local t = ""
  for _, x in ipairs(names) do
    local n = m.v[x]
    t = t .. x .. (n == 1 and "" or ("^" .. (n < 0 and ("(" .. n .. ")") or n)))
  end
  local c = tostring(m.c)
  if t == "" then return c end
  if c == "1" then return t end
  if c == "-1" then return "-" .. t end
  return (c:find("/") and ("(" .. c .. ")") or c) .. t
end
-- Positive exponents only: top/bottom.
local function monoText(m)
  local top, bot = varsText(m.v, 1), varsText(m.v, -1)
  local cn, cd = F.new(m.c.n), F.new(m.c.d)
  local tt = top == "" and tostring(cn) or ((cn.n == 1 and "" or (cn.n == -1 and "-" or tostring(cn))) .. top)
  if bot == "" and cd.n == 1 then return tt end
  local bt = (cd.n == 1 and "" or tostring(cd)) .. bot
  if not bt:match("^%d+$") and not bt:match("^%a$") and not bt:match("^%a%^%d+$") then bt = "(" .. bt .. ")" end
  return tt .. "/" .. bt
end

-- (ab)^n -> a^n b^n, (a^m)^n -> a^(mn), numbers worked out.
local function distribute(e)
  local k = e[1]
  if k == "paren" then
    local inner = distribute(e[2])
    local s = strip(inner)
    if s[1] == "num" or s[1] == "var" or s[1] == "pow" then return inner end
    return { "paren", inner }
  end
  if k == "mul" or k == "div" or k == "neg" then
    local o = { k }
    for i = 2, #e do o[i] = distribute(e[i]) end
    return o
  end
  if k == "pow" then
    local n = constOf(e[3])
    local b = strip(distribute(e[2]))
    if not n then return e end
    if b[1] == "mul" or b[1] == "div" then
      return { b[1], distribute({ "pow", b[2], e[3] }), distribute({ "pow", b[3], e[3] }) }
    end
    if b[1] == "pow" then
      local m = constOf(b[3])
      if m then return distribute({ "pow", b[2], { "num", m * n } }) end
    end
    if b[1] == "num" and F.isInt(n) and n.n >= 0 and n.n <= 12 then return { "num", F.pow(b[2], n.n) } end
    if b[1] == "neg" and F.isInt(n) then
      local inner = distribute({ "pow", b[2], e[3] })
      return n.n % 2 == 0 and inner or { "neg", inner }
    end
    if F.isOne(n) then return b end
    if b[1] ~= "var" and b[1] ~= "num" then b = { "paren", b } end
    return { "pow", b, { "num", n } }
  end
  return e
end
local function expText(e)
  -- negative exponents in parentheses
  local k = e[1]
  if k == "pow" then
    local n = constOf(e[3])
    local base = expText(e[2])
    if n and F.neg(n) then return base .. "^(" .. tostring(n) .. ")" end
    return base .. "^" .. expText(e[3])
  end
  if k == "paren" then return "(" .. expText(e[2]) .. ")" end
  if k == "mul" then
    local a, b = expText(e[2]), expText(e[3])
    if b:match("^%d") or b:match("^%-") then return a .. " * " .. b end
    return a .. b
  end
  if k == "div" then return expText(e[2]) .. "/" .. expText(e[3]) end
  if k == "neg" then return "-" .. expText(e[2]) end
  return P.astText(e)
end

local function oneAst(ctx)
  if I.count(ctx) ~= 1 then return nil end
  if #ctx.exprs == 1 then return ctx.exprs[1].ast end
  if #ctx.aexprs == 1 then return ctx.aexprs[1].ast end
end

C.add {
  id = "expRules", verbs = { "Simplify" }, group = G, name = "Exponent rules (simplify)", example = "(2x^3y^-2)^3/(4xy)",
  form = { fill = I.one("e"), fields = { { k = "e", label = "Expression", kind = "expr", hint = "like (2x^3y)^2/(4x^-1)" } }, build = function(v) return "exponents " .. v.e end },
  formula = { "Product: x^a * x^b = x^(a+b)", "Quotient: x^a / x^b = x^(a-b)", "Power: (x^a)^b = x^(ab)", "(xy)^a = x^a y^a", "Negative: x^-a = 1/x^a", "Zero: x^0 = 1" },
  teach = { spot = "One term with powers multiplied, divided or raised to a power.",
    plan = { "Raise every factor inside ( ) to the outside power (multiply exponents).", "Same letter multiplied: add exponents. Divided: subtract.", "Move negative exponents to the other side of the fraction." },
    warn = { "Multiply the exponents for a power of a power, but add them when multiplying same bases.", "The number in front gets raised to the power too: (2x)^3 = 8x^3." } },
  detect = function(ctx)
    local e = oneAst(ctx)
    if not e or not has(e, "pow") or has(e, "sqrt") then return nil end
    local ok, m = pcall(mono, e)
    if not ok then return nil end
    if ctx.hints.expo then return 120 end
    if not next(m.v) then return nil end
    -- a lone x^2 or 3x^4 isn't asking for rules
    local s = strip(e)
    if s[1] == "pow" and strip(s[2])[1] == "var" then return nil end
    if s[1] == "mul" and strip(s[2])[1] == "num" and strip(s[3])[1] ~= "paren" and not has(s[3], "div") and not has(s[3], "paren") then return nil end
    return 100
  end,
  solve = function(ctx)
    local e = oneAst(ctx)
    local st = C.steps()
    C.step(st, "Start", expText(e))
    local d = distribute(e)
    local dt = expText(d)
    if dt ~= expText(e) then C.step(st, "Power rule", dt, "Raise each factor inside the parentheses to the outside power. A power of a power: multiply the exponents.") end
    local m = mono(e)
    local raw = monoRaw(m)
    if raw ~= dt then C.step(st, "Combine same letters", raw, "Same letter multiplied: add the exponents. Divided: subtract them. Numbers multiply or divide.") end
    local ans = monoText(m)
    local neg = false
    for _, n in pairs(m.v) do if n < 0 then neg = true end end
    if neg then C.step(st, "Negative exponents", ans, "A negative exponent means the factor belongs on the other side of the fraction, with a positive exponent.").key = true
    elseif ans ~= raw then C.step(st, "Simplify", ans) end
    return C.one("Exponent rules", nil, ans, st)
  end,
}

---------------------------------------------------------------- radicals (numbers): sums of c*sqrt(r)
local function rcombine(list)
  local by, order = {}, {}
  for _, t in ipairs(list) do
    if not by[t.r] then by[t.r] = F.new(0); order[#order + 1] = t.r end
    by[t.r] = by[t.r] + t.c
  end
  local out = {}
  for _, r in ipairs(order) do if not F.isZero(by[r]) then out[#out + 1] = { c = by[r], r = r } end end
  return out
end
local function rterm(c, r)
  local k, m = splitSquare(r)
  return { c = c * k, r = m }
end
local function rad(e)
  local k = e[1]
  if k == "num" then return { { c = e[2], r = 1 } } end
  if k == "paren" then return rad(e[2]) end
  if k == "neg" then local o = {} for i, t in ipairs(rad(e[2])) do o[i] = { c = -t.c, r = t.r } end return o end
  if k == "sqrt" then
    local a = rad(e[2])
    if #a ~= 1 or a[1].r ~= 1 or F.neg(a[1].c) then error("needs a positive number under the root", 0) end
    local c = a[1].c -- sqrt(p/q) = sqrt(pq)/q
    return { rterm(F.new(1, c.d), c.n * c.d) }
  end
  if k == "add" or k == "sub" then
    local a, b = rad(e[2]), rad(e[3])
    for _, t in ipairs(b) do a[#a + 1] = { c = k == "add" and t.c or -t.c, r = t.r } end
    return rcombine(a)
  end
  if k == "mul" then
    local a, b, o = rad(e[2]), rad(e[3]), {}
    for _, x in ipairs(a) do for _, y in ipairs(b) do o[#o + 1] = rterm(x.c * y.c, x.r * y.r) end end
    return rcombine(o)
  end
  if k == "div" then
    local a, b = rad(e[2]), rad(e[3])
    if #b ~= 1 or F.isZero(b[1].c) then error("can only divide by a single root", 0) end
    local o = {}
    for _, x in ipairs(a) do o[#o + 1] = rterm(x.c / (b[1].c * b[1].r), x.r * b[1].r) end
    return rcombine(o)
  end
  if k == "pow" then
    local n = constOf(e[3])
    if not n or not F.isInt(n) or n.n < 0 or n.n > 6 then error("whole-number powers only", 0) end
    local acc = { { c = F.new(1), r = 1 } }
    for _ = 1, n.n do
      local o = {}
      for _, x in ipairs(acc) do for _, y in ipairs(rad(e[2])) do o[#o + 1] = rterm(x.c * y.c, x.r * y.r) end end
      acc = rcombine(o)
    end
    return acc
  end
  error("can't use that with roots", 0)
end
local function radText(list)
  if #list == 0 then return "0" end
  local s = ""
  for i, t in ipairs(list) do
    local c = t.c
    local neg = F.neg(c)
    local a = F.abs(c)
    local body
    if t.r == 1 then body = tostring(a)
    else
      local num = a.n == 1 and "" or tostring(a.n)
      body = num .. SQ .. t.r .. (a.d == 1 and "" or ("/" .. a.d))
    end
    if i == 1 then s = (neg and "-" or "") .. body else s = s .. (neg and " - " or " + ") .. body end
  end
  return s
end

-- Each sqrt of a plain number, simplified, with a step.
local function rootSteps(e, st, seen)
  if e[1] == "sqrt" then
    local n = constOf(e[2])
    if n and F.isInt(n) and n.n > 0 and not seen[n.n] then
      seen[n.n] = true
      local k, m = splitSquare(n.n)
      if k > 1 then
        C.step(st, SQ .. n.n, SQ .. n.n .. " = " .. SQ .. (k * k) .. " * " .. SQ .. m .. " = " .. (m == 1 and tostring(k) or (k .. SQ .. m)),
          (k * k) .. " is the biggest perfect square that goes into " .. n.n .. ". Take its root out front.")
      end
    end
  end
  for i = 2, #e do if type(e[i]) == "table" and e[i][1] then rootSteps(e[i], st, seen) end end
end

-- c * sqrt(monomial) with variables: outside, inside monomials.
local function radVars(e)
  local s = strip(e)
  local out = { c = F.new(1), v = {} }
  if s[1] == "mul" and strip(s[3])[1] == "sqrt" then out = mono(s[2]); s = strip(s[3]) end
  if s[1] ~= "sqrt" then return nil end
  local inner = mono(s[2])
  if not F.isInt(inner.c) or inner.c.n < 0 then return nil end
  for _, n in pairs(inner.v) do if n < 0 then return nil end end
  for _, n in pairs(out.v) do if n < 0 then return nil end end
  return out, inner
end

C.add {
  id = "radicals", verbs = { "Simplify" }, group = G, name = "Simplify radicals", example = SQ .. "72 + 3" .. SQ .. "8",
  form = { fill = I.one("e"), fields = { { k = "e", label = "Expression", kind = "expr", hint = "like sqrt(72) or sqrt(50x^3)" } }, build = function(v) return "simplify " .. v.e end },
  formula = { SQ .. "(ab) = " .. SQ .. "a * " .. SQ .. "b", "Pull out perfect squares: 4, 9, 16, 25, 36, 49, 64, 81, 100", "Add only like radicals: 2" .. SQ .. "3 + 5" .. SQ .. "3 = 7" .. SQ .. "3", "No root on the bottom: multiply top and bottom by it" },
  teach = { spot = "A square root that can be made smaller, or roots added, multiplied, or on the bottom.",
    plan = { "Find the biggest perfect square that divides the number under the root.", "Take its root out front.", "Combine roots with the same number inside.", "If there's a root on the bottom, multiply top and bottom by it." },
    warn = { SQ .. "(a + b) is NOT " .. SQ .. "a + " .. SQ .. "b.", "Only add roots with the same number inside." } },
  detect = function(ctx)
    local e = oneAst(ctx)
    if not e or not has(e, "sqrt") then return nil end
    local vars = P.astVars(e)
    if #vars == 0 then
      if not pcall(rad, e) then return nil end
    elseif not (pcall(radVars, e) and radVars(e)) then return nil end
    return ctx.hints.rad and 120 or 100
  end,
  solve = function(ctx)
    local e = oneAst(ctx)
    local st = C.steps()
    if #P.astVars(e) > 0 then
      local out, inner = radVars(e)
      local k, m = splitSquare(inner.c.n)
      local ov, iv = {}, {}
      for x, n in pairs(out.v) do ov[x] = n end
      for x, n in pairs(inner.v) do
        ov[x] = (ov[x] or 0) + math.floor(n / 2)
        if n % 2 == 1 then iv[x] = 1 end
        if ov[x] == 0 then ov[x] = nil end
      end
      local sq = { c = F.new(k * k), v = {} }
      for x, n in pairs(inner.v) do if n >= 2 then sq.v[x] = n - n % 2 end end
      local rest = { c = F.new(m), v = iv }
      C.step(st, "Split into squares", SQ .. "(" .. monoText(sq) .. ") * " .. SQ .. "(" .. monoText(rest) .. ")",
        "Pull out the biggest perfect square: " .. k * k .. " for the number, even powers for the letters.")
      local o = { c = out.c * k, v = ov }
      local ot = monoText(o)
      local it = monoText(rest)
      local ans = it == "1" and ot or ((ot == "1" and "" or (ot == "-1" and "-" or ot)) .. SQ .. ((it:match("^%d+$") or it:match("^%a$")) and it or ("(" .. it .. ")")))
      C.step(st, "Take the roots", ans, SQ .. "(x^2) = x. Half the even power comes out.").key = true
      local r = C.one("Simplify radicals", nil, ans, st)
      r.note = "Assumes the letters are not negative."
      return r
    end
    rootSteps(e, st, {})
    local s = strip(e)
    if s[1] == "div" then
      local b = rad(s[3])
      if b[1] and b[1].r > 1 then C.step(st, "Rationalize", "multiply top and bottom by " .. SQ .. b[1].r, "There can't be a root on the bottom. " .. SQ .. b[1].r .. " * " .. SQ .. b[1].r .. " = " .. b[1].r .. ".") end
    end
    local ans = radText(rad(e))
    C.step(st, "Combine", ans, "Multiply the outside numbers, and add roots that have the same number inside.").key = true
    local r = C.one("Simplify radicals", nil, ans, st)
    local v = P.evalAst(e, {})
    if v == v then r.variants[2] = { label = "Decimal", answer = F.round(v, "%.6g"), steps = st } end
    return r
  end,
}

---------------------------------------------------------------- rational exponents
local function iroot(n, q)
  local neg = n < 0
  if neg and q % 2 == 0 then return nil end
  local r = math.floor(math.abs(n) ^ (1 / q) + 0.5)
  if r ^ q == math.abs(n) then return neg and -r or r end
end
local function rootName(q) return q == 2 and "square root" or (q == 3 and "cube root" or (q .. "th root")) end

C.add {
  id = "ratExp", verbs = { "Evaluate", "Simplify" }, group = G, name = "Rational exponents", example = "8^(2/3)",
  form = { fields = { { k = "b", label = "Base", kind = "num" }, { k = "p", label = "Exponent", kind = "num", hint = "like 2/3 or -1/2" } }, build = function(v) return "(" .. v.b .. ")^(" .. v.p .. ")" end },
  formula = { "x^(1/n) = nth root of x", "x^(m/n) = (nth root of x)^m", "x^(-a) = 1/x^a" },
  teach = { spot = "A number or letter raised to a fraction power.",
    plan = { "The bottom of the fraction is the root. The top is the power.", "Take the root first (smaller numbers).", "Then raise to the power. Negative: flip it (1 over)." },
    warn = { "8^(2/3) means cube root, then square. Not 8 * 2/3." } },
  detect = function(ctx)
    local e = oneAst(ctx)
    if not e then return nil end
    local s = strip(e)
    if s[1] ~= "pow" then return nil end
    local n = constOf(s[3])
    if not n or F.isInt(n) and not F.neg(n) then return nil end
    local b = strip(s[2])
    if b[1] == "num" or b[1] == "var" then return 100 end
  end,
  solve = function(ctx)
    local s = strip(oneAst(ctx))
    local n = constOf(s[3])
    local b = strip(s[2])
    local st = C.steps()
    local neg = F.neg(n)
    local a = F.abs(n)
    local p, q = a.n, a.d
    if b[1] == "var" then
      local x = b[2]
      local inner = p == 1 and x or (x .. "^" .. p)
      local ans = q == 1 and inner or (q == 2 and (SQ .. (p == 1 and x or ("(" .. inner .. ")"))) or ("root(" .. inner .. ", " .. q .. ")"))
      if neg then ans = "1/" .. (ans:find("[ ^]") and not ans:find("^root") and ("(" .. ans .. ")") or ans) end
      C.step(st, "Bottom = root, top = power", ans, "In x^(" .. p .. "/" .. q .. "), " .. q .. " is the root and " .. p .. " is the power." .. (neg and " The negative puts it on the bottom." or "")).key = true
      return C.one("Rational exponent", nil, ans, st)
    end
    local base = b[2]
    if not F.isInt(base) then error("use a whole-number base", 0) end
    if neg then C.step(st, "Negative exponent", "1/" .. tostring(base) .. "^(" .. tostring(a) .. ")", "A negative exponent means 1 over the positive power.") end
    local r = iroot(base.n, q)
    if not r then
      local v = (F.num(base) ^ F.num(a))
      if neg then v = 1 / v end
      local bp = base.n ^ p
      local exact = q == 2 and (SQ .. (p == 1 and base.n or ("(" .. base.n .. "^" .. p .. ")"))) or ("root(" .. base.n .. (p == 1 and "" or ("^" .. p)) .. ", " .. q .. ")")
      C.step(st, "Bottom = root, top = power", exact, base.n .. " has no whole-number " .. rootName(q) .. ", so leave it as a root.")
      if q == 2 and bp < 1e9 then
        local k, m = splitSquare(bp)
        exact = (k == 1 and "" or tostring(k)) .. (m == 1 and "" or (SQ .. m))
        if exact == "" then exact = "1" end
        if k > 1 then C.step(st, "Simplify the root", exact, "Take the biggest perfect square out of the root.") end
      end
      if neg and q == 2 and bp < 1e9 then
        exact = radText(rad({ "div", { "num", F.new(1) }, { "sqrt", { "num", F.new(bp) } } }))
        C.step(st, "No root on the bottom", exact, "Multiply top and bottom by the root.")
      elseif neg then exact = "1/" .. exact end
      st[#st].key = true
      local r2 = C.one("Rational exponent", nil, exact, st)
      r2.variants[2] = { label = "Decimal", answer = F.round(v, "%.6g"), steps = st }
      return r2
    end
    C.step(st, "Take the " .. rootName(q), (q == 2 and SQ or ("root(" .. base.n .. ", " .. q .. ") = ")) .. (q == 2 and (base.n .. " = ") or "") .. r, "The bottom of the exponent (" .. q .. ") says which root.")
    local val = F.pow(F.new(r), p)
    if p > 1 then C.step(st, "Raise to the power " .. p, (r < 0 and ("(" .. r .. ")") or tostring(r)) .. "^" .. p .. " = " .. tostring(val), "The top of the exponent (" .. p .. ") is the power.") end
    local ans = neg and (F.new(1) / val) or val
    C.step(st, "Answer", tostring(ans)).key = true
    return C.one("Rational exponent", nil, tostring(ans), st)
  end,
}

---------------------------------------------------------------- radical equations
local function sqrtForm(la, ra)
  local found, count = nil, 0
  local function rep(a)
    if a[1] == "sqrt" then count = count + 1; found = a[2]; return { "var", "Q" } end
    if a[1] == "num" or a[1] == "var" then return a end
    local o = { a[1] }
    for i = 2, #a do o[i] = type(a[i]) == "table" and a[i][1] and rep(a[i]) or a[i] end
    return o
  end
  local A, B = rep(la), rep(ra)
  if count ~= 1 then return nil end
  local ok1, L = pcall(P.fromAst, A)
  local ok2, R = pcall(P.fromAst, B)
  local ok3, Ep = pcall(P.fromAst, found)
  if not (ok1 and ok2 and ok3) then return nil end
  local v
  for _, p in ipairs({ L, R, Ep }) do
    for _, x in ipairs(P.vars(p)) do if x ~= "Q" then if v and v ~= x then return nil end v = x end end
  end
  if not v or P.degree(P.sub(L, R), "Q") ~= 1 or P.degree(Ep, v) > 2 then return nil end
  return { L = L, R = R, Ep = Ep, Et = fmt.poly(Ep), var = v }
end
local function unQ(st, n, Et)
  local r = SQ .. "(" .. Et .. ")"
  for i = n, #st do
    st[i][2] = st[i][2]:gsub("Q", r)
    if st[i][1] then st[i][1] = st[i][1]:gsub("Q", r) end
    if st[i].why then st[i].why = st[i].why:gsub("Q", r) end
    if st[i].change then st[i].change = st[i].change:gsub("Q", r) end
  end
end

-- Real roots of a degree <= 2 polynomial in v (exact when rational): list of {val=F or nil, num=number, text}.
local function realRoots(p, v, st)
  local d = P.degree(p, v)
  if d == 1 then
    local _, R = C.isolate(p, P.const(0), v, st)
    local x = P.constVal(R)
    return { { val = x, num = F.num(x), text = tostring(x) } }
  end
  local a, b, c = F.num(P.coef(p, { [v] = 2 })), F.num(P.coef(p, { [v] = 1 })), F.num(P.coef(p, {}))
  local q = C.byId("quadratic").solve(I.read(fmt.poly(p) .. " = 0"))
  local qv = q.variants[q.default or 1]
  for _, s in ipairs(qv.steps) do st[#st + 1] = s end
  local D = b * b - 4 * a * c
  if D < 0 then return {} end
  local out = {}
  local exactVals = {}
  if not qv.answer:find("[\194\226]") then
    for t in qv.answer:gmatch(v .. " = ([^ ]+)") do exactVals[#exactVals + 1] = I.num(t) end
  end
  if #exactVals > 0 then
    for _, x in ipairs(exactVals) do out[#out + 1] = { val = x, num = F.num(x), text = tostring(x) } end
  else
    for _, sgn in ipairs({ -1, 1 }) do
      local x = (-b + sgn * math.sqrt(D)) / (2 * a)
      out[#out + 1] = { num = x, text = F.round(x) }
    end
  end
  return out
end

C.add {
  id = "radEq", verbs = { "Solve" }, group = G, name = "Solve a radical equation", example = SQ .. "(x+3)=x-3",
  form = { fill = I.one("eq"), fields = { { k = "eq", label = "Equation", kind = "expr", hint = "like sqrt(2x-1)+2=5" } }, build = function(v) return v.eq end },
  formula = { "Get the root alone", "Square both sides", "Check every answer (squaring can add fake ones)" },
  teach = { spot = "An equation with the letter under a square root.",
    plan = { "Get the square root alone on one side.", "Square both sides.", "Solve.", "Check each answer in the ORIGINAL equation. Cross out the ones that don't work." },
    warn = { "Square the whole side: (x - 3)^2 = x^2 - 6x + 9, not x^2 + 9.", "Always check: squaring can make extraneous answers." } },
  detect = function(ctx)
    if I.count(ctx) ~= 1 or #ctx.aeqs ~= 1 then return nil end
    if sqrtForm(ctx.aeqs[1].la, ctx.aeqs[1].ra) then return 100 end
  end,
  solve = function(ctx)
    local e = ctx.aeqs[1]
    local a = sqrtForm(e.la, e.ra)
    local v = a.var
    local st = C.steps()
    C.sec(st, "Get the root alone")
    local n = #st + 1
    C.step(st, "Start", fmt.eq(a.L, a.R))
    local _, R = C.isolate(a.L, a.R, "Q", st)
    unQ(st, n, a.Et)
    local c = P.constVal(R)
    if c and F.neg(c) then
      C.step(st, "Root can't be negative", SQ .. "(" .. a.Et .. ") = " .. tostring(c), "A square root is never negative, so no number works.").check = "bad"
      return C.one("Radical equation", nil, "No solution", st)
    end
    C.sec(st, "Square both sides")
    local R2 = P.mul(R, R)
    C.step(st, "Square both sides", a.Et .. " = " .. (P.nterms(R) > 1 and ("(" .. fmt.poly(R) .. ")^2") or (fmt.poly(R) .. "^2")), "Squaring undoes the square root.")
    local p = P.sub(a.Ep, R2)
    if P.nterms(R) > 1 then C.step(st, "Multiply out", a.Et .. " = " .. fmt.poly(R2), "(a + b)^2 = a^2 + 2ab + b^2.") end
    C.sec(st, "Solve")
    if F.neg(P.coef(p, { [v] = 2 })) then p = P.neg(p) end
    if P.degree(p, v) == 2 then C.step(st, "Set equal to 0", fmt.poly(p) .. " = 0", "Move everything to one side.") end
    local cands = P.degree(p, v) < 1 and {} or realRoots(p, v, st)
    C.sec(st, "Check (squaring can add fake answers)")
    local good = {}
    for _, x in ipairs(cands) do
      local l, r = P.evalAst(e.la, { [v] = x.num }), P.evalAst(e.ra, { [v] = x.num })
      if l == l and math.abs(l - r) < 1e-7 then
        good[#good + 1] = x
        if x.val then C.check(st, e.la, e.ra, v, x.val) else C.step(st, "Check " .. v .. " = " .. x.text, F.round(l) .. " = " .. F.round(r)).check = "ok" end
      else
        local s = C.step(st, "Extraneous " .. v .. " = " .. x.text, l == l and F.round(l) .. " \226\137\160 " .. F.round(r) or "root of a negative",
          "It doesn't work in the original equation, so cross it out.")
        s.check = "bad"
      end
    end
    local t = {}
    for i, x in ipairs(good) do t[i] = v .. (x.val and " = " or " \226\137\136 ") .. x.text end
    return C.one("Radical equation", nil, #t == 0 and "No solution (extraneous)" or table.concat(t, " or "), st)
  end,
}

---------------------------------------------------------------- exponential equations
-- Side = b^(E) or a number: {base = F, E = poly}.
local function expSide(a, v)
  local s = strip(a)
  local mul = F.new(1)
  if s[1] == "mul" and constOf(s[2]) and strip(s[3])[1] == "pow" then mul = constOf(s[2]); s = strip(s[3]) end
  if s[1] == "pow" then
    local b = constOf(s[2])
    local ok, E = pcall(P.fromAst, s[3])
    if not b or not ok or P.degree(E, v) > 1 or F.neg(b) or F.isZero(b) or F.isOne(b) then return nil end
    return { base = b, E = E, mul = mul }
  end
  local c = constOf(a)
  if c and not F.neg(c) and not F.isZero(c) then return { base = c, E = P.const(1), mul = F.new(1), plain = true } end
end
-- n as g^k (integer k, n may be a fraction).
local function logInt(n, g)
  local k, x = 0, n
  if F.num(x) < 1 then x = F.new(1) / x; k = -1 else k = 1 end
  local m = 0
  while F.num(x) > 1 and m < 40 do
    x = x / g; m = m + 1
    if not F.isInt(x) then return nil end
  end
  if not F.isOne(x) then return nil end
  return k * m
end

C.add {
  id = "expEq", verbs = { "Solve" }, group = G, name = "Solve an exponential equation", example = "2^(x+1)=32",
  form = { fill = I.one("eq"), fields = { { k = "eq", label = "Equation", kind = "expr", hint = "like 3^(2x)=27^(x-1)" } }, build = function(v) return v.eq end },
  formula = { "Same base: if b^m = b^n then m = n", "Write numbers as powers: 8 = 2^3, 27 = 3^3, 1/9 = 3^(-2)", "(b^m)^n = b^(mn)" },
  teach = { spot = "The letter is up in an exponent.",
    plan = { "Write both sides as powers of the same base.", "Set the exponents equal.", "Solve that equation." },
    warn = { "Use parentheses: 8^(x-1) = (2^3)^(x-1) = 2^(3x-3)." } },
  detect = function(ctx)
    if I.count(ctx) ~= 1 or #ctx.aeqs ~= 1 then return nil end
    local e = ctx.aeqs[1]
    local vars = P.astVars({ "sub", e.la, e.ra })
    if #vars ~= 1 then return nil end
    local A, B = expSide(e.la, vars[1]), expSide(e.ra, vars[1])
    if A and B and (not A.plain or not B.plain) and F.isOne(A.mul) and F.isOne(B.mul) then return 100 end
  end,
  solve = function(ctx)
    local e = ctx.aeqs[1]
    local v = P.astVars({ "sub", e.la, e.ra })[1]
    local A, B = expSide(e.la, v), expSide(e.ra, v)
    local st = C.steps()
    local nums = { A.base, B.base }
    local g
    for k = 2, 1000 do
      local all = true
      for _, n in ipairs(nums) do if not logInt(n, F.new(k)) then all = false end end
      if all then g = k; break end
    end
    local function sideText(S, k)
      local E = P.scale(S.E, F.new(k))
      return g .. "^" .. (P.nterms(E) > 1 and ("(" .. fmt.poly(E) .. ")") or fmt.poly(E)), E
    end
    if g then
      local ka, kb = logInt(A.base, F.new(g)), logInt(B.base, F.new(g))
      local function pw(S, k)
        if S.plain then return g .. "^" .. k end
        local et = fmt.poly(S.E)
        if k == 1 then return g .. "^" .. (P.nterms(S.E) > 1 and ("(" .. et .. ")") or et) end
        return "(" .. g .. "^" .. k .. ")^" .. (P.nterms(S.E) > 1 and ("(" .. et .. ")") or et)
      end
      C.step(st, "Same base " .. g, pw(A, ka) .. " = " .. pw(B, kb), "Write " .. tostring(A.base) .. " and " .. tostring(B.base) .. " as powers of " .. g .. ".")
      local ta, Ea = sideText(A, ka)
      local tb, Eb = sideText(B, kb)
      C.step(st, "Power of a power", ta .. " = " .. tb, "Multiply the exponents.")
      C.step(st, "Set exponents equal", fmt.poly(Ea) .. " = " .. fmt.poly(Eb), "Same base on both sides, so the exponents must be equal.").key = true
      C.sec(st, "Solve")
      local tmp = {}
      local ok, _, R, how = pcall(C.isolate, Ea, Eb, v, tmp)
      for _, s in ipairs(tmp) do st[#st + 1] = s end
      if not ok then error("can't solve that one", 0) end
      local ans = how == "all" and "All real numbers" or (how == "none" and "No solution" or (v .. " = " .. fmt.poly(R)))
      if not how then C.check(st, e.la, e.ra, v, P.constVal(R)) end
      return C.one("Exponential equation", nil, ans, st)
    end
    -- different bases: take ln of both sides
    if A.plain and B.plain then error("needs a letter in an exponent", 0) end
    if A.plain then A, B = B, A end -- the side with a letter on the left
    local ln = function(b) return "ln(" .. tostring(b) .. ")" end
    local function ex(S) return P.nterms(S.E) > 1 and ("(" .. fmt.poly(S.E) .. ")") or fmt.poly(S.E) end
    local function fp(c) local t = tostring(c); return t:find("/") and ("(" .. t .. ")") or t end
    local function pw(S) return S.plain and tostring(S.base) or (fp(S.base) .. "^" .. ex(S)) end
    -- signed sum of c*ln(b) (and c*v*ln(b)) items as text
    local function sj(items)
      local out
      for _, it in ipairs(items) do
        if not F.isZero(it.c) then
          local mag = F.abs(it.c)
          local k = F.isOne(mag) and "" or fp(mag)
          local body = it.x and (k .. v .. "*" .. ln(it.b)) or (k == "" and ln(it.b) or (k .. "*" .. ln(it.b)))
          if not out then out = (F.neg(it.c) and "-" or "") .. body else out = out .. (F.neg(it.c) and " - " or " + ") .. body end
        end
      end
      return out or "0"
    end
    local function sideNum(S) return F.num(S.base) end
    local L1 = math.log(F.num(A.base))
    local a1, c1 = F.num(P.coef(A.E, { [v] = 1 })), F.num(P.coef(A.E, {}))
    if a1 == 0 then error("needs a letter in an exponent", 0) end
    C.step(st, "Different bases", "use ln", "There's no common base, so take the ln of both sides.")
    C.step(st, "Take ln of both sides", "ln(" .. pw(A) .. ") = ln(" .. pw(B) .. ")", "Whatever is true on both sides stays true after ln.")
    local x, ans
    if B.plain then
      local L2 = math.log(sideNum(B))
      C.step(st, "Bring the exponent down", ex(A) .. "*" .. ln(A.base) .. " = " .. ln(B.base), "ln(b^E) = E*ln(b).")
      local t = fmt.poly(A.E)
      C.step(st, "Divide by " .. ln(A.base), t .. " = " .. ln(B.base) .. "/" .. ln(A.base), "Divide both sides by " .. ln(A.base) .. ".")
      local q = L2 / L1
      C.step(st, "Work it out", t .. " " .. "\226\137\136" .. " " .. F.round(q, "%.6g"), "Use the calculator for ln.")
      x = (q - c1) / a1
      if not (F.isOne(P.coef(A.E, { [v] = 1 })) and F.isZero(P.coef(A.E, {}))) then
        C.step(st, "Solve for " .. v, v .. " = (" .. F.round(q, "%.6g") .. " - " .. fmt.paren(P.coef(A.E, {})) .. ")/" .. fmt.paren(P.coef(A.E, { [v] = 1 })) .. " " .. "\226\137\136" .. " " .. F.round(x, "%.6g"))
      end
    else
      local a2, c2 = F.num(P.coef(B.E, { [v] = 1 })), F.num(P.coef(B.E, {}))
      local L2 = math.log(F.num(B.base))
      local function side(S) return ex(S) .. "*" .. ln(S.base) end
      C.step(st, "Bring the exponents down", side(A) .. " = " .. side(B), "ln(b^E) = E*ln(b).")
      local A1, A0 = P.coef(A.E, { [v] = 1 }), P.coef(A.E, {})
      local B1, B0 = P.coef(B.E, { [v] = 1 }), P.coef(B.E, {})
      C.step(st, "Multiply out", sj({ { c = A1, b = A.base, x = true }, { c = A0, b = A.base } }) .. " = " .. sj({ { c = B1, b = B.base, x = true }, { c = B0, b = B.base } }), "Multiply each part of the exponent by its ln.")
      local den, num = a1 * L1 - a2 * L2, c2 * L2 - c1 * L1
      local lhs = sj({ { c = A1, b = A.base }, { c = -B1, b = B.base } })
      local rhs = sj({ { c = B0, b = B.base }, { c = -A0, b = A.base } })
      C.step(st, "Letter terms left, numbers right", v .. "(" .. lhs .. ") = " .. rhs, "Move the " .. v .. " terms to one side and the plain terms to the other, then factor out " .. v .. ".")
      if math.abs(den) < 1e-12 then
        local none = math.abs(num) > 1e-9
        C.step(st, none and "No x works" or "Always true", "0 = " .. F.round(num, "%.6g"), none and "The " .. v .. " terms cancel and the numbers don't match." or "Both sides are the same for every " .. v .. ".").check = none and "bad" or "ok"
        return C.one("Exponential equation", nil, none and "No solution" or "All real numbers", st)
      end
      C.step(st, "Divide", v .. " = (" .. rhs .. ")/(" .. lhs .. ")", "Divide both sides by the bracket next to " .. v .. ".")
      x = num / den
      C.step(st, "Work it out", v .. " = " .. F.round(num, "%.6g") .. "/" .. (den < 0 and ("(" .. F.round(den, "%.6g") .. ")") or F.round(den, "%.6g")) .. " " .. "\226\137\136" .. " " .. F.round(x, "%.6g"))
    end
    ans = v .. " \226\137\136 " .. F.round(x, "%.6g")
    C.step(st, "Answer", ans).key = true
    local lv, rv = P.evalAst(e.la, { [v] = x }), P.evalAst(e.ra, { [v] = x })
    C.step(st, "Check " .. v .. " " .. "\226\137\136" .. " " .. F.round(x, "%.4g"), F.round(lv, "%.5g") .. " " .. "\226\137\136" .. " " .. F.round(rv, "%.5g"),
      "Put it back in: both sides match.").check = math.abs(lv - rv) < 1e-6 * math.max(1, math.abs(lv)) and "ok" or "bad"
    return C.one("Exponential equation", nil, ans, st)
  end,
}

return true
