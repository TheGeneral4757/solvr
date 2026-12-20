-- Periodic table screen: arrows move, 1-8 or tab pick what the colors show, enter opens the element.
local CD = req("chemdata")
local T = req("theme")
local PT = {}

local VIEWS = {
  { "Category", "cat" }, { "Electronegativity", "en" }, { "Atomic radius", "radius", "pm" }, { "Ionization energy", "ie", "kJ/mol" },
  { "Melting point", "mp", "K" }, { "Boiling point", "bp", "K" }, { "State at 25 C", "state" }, { "Atomic mass", "mass", "g/mol" },
}
local CAT = {
  alkali = { "alkali metal", { 255, 120, 110 } }, alkaline = { "alkaline earth metal", { 255, 180, 100 } },
  transition = { "transition metal", { 240, 210, 110 } }, post = { "post-transition metal", { 170, 200, 170 } },
  metalloid = { "metalloid", { 130, 210, 190 } }, nonmetal = { "nonmetal", { 120, 190, 255 } },
  halogen = { "halogen", { 170, 160, 255 } }, noble = { "noble gas", { 220, 150, 240 } },
  lanthanide = { "lanthanide", { 255, 170, 200 } }, actinide = { "actinide", { 240, 140, 170 } }, unknown = { "unknown", { 160, 160, 160 } },
}
local STATE = { s = { "solid", { 170, 180, 200 } }, l = { "liquid", { 110, 170, 255 } }, g = { "gas", { 250, 220, 120 } } }
local NONE = { 90, 90, 100 }

-- Table position of each element: row 1-7, f-block rows 8-9 (columns 3-16).
local pos, at = {}, {}
for z, e in ipairs(CD.el) do
  local r, c = e.period, e.group
  if not c then r, c = e.period + 2, 3 + (z - (e.period == 6 and 57 or 89)) end
  pos[z] = { r, c }
  at[r] = at[r] or {}
  at[r][c] = z
end

local V = { z = 26, view = 1 }
function PT.open() V.z = V.z or 1 end
function PT.selected() return CD.el[V.z] end

local range = {}
local function span(k)
  if range[k] then return range[k] end
  local lo, hi
  for _, e in ipairs(CD.el) do
    local v = e[k]
    if type(v) == "number" then lo, hi = math.min(lo or v, v), math.max(hi or v, v) end
  end
  range[k] = { lo, hi }
  return range[k]
end

local function color(e)
  local key = VIEWS[V.view][2]
  local v = e[key]
  if key == "cat" then return (CAT[v] or CAT.unknown)[2] end
  if key == "state" then return STATE[v] and STATE[v][2] or NONE end
  if type(v) ~= "number" then return NONE end
  local r = span(key)
  local t = (r[2] > r[1]) and (v - r[1]) / (r[2] - r[1]) or 0
  return { math.floor(70 + 180 * t), math.floor(140 + 40 * (1 - math.abs(2 * t - 1))), math.floor(250 - 190 * t) }
end

local function valueText(e)
  local vw = VIEWS[V.view]
  local v = e[vw[2]]
  if vw[2] == "cat" then return CAT[v] and CAT[v][1] or "unknown" end
  if vw[2] == "state" then return STATE[v] and STATE[v][1] or "unknown" end
  if v == nil then return "no data" end
  return tostring(v) .. (vw[3] and (" " .. vw[3]) or "")
end

---------------------------------------------------------------- keys
local function nearest(r, c, dc)
  local row = at[r]
  if not row then return nil end
  for d = 0, 18 do
    if dc then
      if row[c + d * dc] then return row[c + d * dc] end
    else
      if row[c + d] then return row[c + d] end
      if row[c - d] then return row[c - d] end
    end
  end
end

function PT.arrow(k)
  local r, c = pos[V.z][1], pos[V.z][2]
  local z
  if k == "left" then z = nearest(r, c - 1, -1) or nearest(r, 18, -1)
  elseif k == "right" then z = nearest(r, c + 1, 1) or nearest(r, 1, 1)
  elseif k == "up" then
    for rr = r - 1, 1, -1 do z = at[rr][c] if z then break end end
    z = z or nearest(math.max(1, r - 1), c)
  elseif k == "down" then
    for rr = r + 1, 9 do z = at[rr] and at[rr][c] if z then break end end
    z = z or nearest(math.min(9, r + 1), c)
  end
  if z then V.z = z end
end

function PT.char(ch)
  local n = tonumber(ch)
  if n and VIEWS[n] then V.view = n end
end
function PT.tab() V.view = V.view % #VIEWS + 1 end
function PT.jump(z) if CD.el[z] then V.z = z end end

---------------------------------------------------------------- paint
function PT.paint(gc)
  local W, H = T.W(), T.H()
  local e = CD.el[V.z]
  T.titleBar(gc, { "Chem", "Periodic table" }, { 76, 208, 138 }, V.view .. "/" .. #VIEWS .. " " .. VIEWS[V.view][1])
  local cw = math.floor((W - 4) / 18)
  local ch = math.max(10, math.floor((H - T.BAR - 70) / 9.3))
  local x0 = math.floor((W - 18 * cw) / 2)
  local y0 = T.BAR + 2
  local function cellXY(r, c)
    local y = y0 + (r - 1) * ch + (r >= 8 and 3 or 0)
    return x0 + (c - 1) * cw, y
  end
  T.font(gc, 7)
  for z, el in ipairs(CD.el) do
    local x, y = cellXY(pos[z][1], pos[z][2])
    T.col(gc, color(el)); gc:fillRect(x, y, cw - 1, ch - 1)
    T.col(gc, { 20, 20, 25 })
    local sw = gc:getStringWidth(el.sym)
    gc:drawString(el.sym, x + math.floor((cw - 1 - sw) / 2), y + math.floor((ch - 1) / 2) - 5, "top")
  end
  -- selected cell outline
  local sx, sy = cellXY(pos[V.z][1], pos[V.z][2])
  T.col(gc, T.TEXT); gc:drawRect(sx - 1, sy - 1, cw, ch)
  gc:drawRect(sx - 2, sy - 2, cw + 2, ch + 2)

  -- big card in the gap above the transition metals (columns 3-12, rows 1-3)
  local bx, by = cellXY(1, 3)
  local bw, bh = 10 * cw - 2, 3 * ch - 3
  T.box(gc, bx + 1, by, bw, bh, color(e), T.CARD)
  T.font(gc, 16, "b"); T.col(gc, T.TEXT)
  gc:drawString(e.sym, bx + 6, by + 2, "top")
  local sw = gc:getStringWidth(e.sym)
  T.font(gc, 9); T.col(gc, T.MUTED)
  gc:drawString(e.z .. "     " .. e.mass .. " g/mol", bx + 10 + sw, by + 3, "top")
  T.font(gc, 10, "b"); T.col(gc, T.TEXT)
  gc:drawString(e.name:sub(1, 1):upper() .. e.name:sub(2), bx + 10 + sw, by + 14, "top")

  -- details below the table
  local _, yb = cellXY(9, 1)
  local y = yb + ch + 2
  T.font(gc, 9); T.col(gc, T.TEXT)
  local where = e.group and ("Group " .. e.group .. ", period " .. e.period) or ("Period " .. e.period .. ", f-block")
  local cat = e.cat and CAT[e.cat] and (", " .. CAT[e.cat][1]) or ""
  gc:drawString(where .. cat, T.PAD, y, "top")
  y = y + 12
  local okc, full, short = pcall(CD.config or error, e.z)
  if okc and (short or full) then
    gc:drawString("Electrons: " .. (short or full), T.PAD, y, "top")
    y = y + 12
  end
  T.col(gc, T.ACCENT)
  gc:drawString(VIEWS[V.view][1] .. ": " .. valueText(e), T.PAD, y, "top")
  T.font(gc, 7); T.col(gc, T.MUTED)
  local hint = "arrows move   1-8 or tab: color by   enter: details"
  gc:drawString(hint, T.PAD, H - 11, "top")
end

PT.help = { tip = "Every element. The colors show one property at a time.", keys = { { "arrows", "move" }, { "1-8, tab", "color by: category, electronegativity, radius, ionization energy, melting, boiling, state, mass" },
  { "enter", "all details of the element" }, { "esc", "back" } } }

return PT
