-- Mini graph: curves, vertical lines, labeled points, or a number line.
-- spec = { curves = { {f = fn(x)->y, dash?} }, vlines = { x }, points = { {x, y, label} },
--          win = {xmin,xmax,ymin,ymax} (fixed window), asym = { v = {x}, h = {y} } (dashed lines), holes = { {x, y} } (open circles),
--          numline = { pieces = { {lo, hi, loIn, hiIn} }, marks = { x } } }
local T = req("theme")
local F = req("frac")
local G = {}

local INF = math.huge

local function niceStep(span)
  local raw = span / 8
  local p = 10 ^ math.floor(math.log10 and math.log10(raw) or (math.log(raw) / math.log(10)))
  for _, m in ipairs({ 1, 2, 5, 10 }) do if raw <= m * p then return m * p end end
  return 10 * p
end

-- Window that shows every point with some room around it.
function G.fit(spec)
  if spec.numline then
    local lo, hi = INF, -INF
    for _, p in ipairs(spec.numline.pieces) do
      for _, v in ipairs({ p[1], p[2] }) do
        if v > -INF and v < INF then lo, hi = math.min(lo, v), math.max(hi, v) end
      end
    end
    for _, v in ipairs(spec.numline.marks or {}) do lo, hi = math.min(lo, v), math.max(hi, v) end
    if lo == INF then lo, hi = -5, 5 end
    local pad = math.max(2, (hi - lo) * 0.4)
    return { xmin = lo - pad, xmax = hi + pad }
  end
  if spec.win then
    local w = spec.win
    return { xmin = w.xmin, xmax = w.xmax, ymin = w.ymin, ymax = w.ymax }
  end
  local xs, ys = {}, {}
  for _, p in ipairs(spec.points or {}) do xs[#xs + 1] = p[1]; ys[#ys + 1] = p[2] end
  for _, v in ipairs(spec.vlines or {}) do xs[#xs + 1] = v end
  xs[#xs + 1] = 0; ys[#ys + 1] = 0
  local xmin, xmax = math.min(unpack(xs)), math.max(unpack(xs))
  local pad = math.max(3, (xmax - xmin) * 0.3)
  xmin, xmax = xmin - pad, xmax + pad
  -- include the curves' values over that x range
  for _, c in ipairs(spec.curves or {}) do
    for i = 0, 20 do
      local ok, y = pcall(c.f, xmin + (xmax - xmin) * i / 20)
      if ok and y and y == y and math.abs(y) < 1e6 and #ys < 60 then ys[#ys + 1] = y end
    end
  end
  local ymin, ymax = math.min(unpack(ys)), math.max(unpack(ys))
  local ypad = math.max(3, (ymax - ymin) * 0.15)
  return { xmin = xmin, xmax = xmax, ymin = ymin - ypad, ymax = ymax + ypad }
end

local function fmtNum(v)
  if math.abs(v - math.floor(v + 0.5)) < 1e-9 then return string.format("%d", math.floor(v + 0.5)) end
  if F.places then return F.round(v) end
  return (string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", ""))
end

local function numberLine(gc, spec, win, x0, y0, w, h, accent)
  local nl = spec.numline
  local function px(v) return x0 + (v - win.xmin) / (win.xmax - win.xmin) * w end
  local y = y0 + math.floor(h / 2)
  T.col(gc, T.MUTED); gc:drawLine(x0, y, x0 + w, y)
  local step = niceStep(win.xmax - win.xmin)
  T.font(gc, 7)
  local v = math.ceil(win.xmin / step) * step
  while v <= win.xmax do
    local x = px(v)
    T.col(gc, T.MUTED); gc:drawLine(x, y - 3, x, y + 3)
    local s = fmtNum(v)
    gc:drawString(s, x - gc:getStringWidth(s) / 2, y + 6, "top")
    v = v + step
  end
  gc:setPen("thick", "smooth")
  for _, p in ipairs(nl.pieces) do
    local a = p[1] == -INF and x0 or px(p[1])
    local b = p[2] == INF and x0 + w or px(p[2])
    T.col(gc, accent)
    gc:drawLine(a, y, b, y)
    if p[1] == -INF then gc:drawLine(a, y, a + 6, y - 4); gc:drawLine(a, y, a + 6, y + 4) end
    if p[2] == INF then gc:drawLine(b, y, b - 6, y - 4); gc:drawLine(b, y, b - 6, y + 4) end
  end
  gc:setPen("thin", "smooth")
  for _, p in ipairs(nl.pieces) do
    for k = 1, 2 do
      local val, closed = p[k], p[k + 2]
      if val > -INF and val < INF then
        local x = px(val)
        T.col(gc, T.BG); gc:fillArc(x - 4, y - 4, 8, 8, 0, 360)
        T.col(gc, accent)
        if closed then gc:fillArc(x - 4, y - 4, 8, 8, 0, 360) else gc:drawArc(x - 4, y - 4, 8, 8, 0, 360) end
        T.font(gc, 9)
        local s = fmtNum(val)
        gc:drawString(s, x - gc:getStringWidth(s) / 2, y - 20, "top")
      end
    end
  end
end

-- Draw the graph in the rectangle; view = { win }.
function G.draw(gc, spec, view, x0, y0, w, h, accent)
  local win = view.win
  gc:clipRect("set", x0, y0, w, h)
  if spec.numline then
    numberLine(gc, spec, win, x0, y0, w, h, accent)
    gc:clipRect("reset")
    return
  end
  local function px(x) return x0 + (x - win.xmin) / (win.xmax - win.xmin) * w end
  local function py(y) return y0 + h - (y - win.ymin) / (win.ymax - win.ymin) * h end
  -- grid + axes
  local sx, sy = niceStep(win.xmax - win.xmin), niceStep(win.ymax - win.ymin)
  T.col(gc, { 34, 38, 46 })
  local v = math.ceil(win.xmin / sx) * sx
  while v <= win.xmax do gc:drawLine(px(v), y0, px(v), y0 + h); v = v + sx end
  v = math.ceil(win.ymin / sy) * sy
  while v <= win.ymax do gc:drawLine(x0, py(v), x0 + w, py(v)); v = v + sy end
  T.col(gc, T.MUTED)
  local ax, ay = px(0), py(0)
  gc:drawLine(x0, ay, x0 + w, ay)
  gc:drawLine(ax, y0, ax, y0 + h)
  T.font(gc, 7)
  local lx = math.max(x0 + 2, math.min(x0 + w - 20, ax + 2))
  local ly = math.max(y0 + 2, math.min(y0 + h - 10, ay + 2))
  gc:drawString(fmtNum(win.xmax - sx), px(win.xmax - sx) - 4, ly, "top")
  gc:drawString(fmtNum(win.ymax - sy), lx, py(win.ymax - sy) - 4, "top")
  -- asymptotes: dashed lines
  local function dashed(x1, y1, x2, y2)
    local len = math.max(math.abs(x2 - x1), math.abs(y2 - y1))
    for t = 0, len - 5, 9 do
      local a, b = t / len, math.min(t + 5, len) / len
      gc:drawLine(x1 + (x2 - x1) * a, y1 + (y2 - y1) * a, x1 + (x2 - x1) * b, y1 + (y2 - y1) * b)
    end
  end
  gc:setPen("thin", "smooth")
  T.col(gc, T.WARN)
  for _, xv in ipairs(spec.asym and spec.asym.v or {}) do dashed(px(xv), y0, px(xv), y0 + h) end
  for _, yv in ipairs(spec.asym and spec.asym.h or {}) do dashed(x0, py(yv), x0 + w, py(yv)) end
  -- curves
  gc:setPen("medium", "smooth")
  local colors = { accent, T.WARN, T.OK }
  for ci, c in ipairs(spec.curves or {}) do
    T.col(gc, c.color or colors[(ci - 1) % #colors + 1])
    local lastX, lastY
    for i = 0, w do
      if c.dash and math.floor(i / 6) % 2 == 1 then lastY = nil end
      local x = win.xmin + (win.xmax - win.xmin) * i / w
      local ok, y = pcall(c.f, x)
      if ok and y and y == y and math.abs(y) < 1e9 and not (c.dash and math.floor(i / 6) % 2 == 1) then
        local X, Y = x0 + i, py(y)
        if lastY and math.abs(Y - lastY) < h then gc:drawLine(lastX, lastY, X, Y) end
        lastX, lastY = X, Y
      else
        lastY = nil
      end
    end
  end
  for _, xv in ipairs(spec.vlines or {}) do
    T.col(gc, accent); gc:drawLine(px(xv), y0, px(xv), y0 + h)
  end
  gc:setPen("thin", "smooth")
  for _, hp in ipairs(spec.holes or {}) do
    local X, Y = px(hp[1]), py(hp[2])
    T.col(gc, T.BG); gc:fillArc(X - 4, Y - 4, 8, 8, 0, 360)
    T.col(gc, accent); gc:drawArc(X - 4, Y - 4, 8, 8, 0, 360)
  end
  -- points
  T.font(gc, 9)
  for _, p in ipairs(spec.points or {}) do
    local X, Y = px(p[1]), py(p[2])
    T.col(gc, T.TEXT); gc:fillArc(X - 3, Y - 3, 6, 6, 0, 360)
    local s = p[3] or ("(" .. fmtNum(p[1]) .. ", " .. fmtNum(p[2]) .. ")")
    local tx = X + 5
    if tx + gc:getStringWidth(s) > x0 + w then tx = X - 5 - gc:getStringWidth(s) end
    gc:drawString(s, tx, Y - 14, "top")
  end
  gc:clipRect("reset")
end

-- Pan by a fraction of the window, zoom about the center.
function G.pan(view, dx, dy)
  local w = view.win
  local sx, sy = (w.xmax - w.xmin) * dx, ((w.ymax or 0) - (w.ymin or 0)) * dy
  w.xmin, w.xmax = w.xmin + sx, w.xmax + sx
  if w.ymin then w.ymin, w.ymax = w.ymin + sy, w.ymax + sy end
end
function G.zoom(view, k)
  local w = view.win
  local cx, hx = (w.xmin + w.xmax) / 2, (w.xmax - w.xmin) / 2 * k
  if hx < 1e-6 or hx > 1e9 then return end
  w.xmin, w.xmax = cx - hx, cx + hx
  if w.ymin then
    local cy, hy = (w.ymin + w.ymax) / 2, (w.ymax - w.ymin) / 2 * k
    w.ymin, w.ymax = cy - hy, cy + hy
  end
end

-- Helpers for solvers: a line y = m x + b, a polynomial, a vertical line.
function G.line(m, b) return { f = function(x) return m * x + b end } end
function G.fn(f) return { f = f } end

return G
