-- Dark theme: colors, font sizes and small drawing helpers shared by every screen.
local T = {
  BG = { 18, 20, 24 }, CARD = { 30, 34, 40 }, TEXT = { 230, 232, 235 }, MUTED = { 138, 144, 153 },
  LINE = { 58, 63, 72 }, OK = { 76, 208, 138 }, BAD = { 255, 107, 107 }, WARN = { 255, 176, 70 },
  ACCENT = { 78, 161, 255 }, BAR = 18, PAD = 6,
}

-- Font sizes per "Font size" setting (1 small, 2 normal, 3 large).
local SIZES = {
  { math = 10, text = 9, small = 7, answer = 11, head = 10 },
  { math = 11, text = 10, small = 9, answer = 12, head = 11 },
  { math = 12, text = 11, small = 9, answer = 16, head = 12 },
}
function T.fonts(size) return SIZES[size or 2] or SIZES[2] end

function T.col(gc, c) gc:setColorRGB(c[1], c[2], c[3]) end
function T.font(gc, size, style) gc:setFont("sansserif", style or "r", size) end
function T.W() return platform.window:width() end
function T.H() return platform.window:height() end

-- Mix a color toward the background (for dim accents).
function T.dim(c, k)
  k = k or 0.35
  return { math.floor(T.BG[1] + (c[1] - T.BG[1]) * k), math.floor(T.BG[2] + (c[2] - T.BG[2]) * k), math.floor(T.BG[3] + (c[3] - T.BG[3]) * k) }
end

-- Word-wrap plain text to a pixel width (font must be set).
function T.wrap(gc, text, width)
  local out = {}
  for para in (text .. "\n"):gmatch("(.-)\n") do
    if gc:getStringWidth(para) <= width then out[#out + 1] = para
    else
      local line = ""
      for word in para:gmatch("%S+") do
        local try = line == "" and word or (line .. " " .. word)
        if gc:getStringWidth(try) > width and line ~= "" then
          out[#out + 1] = line
          line = word
        else
          line = try
        end
      end
      if line ~= "" then out[#out + 1] = line end
    end
  end
  return out
end

-- Draw wrapped text; returns the y below it.
function T.para(gc, text, x, y, width, color, size, style, lineH)
  T.font(gc, size, style)
  T.col(gc, color)
  lineH = lineH or (size + 4)
  for _, l in ipairs(T.wrap(gc, text, width)) do
    gc:drawString(l, x, y, "top")
    y = y + lineH
  end
  return y
end

-- Title bar: breadcrumb on the left, small text on the right, accent underline.
function T.titleBar(gc, crumbs, accent, right)
  local W = T.W()
  T.col(gc, T.CARD); gc:fillRect(0, 0, W, T.BAR)
  T.col(gc, accent or T.ACCENT); gc:fillRect(0, T.BAR - 1, W, 1)
  local x = T.PAD
  local rw = 0
  if right then
    T.font(gc, 9)
    rw = gc:getStringWidth(right) + 8
    T.col(gc, T.MUTED)
    gc:drawString(right, W - T.PAD - rw + 8, 3, "top")
  end
  for i, c in ipairs(crumbs) do
    local last = i == #crumbs
    T.font(gc, last and 10 or 9, last and "b" or "r")
    local room = W - rw - x - T.PAD
    local s = c
    while #s > 3 and gc:getStringWidth(s) > room do s = s:sub(1, -5) .. ".." end
    T.col(gc, last and T.TEXT or T.MUTED)
    gc:drawString(s, x, last and 2 or 3, "top")
    x = x + gc:getStringWidth(s)
    if not last then
      T.col(gc, T.MUTED)
      gc:drawString(" > ", x, 3, "top")
      x = x + gc:getStringWidth(" > ")
    end
  end
end

-- Outlined box (the card style).
function T.box(gc, x, y, w, h, color, fill)
  if fill then T.col(gc, fill); gc:fillRect(x, y, w, h) end
  T.col(gc, color)
  gc:drawRect(x, y, w, h)
end

-- Thin scrollbar on the right edge.
function T.scrollbar(gc, top, viewH, contentH, offset, accent)
  if contentH <= viewH + 1 then return end
  local W = T.W()
  T.col(gc, T.LINE); gc:fillRect(W - 3, top, 2, viewH)
  local h = math.max(12, math.floor(viewH * viewH / contentH))
  local y = top + math.floor((viewH - h) * offset / math.max(1, contentH - viewH))
  T.col(gc, accent or T.ACCENT); gc:fillRect(W - 3, y, 2, h)
end

return T
