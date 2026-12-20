-- Graph an absolute value, exponential or rational function: key features, a table of values and a picture.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local G = "Functions"

local APPROX, PM = "\226\137\136", "\194\177"

-- A float as text: a small fraction when it is one, else rounded.
local function txt(v)
  if v ~= v then return "undefined" end
  local r = math.floor(v + 0.5)
  if math.abs(v - r) < 1e-9 then return string.format("%d", r) end
  if not F.places then
    for d = 2, 24 do
      local n = v * d
      if math.abs(n - math.floor(n + 0.5)) < 1e-9 then return string.format("%d/%d", math.floor(n + 0.5), d) end
    end
  end
  return F.round(v, "%.4g")
end
local function pt(x, y) return "(" .. txt(x) .. ", " .. txt(y) .. ")" end

-- The one function in the problem: f(x)=..., y=..., or a bare expression. Returns ast, var, text.
local function fnOf(ctx)
  local ast
  if ctx.fnames and #ctx.fnames == 1 then
    ast = ctx.funcs[ctx.fnames[1]].ast
  elseif #ctx.aeqs == 1 and #ctx.eqs == 0 and #ctx.exprs == 0 and #ctx.aexprs == 0 then
    local e = ctx.aeqs[1]
    if e.la[1] == "var" and e.la[2] == "y" then ast = e.ra end
  elseif #ctx.eqs + #ctx.aeqs == 0 and #ctx.exprs + #ctx.aexprs == 1 then
    ast = (ctx.aexprs[1] or ctx.exprs[1]).ast
  end
  if not ast then return nil end
  local vars = P.astVars(ast)
  if #vars ~= 1 or vars[1] == "y" then return nil end
  return ast, vars[1], P.astText(ast)
end

local function find(e, v, pred)
  if pred(e) then return e end
  for i = 2, #e do
    if type(e[i]) == "table" and e[i][1] then
      local r = find(e[i], v, pred)
      if r then return r end
    end
  end
end
local function hasVar(e, v)
  for _, n in ipairs(P.astVars(e)) do if n == v then return true end end
  return false
end

local function kindOf(ast, v)
  local a = find(ast, v, function(e) return e[1] == "abs" and hasVar(e[2], v) end)
  local x = find(ast, v, function(e) return e[1] == "pow" and hasVar(e[3], v) and not hasVar(e[2], v) end)
  local r = find(ast, v, function(e) return e[1] == "div" and hasVar(e[3], v) end)
  local n = (a and 1 or 0) + (x and 1 or 0) + (r and 1 or 0)
  if n ~= 1 then return nil end
  return a and "abs" or (x and "exp" or "rat"), a or x or r
end

-- Real roots (exact for linear factors) of a one-variable polynomial.
local function rootsOf(p, v)
  if P.degree(p, v) < 1 then return {} end
  local g, list = C.factorPoly(p)
  list = { unpack(list) }
  if P.degree(g, v) >= 1 then list[#list + 1] = g end -- the GCF can hold x itself
  local out = {}
  local function add(x, f)
    for _, o in ipairs(out) do if math.abs(o.x - x) < 1e-9 then return end end
    out[#out + 1] = { x = x, f = f }
  end
  for _, f in ipairs(list) do
    local d = P.degree(f, v)
    local c1, c0 = P.coef(f, { [v] = 1 }), P.coef(f, {})
    if d == 1 then add(F.num(-c0 / c1), -c0 / c1)
    elseif d == 2 then
      local a, b, c = F.num(P.coef(f, { [v] = 2 })), F.num(c1), F.num(c0)
      local disc = b * b - 4 * a * c
      if disc >= 0 then add((-b - math.sqrt(disc)) / (2 * a)); add((-b + math.sqrt(disc)) / (2 * a)) end
    end
  end
  table.sort(out, function(a, b) return a.x < b.x end)
  return out
end

local function tableStep(st, v, ast, xs, skip)
  local rows = {}
  for i, x in ipairs(xs) do
    local y = skip and skip(x)
    if y == nil then
      local ok, val = pcall(P.evalAst, ast, { [v] = x })
      y = ok and val == val and math.abs(val) < 1e9 and txt(val) or "undefined"
    end
    rows[i] = { txt(x), y }
  end
  C.step(st, "Table of values", "", "Pick x values, put each in, write the y.").grid = { head = { v, "y" }, rows = rows, rules = { [0] = true } }
end
local function around(c, n)
  local xs, base = {}, math.floor(c + 0.5)
  for i = -n, n do xs[#xs + 1] = base + i end
  return xs
end

-- Window with the key x values, and the y values of the curve between (not near asymptotes).
local function autoWin(val, keys, vas, clamp, extraY)
  local lo, hi = 0, 0
  for _, k in ipairs(keys) do lo, hi = math.min(lo, k), math.max(hi, k) end
  lo, hi = lo - 3, hi + 3
  if hi - lo < 8 then local m = (lo + hi) / 2; lo, hi = m - 4, m + 4 end
  local ys = { 0 }
  for _, y in ipairs(extraY) do ys[#ys + 1] = y end
  for i = 0, 80 do
    local x = lo + (hi - lo) * i / 80
    local near = false
    for _, a in ipairs(vas) do if math.abs(x - a) < (hi - lo) * 0.03 then near = true end end
    local y = not near and val(x)
    if y and math.abs(y) <= clamp then ys[#ys + 1] = y end
  end
  local ymin, ymax = math.min(unpack(ys)), math.max(unpack(ys))
  local pad = math.max(1, (ymax - ymin) * 0.15)
  return { xmin = lo, xmax = hi, ymin = ymin - pad, ymax = ymax + pad }
end

---------------------------------------------------------------- absolute value
local function absSteps(st, ast, v, node, val)
  local ok, inner = pcall(P.fromAst, node[2])
  if not ok or P.degree(inner, v) ~= 1 then return nil end
  local b, c = P.coef(inner, { [v] = 1 }), P.coef(inner, {})
  local hF = -c / b
  local h = F.num(hF)
  local k, r1 = val(h), val(h + 1)
  if not (k and r1) then return nil end
  local s = r1 - k
  for _, d in ipairs({ -1, 2, -2 }) do
    local y = val(h + d)
    if not y or math.abs((y - k) - s * math.abs(d)) > 1e-7 * (1 + math.abs(y)) then return nil end
  end
  if math.abs(s) < 1e-9 then return nil end
  C.sec(st, "Key features")
  C.step(st, "Parent graph", "y = |" .. v .. "|", "A V shape with its corner at (0, 0).")
  C.step(st, "Corner: inside = 0", fmt.poly(inner) .. " = 0", "The V turns where the inside of | | is 0.")
  C.step(st, "Solve", v .. " = " .. tostring(hF), "That is the x of the corner.")
  C.step(st, "Corner y", "y = " .. P.astText(C.subAst(ast, v, hF)) .. " = " .. txt(k), "Put " .. tostring(hF) .. " in for " .. v .. ".")
  C.step(st, "Vertex", pt(h, k), (s > 0 and "It opens up, so this is the lowest point." or "It opens down, so this is the highest point.")).key = true
  C.step(st, "Slopes", "right: " .. txt(s) .. ",  left: " .. txt(-s), "Each arm of the V is a straight line. The two slopes are opposite.")
  local pts, y0 = { { h, k } }, val(0)
  C.step(st, "y-intercept", "f(0) = " .. txt(y0), "Put " .. v .. " = 0.")
  pts[#pts + 1] = { 0, y0 }
  local t = -k / s
  local xi
  if t < -1e-9 then xi = "none"
  elseif t < 1e-9 then xi = v .. " = " .. txt(h); pts[#pts + 1] = { h, 0 }
  else
    xi = v .. " = " .. txt(h - t) .. " or " .. txt(h + t)
    pts[#pts + 1] = { h - t, 0 }; pts[#pts + 1] = { h + t, 0 }
  end
  C.step(st, "x-intercepts", xi, t < -1e-9 and "The V never reaches y = 0." or "Where the V crosses y = 0: the arms are " .. txt(math.abs(t)) .. " from the corner.")
  tableStep(st, v, ast, around(h, 3))
  return { answer = "Vertex " .. pt(h, k) .. (s > 0 and ", opens up" or ", opens down"), points = pts }
end

---------------------------------------------------------------- exponential
local function expSteps(st, ast, v, node, val)
  local okb, b = pcall(P.evalAst, node[2], {})
  local oke, E = pcall(P.fromAst, node[3])
  if not (okb and oke) or b ~= b or b <= 0 or math.abs(b - 1) < 1e-12 or P.degree(E, v) ~= 1 then return nil end
  local cc, dd = F.num(P.coef(E, { [v] = 1 })), F.num(P.coef(E, {}))
  local g = function(x) return b ^ (cc * x + dd) end
  local x0 = (((b > 1) == (cc > 0)) and -1 or 1) * 60 / (math.abs(cc) * math.abs(math.log(b)))
  local k, y0 = val(x0), val(0)
  if not (k and y0) then return nil end
  k = math.floor(k * 1e9 + 0.5) / 1e9 -- the far-out value is k plus a tiny rest
  local a = (y0 - k) / g(0)
  if math.abs(a) < 1e-12 then return nil end
  for _, x in ipairs({ 1, -1, 2, -2 }) do
    local y = val(x)
    if not y or math.abs(y - (a * g(x) + k)) > 1e-7 * (1 + math.abs(y)) then return nil end
  end
  C.sec(st, "Key features")
  C.step(st, "Parent graph", "y = " .. (txt(b):find("/") and ("(" .. txt(b) .. ")") or txt(b)) .. "^" .. v, (b > 1 and "Growth: it rises as x gets bigger." or "Decay: it falls as x gets bigger.") .. " It passes through (0, 1).")
  C.step(st, "Horizontal asymptote", "y = " .. txt(k), "The power gets close to 0 but never reaches it, so the curve gets close to y = " .. txt(k) .. " and never touches it.").key = true
  C.step(st, "y-intercept", "f(0) = " .. txt(y0), "Put " .. v .. " = 0.")
  local pts = { { 0, y0 } }
  local t = -k / a
  local xi
  if t > 0 then
    local x = (math.log(t) / math.log(b) - dd) / cc
    pts[#pts + 1] = { x, 0 }
    local sh = dd < 0 and (" + " .. txt(-dd)) or (dd > 0 and (" - " .. txt(dd)) or "")
    local lg = "ln(" .. txt(t) .. ")/ln(" .. txt(b) .. ")"
    if sh ~= "" or cc ~= 1 then lg = "(" .. lg .. sh .. ")" end
    C.step(st, "x-intercept", v .. " = " .. lg .. (cc ~= 1 and ("/" .. txt(cc)) or "") .. " " .. APPROX .. " " .. txt(x),
      "Set y = 0: the power part must equal " .. txt(t) .. ". Use ln to get the exponent.")
    xi = ", x-intercept " .. txt(x)
  else
    C.step(st, "x-intercept", "none", "The power part is always above 0, so y never reaches 0.")
  end
  C.step(st, "Direction", (a * math.log(b) * cc > 0) and "rising" or "falling", "Left to right the curve goes " .. ((a * math.log(b) * cc > 0) and "up" or "down") .. ".")
  tableStep(st, v, ast, around(0, 3))
  return { answer = "Horizontal asymptote y = " .. txt(k) .. ", y-intercept " .. pt(0, y0) .. (xi or ""), points = pts, h = { k },
    win = autoWin(val, { 0, pts[2] and pts[2][1] or 0 }, {}, 30 + math.abs(k) + math.abs(y0), { k }) }
end

---------------------------------------------------------------- rational
local function ftext(p)
  if P.nterms(p) == 1 or #P.vars(p) == 0 then return fmt.poly(p) end
  local g, list = C.factorPoly(p)
  return C.factorText(g, list)
end
local function over(n, d)
  local function grp(t) return (t:match("^[%w%^]+$") or t:match("^%b()$")) and t or ("(" .. t .. ")") end
  if d == "1" then return n end
  return grp(n) .. "/" .. grp(d)
end

local function ratSteps(st, ast, v, node, val)
  local ok, raw = pcall(C.ratRaw, ast, v)
  if not ok or P.isZero(raw.d) or P.degree(raw.d, v) < 1 then return nil end
  local red = C.ratReduce(raw, v)
  local top = ast
  while top[1] == "paren" do top = top[2] end
  C.sec(st, "Key features")
  if top[1] ~= "div" then C.step(st, "One fraction", "y = " .. over(fmt.poly(raw.n), fmt.poly(raw.d)), "Put everything over a common bottom.") end
  C.step(st, "Factor top and bottom", "y = " .. over(ftext(raw.n), ftext(raw.d)), "Factoring shows what cancels and where the bottom is 0.")
  local pts, vas, holes, keys = {}, {}, {}, {}
  local function atRed(x) return P.evalAt(red.n, { [v] = x }), P.evalAt(red.d, { [v] = x }) end
  for _, r in ipairs(rootsOf(raw.d, v)) do
    local n, d = atRed(r.x)
    if math.abs(d) > 1e-9 then
      holes[#holes + 1] = { r.x, n / d }
      C.step(st, "Hole", "x = " .. txt(r.x), "The same factor is on the top and the bottom. It cancels, so there is a hole (open circle) at " .. pt(r.x, n / d) .. ".").key = true
    end
  end
  for _, r in ipairs(rootsOf(red.d, v)) do
    vas[#vas + 1] = r.x
    C.step(st, "Vertical asymptote", "x = " .. txt(r.x), "The bottom is 0 here and the top is not, so the curve shoots up or down next to this line.").key = true
  end
  if #vas == 0 and #holes == 0 then C.step(st, "Vertical asymptote", "none", "The bottom is never 0.") end
  local dN, dD = P.degree(red.n, v), P.degree(red.d, v)
  local hs, slant
  if dD >= 1 then
    if dN < dD then
      hs = 0
      C.step(st, "Horizontal asymptote", "y = 0", "The bottom has the higher degree (" .. dD .. " > " .. dN .. "), so y gets close to 0 far out.").key = true
    elseif dN == dD then
      hs = F.num(P.lead(red.n).c / P.lead(red.d).c)
      C.step(st, "Horizontal asymptote", "y = " .. txt(hs), "Same degree (" .. dN .. "), so y gets close to the ratio of the leading numbers.").key = true
    elseif dN == dD + 1 then
      local q = P.divmod(red.n, red.d, v)
      local qa, qb = F.num(P.coef(q, { [v] = 1 })), F.num(P.coef(q, {}))
      slant = { qa, qb }
      C.step(st, "Slant asymptote", "y = " .. fmt.poly(q), "The top is one degree higher. Long division gives this line; y gets close to it far out.").key = true
    else
      C.step(st, "End behavior", "no asymptote", "The top has a much higher degree, so y grows without limit.")
    end
  end
  local d0 = P.evalAt(red.d, { [v] = 0 })
  local y0 = math.abs(d0) > 1e-9 and P.evalAt(red.n, { [v] = 0 }) / d0 or nil
  if y0 then
    C.step(st, "y-intercept", "f(0) = " .. txt(y0), "Put " .. v .. " = 0.")
    pts[#pts + 1] = { 0, y0 }
  else
    C.step(st, "y-intercept", "none", "x = 0 is not allowed.")
  end
  local xr = rootsOf(red.n, v)
  local xt = {}
  for i, r in ipairs(xr) do xt[i] = txt(r.x); pts[#pts + 1] = { r.x, 0 } end
  C.step(st, "x-intercepts", #xr > 0 and (v .. " = " .. table.concat(xt, " or ")) or "none",
    #xr > 0 and "The top is 0 (and the bottom is not)." or "The top is never 0 where the curve exists.")
  for _, p in ipairs(pts) do keys[#keys + 1] = p[1] end
  for _, a in ipairs(vas) do keys[#keys + 1] = a end
  for _, p in ipairs(holes) do keys[#keys + 1] = p[1] end
  local c = 0
  for _, k in ipairs(keys) do c = c + k end
  tableStep(st, v, ast, around(#keys > 0 and c / #keys or 0, 3), function(x)
    for _, a in ipairs(vas) do if math.abs(x - a) < 1e-9 then return "asymptote" end end
    for _, p in ipairs(holes) do if math.abs(x - p[1]) < 1e-9 then return "hole" end end
  end)
  local parts = {}
  for _, a in ipairs(vas) do parts[#parts + 1] = "x = " .. txt(a) end
  local ans = #parts > 0 and ("Vertical asymptote " .. table.concat(parts, ", ")) or "No vertical asymptote"
  if hs then ans = ans .. "; horizontal y = " .. txt(hs) elseif slant then ans = ans .. "; slant y = " .. fmt.poly(P.divmod(red.n, red.d, v)) end
  for _, hp in ipairs(holes) do ans = ans .. "; hole " .. pt(hp[1], hp[2]) end
  local extra = {}
  if hs then extra[1] = hs end
  return { answer = ans, points = pts, v = vas, h = hs and { hs } or nil, holes = holes, slant = slant,
    win = autoWin(val, keys, vas, 20, extra) }
end

C.add {
  id = "graphFn", verbs = { "Graph" }, group = G, name = "Graph |x|, exponential, rational", example = "graph y=|x-2|+1",
  form = { fill = function(ctx) local _, _, t = fnOf(ctx); return t and { f = t } end,
    fields = { { k = "f", label = "y =", kind = "expr", hint = "like |x-2|+1, 2^x, 1/(x-2)" } },
    build = function(v) return "graph y=" .. v.f end },
  formula = { "Absolute value: y = a|x - h| + k, corner (h, k)", "Exponential: y = a*b^x + k, asymptote y = k", "Rational: bottom = 0 gives a vertical asymptote",
    "Top degree < bottom: y = 0. Same degree: ratio of leading numbers" },
  teach = { spot = "You are asked to graph a function with | |, a letter in an exponent, or a letter in a bottom.",
    plan = { "Find the special feature: the corner, or the asymptotes.", "Find the intercepts.", "Make a table of values near the feature.", "Plot and draw the curve (it never crosses an asymptote)." },
    warn = { "Asymptotes are guide lines: the curve gets close but does not touch them.", "A hole is an open circle where a factor cancelled." } },
  detect = function(ctx)
    local ast, v = fnOf(ctx)
    if not ast then return nil end
    local k = kindOf(ast, v)
    if not k then return nil end
    return ctx.hints.graph and 120 or ((#ctx.aeqs == 1 or ctx.fnames) and 50 or nil)
  end,
  solve = function(ctx)
    local ast, v = fnOf(ctx)
    local kind, node = kindOf(ast, v)
    local function val(x)
      local ok, y = pcall(P.evalAst, ast, { [v] = x })
      if ok and y == y and math.abs(y) < 1e12 then return y end
    end
    local st = C.steps()
    local info
    local fn = kind == "abs" and absSteps or (kind == "exp" and expSteps or ratSteps)
    local ok, r = pcall(fn, st, ast, v, node, val)
    if ok and r then info = r else
      st = C.steps()
      tableStep(st, v, ast, around(0, 3))
      info = { answer = "See the graph", points = {} }
    end
    local res = C.one("Graph of y = " .. P.astText(ast), nil, info.answer, st)
    res.graph = { curves = { { f = function(x) return val(x) or 0 / 0 end } }, points = info.points, win = info.win,
      asym = { v = info.v, h = info.h }, holes = info.holes }
    if info.slant then res.graph.curves[2] = { f = function(x) return info.slant[1] * x + info.slant[2] end, dash = true } end
    return res
  end,
}

return true
