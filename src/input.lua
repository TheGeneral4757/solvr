-- Reads what the user typed (worksheet style) into a problem context.
local F = req("frac")
local P = req("poly")
local M = {}

local NUM = "%-?%d*%.?%d+"
local SQRT = "\226\136\154"
-- Relation signs are stored as one char each: < > = and these three.
local LE, GE, NE = "\1", "\2", "\3"
M.LE, M.GE, M.NE = LE, GE, NE
local REL = "[=<>\1\2\3]"
local OPNAME = { ["<"] = "<", [">"] = ">", [LE] = "<=", [GE] = ">=", [NE] = "!=" }

local function num(s)
  s = s:gsub("/$", "") -- "3/" while typing "3/4"
  local a, b = s:match("^(%-?[%d%.]+)/([%d%.]+)$")
  if a then return F.parse(a:gsub("^%-", "")) * (a:sub(1, 1) == "-" and -1 or 1) / F.parse(b) end
  local neg = s:sub(1, 1) == "-"
  local v = F.parse(neg and s:sub(2) or s)
  return neg and -v or v
end
M.num = num

local REPL = {
  { "\226\136\146", "-" }, -- minus sign
  { "\226\128\147", "-" }, { "\226\128\148", "-" }, -- dashes
  { "\195\151", "*" }, { "\194\183", "*" }, { "\226\128\162", "*" }, { "\226\136\153", "*" },
  { "\195\183", "/" },
  { "\194\178", "^2" }, { "\194\179", "^3" },
  { "\226\128\139", "" },
  { "\226\137\164", LE }, { "\226\137\165", GE }, { "\226\137\160", NE }, -- <= >= !=
  { "<=", LE }, { "=<", LE }, { ">=", GE }, { "=>", GE }, { "!=", NE }, { "<>", NE },
  { "\226\136\158", "inf" }, -- infinity
}

local HINTS = {
  { "slope%-intercept", "si" }, { "slope intercept", "si" }, { "y%s*=%s*mx%s*%+%s*b", "si" },
  { "point%-slope", "ps" }, { "point slope", "ps" },
  { "x%-intercepts?", "xint" }, { "y%-intercepts?", "yint" }, { "intercepts?", "int" }, { "int", "int" },
  { "perpendicular", "perp" }, { "perp", "perp" },
  { "parallel", "par" }, { "par", "par" },
  { "standard", "std" }, { "std", "std" }, { "si", "si" },
  { "vertex form", "vtx" }, { "vertex", "vtx" }, { "vtx", "vtx" },
  { "discriminant", "disc" }, { "disc", "disc" },
  { "completing the square", "cs" }, { "complete the square", "cs" }, { "cs", "cs" },
  { "quadratic formula", "qf" }, { "qf", "qf" },
  { "factori?[sz]?e?d?", "factor" }, { "fac", "factor" },
  { "long division", "div" }, { "synthetic division", "syn" }, { "synthetic", "syn" }, { "syn", "syn" },
  { "divide", "div" }, { "division", "div" }, { "div", "div" },
  { "classify", "classify" }, { "degree", "classify" },
  { "expand", "expand" }, { "distribute", "expand" }, { "foil", "expand" }, { "multiply", "expand" }, { "product", "expand" },
  { "exponents?", "expo" }, { "exp", "expand" },
  { "simplify", "simplify" }, { "combine", "simplify" }, { "simp", "simplify" },
  { "excluded values?", "excl" }, { "excluded", "excl" }, { "restrictions?", "excl" }, { "excl", "excl" },
  { "rational", "rat" }, { "rat", "rat" }, { "radicals?", "rad" }, { "rad", "rad" },
  { "domain", "dom" }, { "range", "dom" }, { "dom", "dom" },
  { "inverse", "inv" }, { "inv", "inv" },
  { "composition", "comp" }, { "compose", "comp" }, { "comp", "comp" },
  { "table", "table" }, { "evaluate", "eval" }, { "eval", "eval" },
  { "functions?", "func" },
  { "inequality", "ineq" }, { "ineq", "ineq" },
  { "substitution", "subs" }, { "substitute", "subs" }, { "elimination", "elim" }, { "eliminate", "elim" },
  { "systems?", "system" }, { "sys", "system" },
  { "slope", "slope" },
  { "line", "line" },
  { "graph", "graph" }, { "plot", "graph" }, { "sketch", "graph" },
  { "solve", "solve" },
}

local STOP2 = { to = 1, of = 1, is = 1, an = 1, at = 1, by = 1, ["in"] = 1, on = 1, ["if"] = 1, be = 1, as = 1, ["or"] = 1, it = 1, so = 1, ["do"] = 1, me = 1 }

local function nrel(s)
  local _, n = s:gsub(REL, "")
  return n
end

-- Split "y = 2x + 1 3x + y = 5" into two equations at the space that gives one relation each side.
local function splitEqs(chunk)
  if nrel(chunk) < 2 then return { chunk } end
  for i = 2, #chunk - 1 do
    if chunk:sub(i, i):match("%s") then
      local a, b = chunk:sub(1, i - 1), chunk:sub(i + 1)
      local la, rb = a:match("(%S)%s*$"), b:match("^%s*(%S)")
      if nrel(a) == 1 and nrel(b) == 1 and la and rb and la:match("[%w%)|]") and rb:match("[%w%(%-|\226]")
        and not a:match(REL .. "%s*$") and not b:match("^%s*" .. REL) then
        local rest = splitEqs(b)
        table.insert(rest, 1, a)
        return rest
      end
    end
  end
  return { chunk }
end

-- abs(...) -> |...|
local function absBars(s)
  while true do
    local i = s:find("abs%s*%(")
    if not i then return s end
    local open = s:find("%(", i)
    local depth, j = 0, open
    while j <= #s do
      local c = s:sub(j, j)
      if c == "(" then depth = depth + 1 elseif c == ")" then depth = depth - 1; if depth == 0 then break end end
      j = j + 1
    end
    if j > #s then return s:sub(1, i - 1) .. "|" .. s:sub(open + 1) .. "|" end
    s = s:sub(1, i - 1) .. "|" .. s:sub(open + 1, j - 1) .. "|" .. s:sub(j + 1)
  end
end

-- f(x)=..., f(3), f(g(x)), a..b range. Fills ctx and returns what is left.
local function functions(s, ctx)
  s = s:gsub("(" .. NUM .. ")%s*%.%.%s*(" .. NUM .. ")", function(a, b)
    ctx.range = { num(a), num(b) }
    return " "
  end)
  local names = {}
  for n in s:gmatch("(%a)%(%s*%a%s*%)%s*=") do names[n] = true end
  if not next(names) then return s end
  ctx.funcs, ctx.fnames = {}, {}
  s = s:gsub("(%a)%(%s*(%a)%s*%(%s*%a%s*%)%s*%)", function(o, i)
    if names[o] and names[i] then ctx.comp = { o, i }; return " " end
  end)
  s = s:gsub("(%a)%(%s*(" .. NUM .. "/?%d*)%s*%)", function(n, v)
    if names[n] then ctx.evalAt = { n, num(v) }; return " " end
  end)
  local defs = {}
  local i = 1
  while true do
    local a, b, n, v = s:find("(%a)%(%s*(%a)%s*%)%s*=", i)
    if not a then break end
    defs[#defs + 1] = { a = a, b = b, n = n, v = v }
    i = b + 1
  end
  local out = s:sub(1, defs[1].a - 1)
  for k, d in ipairs(defs) do
    local stop = defs[k + 1] and defs[k + 1].a - 1 or #s
    local body = s:sub(d.b + 1, stop)
    local cut = body:find("[;,]")
    if cut then out = out .. body:sub(cut); body = body:sub(1, cut - 1) end
    body = body:gsub("^%s+", ""):gsub("%s+$", "")
    local f = { name = d.n, var = d.v, text = body }
    local ok, ast = pcall(P.parse, body)
    if ok then
      f.ast = ast
      local ok2, p = pcall(P.fromAst, ast)
      if ok2 then f.p = p end
    else
      ctx.errors[#ctx.errors + 1] = d.n .. "(" .. d.v .. "): " .. tostring(ast)
    end
    if not ctx.funcs[d.n] then ctx.fnames[#ctx.fnames + 1] = d.n end
    ctx.funcs[d.n] = f
  end
  return out
end

-- One inequality chunk: parts and the signs between them.
local function inequality(part)
  local q = { parts = {}, ops = {}, text = part }
  local rest = part
  while true do
    local i = rest:find("[<>\1\2\3]")
    if not i then break end
    q.parts[#q.parts + 1] = rest:sub(1, i - 1)
    q.ops[#q.ops + 1] = OPNAME[rest:sub(i, i)]
    rest = rest:sub(i + 1)
  end
  q.parts[#q.parts + 1] = rest
  if rest:find("=") or #q.parts > 3 then error("can't read that inequality", 0) end
  q.asts, q.polys = {}, {}
  for k, t in ipairs(q.parts) do
    if not t:find("%S") then error("one side of " .. q.ops[math.min(k, #q.ops)] .. " is empty", 0) end
    q.asts[k] = P.parse(t)
    local ok, p = pcall(P.fromAst, q.asts[k])
    q.polys[k] = ok and p or nil
    if not ok then q.nonpoly = true end
  end
  return q
end

function M.read(raw)
  local ctx = { raw = raw, points = {}, eqs = {}, exprs = {}, aeqs = {}, aexprs = {}, ineqs = {}, hints = {}, errors = {} }
  local s = raw
  for _, r in ipairs(REPL) do s = s:gsub(r[1], r[2]) end
  -- lowercase words only; single letters keep case (A and a are different variables)
  s = " " .. s:gsub("%a%a+", string.lower) .. " "
  s = s:gsub("sqrt", SQRT)
  s = absBars(s)

  -- "solve for y" / "for h", slope values, then hint words
  s = s:gsub("solve%s+for%s+(%a)[^%a]", function(v) ctx.solvefor = v; ctx.hints.solve = true; return " ; " end)
  s = s:gsub("^%s*for%s+(%a)[^%a]", function(v) ctx.solvefor = v; ctx.hints.solve = true; return " ; " end)
  -- a slope value is a lone number: "slope 3x+6y=-30" is an equation, not slope 3
  s = s:gsub("slope%s+of%s+(" .. NUM .. "/?%d*)%f[^%w%(%^%./]", function(v) ctx.slope = num(v); return " ; " end)
  s = s:gsub("slope%s*[=:]?%s*(" .. NUM .. "/?%d*)%f[^%w%(%^%./](%s*,?)", function(v, after)
    if after:find(",") then return nil end -- "slope -2,-4 3,-9" is points, not a slope value
    ctx.slope = num(v)
    return " ; "
  end)
  s = s:gsub("%sand%s", " ; ")
  if s:find("[<>\1\2\3]") and s:find("%sor%s") then
    ctx.orJoin = true
    s = s:gsub("%sor%s", " ; ")
  end
  local wordy = false
  for _, h in ipairs(HINTS) do
    s = s:gsub("%f[%a]" .. h[1] .. "%f[%A]", function() ctx.hints[h[2]] = true; wordy = true; return " " end)
  end
  s = functions(s, ctx)

  -- points in parentheses
  s = s:gsub("%(%s*(" .. NUM .. "/?%d*)%s*,%s*(" .. NUM .. "/?%d*)%s*%)", function(a, b)
    ctx.points[#ctx.points + 1] = { x = num(a), y = num(b) }
    return " ; "
  end)

  -- points without parentheses next to other things: "2x+y=6 4,-4" (needs spaces around it)
  s = s:gsub("%s(" .. NUM .. "/?%d*),%s?(" .. NUM .. "/?%d*)%f[%s]", function(a, b)
    ctx.points[#ctx.points + 1] = { x = num(a), y = num(b) }
    return " ; "
  end)

  -- trig and log functions aren't supported: say so instead of dropping the word
  local fn = s:match("%f[%a](sin)%f[%A]") or s:match("%f[%a](cos)%f[%A]") or s:match("%f[%a](tan)%f[%A]")
    or s:match("%f[%a](log)%f[%A]") or s:match("%f[%a](ln)%f[%A]")
  -- case-checked on the typed text: "CoS" is cobalt sulfide, not cos
  if fn and not raw:lower():find("%f[%a]" .. fn .. "%f[%A]") then fn = nil end
  if fn and not raw:find("%f[%a]" .. fn .. "%f[%A]") and not raw:find("%f[%a]" .. fn:upper() .. "%f[%A]") then fn = nil end
  if fn and not s:find("reg") then ctx.unsupported = fn; ctx.errors[#ctx.errors + 1] = fn .. " isn't supported yet" end

  -- drop leftover words and punctuation
  s = s:gsub("%a%a%a+", function() wordy = true; return " " end)
  s = s:gsub("%f[%a]%a%a%f[%A]", function(w) if STOP2[w] then wordy = true; return " " end end)
  if wordy then s = s:gsub("%s[ai]%s", " ") end
  s = s:gsub("[%?!:\"']", " "):gsub("%.(%D)", " %1")

  -- bare points: "-8,5 -4,0" or "-8 5 -4 0"
  if #ctx.points == 0 and not s:find(REL) and not s:find("%a") and not s:find("[%(%)%*%^|]") then
    local nums = {}
    for v in s:gmatch(NUM .. "/?%d*") do nums[#nums + 1] = v end
    local _, commas = s:gsub(",", "")
    if #nums >= 2 and #nums % 2 == 0 and (commas >= 1 or #nums >= 4) then
      for i = 1, #nums, 2 do ctx.points[#ctx.points + 1] = { x = num(nums[i]), y = num(nums[i + 1]) } end
      s = ""
    end
  end

  for chunk in s:gmatch("[^;,]+") do
    if chunk:find("%S") then
      for _, part in ipairs(splitEqs(chunk)) do
        local ok, err = pcall(function()
          if part:find("[<>\1\2\3]") then
            ctx.ineqs[#ctx.ineqs + 1] = inequality(part)
            return
          end
          local l, r = part:match("^(.-)=(.*)$")
          if l then
            if not l:find("%S") or not r:find("%S") then error("one side of = is empty", 0) end
            local la, ra = P.parse(l), P.parse(r)
            local okL, L = pcall(P.fromAst, la)
            local okR, R = pcall(P.fromAst, ra)
            if not (okL and okR) then
              ctx.aeqs[#ctx.aeqs + 1] = { la = la, ra = ra, text = part, why = okL and R or L }
              return
            end
            local e = { la = la, ra = ra, L = L, R = R, text = part }
            local lv = P.vars(e.L)
            local rc = P.constVal(e.R)
            if #lv == 1 and lv[1] == "m" and P.degree(e.L) == 1 and rc then
              ctx.slope = rc / P.coef(e.L, { m = 1 })
            else
              ctx.eqs[#ctx.eqs + 1] = e
            end
          else
            local a = P.parse(part)
            local okp, p = pcall(P.fromAst, a)
            if okp then
              ctx.exprs[#ctx.exprs + 1] = { ast = a, p = p, text = part }
            else
              ctx.aexprs[#ctx.aexprs + 1] = { ast = a, text = part, why = p }
            end
          end
        end)
        if not ok then ctx.errors[#ctx.errors + 1] = err end
      end
    end
  end
  return ctx
end

-- Total count of problem pieces (for "is this exactly one X" checks).
function M.count(ctx)
  return #ctx.points + #ctx.eqs + #ctx.exprs + #ctx.aeqs + #ctx.aexprs + #ctx.ineqs + (ctx.funcs and #ctx.fnames or 0)
end

-- Helpers for solvers.
function M.linearIn(p, vars)
  for _, t in pairs(p.t) do
    local d = P.mdeg(t.v)
    if d > 1 then return false end
    for n in pairs(t.v) do
      local ok = false
      for _, v in ipairs(vars) do if v == n then ok = true end end
      if not ok then return false end
    end
  end
  return true
end

-- Equation as one polynomial (lhs - rhs).
function M.side0(e) return P.sub(e.L, e.R) end

-- Variables used in an equation.
function M.eqVars(e)
  local s, l = {}, {}
  for _, v in ipairs(P.vars(e.L)) do s[v] = true end
  for _, v in ipairs(P.vars(e.R)) do s[v] = true end
  for v in pairs(s) do l[#l + 1] = v end
  table.sort(l)
  return l
end

---------------------------------------------------------------- form filling
-- A solver's form.fill(ctx) turns a read problem into its field values (the inverse of form.build).
-- These helpers build the common ones. Values are strings (num/expr fields) or option numbers.
local function clean(t)
  t = t:gsub(LE, "<="):gsub(GE, ">="):gsub(NE, "!="):gsub(SQRT, "sqrt")
  return (t:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Text of each piece, in the order eqs, aeqs, ineqs, exprs, aexprs.
function M.pieces(ctx)
  local l = {}
  for _, k in ipairs({ "eqs", "aeqs", "ineqs", "exprs", "aexprs" }) do
    for _, e in ipairs(ctx[k]) do l[#l + 1] = clean(e.text) end
  end
  return l
end

function M.one(k) return function(ctx) local t = M.pieces(ctx)[1]; return t and { [k] = t } end end
function M.list(keys)
  return function(ctx)
    local t, o = M.pieces(ctx), nil
    for i, k in ipairs(keys) do if t[i] then o = o or {}; o[k] = t[i] end end
    return o
  end
end
-- Merge several fillers.
function M.all(...)
  local fs = { ... }
  return function(ctx)
    local o
    for _, f in ipairs(fs) do
      for k, v in pairs(f(ctx) or {}) do o = o or {}; o[k] = v end
    end
    return o
  end
end
-- "y = <text>": the text after the =.
function M.rhs(k)
  return function(ctx)
    local t = M.pieces(ctx)[1]
    local r = t and t:match("=(.*)$")
    return r and { [k] = r:gsub("^%s+", "") }
  end
end
function M.pts(ctx)
  local p = ctx.points
  if #p < 2 then return nil end
  return { x1 = tostring(p[1].x), y1 = tostring(p[1].y), x2 = tostring(p[2].x), y2 = tostring(p[2].y) }
end
function M.pt(ctx)
  local p = ctx.points[1]
  return p and { x1 = tostring(p.x), y1 = tostring(p.y) }
end
function M.slope(ctx) return ctx.slope and { m = tostring(ctx.slope) } end
function M.solvefor(ctx) return ctx.solvefor and { v = ctx.solvefor } end

-- a, b, c of a quadratic in one letter, from an equation, "y = ...", an inequality or a bare expression.
local SIGN = { ["<"] = 1, ["<="] = 2, [">"] = 3, [">="] = 4 }
function M.abc(ctx)
  local p
  local e, q = ctx.eqs[1], ctx.ineqs[1]
  if e then
    local ly, ry = P.vars(e.L), P.vars(e.R)
    if #ly == 1 and ly[1] == "y" and P.nterms(e.L) == 1 and ry[1] ~= "y" then p = e.R else p = M.side0(e) end
  elseif q and #q.polys == 2 then p = P.sub(q.polys[1], q.polys[2])
  elseif ctx.exprs[1] then p = ctx.exprs[1].p end
  local vars = p and P.vars(p)
  if not vars or #vars ~= 1 or P.degree(p, vars[1]) ~= 2 then return nil end
  local v = vars[1]
  local o = { a = tostring(P.coef(p, { [v] = 2 })), b = tostring(P.coef(p, { [v] = 1 })), c = tostring(P.coef(p, {})) }
  if q then o.s = SIGN[q.ops[1]] end
  return o
end

-- Top and bottom of a fraction typed as one expression.
function M.over(k1, k2)
  return function(ctx)
    local e = ctx.exprs[1] or ctx.aexprs[1]
    local a = e and e.ast
    local function bare(x) while x[1] == "paren" do x = x[2] end return x end
    a = a and bare(a)
    if not a or a[1] ~= "div" then return nil end
    return { [k1] = P.astText(bare(a[2])), [k2] = P.astText(bare(a[3])) }
  end
end

-- Function bodies: f(x)=... in order, or a bare expression.
function M.fns(keys)
  return function(ctx)
    local o
    for i, k in ipairs(keys) do
      local n = ctx.fnames and ctx.fnames[i]
      local t = n and ctx.funcs[n].text or (i == 1 and M.pieces(ctx)[1])
      if t then o = o or {}; o[k] = clean(t) end
    end
    return o
  end
end
function M.at(ctx) return ctx.evalAt and { x = tostring(ctx.evalAt[2]) } end
function M.range(ctx) return ctx.range and { a = tostring(ctx.range[1]), b = tostring(ctx.range[2]) } end

-- Forms with a "type it all here" line: fillable and more than one box.
function M.smart(s) return s.form and s.form.fill and #s.form.fields > 1 end

-- Field values for solver s from a read problem, or nil when nothing fits.
function M.fill(s, ctx)
  if not (s.form and s.form.fill) then return nil end
  local ok, v = pcall(s.form.fill, ctx)
  if ok and type(v) == "table" and next(v) then return v end
end

return M
