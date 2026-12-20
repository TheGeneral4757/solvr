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
  return r:find("%f[%a]reg%f[%A]") or r:find("regression") or r:find("best fit") or r:find("linreg")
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
local function eqText(m, b)
  local ms, bs = F.round(m, "%.4g"), F.round(b, "%.4g")
  local mp = ms == "0" and "" or (ms == "1" and "x" or (ms == "-1" and "-x" or (ms .. "x")))
  if mp == "" then return "y = " .. bs end
  if bs == "0" then return "y = " .. mp end
  return "y = " .. mp .. (bs:sub(1, 1) == "-" and (" - " .. bs:sub(2)) or (" + " .. bs))
end

local function sumText(list)
  if #list > 5 then return nil end
  local t = {}
  for i, v in ipairs(list) do t[i] = pn(v) end
  return "(" .. table.concat(t, " + ") .. ")"
end

local function fit(pts)
  local d = { n = #pts, xs = {}, ys = {}, sx = 0, sy = 0, sxy = 0, sxx = 0, syy = 0 }
  for i, p in ipairs(pts) do
    local x, y = F.num(p.x), F.num(p.y)
    d.xs[i], d.ys[i] = x, y
    d.sx, d.sy, d.sxy, d.sxx, d.syy = d.sx + x, d.sy + y, d.sxy + x * y, d.sxx + x * x, d.syy + y * y
  end
  local n = d.n
  d.top = n * d.sxy - d.sx * d.sy
  d.bx = n * d.sxx - d.sx * d.sx
  d.by = n * d.syy - d.sy * d.sy
  d.mx, d.my = d.sx / n, d.sy / n
  if d.bx < 1e-12 * math.max(1, math.abs(n * d.sxx)) then error("All the x values are the same, so no line y = mx + b fits. Use different x values.", 0) end
  d.m = d.top / d.bx
  d.b = d.my - d.m * d.mx
  if d.by > 1e-12 * math.max(1, math.abs(n * d.syy)) then d.r = d.top / math.sqrt(d.bx * d.by) end
  return d
end

local function formulaSteps(st, d)
  C.step(st, "Slope formula", "m = (n*" .. SIGMA .. "xy - " .. SIGMA .. "x*" .. SIGMA .. "y)/(n*" .. SIGMA .. "x^2 - (" .. SIGMA .. "x)^2)",
    "The slope that fits the points best (least squares).")
  C.step(st, "Intercept formula", "b = mean y - m*mean x", "The best line always goes through (mean x, mean y).")
  C.step(st, "Correlation formula", "r = (n*" .. SIGMA .. "xy - " .. SIGMA .. "x*" .. SIGMA .. "y)/" .. "\226\136\154" .. "((n*" .. SIGMA .. "x^2 - (" .. SIGMA .. "x)^2)(n*" .. SIGMA .. "y^2 - (" .. SIGMA .. "y)^2))",
    "r says how close the points are to a line.")
  local _ = d
end

local function mainSteps(st, d, sums)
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
      head = { "x", "y", "xy", "x^2", "y^2" }, rows = rows, rules = { [0] = true, [n] = true } }
    C.sec(st, "Formulas")
    formulaSteps(st, d)
    C.sec(st, "Numbers")
  end
  C.step(st, "Count", "n = " .. n, "n is the number of points.")
  local sx, sy = sumText(d.xs), sumText(d.ys)
  C.step(st, "Mean of x", "mean x = " .. (sx and (sx .. "/" .. n .. " = ") or "") .. nf(d.sx) .. "/" .. n .. " = " .. nf(d.mx),
    "Add the x values, then divide by n.")
  C.step(st, "Mean of y", "mean y = " .. (sy and (sy .. "/" .. n .. " = ") or "") .. nf(d.sy) .. "/" .. n .. " = " .. nf(d.my),
    "Add the y values, then divide by n.")
  C.step(st, "Slope m", "m = (" .. n .. "*" .. nf(d.sxy) .. " - " .. pn(d.sx) .. "*" .. pn(d.sy) .. ")/(" .. n .. "*" .. nf(d.sxx) .. " - " .. pn(d.sx) .. "^2) = " .. nf(d.top) .. "/" .. nf(d.bx) .. " = " .. nf(d.m),
    sums and "Use the sums from the table." or "Use the sums of x, y, xy and x^2 (see Sums table).").key = true
  C.step(st, "Intercept b", "b = " .. nf(d.my) .. " - " .. pn(d.m) .. "*" .. pn(d.mx) .. " = " .. nf(d.b),
    "Put the means and m into b = mean y - m*mean x.").key = true
  C.step(st, "Line", eqText(d.m, d.b), "Put m and b into y = mx + b.").key = true
  if d.r then
    C.step(st, "Correlation r", "r = " .. nf(d.top) .. "/" .. "\226\136\154" .. "(" .. nf(d.bx) .. "*" .. nf(d.by) .. ") = " .. F.round(d.r, "%.4g"),
      "Same top as m. The bottom uses the x spread and the y spread.").key = true
    C.step(st, "r squared", "r^2 = " .. F.round(d.r * d.r, "%.4g"), "Square r. It is the share of y explained by the line.")
  else
    C.step(st, "Correlation r", "r = undefined", "All the y values are the same, so the bottom of r is 0.").check = "bad"
  end
end

local function residualSteps(st, d)
  local rows = {}
  for i = 1, d.n do
    local p = d.m * d.xs[i] + d.b
    rows[i] = { nf(d.xs[i]), nf(d.ys[i]), nf(p), nf(d.ys[i] - p) }
  end
  C.step(st, "Line", eqText(d.m, d.b), "This is the best-fit line.")
  C.step(st, "Residual = y - (m*x + b). Above the line is positive.", "").grid = {
    head = { "x", "y", "pred y", "residual" }, rows = rows, rules = { [0] = true } }
end

local function predictions(st, d, pxs, pys)
  local ans = {}
  local lo, hi = math.min(unpack(d.xs)), math.max(unpack(d.xs))
  if #pxs > 0 then
    local rows, far = {}, false
    for i, x in ipairs(pxs) do
      rows[i] = { nf(x), nf(d.m * x + d.b) }
      ans[#ans + 1] = "y(" .. nf(x) .. ") = " .. nf(d.m * x + d.b)
      if x < lo or x > hi then far = true end
    end
    C.step(st, "Predict y", eqText(d.m, d.b), "Put each x into y = mx + b.")
    C.step(st, "Predicted y", "", far and "Some x are outside your data, so those are only a guess." or nil).grid = {
      head = { "x", "y" }, rows = rows, rules = { [0] = true } }
  end
  for _, y in ipairs(pys) do
    if math.abs(d.m) < 1e-12 then
      C.step(st, "Find x at y = " .. nf(y), "m = 0", "The line is flat, so one y does not give one x. Can't find x.").check = "bad"
      ans[#ans + 1] = "x: no answer (m = 0)"
    else
      local x = (y - d.b) / d.m
      C.step(st, "Find x at y = " .. nf(y), "x = (" .. nf(y) .. " - " .. pn(d.b) .. ")/" .. pn(d.m) .. " = " .. nf(x),
        "Solve y = mx + b for x: x = (y - b)/m.").key = true
      ans[#ans + 1] = "x(" .. nf(y) .. ") = " .. nf(x)
    end
  end
  return ans
end

local function lineGraph(d)
  local g = { points = {}, curves = { { f = function(x) return d.m * x + d.b end } } }
  for i = 1, d.n do g.points[i] = { d.xs[i], d.ys[i], d.n > 4 and "" or nil } end -- labels only when there are few points
  return g
end

C.add {
  id = "linreg", verbs = { "Find", "Write", "Graph", "Evaluate" }, group = G, name = "Linear regression (best-fit line)", example = "reg (1,2) (2,4) (3,7)",
  form = {
    grid = true,
    fields = {
      { k = "rows", label = "Points", kind = "grid", optional = true },
      { k = "px", label = "Predict y at x", kind = "expr", optional = true, hint = "x values, like 4 6" },
      { k = "py", label = "Find x at y", kind = "expr", optional = true, hint = "y values, like 10" },
    },
    build = function(v)
      local t = "reg " .. pointsText(v.rows)
      if v.px and v.px:find("%S") then t = t .. " predict " .. v.px end
      if v.py and v.py:find("%S") then t = t .. " find " .. v.py end
      return t
    end,
  },
  formula = { "Slope: m = (n" .. SIGMA .. "xy - " .. SIGMA .. "x" .. SIGMA .. "y)/(n" .. SIGMA .. "x^2 - (" .. SIGMA .. "x)^2)", "Intercept: b = mean y - m(mean x)",
    "r = (n" .. SIGMA .. "xy - " .. SIGMA .. "x" .. SIGMA .. "y)/\226\136\154((n" .. SIGMA .. "x^2 - (" .. SIGMA .. "x)^2)(n" .. SIGMA .. "y^2 - (" .. SIGMA .. "y)^2))",
    "Residual = y - predicted y" },
  teach = { spot = "You have a list of (x, y) data and want the line that fits it best, or a prediction from it.",
    plan = { "Find n and the means of x and y.", "Find the slope m from the sums.", "Find b so the line goes through (mean x, mean y).", "Find r to see how well the line fits." },
    warn = { "r near 1 or -1 means a good fit. r near 0 means a weak one.", "Predicting far outside your x values is only a guess." } },
  detect = function(ctx)
    if wantsReg(ctx) then return 120 end
    return nil
  end,
  solve = function(ctx)
    if #ctx.points < 2 then error("Enter at least 2 points", 0) end
    local d = fit(ctx.points)
    local r = ctx.raw:lower()
    local pxs = numList(r:match("predict(.-)%f[%a]find") or r:match("predict(.*)$"), "Predict y at x")
    local pys = numList(r:match("find(.*)$"), "Find x at y")
    local eq = eqText(d.m, d.b)
    local short, sums, resid = C.steps(), C.steps(), C.steps()
    mainSteps(short, d, false)
    mainSteps(sums, d, true)
    residualSteps(resid, d)
    local vs = {
      { label = "Short", answer = eq, steps = short },
      { label = "Sums table", answer = eq, steps = sums },
      { label = "Residuals", answer = eq, steps = resid },
    }
    local res = { title = "Linear regression", variants = vs, graph = lineGraph(d),
      key = d.r and ("r = " .. F.round(d.r, "%.4g") .. ",  r^2 = " .. F.round(d.r * d.r, "%.4g")) or "r = undefined",
      note = fitNote(d.r) }
    if #pxs + #pys > 0 then
      local pst = C.steps()
      local ans = predictions(pst, d, pxs, pys)
      vs[#vs + 1] = { label = "Predictions", answer = eq .. "; " .. table.concat(ans, ", "), steps = pst }
      res.default = #vs
    end
    return res
  end,
}
