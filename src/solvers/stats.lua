-- Stats: linear regression (least squares line y = mx + b) with r and predictions.
local F = req("frac")
local C = req("core")
local I = req("input")
local G = "Statistics"

local SIGMA = "\206\163"
local MAXROWS = 50

-- A number as text: whole numbers plain, others rounded by the decimal-places setting.
local function nf(v)
  if math.abs(v - math.floor(v + 0.5)) < 1e-9 and math.abs(v) < 1e15 then return string.format("%d", math.floor(v + 0.5)) end
  return F.round(v, "%.5g")
end
local function pn(v) local s = nf(v); return s:sub(1, 1) == "-" and ("(" .. s .. ")") or s end

-- "1,2;2,4" -> "(1,2) (2,4)"; blank rows are skipped.
local CELL = "^%-?[%d%.]*/?[%d%.]*$"
local function pointsText(rows)
  local out, n, rn = {}, 0, 0
  for row in (rows or ""):gmatch("[^;]+") do
    rn = rn + 1
    local a, b = row:match("^([^,]*),([^,]*)$")
    a, b = a or "", b or ""
    if a ~= "" or b ~= "" then
      if a == "" or b == "" then error("Row " .. rn .. " needs both x and y", 0) end
      if not (a:match(CELL) and b:match(CELL) and a:match("%d") and b:match("%d")) then error("Row " .. rn .. ": can't read " .. a .. ", " .. b, 0) end
      n = n + 1
      out[n] = "(" .. a .. "," .. b .. ")"
    end
  end
  if n < 2 then error("Enter at least 2 points", 0) end
  return table.concat(out, " ")
end

local function numList(s, what)
  local out = {}
  for tok in (s or ""):gmatch("%S+") do
    local ok, v = pcall(I.num, tok)
    if not ok or not tok:match("%d") then error(what .. ": can't read '" .. tok .. "'", 0) end
    out[#out + 1] = F.num(v)
  end
  return out
end

local function wantsReg(ctx)
  local r = ctx.raw:lower()
  return r:find("reg%f[%A]") or r:find("regression") or r:find("best fit")
end

-- Curve type named in the text, or nil for a straight line.
local function kindOf(r)
  if r:find("quad") then return "quad" end
  if r:find("exp") then return "exp" end
  if r:find("pow") then return "pow" end
  if r:find("log") or r:find("%f[%a]ln") then return "log" end
end

local function fitNote(r)
  if not r then return "All the y values are the same, so the line is flat and r is not defined." end
  local a = math.abs(r)
  local dir = r > 0 and "positive" or "negative"
  if a >= 1 - 1e-9 then return "r = " .. (r > 0 and "1" or "-1") .. ": a perfect " .. dir .. " fit. Every point is on the line." end
  local w = a >= 0.7 and "strong" or (a >= 0.4 and "moderate" or "weak")
  return "A " .. w .. " " .. dir .. " fit" .. (a < 0.4 and ": the points are scattered around the line." or ".")
end

-- Equation text for rounded m and b.
local function eqText(m, b, xn, yn)
  xn, yn = xn or "x", yn or "y"
  local ms, bs = F.round(m, "%.4g"), F.round(b, "%.4g")
  local mp = ms == "0" and "" or (ms == "1" and xn or (ms == "-1" and ("-" .. xn) or (ms .. xn)))
  if mp == "" then return yn .. " = " .. bs end
  if bs == "0" then return yn .. " = " .. mp end
  return yn .. " = " .. mp .. (bs:sub(1, 1) == "-" and (" - " .. bs:sub(2)) or (" + " .. bs))
end

local function sumText(list)
  if #list > 5 then return nil end
  local t = {}
  for i, v in ipairs(list) do t[i] = pn(v) end
  return "(" .. table.concat(t, " + ") .. ")"
end

local function fitXY(xs, ys, what)
  local d = { n = #xs, xs = xs, ys = ys, sx = 0, sy = 0, sxy = 0, sxx = 0, syy = 0 }
  for i = 1, d.n do
    local x, y = xs[i], ys[i]
    d.sx, d.sy, d.sxy, d.sxx, d.syy = d.sx + x, d.sy + y, d.sxy + x * y, d.sxx + x * x, d.syy + y * y
  end
  local n = d.n
  d.top = n * d.sxy - d.sx * d.sy
  d.bx = n * d.sxx - d.sx * d.sx
  d.by = n * d.syy - d.sy * d.sy
  d.mx, d.my = d.sx / n, d.sy / n
  if d.bx < 1e-12 * math.max(1, math.abs(n * d.sxx)) then error("All the x values are the same, so no " .. (what or "line y = mx + b") .. " fits. Use different x values.", 0) end
  d.m = d.top / d.bx
  d.b = d.my - d.m * d.mx
  if d.by > 1e-12 * math.max(1, math.abs(n * d.syy)) then d.r = d.top / math.sqrt(d.bx * d.by) end
  return d
end

local function fit(pts)
  local xs, ys = {}, {}
  for i, p in ipairs(pts) do xs[i], ys[i] = F.num(p.x), F.num(p.y) end
  return fitXY(xs, ys)
end

local function formulaSteps(st, d)
  C.step(st, "Slope formula", "m = (n*" .. SIGMA .. "xy - " .. SIGMA .. "x*" .. SIGMA .. "y)/(n*" .. SIGMA .. "x^2 - (" .. SIGMA .. "x)^2)",
    "The slope that fits the points best (least squares).")
  C.step(st, "Intercept formula", "b = mean y - m*mean x", "The best line always goes through (mean x, mean y).")
  C.step(st, "Correlation formula", "r = (n*" .. SIGMA .. "xy - " .. SIGMA .. "x*" .. SIGMA .. "y)/" .. "\226\136\154" .. "((n*" .. SIGMA .. "x^2 - (" .. SIGMA .. "x)^2)(n*" .. SIGMA .. "y^2 - (" .. SIGMA .. "y)^2))",
    "r says how close the points are to a line.")
  local _ = d
end

local function mainSteps(st, d, sums, nm)
  nm = nm or { x = "x", y = "y" }
  local n = d.n
  if sums then
    C.sec(st, "Sums")
    local rows = {}
    for i = 1, n do
      local x, y = d.xs[i], d.ys[i]
      rows[i] = { nf(x), nf(y), nf(x * y), nf(x * x), nf(y * y) }
    end
    rows[n + 1] = { nf(d.sx), nf(d.sy), nf(d.sxy), nf(d.sxx), nf(d.syy) }
    C.step(st, "Fill the table. The last row is the sums (" .. SIGMA .. ").", "").grid = {
      head = { nm.x, nm.y, nm.x .. nm.y, nm.x .. "^2", nm.y .. "^2" }, rows = rows, rules = { [0] = true, [n] = true } }
    C.sec(st, "Formulas")
    formulaSteps(st, d)
    C.sec(st, "Numbers")
  end
  C.step(st, "Count", "n = " .. n, "n is the number of points.")
  local sx, sy = sumText(d.xs), sumText(d.ys)
  C.step(st, "Mean of " .. nm.x, "mean " .. nm.x .. " = " .. (sx and (sx .. "/" .. n .. " = ") or "") .. nf(d.sx) .. "/" .. n .. " = " .. nf(d.mx),
    "Add the " .. nm.x .. " values, then divide by n.")
  C.step(st, "Mean of " .. nm.y, "mean " .. nm.y .. " = " .. (sy and (sy .. "/" .. n .. " = ") or "") .. nf(d.sy) .. "/" .. n .. " = " .. nf(d.my),
    "Add the " .. nm.y .. " values, then divide by n.")
  C.step(st, "Slope m", "m = (" .. n .. "*" .. nf(d.sxy) .. " - " .. pn(d.sx) .. "*" .. pn(d.sy) .. ")/(" .. n .. "*" .. nf(d.sxx) .. " - " .. pn(d.sx) .. "^2) = " .. nf(d.top) .. "/" .. nf(d.bx) .. " = " .. nf(d.m),
    sums and "Use the sums from the table." or "Use the sums of x, y, xy and x^2 (see Sums table).").key = true
  C.step(st, "Intercept b", "b = " .. nf(d.my) .. " - " .. pn(d.m) .. "*" .. pn(d.mx) .. " = " .. nf(d.b),
    "Put the means and m into b = mean " .. nm.y .. " - m*mean " .. nm.x .. ".").key = true
  C.step(st, "Line", eqText(d.m, d.b, nm.x, nm.y), "Put m and b into " .. nm.y .. " = m" .. nm.x .. " + b.").key = true
  if d.r then
    C.step(st, "Correlation r", "r = " .. nf(d.top) .. "/" .. "\226\136\154" .. "(" .. nf(d.bx) .. "*" .. nf(d.by) .. ") = " .. F.round(d.r, "%.4g"),
      "Same top as m. The bottom uses the x spread and the y spread.").key = true
    C.step(st, "r squared", "r^2 = " .. F.round(d.r * d.r, "%.4g"), "Square r. It is the share of y explained by the line.")
  else
    C.step(st, "Correlation r", "r = undefined", "All the y values are the same, so the bottom of r is 0.").check = "bad"
  end
end

-- A fitted model: { eq = text, f = fn(x) -> y|nil, inv = fn(y) -> xs, math, why, lo, hi = x range of the data }.
local function residualSteps(st, d, mod)
  local rows = {}
  for i = 1, d.n do
    local p = mod.f(d.ox[i])
    rows[i] = { nf(d.ox[i]), nf(d.oy[i]), nf(p), nf(d.oy[i] - p) }
  end
  C.step(st, "Model", mod.eq, "This is the best-fit curve.")
  C.step(st, "Residual = y - predicted y. Above the curve is positive.", "").grid = {
    head = { "x", "y", "pred y", "residual" }, rows = rows, rules = { [0] = true } }
end

local function predictions(st, mod, pxs, pys)
  local ans = {}
  if #pxs > 0 then
    local rows, far = {}, false
    for i, x in ipairs(pxs) do
      local y = mod.f(x)
      rows[i] = { nf(x), y and nf(y) or "none" }
      ans[#ans + 1] = y and ("y(" .. nf(x) .. ") = " .. nf(y)) or ("y(" .. nf(x) .. "): no answer")
      if x < mod.lo or x > mod.hi then far = true end
    end
    C.step(st, "Predict y", mod.eq, "Put each x into the model.")
    C.step(st, "Predicted y", "", far and "Some x are outside your data, so those are only a guess." or nil).grid = {
      head = { "x", "y" }, rows = rows, rules = { [0] = true } }
  end
  for _, y in ipairs(pys) do
    local xs, m, why = mod.inv(y)
    if not xs or #xs == 0 then
      C.step(st, "Find x at y = " .. nf(y), m, why).check = "bad"
      ans[#ans + 1] = "x: no answer (" .. m .. ")"
    else
      C.step(st, "Find x at y = " .. nf(y), m, why).key = true
      local t = {}
      for i, x in ipairs(xs) do t[i] = nf(x) end
      ans[#ans + 1] = "x(" .. nf(y) .. ") = " .. table.concat(t, " or ")
    end
  end
  return ans
end

local function lineModel(d)
  local mod = { eq = eqText(d.m, d.b), lo = math.min(unpack(d.xs)), hi = math.max(unpack(d.xs)) }
  mod.f = function(x) return d.m * x + d.b end
  mod.inv = function(y)
    if math.abs(d.m) < 1e-12 then return nil, "m = 0", "The line is flat, so one y does not give one x. Can't find x." end
    local x = (y - d.b) / d.m
    return { x }, "x = (" .. nf(y) .. " - " .. pn(d.b) .. ")/" .. pn(d.m) .. " = " .. nf(x), "Solve y = mx + b for x: x = (y - b)/m."
  end
  d.ox, d.oy = d.xs, d.ys
  return mod
end

local function curveGraph(d, mod)
  local g = { points = {}, curves = { { f = function(x) return mod.f(x) or 0 / 0 end } } }
  for i = 1, d.n do g.points[i] = { d.ox[i], d.oy[i], d.n > 4 and "" or nil } end -- labels only when there are few points
  return g
end

-- Shared by every regression: variants, predictions, graph.
local function finish(ctx, title, d, mod, short, sums, r, note)
  local pxs = numList(r:match("predict(.-)%f[%a]find") or r:match("predict(.*)$"), "Predict y at x")
  local pys = numList(r:match("find(.*)$"), "Find x at y")
  local resid = C.steps()
  residualSteps(resid, d, mod)
  local vs = { { label = d.label or "Short", answer = mod.eq, steps = short } }
  if sums then vs[2] = { label = "Sums table", answer = mod.eq, steps = sums } end
  vs[#vs + 1] = { label = "Residuals", answer = mod.eq, steps = resid }
  local res = { title = title, variants = vs, graph = curveGraph(d, mod), note = note,
    key = d.rk or (d.r and ("r = " .. F.round(d.r, "%.4g") .. ",  r^2 = " .. F.round(d.r * d.r, "%.4g")) or "r = undefined") }
  if #pxs + #pys > 0 then
    local pst = C.steps()
    local ans = predictions(pst, mod, pxs, pys)
    vs[#vs + 1] = { label = "Predictions", answer = mod.eq .. "; " .. table.concat(ans, ", "), steps = pst }
    res.default = #vs
  end
  return res
end

local function regForm(cmd)
  return {
    grid = true,
    fields = {
      { k = "rows", label = "Points", kind = "grid", optional = true },
      { k = "px", label = "Predict y at x", kind = "expr", optional = true, hint = "x values, like 4 6" },
      { k = "py", label = "Find x at y", kind = "expr", optional = true, hint = "y values, like 10" },
    },
    build = function(v)
      local t = cmd .. " " .. pointsText(v.rows)
      if v.px and v.px:find("%S") then t = t .. " predict " .. v.px end
      if v.py and v.py:find("%S") then t = t .. " find " .. v.py end
      return t
    end,
  }
end

C.add {
  id = "linreg", verbs = { "Find", "Write", "Graph", "Evaluate" }, group = G, name = "Linear regression (best-fit line)", example = "reg (1,2) (2,4) (3,7)",
  form = regForm("reg"),
  formula = { "Slope: m = (n" .. SIGMA .. "xy - " .. SIGMA .. "x" .. SIGMA .. "y)/(n" .. SIGMA .. "x^2 - (" .. SIGMA .. "x)^2)", "Intercept: b = mean y - m(mean x)",
    "r = (n" .. SIGMA .. "xy - " .. SIGMA .. "x" .. SIGMA .. "y)/\226\136\154((n" .. SIGMA .. "x^2 - (" .. SIGMA .. "x)^2)(n" .. SIGMA .. "y^2 - (" .. SIGMA .. "y)^2))",
    "Residual = y - predicted y" },
  teach = { spot = "You have a list of (x, y) data and want the line that fits it best, or a prediction from it.",
    plan = { "Find n and the means of x and y.", "Find the slope m from the sums.", "Find b so the line goes through (mean x, mean y).", "Find r to see how well the line fits." },
    warn = { "r near 1 or -1 means a good fit. r near 0 means a weak one.", "Predicting far outside your x values is only a guess." } },
  detect = function(ctx)
    if wantsReg(ctx) and not kindOf(ctx.raw:lower()) then return 120 end
    return nil
  end,
  solve = function(ctx)
    if #ctx.points < 2 then error("Enter at least 2 points", 0) end
    local d = fit(ctx.points)
    local mod = lineModel(d)
    local short, sums = C.steps(), C.steps()
    mainSteps(short, d, false)
    mainSteps(sums, d, true)
    return finish(ctx, "Linear regression", d, mod, short, sums, ctx.raw:lower(), fitNote(d.r))
  end,
}

---------------------------------------------------------------- curve regressions: exponential, power, log, quadratic
local PM, ROOT = "\194\177", "\226\136\154"

local function cf(v) return F.round(v, "%.4g") end
local function sgn(v, body) return (v < 0 and " - " or " + ") .. body end

-- Types fitted as a straight line after taking ln of x and/or y.
local TK = {
  exp = { id = "expreg", cmd = "expreg", name = "Exponential regression (y = a*b^x)", title = "Exponential regression", example = "expreg (0,2) (1,6) (2,17)",
    nm = { x = "x", y = "Y" }, cols = { "Y" }, twhy = "Taking ln turns y = a*b^x into the line Y = ln a + (ln b)x.",
    t = { "Y = ln(y)" }, need = "Every y must be above 0 for an exponential fit." },
  pow = { id = "powreg", cmd = "powreg", name = "Power regression (y = a*x^b)", title = "Power regression", example = "powreg (1,2) (2,6) (3,11)",
    nm = { x = "X", y = "Y" }, cols = { "X", "Y" }, twhy = "Taking ln of both turns y = a*x^b into the line Y = ln a + b*X.",
    t = { "X = ln(x)", "Y = ln(y)" }, need = "Every x and y must be above 0 for a power fit." },
  log = { id = "lnreg", cmd = "lnreg", name = "Log regression (y = a + b*ln x)", title = "Log regression", example = "lnreg (1,1) (2,3) (4,5) (8,6)",
    nm = { x = "X", y = "y" }, cols = { "X" }, twhy = "Taking ln of x turns y = a + b*ln x into the line y = a + b*X.",
    t = { "X = ln(x)" }, need = "Every x must be above 0 for a log fit." },
}

local function trModel(kind, d)
  local m, b0 = d.m, d.b
  local mod = { lo = math.min(unpack(d.ox)), hi = math.max(unpack(d.ox)) }
  if kind == "exp" then
    local a, base = math.exp(b0), math.exp(m)
    d.a, d.base = a, base
    mod.eq = "y = " .. (cf(a) == "1" and "" or (cf(a) .. "*")) .. cf(base) .. "^x"
    mod.f = function(x) return a * base ^ x end
    mod.inv = function(y)
      if y <= 0 then return nil, "y must be above 0", "y = a*b^x is always above 0, so no x gives that y." end
      if math.abs(m) < 1e-12 then return nil, "b = 1", "The curve is flat, so one y does not give one x. Can't find x." end
      local x = math.log(y / a) / m
      return { x }, "x = ln(" .. nf(y) .. "/" .. nf(a) .. ")/ln(" .. nf(base) .. ") = " .. nf(x), "Solve y = a*b^x for x: x = ln(y/a)/ln(b)."
    end
  elseif kind == "pow" then
    local a = math.exp(b0)
    d.a = a
    mod.eq = "y = " .. (cf(a) == "1" and "" or (cf(a) .. "*")) .. "x^" .. pn(m):gsub("^%((.*)%)$", "(%1)")
    mod.f = function(x) if x > 0 then return a * x ^ m end end
    mod.inv = function(y)
      if y <= 0 then return nil, "y must be above 0", "y = a*x^b is above 0 for x above 0, so no x gives that y." end
      if math.abs(m) < 1e-12 then return nil, "b = 0", "The curve is flat, so one y does not give one x. Can't find x." end
      local x = (y / a) ^ (1 / m)
      return { x }, "x = (" .. nf(y) .. "/" .. nf(a) .. ")^(1/" .. pn(m) .. ") = " .. nf(x), "Solve y = a*x^b for x: x = (y/a)^(1/b)."
    end
  else
    mod.eq = "y = " .. cf(b0) .. sgn(m, (cf(math.abs(m)) == "1" and "" or (cf(math.abs(m)) .. "*")) .. "ln(x)")
    mod.f = function(x) if x > 0 then return b0 + m * math.log(x) end end
    mod.inv = function(y)
      if math.abs(m) < 1e-12 then return nil, "b = 0", "The curve is flat, so one y does not give one x. Can't find x." end
      local x = math.exp((y - b0) / m)
      return { x }, "x = e^((" .. nf(y) .. " - " .. pn(b0) .. ")/" .. pn(m) .. ") = " .. nf(x), "Solve y = a + b*ln x for x: x = e^((y - a)/b)."
    end
  end
  return mod
end

local function trSteps(kind, K, d, sums)
  local st = C.steps()
  local nm = K.nm
  C.sec(st, "Straighten the data")
  for i, t in ipairs(K.t) do C.step(st, i == 1 and "Take ln" or "Take ln of x too", t, i == 1 and K.twhy or nil) end
  local head, idx, rows = { "x", "y" }, {}, {}
  for _, c in ipairs(K.cols) do head[#head + 1] = c; idx[#idx + 1] = c == "X" and "xs" or "ys" end
  for i = 1, d.n do
    rows[i] = { nf(d.ox[i]), nf(d.oy[i]) }
    for _, k in ipairs(idx) do rows[i][#rows[i] + 1] = nf(d[k][i]) end
  end
  C.step(st, "Table of the new values", "").grid = { head = head, rows = rows, rules = { [0] = true } }
  if not sums then C.sec(st, "Line of best fit") end
  mainSteps(st, d, sums, nm)
  C.sec(st, "Back to the curve")
  if kind == "exp" then
    C.step(st, "Find a", "a = e^" .. pn(d.b) .. " = " .. nf(d.a), "ln a is the intercept, so a = e^(intercept).")
    C.step(st, "Find b", "b = e^" .. pn(d.m) .. " = " .. nf(d.base), "ln b is the slope, so b = e^(slope).")
  elseif kind == "pow" then
    C.step(st, "Find a", "a = e^" .. pn(d.b) .. " = " .. nf(d.a), "ln a is the intercept, so a = e^(intercept).")
    C.step(st, "Find b", "b = " .. nf(d.m), "b is the slope.")
  else
    C.step(st, "Find a and b", "a = " .. nf(d.b) .. ", b = " .. nf(d.m), "a is the intercept and b is the slope.")
  end
  return st
end

local TRANS_FORMULA = {
  exp = { "y = a*b^x", "Y = ln y is a line: Y = ln a + (ln b)x", "a = e^(intercept), b = e^(slope)" },
  pow = { "y = a*x^b", "X = ln x, Y = ln y: Y = ln a + b*X", "a = e^(intercept), b = slope" },
  log = { "y = a + b*ln x", "X = ln x: y = a + b*X", "a = intercept, b = slope" },
}
local TRANS_TEACH = {
  exp = { spot = "Data that grows or shrinks by the same factor each step (doubling, decay).", plan = { "Take ln of every y.", "Fit a line to (x, ln y).", "Turn the intercept and slope back into a and b with e^." }, warn = { "Every y must be above 0.", "r is for the straightened line, not the curve." } },
  pow = { spot = "Data where y is a power of x (area, volume, y = a*x^b).", plan = { "Take ln of every x and y.", "Fit a line to (ln x, ln y).", "a = e^(intercept), b = slope." }, warn = { "Every x and y must be above 0.", "r is for the straightened line, not the curve." } },
  log = { spot = "Data that rises fast then levels off.", plan = { "Take ln of every x.", "Fit a line to (ln x, y).", "a = intercept, b = slope." }, warn = { "Every x must be above 0.", "r is for the straightened line, not the curve." } },
}

for kind, K in pairs(TK) do
  C.add {
    id = K.id, verbs = { "Find", "Write", "Graph", "Evaluate" }, group = G, name = K.name, example = K.example,
    form = regForm(K.cmd), formula = TRANS_FORMULA[kind], teach = TRANS_TEACH[kind],
    detect = function(ctx)
      local r = ctx.raw:lower()
      if wantsReg(ctx) and kindOf(r) == kind then return 130 end
    end,
    solve = function(ctx)
      if #ctx.points < 2 then error("Enter at least 2 points", 0) end
      local ox, oy, X, Y = {}, {}, {}, {}
      for i, p in ipairs(ctx.points) do
        local x, y = F.num(p.x), F.num(p.y)
        if (kind ~= "exp" and x <= 0) or (kind ~= "log" and y <= 0) then error(K.need, 0) end
        ox[i], oy[i] = x, y
        X[i] = (kind == "exp") and x or math.log(x)
        Y[i] = (kind == "log") and y or math.log(y)
      end
      local d = fitXY(X, Y, "curve")
      d.ox, d.oy = ox, oy
      local mod = trModel(kind, d)
      local short, sums = trSteps(kind, K, d, false), trSteps(kind, K, d, true)
      C.step(short, "Curve", mod.eq, "Put a and b into the model.").key = true
      return finish(ctx, K.title, d, mod, short, sums, ctx.raw:lower(),
        fitNote(d.r) .. " (r is for the straightened line.)")
    end,
  }
end

-- Quadratic: normal equations solved with Cramer's rule.
local function det3(m)
  return m[1][1] * (m[2][2] * m[3][3] - m[2][3] * m[3][2]) - m[1][2] * (m[2][1] * m[3][3] - m[2][3] * m[3][1]) + m[1][3] * (m[2][1] * m[3][2] - m[2][2] * m[3][1])
end

local function lin3(c, v)
  local t = ""
  for i = 1, 3 do
    local k = c[i]
    local body = (k == 1 and "" or nf(math.abs(k))) .. v[i]
    if i == 1 then t = (k < 0 and "-" or "") .. body else t = t .. (k < 0 and " - " or " + ") .. body end
  end
  return t
end

local function quadText(a, b, c)
  local t = {}
  for _, p in ipairs({ { a, "x^2" }, { b, "x" }, { c, "" } }) do
    local s = cf(math.abs(p[1]))
    if s ~= "0" then
      local body = (s == "1" and p[2] ~= "") and p[2] or (s .. p[2])
      t[#t + 1] = { p[1] < 0, body }
    end
  end
  if #t == 0 then return "y = 0" end
  local out = "y = " .. (t[1][1] and "-" or "") .. t[1][2]
  for i = 2, #t do out = out .. (t[i][1] and " - " or " + ") .. t[i][2] end
  return out
end

local function quadFit(xs, ys)
  local n = #xs
  local s = { x = 0, x2 = 0, x3 = 0, x4 = 0, y = 0, xy = 0, x2y = 0, yy = 0 }
  for i = 1, n do
    local x, y = xs[i], ys[i]
    s.x, s.x2, s.x3, s.x4 = s.x + x, s.x2 + x ^ 2, s.x3 + x ^ 3, s.x4 + x ^ 4
    s.y, s.xy, s.x2y, s.yy = s.y + y, s.xy + x * y, s.x2y + x * x * y, s.yy + y * y
  end
  local d = { n = n, xs = xs, ys = ys, ox = xs, oy = ys, s = s }
  d.M = { { s.x4, s.x3, s.x2 }, { s.x3, s.x2, s.x }, { s.x2, s.x, n } }
  d.rhs = { s.x2y, s.xy, s.y }
  d.D = det3(d.M)
  if math.abs(d.D) <= 1e-9 * math.max(1, math.abs(s.x4 * s.x2 * n)) then error("A parabola needs at least 3 different x values.", 0) end
  d.Dk = {}
  for k = 1, 3 do
    local m = { {}, {}, {} }
    for i = 1, 3 do for j = 1, 3 do m[i][j] = (j == k) and d.rhs[i] or d.M[i][j] end end
    d.Dk[k] = det3(m)
  end
  d.a, d.b, d.c = d.Dk[1] / d.D, d.Dk[2] / d.D, d.Dk[3] / d.D
  local my = s.y / n
  d.ssres, d.sstot = 0, s.yy - n * my * my
  for i = 1, n do d.ssres = d.ssres + (ys[i] - (d.a * xs[i] ^ 2 + d.b * xs[i] + d.c)) ^ 2 end
  if d.sstot > 1e-12 * math.max(1, s.yy) then d.r2 = 1 - d.ssres / d.sstot end
  return d
end

local function quadModel(d)
  local a, b, c = d.a, d.b, d.c
  local mod = { eq = quadText(a, b, c), lo = math.min(unpack(d.xs)), hi = math.max(unpack(d.xs)) }
  mod.f = function(x) return a * x * x + b * x + c end
  mod.inv = function(y)
    local k = c - y
    if math.abs(a) < 1e-12 then
      if math.abs(b) < 1e-12 then return nil, "a = 0 and b = 0", "The curve is flat. Can't find x." end
      local x = -k / b
      return { x }, "x = (" .. nf(y) .. " - " .. pn(c) .. ")/" .. pn(b) .. " = " .. nf(x), "The curve is a line here: x = (y - c)/b."
    end
    local disc = b * b - 4 * a * k
    if disc < -1e-12 then return nil, "b^2 - 4a(c - y) < 0", "The curve never reaches that y, so no real x works." end
    disc = math.max(disc, 0)
    local x1, x2 = (-b - math.sqrt(disc)) / (2 * a), (-b + math.sqrt(disc)) / (2 * a)
    local xs = disc == 0 and { x1 } or { math.min(x1, x2), math.max(x1, x2) }
    local t = {}
    for i, x in ipairs(xs) do t[i] = nf(x) end
    return xs, "x = (" .. nf(-b) .. " " .. PM .. " " .. ROOT .. nf(disc) .. ")/" .. nf(2 * a) .. " = " .. table.concat(t, " or "),
      "Solve ax^2 + bx + (c - y) = 0 with the quadratic formula."
  end
  return mod
end

local function quadSteps(d)
  local st, s, n = C.steps(), d.s, d.n
  C.sec(st, "Sums")
  local rows = {}
  for i = 1, n do
    local x, y = d.xs[i], d.ys[i]
    rows[i] = { nf(x), nf(y), nf(x ^ 2), nf(x ^ 3), nf(x ^ 4), nf(x * y), nf(x * x * y) }
  end
  rows[n + 1] = { nf(s.x), nf(s.y), nf(s.x2), nf(s.x3), nf(s.x4), nf(s.xy), nf(s.x2y) }
  C.step(st, "Fill the table. The last row is the sums (" .. SIGMA .. ").", "").grid = {
    head = { "x", "y", "x^2", "x^3", "x^4", "xy", "x^2y" }, rows = rows, rules = { [0] = true, [n] = true } }
  C.sec(st, "Normal equations")
  C.step(st, "Equation 1", nf(s.x2y) .. " = " .. lin3({ s.x4, s.x3, s.x2 }, { "a", "b", "c" }), "From " .. SIGMA .. "x^2y = a" .. SIGMA .. "x^4 + b" .. SIGMA .. "x^3 + c" .. SIGMA .. "x^2.")
  C.step(st, "Equation 2", nf(s.xy) .. " = " .. lin3({ s.x3, s.x2, s.x }, { "a", "b", "c" }), "From " .. SIGMA .. "xy = a" .. SIGMA .. "x^3 + b" .. SIGMA .. "x^2 + c" .. SIGMA .. "x.")
  C.step(st, "Equation 3", nf(s.y) .. " = " .. lin3({ s.x2, s.x, n }, { "a", "b", "c" }), "From " .. SIGMA .. "y = a" .. SIGMA .. "x^2 + b" .. SIGMA .. "x + cn.")
  C.sec(st, "Solve with determinants")
  C.step(st, "Find D", "D = " .. nf(d.D), "D is the determinant of the numbers in front of a, b, c.")
  for k, v in ipairs({ "a", "b", "c" }) do
    C.step(st, "Find D" .. v, "D" .. v .. " = " .. nf(d.Dk[k]), "Swap the " .. v .. " column for the left sides, then take the determinant.")
  end
  for k, v in ipairs({ "a", "b", "c" }) do
    C.step(st, "Find " .. v, v .. " = D" .. v .. "/D = " .. nf(d.Dk[k]) .. "/" .. nf(d.D) .. " = " .. nf(d[v]), "Cramer's rule: divide by D.")
  end
  C.sec(st, "Parabola")
  C.step(st, "Curve", quadText(d.a, d.b, d.c), "Put a, b and c into y = ax^2 + bx + c.").key = true
  if d.r2 then
    C.step(st, "R squared", "R^2 = 1 - " .. nf(d.ssres) .. "/" .. nf(d.sstot) .. " = " .. F.round(d.r2, "%.4g"), "R^2 is the share of y the parabola explains.").key = true
  else
    C.step(st, "R squared", "R^2 = undefined", "All the y values are the same.").check = "bad"
  end
  return st
end

C.add {
  id = "quadreg", verbs = { "Find", "Write", "Graph", "Evaluate" }, group = G, name = "Quadratic regression (parabola)", example = "quadreg (1,2) (2,5) (3,12) (4,25)",
  form = regForm("quadreg"),
  formula = { "y = ax^2 + bx + c", SIGMA .. "y = a" .. SIGMA .. "x^2 + b" .. SIGMA .. "x + cn", SIGMA .. "xy = a" .. SIGMA .. "x^3 + b" .. SIGMA .. "x^2 + c" .. SIGMA .. "x",
    SIGMA .. "x^2y = a" .. SIGMA .. "x^4 + b" .. SIGMA .. "x^3 + c" .. SIGMA .. "x^2", "R^2 = 1 - SSres/SStot" },
  teach = { spot = "Data that rises then falls (or falls then rises), and you want the best parabola.",
    plan = { "Fill a table of x, y, x^2, x^3, x^4, xy, x^2y and add each column.", "Write the 3 normal equations.", "Solve them for a, b, c (determinants).", "Use R^2 to see how well it fits." },
    warn = { "You need at least 3 different x values.", "Far outside your x values the parabola is only a guess." } },
  detect = function(ctx)
    if wantsReg(ctx) and kindOf(ctx.raw:lower()) == "quad" then return 130 end
  end,
  solve = function(ctx)
    if #ctx.points < 3 then error("Enter at least 3 points", 0) end
    local xs, ys = {}, {}
    for i, p in ipairs(ctx.points) do xs[i], ys[i] = F.num(p.x), F.num(p.y) end
    local d = quadFit(xs, ys)
    d.label = "Steps"
    local mod = quadModel(d)
    d.rk = d.r2 and ("R^2 = " .. F.round(d.r2, "%.4g")) or "R^2 = undefined"
    local note
    if not d.r2 then note = "All the y values are the same, so R^2 is not defined."
    elseif d.r2 > 1 - 1e-9 then note = "A perfect fit. Every point is on the parabola."
    else note = "A " .. (d.r2 >= 0.7 and "strong" or (d.r2 >= 0.4 and "moderate" or "weak")) .. " fit: the parabola explains " .. F.round(d.r2 * 100, "%.3g") .. "% of the change in y." end
    return finish(ctx, "Quadratic regression", d, mod, quadSteps(d), nil, ctx.raw:lower(), note)
  end,
}
