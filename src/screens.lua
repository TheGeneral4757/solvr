-- Drawing for every screen, plus touchpad hit areas.
local C = req("core")
local I = req("input")
local P = req("poly")
local T = req("theme")
local MD = req("mathdraw")
local G = req("graph")
local S = req("state")
local B = req("buildinfo")
local ST = req("study")
local SC = {}

local hits = {}
local function hitArea(x, y, w, h, t) t.x, t.y, t.w, t.h = x, y, w, h; hits[#hits + 1] = t end
function SC.hit(x, y)
  for i = #hits, 1, -1 do
    local h = hits[i]
    if x >= h.x and x <= h.x + h.w and y >= h.y and y <= h.y + h.h then return h end
  end
end

local function F() return T.fonts(S.settings.size) end
local function accentOf(id)
  local s = id and C.byId(id)
  return s and C.groupOf(s).color or T.ACCENT
end
local function groupName(id)
  local s = id and C.byId(id)
  return s and s.group or "Solvr"
end

-- Text box with a cursor. Returns its height.
local function editBox(gc, ed, x, y, w, focused, accent, placeholder, size)
  size = size or 11
  local h = size + 11
  T.box(gc, x, y, w, h, focused and accent or T.LINE, T.CARD)
  T.font(gc, size)
  local before = ed.text:sub(1, ed.cur)
  local inner = w - 12
  local off = math.max(0, gc:getStringWidth(before) - inner)
  gc:clipRect("set", x + 1, y + 1, w - 2, h - 2)
  if ed.text == "" and placeholder then
    T.col(gc, T.MUTED); gc:drawString(placeholder, x + 5, y + 4, "top")
  else
    T.col(gc, T.TEXT); gc:drawString(ed.text, x + 5 - off, y + 4, "top")
  end
  if focused then
    T.col(gc, accent)
    gc:fillRect(x + 5 - off + gc:getStringWidth(before), y + 3, 2, h - 6)
  end
  gc:clipRect("reset")
  return h
end

-- Read, choose and fill once per text change (the screens repaint on every key).
local cache = {}
function SC.dirty() cache = {} end
function SC.analyze(text)
  local key = text .. "\0" .. (S.forced or "")
  if cache.key == key then return cache end
  local c = { key = key }
  cache = c
  local ok, ctx = pcall(I.read, text)
  if not ok then c.err = tostring(ctx); return c end
  c.ctx = ctx
  local ok2, ch = pcall(C.choose, ctx, S.memory)
  c.ch = ok2 and ch or {}
  c.solver = S.forced and C.byId(S.forced) or c.ch.auto
  c.vals = c.solver and I.fill(c.solver, ctx)
  return c
end

-- "a=1 b=-4 c=1" for a solver's filled values.
local function fillText(s, vals)
  local t = {}
  for _, f in ipairs(s.form.fields) do
    local v = vals[f.k]
    if v ~= nil then
      if f.options then t[#t + 1] = tostring(f.options[v] or v)
      elseif f.kind == "num" or not f.kind then t[#t + 1] = f.k .. "=" .. v
      else t[#t + 1] = tostring(v) end
    end
  end
  return table.concat(t, "  ")
end

-- Live 2D preview of typed math, or the reason it can't be read. Returns the new y.
local function preview(gc, text, x, y, w, accent)
  if not text:find("%S") then return y end
  local ok, ny = pcall(function()
    local c = SC.analyze(text)
    local err = c.err or (#c.ctx.errors > 0 and c.ctx.errors[1])
    if err then return T.para(gc, "Can't read: " .. err, x, y, w, T.BAD, 9) end
    local shown = text:gsub("sqrt", "\226\136\154")
    local L = MD.layout(gc, shown, F().math, false, w)
    MD.draw(gc, L, x, y, { color = T.TEXT })
    return y + L.h + 4
  end)
  if ok then return ny end
  gc:clipRect("reset")
  return T.para(gc, "Can't show that yet", x, y, w, T.MUTED, 9)
end

---------------------------------------------------------------- splash
local function splash(gc)
  local W, H = T.W(), T.H()
  local k = 44
  T.logo(gc, math.floor((W - k * 1.9) / 2), math.floor(H / 2) - 62, k)
  T.font(gc, 24, "b")
  local tw = gc:getStringWidth("Solvr")
  local x, y = math.floor((W - tw) / 2), math.floor(H / 2) - 6
  for i, c in ipairs({ "S", "o", "l", "v", "r" }) do
    T.col(gc, C.subjects[(i - 1) % #C.subjects + 1].color)
    gc:drawString(c, x, y, "top")
    x = x + gc:getStringWidth(c)
  end
  T.font(gc, 10)
  T.col(gc, T.MUTED)
  local s = "v" .. C.VERSION .. " by James Thiessen"
  gc:drawString(s, math.floor((W - gc:getStringWidth(s)) / 2), y + 34, "top")
  T.font(gc, 9)
  s = "GPL-3.0. Not affiliated with Texas Instruments."
  gc:drawString(s, math.floor((W - gc:getStringWidth(s)) / 2), H - 14, "top")
end

---------------------------------------------------------------- home
local function detection(c)
  local ch = c.ch or {}
  if ch.auto then
    local s = ch.auto
    if c.vals and #s.form.fields > 1 then return s.name .. ": " .. fillText(s, c.vals), T.MUTED end
    return "Detected: " .. s.name, T.MUTED
  end
  if ch.list then return #ch.list .. " possible problems - enter to pick", T.MUTED end
  return "Not sure yet - enter tries the calculator", T.MUTED
end

-- Subject bar: one tab per subject, the current one underlined in its color. Returns the y below it.
local function subjectBar(gc, y)
  local W, PAD = T.W(), T.PAD
  local tw = math.floor((W - 2 * PAD) / #C.subjects)
  T.font(gc, 9)
  for i, sub in ipairs(C.subjects) do
    local x, cur = PAD + (i - 1) * tw, i == S.subject
    T.font(gc, 9, cur and "b" or "r")
    T.col(gc, cur and T.TEXT or T.MUTED)
    gc:drawString(sub.name, x + math.floor((tw - gc:getStringWidth(sub.name)) / 2), y, "top")
    if cur then T.col(gc, sub.color); gc:fillRect(x + 2, y + 12, tw - 4, 2) end
    hitArea(x, y - 2, tw, 16, { subject = i })
  end
  return y + 17
end

-- Notes subject home: drawn by src/notes.lua.
function SC.notes_home(gc, y) req("notes").home(gc, y, hitArea) end

local function home(gc)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local sub = C.subjects[S.subject]
  T.titleBar(gc, { "Solvr" }, sub.color, "? help")
  local y = subjectBar(gc, T.BAR + 4)
  local ph = S.focus and "type a problem" or "tab: type a problem"
  local bh = editBox(gc, S.box, PAD, y, W - 2 * PAD, S.focus, S.forced and accentOf(S.forced) or T.ACCENT, ph)
  hitArea(PAD, y, W - 2 * PAD, bh, { box = true })
  y = y + bh + 3
  if S.err then
    y = T.para(gc, S.err, PAD, y, W - 2 * PAD, T.BAD, 9)
  elseif S.forced then
    local s = C.byId(S.forced)
    y = T.para(gc, "Using: " .. s.name .. (s.example and ("  e.g. " .. s.example) or "") .. "  (esc undo)", PAD, y, W - 2 * PAD, accentOf(S.forced), 9)
  elseif S.box.text:find("%S") then
    local msg, col = detection(SC.analyze(S.box.text))
    y = T.para(gc, msg, PAD, y, W - 2 * PAD, col, 9)
  end
  if S.focus and S.box.text:find("%S") then
    y = preview(gc, S.box.text, PAD, y + 2, W - 2 * PAD)
    T.font(gc, 9); T.col(gc, T.MUTED)
    gc:drawString(SC.analyze(S.box.text).vals and "enter solve   tab form   esc menu   ctrl+del clear" or "enter solve   esc menu   ctrl+del clear", PAD, H - 13, "top")
    return
  end
  -- group grid (this subject's groups)
  y = y + 2
  local cw = math.floor((W - 2 * PAD) / 2)
  if S.subject == #C.subjects then
    SC.notes_home(gc, y)
  elseif #sub.groups == 0 then
    T.font(gc, 10); T.col(gc, T.MUTED)
    gc:drawString("No " .. sub.name .. " tools yet. They come in a later update.", PAD, y + 6, "top")
  else
    local n = 0
    for _, g in ipairs(sub.groups) do
      if g.key == "" then break end -- keyless groups live in the menu only
      n = n + 1
      local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
      local gx, gy = PAD + col * cw, y + row * 15
      T.font(gc, 10, "b"); T.col(gc, g.color)
      gc:drawString(g.key, gx + 2, gy, "top")
      T.font(gc, 10); T.col(gc, #g.list > 0 and T.TEXT or T.MUTED)
      gc:drawString(g.name, gx + 14, gy, "top")
      hitArea(gx, gy, cw, 14, { group = g })
    end
    if S.subject == 1 then
      T.font(gc, 10, "b"); T.col(gc, T.TEXT)
      gc:drawString(".", PAD + 4, y + 75, "top")
      T.font(gc, 10); gc:drawString("By task", PAD + 14, y + 75, "top")
      hitArea(PAD, y + 75, cw, 14, { tasks = true })
    end
  end
  y = y + 6 * 15 + 3
  local notes = {}
  local nNew = S.inboxNew()
  if nNew > 0 then notes[#notes + 1] = { nNew .. " new in Inbox (menu: Solvr)", T.ACCENT, "inbox" } end
  if S.link.update then notes[#notes + 1] = { "Update ready, plug in to install", T.ACCENT } end
  T.font(gc, 9)
  for i, n in ipairs(notes) do
    local ny = H - 13 - (#notes - i) * 11
    T.col(gc, n[2]); gc:drawString(n[1], PAD, ny, "top")
    if n[3] then hitArea(PAD, ny, gc:getStringWidth(n[1]), 11, { notice = n[3] }) end
  end
  if #S.recent > 0 and S.subject ~= #C.subjects then
    T.font(gc, 9); T.col(gc, T.MUTED)
    gc:drawString("Recent", PAD, y, "top")
    local rows = math.max(0, math.floor((H - 14 - #notes * 11 - y) / 13))
    for i = 1, math.min(#S.recent, rows) do
      local s = C.byId(S.recent[i])
      if s then
        local ry = y + (i - 1) * 13
        if S.rsel == i then T.box(gc, PAD + 40, ry - 1, W - 2 * PAD - 40, 13, accentOf(s.id)) end
        T.font(gc, 9); T.col(gc, S.rsel == i and T.TEXT or T.MUTED)
        gc:drawString(s.name, PAD + 44, ry, "top")
        hitArea(PAD + 40, ry - 1, W - 2 * PAD - 40, 13, { recent = i })
      end
    end
  end
  T.font(gc, 7); T.col(gc, T.MUTED)
  local credit = "Solvr v" .. C.VERSION .. " by James Thiessen"
  gc:drawString(credit, W - PAD - gc:getStringWidth(credit), H - 10, "top")
end

---------------------------------------------------------------- group list
local function listRows(gc, items, sel, accent, y0, numbered)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local rowH = 17
  if #items == 0 then T.para(gc, "Nothing here yet.", PAD, y0, W - 2 * PAD, T.MUTED, 10); return end
  sel = math.max(1, sel)
  local rows = math.floor((H - y0 - 14) / rowH)
  local first = math.max(1, math.min(sel - rows + 1, #items - rows + 1))
  if sel < first then first = sel end
  for i = first, math.min(#items, first + rows - 1) do
    local y = y0 + (i - first) * rowH
    if i == sel then T.box(gc, PAD - 2, y - 2, W - 2 * PAD + 4, rowH, accent) end
    if numbered then
      T.font(gc, 10, "b"); T.col(gc, accent)
      gc:drawString(i <= 9 and tostring(i) or (i == 10 and "0" or " "), PAD + 2, y, "top")
    end
    T.font(gc, 10); T.col(gc, T.TEXT)
    gc:drawString(items[i], PAD + 18, y, "top")
    hitArea(PAD - 2, y - 2, W - 2 * PAD + 4, rowH, { row = i })
  end
  T.scrollbar(gc, y0, rows * rowH, #items * rowH, (first - 1) * rowH, accent)
end

local function group(gc)
  local g = S.curGroup()
  T.titleBar(gc, { "Solvr", g.name }, g.color, "esc back")
  local names = {}
  for i, s in ipairs(g.list) do names[i] = s.name end
  listRows(gc, names, S.gsel, g.color, T.BAR + 6, true)
  T.font(gc, 9); T.col(gc, T.MUTED)
  gc:drawString("number or enter to open", T.PAD, T.H() - 12, "top")
end

---------------------------------------------------------------- grid form (x | y table + optional boxes)
local function gridForm(gc, s, acc)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local g = S.form.grid
  local fields = s.form.fields
  local onGrid = S.form.idx == 1
  T.titleBar(gc, { s.group, s.name }, acc, "esc back")
  local y0 = T.BAR + 5
  local cw, rh = 58, 15
  T.font(gc, 9, "b"); T.col(gc, onGrid and acc or T.MUTED)
  gc:drawString("x", PAD + 4, y0, "top")
  gc:drawString("y", PAD + cw + 6, y0, "top")
  local top = y0 + 14
  local vis = math.max(1, math.floor((H - 28 - top) / rh))
  g.top = g.top or 1
  if g.r < g.top then g.top = g.r end
  if g.r > g.top + vis - 1 then g.top = g.r - vis + 1 end
  local used = 0
  for _, row in ipairs(g.rows) do if row[1] ~= "" or row[2] ~= "" then used = used + 1 end end
  for i = 0, vis - 1 do
    local r = g.top + i
    if not g.rows[r] then break end
    local y = top + i * rh
    for c = 1, 2 do
      local x = PAD + (c - 1) * (cw + 2)
      local cur = onGrid and r == g.r and c == g.c
      local ed = cur and S.form.ed or { text = g.rows[r][c], cur = 0 }
      T.box(gc, x, y, cw, rh - 1, cur and acc or T.LINE, T.CARD)
      T.font(gc, 10)
      local before = ed.text:sub(1, ed.cur)
      local off = math.max(0, gc:getStringWidth(before) - (cw - 10))
      gc:clipRect("set", x + 1, y + 1, cw - 2, rh - 3)
      T.col(gc, T.TEXT)
      gc:drawString(ed.text, x + 4 - off, y + 1, "top")
      if cur then T.col(gc, acc); gc:fillRect(x + 4 - off + gc:getStringWidth(before), y + 2, 2, rh - 5) end
      gc:clipRect("reset")
      hitArea(x, y, cw, rh - 1, { cell = { r, c } })
    end
  end
  -- right side: the optional boxes
  local x0 = PAD + 2 * cw + 14
  local w = W - PAD - x0
  local y = y0
  for fi = 2, #fields do
    local fd = fields[fi]
    local cur = S.form.idx == fi
    T.font(gc, 9); T.col(gc, cur and acc or T.MUTED)
    gc:drawString(fd.label .. " (optional)", x0, y, "top")
    local ed = cur and S.form.ed or { text = type(S.form.vals[fd.k]) == "string" and S.form.vals[fd.k] or "", cur = 0 }
    local h = editBox(gc, ed, x0, y + 12, w, cur, acc, fd.hint, 9)
    hitArea(x0, y, w, h + 12, { field = fi })
    y = y + h + 18
  end
  T.font(gc, 9); T.col(gc, T.MUTED)
  gc:drawString(used .. " point" .. (used == 1 and "" or "s") .. ", row " .. g.r .. " of " .. #g.rows, x0, y, "top")
  y = y + 13
  if S.err then T.para(gc, S.err, x0, y, w, T.BAD, 9) end
  T.font(gc, 9); T.col(gc, T.MUTED)
  gc:drawString("enter down   tab x/y   up/down rows   (-) . /", PAD, H - 25, "top")
  gc:drawString("del on empty: remove row   ctrl+del clear   down: boxes", PAD, H - 13, "top")
end

---------------------------------------------------------------- form
local function form(gc)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local s = C.byId(S.form.id)
  local acc = C.groupOf(s).color
  if s.form.grid then return gridForm(gc, s, acc) end
  T.titleBar(gc, { s.group, s.name }, acc, "esc back")
  local fields = s.form.fields
  local y = T.BAR + 5
  local smart = I.smart(s)
  if smart then
    local sw = W - 2 * PAD
    local ed = S.form.idx == 0 and S.form.ed or S.form.smart
    local bh = editBox(gc, ed, PAD, y, sw, S.form.idx == 0, acc, "type it all here, enter fills the boxes", 10)
    hitArea(PAD, y, sw, bh, { field = 0 })
    y = y + bh + 6
  end
  local half = math.floor((W - 2 * PAD - 6) / 2)
  local i = 1
  while i <= #fields do
    local f = fields[i]
    local pair = (f.kind == "num" or not f.kind) and fields[i + 1] and (fields[i + 1].kind == "num" or not fields[i + 1].kind) and not f.full and not fields[i + 1].full
    local list = pair and { i, i + 1 } or { i }
    local rowH = 0
    for c, fi in ipairs(list) do
      local fd = fields[fi]
      local x = PAD + (c - 1) * (half + 6)
      local w = pair and half or (W - 2 * PAD)
      T.font(gc, 9); T.col(gc, fi == S.form.idx and acc or T.MUTED)
      local lw = gc:getStringWidth(fd.label) + 4
      gc:drawString(fd.label, x, y + 4, "top")
      local cur = fi == S.form.idx
      local bx, bw = x + lw, w - lw
      if fd.kind == "sign" or fd.kind == "choice" then
        local chosen = S.form.vals[fd.k]
        T.box(gc, bx, y, bw, 20, cur and acc or T.LINE, T.CARD)
        local ox = bx + 4
        for n, o in ipairs(fd.options) do
          local t = n .. " " .. MD.pretty(o)
          T.font(gc, 9, chosen == n and "b" or "r")
          T.col(gc, chosen == n and acc or T.MUTED)
          if ox + gc:getStringWidth(t) > bx + bw - 2 then break end
          gc:drawString(t, ox, y + 4, "top")
          ox = ox + gc:getStringWidth(t) + 8
        end
        rowH = math.max(rowH, 20)
      else
        local ed = cur and S.form.ed or { text = type(S.form.vals[fd.k]) == "string" and S.form.vals[fd.k] or "", cur = 0 }
        rowH = math.max(rowH, editBox(gc, ed, bx, y, bw, cur, acc, fd.hint, 10))
      end
      hitArea(x, y, w, 20, { field = fi })
    end
    y = y + rowH + 5
    i = i + #list
  end
  local f = fields[S.form.idx] or {}
  if S.err then y = T.para(gc, S.err, PAD, y, W - 2 * PAD, T.BAD, 9) end
  if S.form.idx == 0 then y = preview(gc, S.form.ed.text, PAD, y + 2, W - 2 * PAD) end
  if f.kind == "expr" then y = preview(gc, S.form.ed.text, PAD, y + 2, W - 2 * PAD) end
  if f.note then y = T.para(gc, f.note, PAD, y, W - 2 * PAD, T.MUTED, 9) end
  T.font(gc, 9); T.col(gc, T.MUTED)
  local last = S.form.idx == #fields
  if S.form.idx == 0 then
    gc:drawString("enter fill the boxes   down boxes   ctrl+del clear", PAD, H - 12, "top")
    return
  end
  gc:drawString(last and "enter solve   up/down boxes   ans = last answer" or "enter next box   up/down boxes   ans = last answer", PAD, H - 12, "top")
end

---------------------------------------------------------------- pick
local function pick(gc)
  T.titleBar(gc, { "Solvr", "What do you want?" }, T.ACCENT, "esc back")
  local names = {}
  for i, s in ipairs(S.list) do names[i] = s.name .. "  (" .. s.group .. ")" end
  listRows(gc, names, S.sel, T.ACCENT, T.BAR + 6, true)
end

---------------------------------------------------------------- result + steps
local function answerCard(gc, text, y, acc)
  local W, PAD = T.W(), T.PAD
  local L = MD.layout(gc, text, F().answer, true, W - 2 * PAD - 14)
  local h = L.h + 10
  T.box(gc, PAD, y, W - 2 * PAD, h, acc, T.CARD)
  T.box(gc, PAD + 1, y + 1, W - 2 * PAD - 2, h - 2, acc)
  MD.draw(gc, L, PAD + 7, y + 5, { color = T.TEXT })
  return h
end

local function result(gc)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local r, v = S.res, S.variant()
  local acc = accentOf(S.solverId)
  T.titleBar(gc, { groupName(S.solverId), r.title }, acc, S.multi and (S.multi.i .. "/" .. #S.multi.parts) or nil)
  local y = T.BAR + 4
  if S.multi then
    local L = MD.layout(gc, MD.pretty(S.multi.parts[S.multi.i]), F().text, false, W - 2 * PAD)
    MD.draw(gc, L, PAD, y, { color = T.MUTED })
    y = y + L.h + 4
  end
  if r.key and r.key ~= v.answer then
    local L = MD.layout(gc, r.key, F().math, false, W - 2 * PAD)
    MD.draw(gc, L, PAD, y, { color = T.TEXT })
    y = y + L.h + 4
  end
  local ch = answerCard(gc, v.answer, y, acc)
  hitArea(PAD, y, (W - 2 * PAD) / 2, ch, { variant = "left" })
  hitArea(PAD + (W - 2 * PAD) / 2, y, (W - 2 * PAD) / 2, ch, { variant = "right" })
  y = y + ch + 3
  if #r.variants > 1 then
    T.font(gc, 9); T.col(gc, acc)
    local s = "< " .. v.label .. " >   " .. S.var .. "/" .. #r.variants
    gc:drawString(s, math.floor((W - gc:getStringWidth(s)) / 2), y, "top")
    y = y + 13
  end
  if r.note then y = T.para(gc, r.note, PAD, y, W - 2 * PAD, T.WARN, 9) end
  if S.flash then y = T.para(gc, S.flash, PAD, y, W - 2 * PAD, T.OK, 9) end
  local hint = {
    "enter steps (" .. #v.steps .. ")   1 explain   3 formula   4 copy",
    "5 teach   6 compare" .. (r.graph and "   7 graph" or "") .. "   9 round   0 edit" .. (S.multi and "   ( ) other" or ""),
  }
  T.font(gc, 9); T.col(gc, T.MUTED)
  local hy = math.max(y + 2, H - 28)
  for i, l in ipairs(hint) do gc:drawString(l, PAD, hy + (i - 1) * 12, "top") end
end

-- Split "lhs = rhs" (one top-level " = ", no "or").
-- "L rel R" with exactly one relation sign: L, R, sign.
local RELS = { " = ", " < ", " > ", " \226\137\164 ", " \226\137\165 " }
local function splitEq(m)
  if not m or m:find(" or ") or m:find(" and ") then return nil end
  local found
  for _, r in ipairs(RELS) do
    local a, b = m:find(r, 1, true)
    if a then
      if found or m:find(r, b + 1, true) then return nil end
      found = { m:sub(1, a - 1), m:sub(b + 1), r:sub(2, -2) }
    end
  end
  if found then return found[1], found[2], found[3] end
end

-- A table step: s.grid = { head = {...}?, rows = { {...}, ... }, rules = { [n] = true }?, bar = col? }
-- Cells are plain text, right-aligned. rules[n] draws a line under row n (0 = under the head).
-- bar = n draws a vertical line after column n (synthetic division).
-- bracket = true: long division. Column 1 holds the divisor next to row 2; the bar and a line over row 2 form the bracket,
-- and rules start at the bar. Returns the new y.
local function gridStep(gc, g, x, y, avail, f, acc)
  local all = {}
  local function sup(c) return (MD.pretty(c):gsub("%^2", "\194\178"):gsub("%^3", "\194\179")) end
  if g.head then all[1] = g.head end
  for _, r in ipairs(g.rows) do all[#all + 1] = r end
  local off = g.head and 1 or 0
  local size, widths, total
  for _, sz in ipairs({ f.math, f.small, 7 }) do
    size, widths, total = sz, {}, 0
    T.font(gc, size)
    for _, r in ipairs(all) do
      for c, cell in ipairs(r) do widths[c] = math.max(widths[c] or 0, gc:getStringWidth(sup(cell))) end
    end
    for _, w in ipairs(widths) do total = total + w + 10 end
    if total <= avail then break end
  end
  local rh = size + 5
  local bx = x + (widths[1] or 0) + 6 -- x of the bar after column 1
  for ri, r in ipairs(all) do
    local cx = x
    if g.bracket and ri == 2 then T.col(gc, T.dim(acc, 0.7)); gc:fillRect(bx, y - 1, total - (widths[1] or 0) - 10, 1) end
    for c, cell in ipairs(r) do
      local head = g.head and ri == 1
      T.font(gc, size, head and "b" or "r"); T.col(gc, head and T.MUTED or T.TEXT)
      local t = sup(cell)
      cx = cx + widths[c] + 10
      gc:drawString(t, cx - 10 - gc:getStringWidth(t), y, "top")
      if (g.bar == c or (g.bracket and c == 1 and ri == 2)) then T.col(gc, T.dim(acc, 0.7)); gc:fillRect(cx - 4, y - 1, 1, rh) end
    end
    y = y + rh
    if g.rules and g.rules[ri - off] then
      local rx = g.bracket and bx + 1 or x
      T.col(gc, T.dim(acc, 0.7)); gc:fillRect(rx, y - 2, x + total - 4 - rx, 1)
    end
  end
  return y + 2
end

local function changeText(c)
  return MD.pretty(c):gsub("^/", "\195\183"):gsub("^%*", "\195\151")
end

-- Paper style: the whole term in side text t that a "+6" / "-x" change cancels, as a strike range.
local function cancelRange(t, change)
  local sign, term = change:match("^([%+%-])(.+)$")
  if not sign then return nil end
  t, term = MD.pretty(t), MD.pretty(term)
  local want = sign == "+" and "-" or "+"
  local function ends(b) local c = t:sub(b + 1, b + 1); return c == "" or c == " " end
  local i = 1
  while true do
    local a, b = t:find(" " .. want .. " " .. term, i, true)
    if not a then break end
    if ends(b) then return { { a + 1, b } } end
    i = a + 1
  end
  local lead = want == "-" and ("-" .. term) or term
  if t:sub(1, #lead) == lead and ends(#lead) and #lead < #t then return { { 1, #lead } } end
end

local function steps(gc)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local f = F()
  local r, v = S.res, S.variant()
  local acc = accentOf(S.solverId)
  local fv = S.fv
  local fi = fv and math.max(1, math.min(S.fi or 1, #v.steps)) or nil
  T.titleBar(gc, { r.title, #r.variants > 1 and v.label or "steps" }, acc,
    fv and (fi .. " of " .. #v.steps) or ((S.one and "one at a time" or "all steps") .. (S.explain and " + explain" or "")))
  local top = T.BAR + 2
  local numW = 15
  local x0 = PAD + numW
  local avail = W - x0 - PAD - 4
  local count = S.one and math.max(1, S.shown) or #v.steps
  count = math.min(count, #v.steps)
  local from, total = 1, count
  if fv then from, count, total = fi, fi, #v.steps end -- focus view: one open step, the rest folded
  -- equals column
  local eqX = 0
  for i = from, count do
    local l = splitEq(v.steps[i][2])
    if l then
      local L = MD.layout(gc, l, f.math, false)
      if L.w <= avail * 0.45 then eqX = math.max(eqX, L.w) end
    end
  end
  gc:clipRect("set", 0, top, W, H - top)
  local y = top + 3 - S.scroll
  local y0 = y
  if fv and fi > 1 then
    -- finished steps: one line each (number, label, math), the last few only
    local rowH = f.small + 6
    local first = math.max(1, fi - 5)
    if first > 1 then
      T.font(gc, f.small); T.col(gc, T.MUTED)
      gc:drawString("... " .. (first - 1) .. " earlier", x0, y, "top")
      y = y + rowH
    end
    for i = first, fi - 1 do
      local st = v.steps[i]
      hitArea(PAD, y - 1, W - 2 * PAD, rowH, { fstep = i })
      T.font(gc, f.small); T.col(gc, T.MUTED)
      gc:drawString(tostring(i), PAD, y, "top")
      gc:drawString(st[1] or "", x0, y, "top")
      local lw = gc:getStringWidth(st[1] or "") + 10
      local m = MD.pretty(st[2] or "")
      T.col(gc, T.dim(T.TEXT, 0.6))
      local room = avail - lw
      if st.grid or m == "" then m = st.grid and "(table)" or ""
      elseif gc:getStringWidth(m) > room then
        while #m > 1 and gc:getStringWidth(m .. "...") > room do m = m:sub(1, #m - 1) end
        m = m .. "..."
      end
      gc:drawString(m, x0 + lw, y, "top")
      T.col(gc, T.LINE); gc:fillRect(x0, y + rowH - 3, avail, 1)
      y = y + rowH
    end
    y = y + 3
  end
  local prevL, prevR
  local paper = S.settings.work ~= 2
  local soft = T.dim(acc, 0.75)
  local prevSL, prevSR, prevRw
  -- "-6   -6" under each side: under the struck term if there is one, else at the side's end
  local function opRow(change, y)
    local ct = changeText(change)
    if paper then T.font(gc, f.small); T.col(gc, soft) else T.font(gc, f.small, "b"); T.col(gc, T.dim(acc, 0.9)) end
    local cw = gc:getStringWidth(ct)
    local lx = prevSL and math.floor((prevSL[1] + prevSL[2] - cw) / 2) or (x0 + eqX - cw)
    local rx = prevSR and math.floor((prevSR[1] + prevSR[2] - cw) / 2) or (x0 + eqX + 16 + math.max(0, prevRw - cw))
    gc:drawString(ct, lx, y, "top")
    gc:drawString(ct, rx, y, "top")
    return y + f.small
  end
  for i = from, count do
    local s = v.steps[i]
    local nxt = i < total and v.steps[i + 1] or nil
    local chain = paper and not S.explain and nxt and nxt.change
    local math_ = s[2] or ""
    if s.section then
      T.font(gc, f.text, "b"); T.col(gc, acc)
      gc:drawString(s.section, PAD, y, "top")
      y = y + f.text + 6
    end
    if s.grid then
      T.font(gc, f.small); T.col(gc, T.MUTED)
      gc:drawString(tostring(i), PAD, y + 2, "top")
      if s[1] and s[1] ~= "" then gc:drawString(s[1], x0, y, "top"); y = y + f.small + 4 end
      y = gridStep(gc, s.grid, x0, y, avail, f, acc)
      prevL, prevR = nil, nil
    else
    local l, rr, rel = splitEq(math_)
    local Ll, Lr, Lm
    local mathColor = s.check == "ok" and T.OK or (s.check == "bad" and T.BAD or T.TEXT)
    if l then
      Ll = MD.layout(gc, l, f.math, s.key, nil)
      if Ll.w > eqX then l = nil end
    end
    -- change annotation under the previous line
    -- compact: change annotation above this line (paper draws it under the previous line instead)
    if s.change and l and prevL and not paper then
      y = opRow(s.change, y - 3) + 3
    end
    -- label: right side if it fits, else its own line
    T.font(gc, f.small)
    local label = s[1] or ""
    local lw = gc:getStringWidth(label)
    local mathW
    if l then
      Lr = MD.layout(gc, rr, f.math, s.key, avail - eqX - 16)
      mathW = eqX + 16 + Lr.w
    else
      Lm = MD.layout(gc, MD.pretty(math_), f.math, s.key, avail)
      mathW = Lm.w
    end
    local labelRight = mathW + 10 + lw <= avail
    if not labelRight and label ~= "" then
      T.col(gc, T.MUTED); gc:drawString(label, x0, y, "top")
      y = y + f.small + 4
    end
    T.font(gc, f.small); T.col(gc, T.MUTED)
    gc:drawString(tostring(i), PAD, y + 2, "top")
    local h
    if l then
      local hlL = prevL and MD.diff(prevL, l) or nil
      local hlR = prevR and MD.diff(prevR, rr) or nil
      -- paper: strike the term the next step's change cancels
      local stL, stR
      if paper and s.strike then stL, stR = MD.find(l, s.strike), MD.find(rr, s.strike) end
      if paper and nxt and nxt.change and not (stL or stR) then
        stL = cancelRange(l, nxt.change)
        if not stL then stR = cancelRange(rr, nxt.change) end
      end
      local oL = { color = mathColor, hl = hlL, hlColor = acc, strike = stL, strikeColor = soft }
      local oR = { color = mathColor, hl = hlR, hlColor = acc, strike = stR, strikeColor = soft }
      MD.draw(gc, Ll, x0 + eqX - Ll.w, y + (MD.ascent(Lr) - MD.ascent(Ll)) * (MD.ascent(Lr) > MD.ascent(Ll) and 1 or 0), oL)
      local ay = y + math.max(0, MD.ascent(Ll) - MD.ascent(Lr))
      local base = y + math.max(MD.ascent(Ll), MD.ascent(Lr))
      T.font(gc, f.math, s.key and "b" or "r"); T.col(gc, T.TEXT)
      gc:drawString(rel, x0 + eqX + 8 - math.floor(gc:getStringWidth(rel) / 2), base, "baseline")
      MD.draw(gc, Lr, x0 + eqX + 16, ay, oR)
      h = math.max(Ll.h, Lr.h) + math.abs(MD.ascent(Ll) - MD.ascent(Lr))
      prevL, prevR, prevRw = l, rr, Lr.w
      prevSL = oL.sx1 and { oL.sx1, oL.sx2 } or nil
      prevSR = oR.sx1 and { oR.sx1, oR.sx2 } or nil
    else
      MD.draw(gc, Lm, x0, y, { color = mathColor, strike = paper and s.strike and MD.find(math_, s.strike), strikeColor = soft })
      h = Lm.h
      prevL, prevR = nil, nil
    end
    if s.check == "bad" then T.col(gc, T.BAD); gc:fillRect(x0, y + math.floor(h / 2), mathW, 1) end
    if labelRight and label ~= "" then
      T.font(gc, f.small); T.col(gc, T.MUTED)
      gc:drawString(label, W - PAD - 4 - lw, y + 2, "top")
    end
    y = y + h + 4
    -- paper: the next step's operation goes right under this line
    if paper and l and nxt and nxt.change and splitEq(nxt[2]) then y = opRow(nxt.change, y - 3) + 4 end
    end
    if S.explain and s.why then
      y = T.para(gc, (s.why:gsub("%^2", "\194\178"):gsub("%^3", "\194\179")), x0 + 4, y - 1, avail - 4, T.dim(acc, 0.85), f.small, "i", f.small + 3) + 2
    end
    if not chain then T.col(gc, T.LINE); gc:fillRect(x0, y - 2, avail, 1) end
    y = y + 2
  end
  if fv and fi < #v.steps then
    hitArea(0, y, W, H - y, { fnext = true })
    T.font(gc, 9); T.col(gc, T.MUTED)
    gc:drawString("2 next step   8 back   enter: why this step", PAD, y + 2, "top")
    y = y + 16
  elseif S.one and S.shown < #v.steps then
    T.font(gc, 9); T.col(gc, T.MUTED)
    gc:drawString("enter or 2: next step (" .. math.max(1, S.shown) .. "/" .. #v.steps .. ")   8 back", PAD, y + 2, "top")
    y = y + 16
  else
    y = y + 3 + answerCard(gc, v.answer, y + 3, acc) + 4
  end
  gc:clipRect("reset")
  local content = y - y0 + 4
  S.scrollMax = math.max(0, content - (H - top))
  T.scrollbar(gc, top, H - top, content, S.scroll, acc)
end

---------------------------------------------------------------- one step in full
local function reason(gc)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local f = F()
  local r, v = S.res, S.variant()
  local acc = accentOf(S.solverId)
  local i = math.max(1, math.min(S.fi or 1, #v.steps))
  local st = v.steps[i]
  T.titleBar(gc, { r.title, "step " .. i .. " of " .. #v.steps }, acc, "esc back")
  local top = T.BAR + 4
  local y = top - S.scroll
  local y0 = y
  local avail = W - 2 * PAD - 6
  gc:clipRect("set", 0, T.BAR, W, H - T.BAR - 13)
  if st.section then
    T.font(gc, f.text, "b"); T.col(gc, acc)
    gc:drawString(st.section, PAD, y, "top"); y = y + f.text + 6
  end
  T.font(gc, f.text, "b"); T.col(gc, T.TEXT)
  gc:drawString(st[1] or "", PAD, y, "top"); y = y + f.text + 6
  if st.grid then
    y = gridStep(gc, st.grid, PAD, y, avail, f, acc) + 4
  elseif st[2] and st[2] ~= "" then
    local L = MD.layout(gc, MD.pretty(st[2]), f.answer, true, avail)
    local col = st.check == "ok" and T.OK or (st.check == "bad" and T.BAD or T.TEXT)
    MD.draw(gc, L, PAD + 4, y, { color = col })
    y = y + L.h + 8
  end
  if st.change then
    T.font(gc, f.small, "b"); T.col(gc, T.dim(acc, 0.9))
    gc:drawString("Do to both sides: " .. changeText(st.change), PAD, y, "top"); y = y + f.small + 6
  end
  T.font(gc, f.small, "b"); T.col(gc, T.MUTED)
  gc:drawString("Why", PAD, y, "top"); y = y + f.small + 3
  y = T.para(gc, ((st.why or "This step writes down the result of the one before it."):gsub("%^2", "\194\178"):gsub("%^3", "\194\179")), PAD, y, avail, T.TEXT, f.text, "r", f.text + 4) + 4
  local prev = v.steps[i - 1]
  if prev and not prev.grid and prev[2] and prev[2] ~= "" then
    T.font(gc, f.small, "b"); T.col(gc, T.MUTED)
    gc:drawString("Step before", PAD, y, "top"); y = y + f.small + 3
    local L = MD.layout(gc, MD.pretty(prev[2]), f.math, false, avail)
    MD.draw(gc, L, PAD + 4, y, { color = T.dim(T.TEXT, 0.6) })
    y = y + L.h + 6
  end
  gc:clipRect("reset")
  S.scrollMax = math.max(0, y - y0 - (H - T.BAR - 13 - 4))
  T.scrollbar(gc, T.BAR, H - T.BAR - 13, y - y0 + 4, S.scroll, acc)
  T.font(gc, 7); T.col(gc, T.MUTED)
  gc:drawString("left/right other step   up/down scroll   esc back", PAD, H - 12, "top")
end

---------------------------------------------------------------- graph, formula, teach, compare
local function graph(gc)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local acc = accentOf(S.solverId)
  T.titleBar(gc, { S.res.title, "graph" }, acc, "esc back")
  G.draw(gc, S.res.graph, S.gview, 0, T.BAR, W, H - T.BAR - 13, acc)
  T.font(gc, 9); T.col(gc, T.MUTED)
  gc:drawString("arrows move   + - zoom", PAD, H - 12, "top")
end

local function formula(gc)
  local W, PAD = T.W(), T.PAD
  local acc = accentOf(S.solverId)
  T.titleBar(gc, { S.res.title, "formulas" }, acc, "esc back")
  local s = S.solverId and C.byId(S.solverId)
  local list = S.res.formula or (s and s.formula)
  local y = T.BAR + 6
  if not list or #list == 0 then
    T.para(gc, "No formula for this one. Open the steps (enter) to see each move.", PAD, y, W - 2 * PAD, T.MUTED, 10)
    return
  end
  for _, fx in ipairs(list) do
    local name, m = fx:match("^(.-):%s*(.*)$")
    if not name or name:find("[=/%^]") then name, m = nil, fx end
    if name then
      T.font(gc, 9); T.col(gc, T.MUTED)
      gc:drawString(name, PAD, y, "top")
      y = y + 12
    end
    local L = MD.layout(gc, m, F().answer, false, W - 2 * PAD - 12)
    T.box(gc, PAD, y, W - 2 * PAD, L.h + 8, acc)
    MD.draw(gc, L, PAD + 6, y + 4, { color = T.TEXT })
    y = y + L.h + 14
  end
end

local function teach(gc)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local f = F()
  local acc = accentOf(S.solverId)
  local tp = S.teach
  local page = tp.pages[tp.page]
  T.titleBar(gc, { "Teach " .. tp.page .. "/" .. #tp.pages, page.title }, acc, "esc done")
  local top = T.BAR + 2
  gc:clipRect("set", 0, top, W, H - top - 13)
  local y = top + 4 - S.scroll
  local y0 = y
  local w = W - 2 * PAD - 4
  for _, it in ipairs(page.items) do
    if it.k == "text" then y = T.para(gc, it.s, PAD, y, w, T.TEXT, f.text) + 2
    elseif it.k == "head" then
      T.font(gc, f.text, "b"); T.col(gc, acc); gc:drawString(it.s, PAD, y, "top"); y = y + f.text + 6
    elseif it.k == "math" then
      local L = MD.layout(gc, it.s, f.math, false, w)
      MD.draw(gc, L, PAD + 4, y, { color = T.TEXT }); y = y + L.h + 6
    elseif it.k == "step" then
      T.font(gc, f.text, "b"); T.col(gc, acc)
      gc:drawString(it.n .. ". " .. it.label, PAD, y, "top"); y = y + f.text + 5
      local L = MD.layout(gc, it.math or "", f.math, false, w - 8)
      MD.draw(gc, L, PAD + 8, y, { color = T.TEXT }); y = y + L.h + 3
      if it.why then y = T.para(gc, it.why, PAD + 8, y, w - 8, T.MUTED, f.small) end
      if it.keys then y = T.para(gc, "Calculator: type " .. it.keys .. " then enter", PAD + 8, y, w - 8, T.dim(acc, 0.85), f.small) end
      y = y + 5
    end
  end
  gc:clipRect("reset")
  local content = y - y0
  S.scrollMax = math.max(0, content - (H - top - 13))
  T.scrollbar(gc, top, H - top - 13, content, S.scroll, acc)
  T.font(gc, 9); T.col(gc, T.MUTED)
  gc:drawString("enter/right next   left back   up/down scroll", PAD, H - 12, "top")
end

local function compare(gc)
  local W, PAD = T.W(), T.PAD
  local acc = accentOf(S.solverId)
  T.titleBar(gc, { S.res.title, "compare" }, acc, "esc back")
  local y = T.BAR + 6
  y = T.para(gc, "Type your answer, then enter:", PAD, y, W - 2 * PAD, T.MUTED, 10)
  y = y + editBox(gc, S.cmp.ed, PAD, y + 2, W - 2 * PAD, true, acc, nil, 11) + 6
  y = preview(gc, S.cmp.ed.text, PAD, y, W - 2 * PAD)
  if S.cmp.msg then
    y = T.para(gc, (S.cmp.same and "Match: " or "No match: ") .. S.cmp.msg, PAD, y + 4, W - 2 * PAD, S.cmp.same and T.OK or T.BAD, 10)
  end
end

---------------------------------------------------------------- settings, about, news, help
local function settings(gc)
  local W, PAD = T.W(), T.PAD
  T.titleBar(gc, { "Solvr", "Settings" }, T.ACCENT, "esc back")
  local y = T.BAR + 5
  for i, row in ipairs(S.SETTINGS) do
    local sel = i == S.ssel
    if sel then T.box(gc, PAD - 2, y - 2, W - 2 * PAD + 4, 16, T.ACCENT) end
    T.font(gc, 10, "b"); T.col(gc, T.ACCENT); gc:drawString(i <= 10 and tostring(i % 10) or " ", PAD + 2, y, "top")
    T.font(gc, 10); T.col(gc, T.TEXT); gc:drawString(row.name, PAD + 16, y, "top")
    local val = row.opts[S.settingGet(row)]
    local s = sel and ("< " .. val .. " >") or val
    T.col(gc, sel and T.ACCENT or T.MUTED)
    gc:drawString(s, W - PAD - 4 - gc:getStringWidth(s), y, "top")
    hitArea(PAD - 2, y - 2, W - 2 * PAD + 4, 16, { row = i })
    y = y + 16
  end
  T.font(gc, 9); T.col(gc, T.MUTED)
  gc:drawString("left/right or number to change", PAD, T.H() - 12, "top")
end

local function kb(n)
  if n >= 1048576 then return string.format("%.1f MB", n / 1048576) end
  return string.format("%.1f KB", n / 1024)
end

local function about(gc)
  local W, PAD = T.W(), T.PAD
  T.titleBar(gc, { "Solvr", "About" }, T.ACCENT, "esc back")
  local y = T.BAR + 8
  T.logo(gc, PAD, y + 2, 14)
  T.font(gc, 16, "b")
  local x = PAD + 34
  for i, c in ipairs({ "S", "o", "l", "v", "r" }) do
    T.col(gc, C.subjects[(i - 1) % #C.subjects + 1].color)
    gc:drawString(c, x, y, "top")
    x = x + gc:getStringWidth(c)
  end
  T.font(gc, 10); T.col(gc, T.MUTED); gc:drawString("v" .. C.VERSION, x + 6, y + 6, "top")
  y = y + 26
  local lines = {
    { "By James Thiessen (TheGeneral4757)", T.TEXT },
    { "\194\169 2026 James Thiessen. GPL-3.0. No warranty.", T.TEXT },
    { "github.com/TheGeneral4757/solvr", T.ACCENT },
    { "Built " .. B.date .. ", commit " .. B.commit .. ", " .. #C.solvers .. " solvers", T.MUTED },
    { "Not affiliated with Texas Instruments.", T.MUTED },
    { "Last backup: " .. (S.link.lastBackup or "never"), T.TEXT },
    { "Saved data: " .. kb(S.saveSize()) .. ", room left: " .. (S.link.free and kb(S.link.free) or "unknown, plug in to sync"), T.TEXT },
  }
  for _, l in ipairs(lines) do y = T.para(gc, l[1], PAD, y, W - 2 * PAD, l[2], 10) + 2 end
  T.font(gc, 9); T.col(gc, T.MUTED)
  gc:drawString("enter: what's new   1: license   2: credits   3: study stats", PAD, T.H() - 12, "top")
end

-- Study stats: totals, topics and weeks as bars.
local function stats(gc)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local st = S.stats
  T.titleBar(gc, { "Solvr", "Study stats" }, T.ACCENT, "esc back")
  local top = T.BAR + 2
  gc:clipRect("set", 0, top, W, H - top)
  local y0 = top + 4 - S.scroll
  local y = y0
  local cur = ST.weekKey(ST.now())
  local weekN = 0
  if cur and st.w[cur] then for _, v in pairs(st.w[cur]) do weekN = weekN + v end end
  T.font(gc, 11, "b"); T.col(gc, T.TEXT)
  gc:drawString(st.n .. " solved" .. (cur and ("   " .. weekN .. " this week") or ""), PAD, y, "top")
  y = y + 18
  local function bars(head, list, maxN, nameOf, colorOf)
    T.font(gc, 10, "b"); T.col(gc, T.ACCENT); gc:drawString(head, PAD, y, "top"); y = y + 15
    local best = 1
    for _, r in ipairs(list) do best = math.max(best, r[2]) end
    local labW = 118
    for i, r in ipairs(list) do
      if i > maxN then break end
      T.font(gc, 9); T.col(gc, T.TEXT)
      local label = nameOf(r[1])
      while #label > 1 and gc:getStringWidth(label) > labW - 4 do label = label:sub(1, #label - 1) end
      gc:drawString(label, PAD, y, "top")
      T.col(gc, colorOf(r[1]))
      local bw = math.max(2, math.floor((W - 2 * PAD - labW - 30) * r[2] / best))
      gc:fillRect(PAD + labW, y + 2, bw, 8)
      T.col(gc, T.MUTED); gc:drawString(tostring(r[2]), PAD + labW + bw + 4, y, "top")
      y = y + 13
    end
    y = y + 4
  end
  if st.n == 0 then
    y = T.para(gc, "Nothing yet. Every problem you solve is counted here, by topic and week. It is kept on the calculator and solvr-link can read it.", PAD, y, W - 2 * PAD, T.MUTED, 9, "r", 12)
  else
    bars("By topic", ST.ranked(st.g), 11, function(n) return n end, function(n) local g = C.groups[n]; return g and g.color or T.ACCENT end)
    bars("Most used", ST.ranked(st.s), 6, function(id) local s = C.byId(id); return s and s.name or id end, function(id) local s = C.byId(id); return s and C.groupOf(s).color or T.ACCENT end)
    local wl = ST.weeks(st)
    if #wl > 0 then bars("By week", wl, 8, function(w) return w end, function() return T.ACCENT end) end
  end
  gc:clipRect("reset")
  S.scrollMax = math.max(0, y - y0 - (H - top) + 8)
  T.scrollbar(gc, top, H - top, y - y0 + 8, S.scroll)
end

local function scrollText(gc, crumbs, items, footer)
  local W, H, PAD = T.W(), T.H(), T.PAD
  T.titleBar(gc, crumbs, T.ACCENT, "esc back")
  local top = T.BAR + 2
  local bottom = footer and H - 13 or H
  gc:clipRect("set", 0, top, W, bottom - top)
  local y = top + 4 - S.scroll
  local y0 = y
  for _, it in ipairs(items) do
    if it.head then
      T.font(gc, 10, "b"); T.col(gc, it.color or T.ACCENT); gc:drawString(it.head, PAD, y, "top"); y = y + 15
    elseif it.key then
      T.font(gc, 9, "b"); T.col(gc, T.TEXT); gc:drawString(it.key, PAD + 2, y, "top")
      y = T.para(gc, it.text, PAD + 78, y, W - 2 * PAD - 84, T.MUTED, 9, "r", 12)
    else
      y = T.para(gc, it.text, PAD, y, W - 2 * PAD - 4, it.color or T.TEXT, 9, "r", 12) + 1
    end
  end
  gc:clipRect("reset")
  S.scrollMax = math.max(0, y - y0 - (bottom - top) + 6)
  T.scrollbar(gc, top, bottom - top, y - y0 + 6, S.scroll)
  if footer then T.font(gc, 9); T.col(gc, T.MUTED); gc:drawString(footer, PAD, H - 12, "top") end
end

local function inbox(gc)
  T.titleBar(gc, { "Solvr", "Inbox" }, T.ACCENT, "esc back")
  local names = {}
  for i, ix in ipairs(S.inboxOrder()) do
    local it = S.inbox[ix]
    local n = (it.opened and "  " or "* ") .. it.title
    T.font(gc, 10)
    while #n > 4 and gc:getStringWidth(n) > T.W() - 2 * T.PAD - 24 do n = n:gsub("[\128-\191]*[^\128-\191]$", "") end
    names[i] = n
  end
  listRows(gc, names, S.isel, T.ACCENT, T.BAR + 6, true)
  if #names > 0 then
    T.font(gc, 9); T.col(gc, T.MUTED)
    gc:drawString("* = new   number or enter to read", T.PAD, T.H() - 12, "top")
  end
end

local function inboxItem(gc)
  local it = S.item
  local items = { { head = it.title }, { text = it.kind .. (it.by ~= "" and (" from " .. it.by) or "") .. (it.date ~= "" and (", " .. it.date) or ""), color = T.MUTED } }
  if it.kind == "doc" and it.body == "" then items[#items + 1] = { text = "This item is a document with no text." }
  else items[#items + 1] = { text = it.body } end
  scrollText(gc, { "Inbox", "Read" }, items)
end

local function license(gc)
  scrollText(gc, { "About", "License" }, {
    { head = "Free software" },
    { text = "Solvr is free software under the GNU General Public License v3.0. You may use, share and change it under those terms." },
    { head = "No warranty" },
    { text = "It comes with no warranty, to the extent the law allows. Check your answers." },
    { text = "The full license text is the LICENSE file in the repository: github.com/TheGeneral4757/solvr" },
    { head = "Trademarks" },
    { text = "Not affiliated with Texas Instruments. TI-Nspire is a trademark of Texas Instruments." },
  })
end

local function credits(gc)
  scrollText(gc, { "About", "Credits" }, {
    { head = "Solvr" }, { text = "By James Thiessen (TheGeneral4757)." },
    { head = "Luna" }, { text = "Packs the .tns file. By Olivier Armand, Mozilla Public License 1.1." },
    { head = "Lua" }, { text = "The language the calculator runs. lua.org, PUC-Rio, MIT license." },
    { head = "libnspire, nspire-cli" }, { text = "Used for the PC side (coming later)." },
  })
end

local function news(gc)
  local items = { { head = "What's new in v" .. C.VERSION } }
  for _, l in ipairs(B.news) do items[#items + 1] = { text = "- " .. l } end
  scrollText(gc, { "About", "What's new" }, items)
end

local HELP = {
  home = { tip = "Press a number to pick a topic and fill in boxes, or tab to type a problem the worksheet way.",
    keys = { { "1-9, 0", "open a topic" }, { "tab", "type in the box; while typing, open that solver's form filled in" }, { "enter", "solve" }, { "up/down", "recent (or history while typing)" },
      { "ctrl+del", "clear the box" }, { "esc", "leave the box / undo a picked solver" }, { "menu", "every solver, settings, about" } } },
  group = { tip = "Pick what the problem asks for.", keys = { { "1-9, 0", "open that one" }, { "up/down", "move" }, { "enter", "open" }, { "esc", "back" } } },
  form = { tip = "Fill each box with numbers. Use (-) for negatives and / for fractions. Type ans to reuse the last answer.",
    keys = { { "enter", "next box, solve on the last" }, { "space ,", "next box" }, { "up/down", "move between boxes (up from the first reaches the type-it-all line)" }, { "1-4", "pick a sign or choice" },
      { "ctrl+del", "clear this box" }, { "esc", "back" } } },
  pick = { tip = "Your input fits more than one problem type. Pick the one the question asks.", keys = { { "1-6", "pick" }, { "enter", "pick the highlighted one" } } },
  result = { tip = "The answer is in the box. Press enter for the work.",
    keys = { { "enter", "show steps" }, { "1", "explain on/off" }, { "3", "formula card" }, { "4", "copy answer" }, { "5", "teach me" },
      { "6", "compare my answer" }, { "7", "graph" }, { "9", "decimal places: auto, 1, 2, 3" }, { "0", "edit and solve again" }, { "left/right", "other form or method" },
      { "tab", "steps all at once / one at a time / focus" }, { "8 / 2", "step back / forward (one at a time, focus)" }, { "enter", "focus: why this step" }, { "( )", "other problems (when you typed several)" }, { "letters", "start a new problem" } } },
  graph = { tip = "The graph fits the important points. Move around to see more.", keys = { { "arrows", "move" }, { "+ -", "zoom in / out" }, { "esc", "back" } } },
  teach = { tip = "A short lesson with your numbers.", keys = { { "enter right", "next page" }, { "left", "previous page" }, { "esc", "back" } } },
  compare = { tip = "Type the answer you got. Different forms of the same answer count as a match.", keys = { { "enter", "check" }, { "esc", "back" } } },
  settings = { tip = "Settings are saved with the document.", keys = { { "up/down", "pick a setting" }, { "left/right", "change it" } } },
}
HELP.reason = { tip = "One step, explained.", keys = { { "left/right", "other step" }, { "up/down", "scroll" }, { "esc", "back" } } }
HELP.steps = HELP.result
HELP.formula = HELP.result
HELP.notes = req("notes").help
HELP.ptable = req("ptable").help

local function help(gc)
  local prev = S.stack[#S.stack]
  local which = prev and prev.mode or "home"
  local h = HELP[which] or HELP.home
  local items = { { text = h.tip }, { head = "Keys" } }
  for _, k in ipairs(h.keys) do items[#items + 1] = { key = k[1], text = k[2] } end
  scrollText(gc, { "Help", which }, items, "? again: full guide with examples")
end

local function guide(gc)
  local items = { { head = "Type it like the worksheet" },
    { text = "Points: (-8,5) (-4,0) or just -8 5 -4 0. Fractions: 3/4. Negatives: the (-) key. Words like parallel, factor, vertex help it choose." },
    { text = "Several problems: separate them with ; and flip with ( )." } }
  for _, g in ipairs(C.groups) do
    if #g.list > 0 then
      items[#items + 1] = { head = g.key .. "  " .. g.name, color = g.color }
      for _, s in ipairs(g.list) do
        items[#items + 1] = { text = s.name .. (s.example and (":  " .. s.example) or ""), color = T.TEXT }
      end
    end
  end
  items[#items + 1] = { head = "Shortcut words" }
  items[#items + 1] = { text = "slope line par perp std si int for ineq sys vtx disc cs qf fac exp(and) expo(nents) simp div syn classify rat excl rad dom inv comp table graph quadreg expreg powreg lnreg function consecutive mixture percent interest" }
  scrollText(gc, { "Help", "Guide" }, items)
end

---------------------------------------------------------------- dispatch
local SCREENS = {
  splash = splash, home = home, group = group, form = form, pick = pick, result = result, steps = steps,
  reason = reason, stats = stats, graph = graph, formula = formula, teach = teach, compare = compare, settings = settings, about = about,
  notes = function(gc) req("notes").paint(gc) end,
  ptable = function(gc) req("ptable").paint(gc) end,
  news = news, license = license, credits = credits, inbox = inbox, inboxItem = inboxItem, help = help, guide = guide,
}

function SC.paint(gc)
  hits = {}
  T.col(gc, T.BG); gc:fillRect(0, 0, T.W(), T.H())
  local f = SCREENS[S.mode] or home
  local ok, err = pcall(f, gc)
  if not ok then
    gc:clipRect("reset")
    T.para(gc, "Screen error: " .. tostring(err), T.PAD, T.BAR + 4, T.W() - 2 * T.PAD, T.BAD, 9)
    if SOLVR_TEST then error(err, 0) end
  end
end

return SC
