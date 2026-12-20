-- Notes: folders by subject, a reader that draws headings, lists and bold, links to solvers,
-- quick capture, search, pinned notes and formula sheets. Layout of the saved data: docs/state.md.
-- Entry for the home screen: S.openNotes() (or S.openNotes(noteId)); pinned list: S.pinnedNotes().
local C = req("core")
local T = req("theme")
local S = req("state")
local N = {}

local FOLDERS = { { "math", "Math" }, { "science", "Science" }, { "earth", "Earth" }, { "computer", "Computer" }, { "other", "Other" } }
for i, f in ipairs(FOLDERS) do f[3] = C.subjects[i].color end -- same colors as the subject bar (other = Notes)
local function folderInfo(f) for _, r in ipairs(FOLDERS) do if r[1] == f then return r end end end
-- Caps match solvr-link (link/core/src/notes.rs): it refuses a library that goes over them.
local MAX_NOTES, MAX_BODY, MAX_TOTAL, MAX_TITLE, CAP_MAX = 80, 3000, 60000, 60, 300

local function changed() if document and document.markChanged then document.markChanged() end end
local function str(v, max) if type(v) == "string" then return v:sub(1, max) end end

---------------------------------------------------------------- saved data
-- S.notes: list of { id, f folder, t title, b body, k "f" = formula sheet, p pinned, u unsynced quick note, d date }
function N.save() return { list = S.notes } end

function N.restore(t)
  S.notes = {}
  if type(t) ~= "table" or type(t.list) ~= "table" then return end
  local total, seen = 0, {}
  for _, n in ipairs(t.list) do
    if #S.notes >= MAX_NOTES then break end
    if type(n) == "table" and type(n.id) == "string" and type(n.t) == "string" and not seen[n.id] then
      local b = str(n.b, MAX_BODY) or ""
      if total + #b <= MAX_TOTAL then
        total = total + #b
        seen[n.id] = true
        S.notes[#S.notes + 1] = { id = n.id:sub(1, 64), f = folderInfo(n.f) and n.f or "other", t = n.t:sub(1, MAX_TITLE), b = b,
          k = n.k == "f" and "f" or nil, p = n.p == true or nil, u = n.u == true or nil, d = str(n.d, 20) }
      end
    end
  end
end

-- Pinned notes for the home screen: { { id, title, folder }, ... } by title.
function N.pinned()
  local o = {}
  for _, n in ipairs(S.notes) do if n.p then o[#o + 1] = { id = n.id, title = n.t, folder = n.f } end end
  table.sort(o, function(a, b) return a.title:lower() < b.title:lower() end)
  return o
end
function N.unsynced()
  local c = 0
  for _, n in ipairs(S.notes) do if n.u then c = c + 1 end end
  return c
end
S.pinnedNotes = N.pinned

---------------------------------------------------------------- view state
local V = { view = "top", nav = {}, sel = 1, kind = "folder", folder = "math", q = { text = "", cur = 0 }, ed = { text = "", cur = 0 } }

function N.reading() return V.view == "read" end

local function items()
  local o, words = {}, {}
  if V.kind == "search" then for w in V.q.text:lower():gmatch("%S+") do words[#words + 1] = w end end
  local all = S.notes
  if V.kind == "search" then -- search covers the built-in cards too
    all = {}
    for _, n in ipairs(S.notes) do all[#all + 1] = n end
    for _, c in ipairs(C.cards) do
      c.f = c.f or FOLDERS[C.groups[c.group].subject][1]
      all[#all + 1] = c
    end
  end
  for _, n in ipairs(all) do
    local ok
    if V.kind == "folder" then ok = n.f == V.folder
    elseif V.kind == "pinned" then ok = n.p
    else
      ok = #words > 0
      local hay = (n.t .. " " .. n.b):lower()
      for _, w in ipairs(words) do if not hay:find(w, 1, true) then ok = false end end
    end
    if ok then o[#o + 1] = n end
  end
  table.sort(o, function(a, b)
    local x, y = a.t:lower(), b.t:lower()
    if x ~= y then return x < y end
    return a.id < b.id
  end)
  return o
end

local function go(view)
  V.nav[#V.nav + 1] = { view = V.view, kind = V.kind, folder = V.folder, sel = V.sel, scroll = S.scroll, q = V.q, note = V.note }
  V.view, V.sel, S.scroll = view, 1, 0
end

-- Parse a body into blocks of words. Inline: **bold** and [label](solvr:id).
local function inline(text, links)
  local out, bold, endsSpace = {}, false, true
  local function add(s, b)
    local first = true
    for sp, w in s:gmatch("(%s*)(%S+)") do
      out[#out + 1] = { s = w, b = b, g = first and sp == "" and #out > 0 and not endsSpace or nil }
      first = false
    end
    if s ~= "" then endsSpace = s:match("%s$") ~= nil end
  end
  local pos = 1
  while pos <= #text do
    local la, le, label, id = text:find("%[([^%]]*)%]%(solvr:([%w_%-]+)%)", pos)
    local ba = text:find("**", pos, true)
    if la and (not ba or la < ba) then
      add(text:sub(pos, la - 1), bold)
      if C.byId(id) then
        links[#links + 1] = { id = id, label = label }
        local k, first = #links, true
        for w in label:gmatch("%S+") do
          out[#out + 1] = { s = first and ("[" .. k .. "] " .. w) or w, b = bold, l = k }
          first = false
        end
        endsSpace = false
      else add(label, bold) end
      pos = le + 1
    elseif ba then
      add(text:sub(pos, ba - 1), bold); bold = not bold; pos = ba + 2
    else
      add(text:sub(pos), bold); break
    end
  end
  return out
end

local function parse(body)
  local blocks, links = {}, {}
  for line in (body .. "\n"):gmatch("(.-)\r?\n") do
    local h, ht = line:match("^(#+)%s+(.*)$")
    local sp, li = line:match("^(%s*)[-*+]%s+(.*)$")
    local sn, num, ol = line:match("^(%s*)(%d+)[.)]%s+(.*)$")
    if line:match("^%s*$") or line:match("^%-%-%-+$") then blocks[#blocks + 1] = { gap = true }
    elseif h then blocks[#blocks + 1] = { k = #h == 1 and "h1" or "h2", ind = 0, words = inline(ht, links) }
    elseif li then blocks[#blocks + 1] = { k = "li", ind = math.min(2, math.floor(#sp / 2)), mark = "-", words = inline(li, links) }
    elseif ol then blocks[#blocks + 1] = { k = "ol", ind = math.min(2, math.floor(#sn / 2)), mark = num .. ".", words = inline(ol, links) }
    else blocks[#blocks + 1] = { k = "p", ind = 0, words = inline((line:gsub("^>%s?", "")), links) } end
  end
  return blocks, links
end

local function openNote(n)
  go("read")
  V.note = n
  V.blocks, V.links = parse(n.b)
  V.confirm = nil
end

function N.open(id)
  V.nav, V.view, V.sel, V.msg, V.kind, V.q = {}, "top", 1, nil, "folder", { text = "", cur = 0 }
  if id then for _, n in ipairs(S.notes) do if n.id == id then openNote(n) end end end
  local c = id and C.cardById(id)
  if c then
    -- built-in card: read-only, folder by its subject
    c.f = c.f or FOLDERS[C.groups[c.group].subject][1]
    openNote(c)
    V.nav = {} -- esc leaves Notes, back to the group list
  end
end

---------------------------------------------------------------- text entry (quick note, search)
local function ins(ed, ch)
  if #ed.text + #ch > CAP_MAX then return end
  ed.text = ed.text:sub(1, ed.cur) .. ch .. ed.text:sub(ed.cur + 1)
  ed.cur = ed.cur + #ch
end
local function bak(ed)
  if ed.cur <= 0 then return end
  local p = S.prevPos(ed.text, ed.cur)
  ed.text = ed.text:sub(1, p) .. ed.text:sub(ed.cur + 1)
  ed.cur = p
end

local function capture(text, folder)
  text = text:gsub("%s+", " "):match("^%s*(.-)%s*$")
  if text == "" then return end
  if #S.notes >= MAX_NOTES then return "Notes are full (" .. MAX_NOTES .. ")" end
  local taken = {}
  for _, n in ipairs(S.notes) do taken[n.id] = true end
  local stamp = tostring(os and os.time and os.time() or 0)
  local id, k = "q" .. stamp, 1
  while taken[id] do k = k + 1; id = "q" .. stamp .. "-" .. k end
  local title = text:sub(1, MAX_TITLE)
  if #text > MAX_TITLE then title = title:gsub("[\192-\255][\128-\191]*$", "") end
  local okd, date = pcall(os and os.date, "%Y-%m-%d")
  S.notes[#S.notes + 1] = { id = id, f = folder, t = title, b = text, u = true, d = okd and date or nil }
  changed()
  return "Saved. solvr-link copies it to your PC on the next sync."
end

---------------------------------------------------------------- keys
local function listLen() return V.view == "top" and 9 or #items() end

function N.char(ch)
  V.msg = nil
  local v = V.view
  if v == "edit" then ins(V.ed, ch)
  elseif v == "list" and V.kind == "search" then ins(V.q, ch); V.sel = 1
  elseif ch == "?" then S.push("help")
  elseif v == "top" then
    local n = tonumber(ch)
    if n and n >= 1 and n <= 9 then V.sel = n; N.enter() end
  elseif v == "list" then
    local n = tonumber(ch)
    if n == 0 then n = 10 end
    local it = n and items()[n]
    if it then openNote(it) end
  elseif v == "read" then
    local l = V.links[tonumber(ch) or 0]
    if l then S.openSolverId(l.id) end
  end
end

function N.enter()
  V.msg = nil
  local v = V.view
  if v == "top" then
    local n = V.sel
    if n <= 5 then go("list"); V.kind, V.folder = "folder", FOLDERS[n][1]
    elseif n == 6 then go("list"); V.kind = "pinned"
    elseif n == 7 then S.isel = 1; S.push("inbox")
    elseif n == 8 then go("list"); V.kind, V.q = "search", { text = "", cur = 0 }
    else go("edit"); V.ed, V.capFolder = { text = "", cur = 0 }, "other" end
  elseif v == "list" then
    local it = items()[V.sel]
    if it then openNote(it) end
  elseif v == "read" then
    if #V.links == 1 then S.openSolverId(V.links[1].id) end
  elseif v == "edit" then
    local msg = capture(V.ed.text, V.capFolder)
    if not N.back() then S.pop() end
    V.msg = msg
  end
end

function N.arrow(k)
  V.msg = nil
  local v = V.view
  if v == "edit" then
    if k == "left" then V.ed.cur = S.prevPos(V.ed.text, V.ed.cur) elseif k == "right" then V.ed.cur = S.nextPos(V.ed.text, V.ed.cur) end
  elseif v == "read" then
    local d = k == "up" and -30 or (k == "down" and 30 or 0)
    S.scroll = math.max(0, math.min(S.scrollMax or 0, S.scroll + d))
  elseif k == "up" then V.sel = math.max(1, V.sel - 1)
  elseif k == "down" then V.sel = math.max(1, math.min(listLen(), V.sel + 1)) end
end

function N.tab()
  V.msg = nil
  if V.view == "read" and V.note.card then return
  elseif V.view == "read" then
    V.note.p = (not V.note.p) or nil
    V.msg = V.note.p and "Pinned" or "Unpinned"
    changed()
  elseif V.view == "list" and V.kind == "folder" then
    go("edit"); V.ed, V.capFolder = { text = "", cur = 0 }, V.folder
  end
end

function N.clear()
  if V.view == "edit" then V.ed.text, V.ed.cur = "", 0
  elseif V.view == "list" and V.kind == "search" then V.q.text, V.q.cur, V.sel = "", 0, 1 end
end

function N.backspace()
  V.msg = nil
  if V.view == "edit" then bak(V.ed)
  elseif V.view == "list" and V.kind == "search" then bak(V.q); V.sel = 1
  elseif V.view == "read" and V.note.u then
    -- only quick notes not yet on the PC can be deleted here; the library is the master copy
    if V.confirm == V.note then
      for i, n in ipairs(S.notes) do if n == V.note then table.remove(S.notes, i); break end end
      changed()
      V.confirm = nil
      N.back()
      V.msg = "Deleted"
    else V.confirm = V.note; V.msg = "Press del again to delete this quick note" end
  else N.back() end
end

function N.paste(t)
  local ed = V.view == "edit" and V.ed or (V.view == "list" and V.kind == "search" and V.q)
  if ed then for ch in t:gmatch("[%z\1-\127\194-\244][\128-\191]*") do ins(ed, ch) end end
end

-- Esc: one level up inside Notes. False at the top, so the app leaves the screen.
function N.back()
  V.msg, V.confirm = nil, nil
  local s = table.remove(V.nav)
  if not s then return false end
  V.view, V.kind, V.folder, V.sel, S.scroll, V.q, V.note = s.view, s.kind, s.folder, s.sel, s.scroll, s.q, s.note
  if V.view == "read" then V.blocks, V.links = parse(V.note.b) end
  return true
end

---------------------------------------------------------------- drawing
local function fit(gc, s, room)
  while #s > 3 and gc:getStringWidth(s) > room do s = s:gsub("[\128-\191]*[^\128-\191]$", "") end
  return s
end

-- rows = { { label, tag?, color? } }; numbered with 1-9, 0.
local function drawRows(gc, rows, y0, numbered)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local rowH = 17
  if #rows == 0 then return end
  local n = math.floor((H - y0 - 14) / rowH)
  local sel = math.max(1, math.min(V.sel, #rows))
  local first = math.max(1, math.min(sel - n + 1, #rows - n + 1))
  if sel < first then first = sel end
  for i = first, math.min(#rows, first + n - 1) do
    local r, y = rows[i], y0 + (i - first) * rowH
    local col = r.color or T.ACCENT
    if i == sel then T.box(gc, PAD - 2, y - 2, W - 2 * PAD + 4, rowH, col) end
    local x = PAD + 2
    if numbered then
      T.font(gc, 10, "b"); T.col(gc, col)
      gc:drawString(i <= 9 and tostring(i) or (i == 10 and "0" or " "), x, y, "top")
      x = PAD + 18
    end
    local tw = 0
    if r.tag then T.font(gc, 9); tw = gc:getStringWidth(r.tag) + 6 end
    T.font(gc, 10); T.col(gc, T.TEXT)
    gc:drawString(fit(gc, r.label, W - x - PAD - tw - 6), x, y, "top")
    if r.tag then T.font(gc, 9); T.col(gc, T.MUTED); gc:drawString(r.tag, W - PAD - tw - 2, y + 1, "top") end
  end
  T.scrollbar(gc, y0, n * rowH, #rows * rowH, (first - 1) * rowH)
end

local function footer(gc, text)
  local H = T.H()
  T.font(gc, 9)
  if V.msg then T.col(gc, T.OK); gc:drawString(V.msg, T.PAD, H - 12, "top")
  else T.col(gc, T.MUTED); gc:drawString(text, T.PAD, H - 12, "top") end
end

local function noteTag(n) return n.u and "unsynced" or (n.k == "f" and "formulas" or nil) end

local function top(gc)
  T.titleBar(gc, { "Solvr", "Notes" }, T.ACCENT, "esc back")
  local rows = {}
  for _, f in ipairs(FOLDERS) do
    local c = 0
    for _, n in ipairs(S.notes) do if n.f == f[1] then c = c + 1 end end
    rows[#rows + 1] = { label = f[2], tag = c > 0 and tostring(c) or nil, color = f[3] }
  end
  local p = #N.pinned()
  rows[#rows + 1] = { label = "Pinned", tag = p > 0 and tostring(p) or nil }
  local nNew = S.inboxNew and S.inboxNew() or 0
  rows[#rows + 1] = { label = "Inbox", tag = nNew > 0 and (nNew .. " new") or nil }
  rows[#rows + 1] = { label = "Search all notes" }
  rows[#rows + 1] = { label = "Quick note" }
  drawRows(gc, rows, T.BAR + 6, true)
  local u = N.unsynced()
  footer(gc, u > 0 and (u .. " quick note" .. (u > 1 and "s" or "") .. " waiting for sync") or "number or enter to open")
end

local function list(gc)
  local W, PAD = T.W(), T.PAD
  local fi = folderInfo(V.folder)
  local name = V.kind == "folder" and fi[2] or (V.kind == "pinned" and "Pinned" or "Search")
  T.titleBar(gc, { "Notes", name }, V.kind == "folder" and fi[3] or T.ACCENT, "esc back")
  local y0 = T.BAR + 6
  if V.kind == "search" then
    T.box(gc, PAD, y0 - 2, W - 2 * PAD, 17, T.ACCENT)
    T.font(gc, 10); T.col(gc, T.TEXT)
    local t = V.q.text:sub(1, V.q.cur) .. "|" .. V.q.text:sub(V.q.cur + 1)
    gc:drawString(fit(gc, t, W - 2 * PAD - 8), PAD + 3, y0, "top")
    y0 = y0 + 22
  end
  local rows = {}
  for _, n in ipairs(items()) do rows[#rows + 1] = { label = (n.p and "* " or "") .. n.t, tag = noteTag(n), color = (folderInfo(n.f) or FOLDERS[5])[3] } end
  if #rows == 0 then
    local msg = V.kind == "search" and (V.q.text == "" and "Type to search titles and text." or "No match.")
      or (V.kind == "pinned" and "Nothing pinned. Open a note and press tab." or "No notes here yet. tab: quick note.")
    T.para(gc, msg, PAD, y0, W - 2 * PAD, T.MUTED, 10)
  else
    V.sel = math.max(1, math.min(V.sel, #rows))
    drawRows(gc, rows, y0, V.kind ~= "search")
  end
  footer(gc, V.kind == "search" and "type   up/down   enter open   ctrl+del clear" or (V.kind == "folder" and "number or enter open   tab quick note" or "number or enter to open"))
end

-- Draws (and measures) the blocks from y; only lines inside the viewport are drawn.
local function render(gc, y, vtop, vbottom)
  local PAD = T.PAD
  local maxX = T.W() - PAD - 6
  for _, b in ipairs(V.blocks) do
    if b.gap then y = y + 5
    else
      local size, style = 9, "r"
      if b.k == "h1" then size, style = 11, "b" elseif b.k == "h2" then size, style = 10, "b" end
      local lineH = size + 4
      local x0 = PAD + b.ind * 10
      if b.mark then
        if y + lineH > vtop and y < vbottom then
          if b.k == "li" then T.col(gc, T.ACCENT); gc:fillRect(x0 + 2, y + 4, 3, 3)
          else T.font(gc, size, "b"); T.col(gc, T.ACCENT); gc:drawString(b.mark, x0, y, "top") end
        end
        x0 = x0 + 13
      end
      local x = x0
      for _, w in ipairs(b.words) do
        T.font(gc, size, (w.b or style == "b") and "b" or "r")
        local ww = gc:getStringWidth(w.s)
        local sp = (w.g or x == x0) and 0 or gc:getStringWidth(" ")
        if x ~= x0 and x + sp + ww > maxX then y = y + lineH; x = x0; sp = 0 end
        x = x + sp
        if y + lineH > vtop and y < vbottom then
          T.col(gc, w.l and T.ACCENT or (b.k == "h1" and T.ACCENT or T.TEXT))
          gc:drawString(w.s, x, y, "top")
        end
        x = x + ww
      end
      y = y + lineH + (b.k == "h1" and 3 or (b.k == "h2" and 1 or 0))
    end
  end
  return y
end

local function read(gc)
  local W, H = T.W(), T.H()
  local n = V.note
  local fi = folderInfo(n.f) or FOLDERS[5]
  T.titleBar(gc, { "Notes", fi[2], n.t }, fi[3], n.p and "pinned" or (n.u and "unsynced" or nil))
  local top, bottom = T.BAR + 2, H - 13
  gc:clipRect("set", 0, top, W, bottom - top)
  local y0 = top + 4 - S.scroll
  local y = render(gc, y0, top, bottom)
  gc:clipRect("reset")
  S.scrollMax = math.max(0, y - y0 - (bottom - top) + 6)
  T.scrollbar(gc, top, bottom - top, y - y0 + 6, S.scroll, fi[3])
  local hint = (#V.links > 1 and ("1-" .. #V.links .. " solver   ") or (#V.links == 1 and "1 solver   " or "")) .. (n.card and "card" or "tab pin") .. (n.u and "   del delete" or "")
  footer(gc, hint)
end

local function edit(gc)
  local W, PAD = T.W(), T.PAD
  local fi = folderInfo(V.capFolder)
  T.titleBar(gc, { "Notes", "Quick note" }, fi[3], "esc cancel")
  local y = T.para(gc, "Type one line. It stays on the calculator, marked unsynced, until solvr-link pulls it to your PC.", PAD, T.BAR + 6, W - 2 * PAD, T.MUTED, 9)
  y = y + 4
  local t = V.ed.text:sub(1, V.ed.cur) .. "|" .. V.ed.text:sub(V.ed.cur + 1)
  T.font(gc, 10)
  local lines = T.wrap(gc, t, W - 2 * PAD - 8)
  local h = #lines * 14 + 6
  T.box(gc, PAD, y, W - 2 * PAD, h, fi[3])
  T.col(gc, T.TEXT)
  for i, l in ipairs(lines) do gc:drawString(l, PAD + 4, y + 3 + (i - 1) * 14, "top") end
  T.font(gc, 9); T.col(gc, T.MUTED)
  gc:drawString("Saved in: " .. fi[2] .. "   " .. #V.ed.text .. "/" .. CAP_MAX, PAD, y + h + 4, "top")
  footer(gc, "enter save   ctrl+del clear   esc cancel")
end

function N.paint(gc)
  local v = V.view
  if v == "top" then top(gc) elseif v == "list" then list(gc) elseif v == "read" then read(gc) else edit(gc) end
end

-- Home screen of the Notes subject (called by SC.notes_home). hit(x, y, w, h, t) registers a touch area.
local ROWS = { "Math", "Science", "Earth", "Computer", "Other", "Pinned", "Inbox", "Search", "Quick note" }
function N.home(gc, y, hit)
  local W, H, PAD = T.W(), T.H(), T.PAD
  local cw = math.floor((W - 2 * PAD) / 2)
  local pins = N.pinned()
  for i, name in ipairs(ROWS) do
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    local gx, gy = PAD + col * cw, y + row * 15
    T.font(gc, 10, "b"); T.col(gc, i <= 5 and FOLDERS[i][3] or T.ACCENT)
    gc:drawString(tostring(i), gx + 2, gy, "top")
    T.font(gc, 10); T.col(gc, T.TEXT)
    gc:drawString(name, gx + 14, gy, "top")
    local c = i <= 5 and 0 or (i == 6 and #pins or (i == 7 and (S.inboxNew and S.inboxNew() or 0) or 0))
    if i <= 5 then for _, n in ipairs(S.notes) do if n.f == FOLDERS[i][1] then c = c + 1 end end end
    if c > 0 then
      T.font(gc, 9); T.col(gc, T.MUTED)
      local tag = tostring(c)
      gc:drawString(tag, gx + cw - 8 - gc:getStringWidth(tag), gy + 1, "top")
    end
    hit(gx, gy, cw, 14, { notes = i })
  end
  y = y + 5 * 15 + 3
  local rows = math.max(0, math.floor((H - 40 - y) / 13))
  if #pins > 0 and rows > 0 then
    T.font(gc, 9); T.col(gc, T.MUTED)
    gc:drawString("Pinned", PAD, y, "top")
    for i = 1, math.min(#pins, rows) do
      local ry = y + (i - 1) * 13
      if S.rsel == i then T.box(gc, PAD + 40, ry - 1, W - 2 * PAD - 40, 13, T.ACCENT) end
      T.font(gc, 9); T.col(gc, S.rsel == i and T.TEXT or T.MUTED)
      gc:drawString(fit(gc, pins[i].title, W - 2 * PAD - 52), PAD + 44, ry, "top")
      hit(PAD + 40, ry - 1, W - 2 * PAD - 40, 13, { npin = i })
    end
  elseif #pins == 0 then
    T.font(gc, 9); T.col(gc, T.MUTED)
    gc:drawString("Pin a note (tab while reading) to list it here.", PAD, y, "top")
  end
end
-- Digit on the Notes home: open that row. Pinned list entry: open that note. Both return to home on esc.
function N.homeKey(ch)
  local n = tonumber(ch)
  if not n or n < 1 or n > 9 then return end
  if n == 7 then S.isel = 1; S.push("inbox"); return end
  N.open(); S.push("notes"); N.char(ch); V.nav = {}
end
function N.homeOpen(i)
  local p = N.pinned()[i]
  if not p then return end
  N.open(p.id); S.push("notes"); V.nav = {}
end

N.help = { tip = "Your notes, by subject. The PC library is the master copy; Quick notes typed here are pulled to it on the next sync.",
  keys = { { "1-9", "open a row, or a solver link in a note" }, { "up/down", "move, or scroll a note" }, { "enter", "open" },
    { "tab", "pin a note; in a folder, a quick note" }, { "del", "delete an unsynced quick note" }, { "esc", "back" } } }

return N
