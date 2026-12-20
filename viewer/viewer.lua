-- Document viewer for a .tns made by solvr-link (docs/solvr-link.md). The table DOC is written above this code.
-- Pages are stored as packed gray levels (0 = black), 1, 2 or 4 bits per pixel, and turned into TI images when shown.
local VH, W, DY, DX = 200, 318, 40, 64
local pages, N = DOC.pages, #DOC.pages
local cur, zoom, text, ox, oy, tscroll, help = 1, false, false, 0, 0, 0, true
local luts, cache, wrapped = {}, nil, {}

local function lutfor(bits)
  if luts[bits] then return luts[bits] end
  local t, per, mask = {}, math.floor(8 / bits), 2 ^ bits - 1
  for v = 0, 255 do
    local s = {}
    for k = 1, per do
      local lv = math.floor(v / 2 ^ (8 - bits * k)) % (mask + 1)
      local p = 32768 + math.floor(lv * 31 / mask + 0.5) * 1057 -- RGB555, top bit = drawn
      s[k] = string.char(p % 256, math.floor(p / 256))
    end
    t[string.char(v)] = table.concat(s)
  end
  luts[bits] = t
  return t
end

local function le32(n)
  return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, 0)
end

-- TI.Image string for the visible part of a page (cw x VH pixels)
local function view(pg, zoomed)
  local d, w, h, b = pg.f, pg.fw, pg.fh, pg.fb
  if zoomed then d, w, h, b = pg.z, pg.zw, pg.zh, pg.zb end
  local rb, cw = w * b / 8, math.min(320, w)
  local x0 = zoomed and ox * b / 8 or 0
  local lut, rows = lutfor(b), {}
  local blank = string.rep("\255\255", cw)
  for r = 0, VH - 1 do
    local y = oy + r
    if y < h then
      local from = y * rb + x0 + 1
      rows[r + 1] = (string.gsub(string.sub(d, from, from + cw * b / 8 - 1), "[%z\1-\255]", lut))
    else
      rows[r + 1] = blank
    end
  end
  return le32(cw) .. le32(VH) .. "\0\0\0\0" .. le32(cw * 2) .. "\16\0\1\0" .. table.concat(rows)
end

local function maxes()
  local pg = pages[cur]
  if zoom then return math.max(0, pg.zh - VH), math.max(0, pg.zw - 320) end
  return math.max(0, pg.fh - VH), 0
end

local function go(n, bottom)
  cur, ox, oy, tscroll, cache = n, 0, 0, 0, nil
  if bottom then oy = (maxes()) end
end

local function setzoom(z)
  if z == zoom then return end
  zoom = z
  oy, ox, cache = z and oy * 2 or math.floor(oy / 2), 0, nil
  oy = math.min(oy, (maxes()))
end

local function lines(gc, pg)
  local key = cur .. ":" .. W
  if wrapped[key] then return wrapped[key] end
  local out = {}
  for para in (pg.t or ""):gmatch("[^\n]+") do
    local line = ""
    for word in para:gmatch("%S+") do
      local try = line == "" and word or line .. " " .. word
      if line ~= "" and gc:getStringWidth(try) > W - 8 then
        out[#out + 1] = line
        line = word
      else
        line = try
      end
    end
    out[#out + 1] = line
  end
  if #out == 0 then out[1] = "(no text on this page)" end
  wrapped = { [key] = out }
  return out
end

local function redraw() platform.window:invalidate() end

function on.paint(gc)
  local pg = pages[cur]
  gc:setColorRGB(255, 255, 255)
  gc:fillRect(0, 0, W, 212)
  if text then
    local ls = lines(gc, pg)
    tscroll = math.max(0, math.min(tscroll, #ls - 1))
    gc:setFont("sansserif", "r", 9)
    gc:setColorRGB(0, 0, 0)
    for i = 1, math.floor(VH / 13) do
      local l = ls[tscroll + i]
      if l then gc:drawString(l, 4, (i - 1) * 13, "top") end
    end
  else
    local key = cur .. (zoom and "z" or "f") .. ox .. ":" .. oy
    if not cache or cache.key ~= key then cache = { key = key, img = image.new(view(pg, zoom)) } end
    gc:drawImage(cache.img, 0, 0)
  end
  gc:setColorRGB(40, 40, 40)
  gc:fillRect(0, VH, W, 212 - VH)
  gc:setFont("sansserif", "r", 9)
  gc:setColorRGB(255, 255, 255)
  local msg = DOC.first + cur - 1 .. "/" .. DOC.total .. (text and "  text" or zoom and "  zoom" or "  fit")
  if help then
    msg = msg .. "   tab next  +/- zoom  enter text"
  elseif cur == N and DOC.part < DOC.parts then
    msg = msg .. "   next: " .. DOC.files[DOC.part + 1]
  end
  gc:drawString(msg, 3, VH, "top")
end

function on.arrowKey(k)
  help = false
  if text then
    tscroll = math.max(0, tscroll + (k == "down" and 6 or k == "up" and -6 or 0))
  else
    local my, mx = maxes()
    if k == "down" then
      if oy >= my and cur < N then go(cur + 1) else oy = math.min(my, oy + DY) end
    elseif k == "up" then
      if oy <= 0 and cur > 1 then go(cur - 1, true) else oy = math.max(0, oy - DY) end
    elseif k == "right" then ox = math.min(mx, ox + DX)
    elseif k == "left" then ox = math.max(0, ox - DX) end
  end
  redraw()
end

function on.tabKey() help = false; if cur < N then go(cur + 1) end; redraw() end
function on.backtabKey() help = false; if cur > 1 then go(cur - 1) end; redraw() end
function on.enterKey() help = false; text = not text; tscroll = 0; redraw() end
function on.charIn(c)
  help = false
  if c == "+" then setzoom(true) elseif c == "-" then setzoom(false) end
  redraw()
end
-- esc only goes back: text -> page, zoom -> fit
function on.escapeKey()
  if text then text = false elseif zoom then setzoom(false) end
  redraw()
end
function on.save() return { cur = cur, zoom = zoom, ox = ox, oy = oy } end
function on.restore(s)
  if type(s) ~= "table" or not pages[s.cur] then return end
  cur, zoom, ox, oy, cache = s.cur, s.zoom and true or false, s.ox or 0, s.oy or 0, nil
  local my, mx = maxes()
  oy, ox = math.min(oy, my), math.min(ox, mx)
end
function on.resize() cache = nil end
