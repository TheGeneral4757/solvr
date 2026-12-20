-- Solvr: state, solving flow, keys, touchpad, menu and save/restore. Drawing is in screens.lua.
local F = req("frac")
local C = req("core")
local I = req("input")
local G = req("graph")
local TE = req("teach")
local CM = req("compare")
local MD = req("mathdraw")
local N = req("notes")
local PT = req("ptable")
local SC = req("screens")
local S = req("state")
local ST = req("study")
local T = req("theme")

local function redraw() platform.window:invalidate() end
-- Flag the document as modified so closing it asks "Save changes?" (Lua can't save by itself).
local function changed() if document and document.markChanged then document.markChanged() end end

---------------------------------------------------------------- text editing
-- An editor is { text, cur }. Handles UTF-8, calculator symbols and auto-closing brackets.
local NORM = {
  ["\226\136\146"] = "-", ["\195\151"] = "*", ["\194\183"] = "*", ["\195\183"] = "/",
  ["\194\178"] = "^2", ["\194\179"] = "^3", ["\226\136\154"] = "sqrt",
}
local function prevPos(s, i)
  if i <= 0 then return 0 end
  i = i - 1
  while i > 0 and s:byte(i + 1) and s:byte(i + 1) >= 128 and s:byte(i + 1) < 192 do i = i - 1 end
  return i
end
local function nextPos(s, i)
  if i >= #s then return #s end
  i = i + 1
  while i < #s and s:byte(i + 1) >= 128 and s:byte(i + 1) < 192 do i = i + 1 end
  return i
end
local function edInsert(ed, ch)
  ch = NORM[ch] or ch:gsub("\226\136\154", "sqrt")
  local nextCh = ed.text:sub(ed.cur + 1, ed.cur + 1)
  if ch == ")" and nextCh == ")" then ed.cur = ed.cur + 1; return end
  if ch == "|" and nextCh == "|" then ed.cur = ed.cur + 1; return end
  local close = ""
  if ch:sub(-1) == "(" then close = ")" end
  if ch == "|" and select(2, ed.text:gsub("|", "")) % 2 == 0 then close = "|" end
  ed.text = ed.text:sub(1, ed.cur) .. ch .. close .. ed.text:sub(ed.cur + 1)
  ed.cur = ed.cur + #ch
end
local function edBack(ed)
  if ed.cur <= 0 then return end
  local p = prevPos(ed.text, ed.cur)
  local gone, nxt = ed.text:sub(p + 1, ed.cur), ed.text:sub(ed.cur + 1, ed.cur + 1)
  local extra = ((gone == "(" and nxt == ")") or (gone == "|" and nxt == "|")) and 1 or 0
  ed.text = ed.text:sub(1, p) .. ed.text:sub(ed.cur + 1 + extra)
  ed.cur = p
end
S.prevPos, S.nextPos = prevPos, nextPos

---------------------------------------------------------------- settings / prefs
local PREF_LABELS = {
  lineForm = { "Slope-intercept", "Standard", "Point-slope" },
  sysMethod = { nil, "Substitution", "Elimination" },
  quadMethod = { nil, "Factoring", "Quadratic formula", "Completing the square" },
}
local function pickVariant(res, label)
  for i, v in ipairs(res.variants) do if v.label == label then return i end end
end
local function applyPrefs(res)
  if res.hinted then return res.default or 1 end
  local st = S.settings
  local d = res.default or 1
  for key, labels in pairs(PREF_LABELS) do
    local l = labels[st[key]]
    local i = l and pickVariant(res, l)
    if i then d = i end
  end
  if st.numbers == 2 then d = pickVariant(res, "Decimal") or d end
  return d
end

---------------------------------------------------------------- solving
local function variant() return S.res and S.res.variants[S.var] end
S.variant = variant

local function lastValue()
  local v = S.lastAnswer
  if not v then return nil end
  return v:match("=%s*([^=,]+)$") or v
end

local function fallback(ctx, why)
  if not math.evalStr then return nil end
  local cmd
  local eqs = {}
  for _, e in ipairs(ctx.eqs) do eqs[#eqs + 1] = e.text end
  for _, e in ipairs(ctx.aeqs) do eqs[#eqs + 1] = e.text end
  local exprs = {}
  for _, e in ipairs(ctx.exprs) do exprs[#exprs + 1] = e.text end
  for _, e in ipairs(ctx.aexprs) do exprs[#exprs + 1] = e.text end
  local function cas(t) return (t:gsub("\226\136\154", "sqrt")) end
  if #eqs == 1 then
    local v = ctx.solvefor or (eqs[1]:find("x") and "x") or (eqs[1]:match("%a")) or "x"
    cmd = "solve(" .. cas(eqs[1]) .. "," .. v .. ")"
  elseif #eqs == 2 then
    cmd = "solve(" .. cas(eqs[1]) .. " and " .. cas(eqs[2]) .. ",{x,y})"
  elseif #exprs == 1 then
    cmd = (ctx.hints.factor and "factor(" or (ctx.hints.expand or ctx.hints.simplify) and "expand(" or "factor(") .. cas(exprs[1]) .. ")"
  else
    return nil
  end
  local ok, out = pcall(math.evalStr, cmd)
  if not ok or not out then return nil end
  return {
    title = "Calculator answer", note = "answer only - no steps for this type yet" .. (why and (" (" .. why .. ")") or ""),
    variants = { { label = "", answer = out, steps = { { "Calculator", cmd }, { "Result", out } } } },
  }
end

local function remember(id)
  if not id then return end
  for i = #S.recent, 1, -1 do if S.recent[i] == id then table.remove(S.recent, i) end end
  table.insert(S.recent, 1, id)
  while #S.recent > 5 do table.remove(S.recent) end
  for k, w in pairs(S.memory) do S.memory[k] = w * 0.8 end
  S.memory[id] = (S.memory[id] or 0) + 10
  SC.dirty()
  changed()
end

-- Drop detail steps (small arithmetic) unless the setting shows them.
local function hideDetail(res)
  if S.settings.arith == 2 then return end
  for _, v in ipairs(res.variants) do
    local kept = {}
    for _, st in ipairs(v.steps or {}) do if not st.detail then kept[#kept + 1] = st end end
    if #kept > 0 then v.steps = kept end
  end
end

local function show(res, text, id)
  hideDetail(res)
  S.res, S.scroll, S.shown = res, 0, 0
  S.var = applyPrefs(res)
  S.solverId = id
  S.mode = "result"
  S.explain = S.settings.explain
  S.one = S.settings.stepMode == 2
  S.fv, S.fi = S.settings.stepMode == 3, 1
  S.last = { text = text, id = id }
  S.rawText = text
  local sv = id and C.byId(id)
  if sv and not S.noStat then ST.count(S.stats, id, sv.group, ST.now()); changed() end
  local v = variant()
  if v then S.lastAnswer = v.answer end
  remember(id)
end

-- Decimal places for a solver: its key-9 override, else the setting (1 = Auto, 2-8 = 0-6).
local function setPlaces(id)
  local i = (id and S.places[id]) or S.settings.places
  F.places = i > 1 and i - 2 or nil
end

local function runSolver(s, ctx, text)
  setPlaces(s.id)
  local ok, res = pcall(s.solve, ctx)
  if ok and res then show(res, text, s.id); return true end
  local fb = fallback(ctx, s.name .. ": " .. tostring(res))
  if fb then show(fb, text, nil); return true end
  S.err = "Couldn't solve as \"" .. s.name .. "\": " .. tostring(res)
  return false
end

local function addHistory(text)
  for i = #S.hist, 1, -1 do if S.hist[i] == text then table.remove(S.hist, i) end end
  S.hist[#S.hist + 1] = text
  while #S.hist > 30 do table.remove(S.hist, 1) end
  S.hi = 0
  changed()
end

-- Solve one problem text. forced = solver id or nil. Returns true when a screen changed.
local function solveText(text, forced)
  local lv = lastValue()
  if lv and I.num and pcall(I.num, lv) then text = text:gsub("%f[%a]ans%f[%A]", function() return "(" .. lv .. ")" end) end
  local ctx = I.read(text)
  if forced then
    local s = C.byId(forced)
    if s then return runSolver(s, ctx, text) end
  end
  local ch = C.choose(ctx, S.memory)
  if ch.auto then return runSolver(ch.auto, ctx, text) end
  if ch.list then
    S.list, S.sel, S.mode, S.ctx, S.ctxText = ch.list, 1, "pick", ctx, text
    return true
  end
  local fb = fallback(ctx, #ctx.errors > 0 and ctx.errors[1] or nil)
  if fb then show(fb, text, nil); return true end
  S.err = #ctx.errors > 0 and ("Couldn't read that: " .. ctx.errors[1]) or "Not sure what to do - try menu to pick a solver"
  return false
end

-- Smart box: one problem, or several separated by ';' when the whole thing isn't one problem.
local function solveBox()
  local text = S.box.text
  if not text:find("%S") then return end
  addHistory(text)
  S.err = nil
  S.multi = nil
  local forced = S.forced
  S.forced = nil
  S.origin = { kind = "box", text = text, forced = forced }
  if not forced and text:find(";") then
    local ctx = I.read(text)
    if not C.choose(ctx).auto and not C.choose(ctx).list then
      local parts = {}
      for p in (text .. ";"):gmatch("([^;]*);") do if p:find("%S") then parts[#parts + 1] = p end end
      if #parts > 1 then
        S.multi = { parts = parts, i = 1 }
        solveText(parts[1])
        return
      end
    end
  end
  solveText(text, forced)
end
S.solveBox = solveBox

local function multiGo(d)
  local m = S.multi
  if not m then return end
  local i = m.i + d
  if i < 1 or i > #m.parts then return end
  m.i = i
  m.seen = m.seen or { true }
  S.noStat = m.seen[i] -- a problem already solved once is not counted again
  m.seen[i] = true
  local solved = solveText(m.parts[i])
  S.noStat = nil
  if not solved then
    S.res = { title = "Problem " .. i, variants = { { label = "", answer = S.err or "Couldn't solve", steps = {} } } }
    S.var, S.mode, S.err = 1, "result", nil
  end
end

---------------------------------------------------------------- navigation
local function go(mode) S.mode = mode; S.scroll = 0 end
local function push(mode)
  S.stack[#S.stack + 1] = { mode = S.mode, scroll = S.scroll }
  go(mode)
end
local function pop()
  local t = table.remove(S.stack)
  if t then S.mode, S.scroll = t.mode, t.scroll else go("home") end
end

-- S.group: index into C.groups, or a verb list from the "By task" menu.
function S.curGroup() return type(S.group) == "table" and S.group or C.groups[S.group] end

local function openGroup(i)
  if type(i) == "table" then
    for gi, g in ipairs(C.groups) do if g == i then i = gi end end
  end
  S.group, S.gsel = i, 1
  go("group")
end
local openSolver
-- A list row is a solver, or a verb's list inside "By task".
local function openItem(it)
  if it.list then S.group, S.gsel = it, 1; go("group")
  elseif it.card then S.openNotes(it.id)
  elseif it.screen then push(it.screen) else openSolver(it) end
end

local gridEnter, gridCommit -- grid form (two-column table), defined after formMove

-- vals (optional): field values to open the form with, instead of what was typed last time.
function openSolver(s, vals)
  S.err = nil
  if s.form then
    vals = vals or S.forms[s.id] or {}
    S.forms[s.id] = vals
    S.form = { id = s.id, idx = 1, vals = vals, smart = { text = "", cur = 0 }, ed = { text = vals[s.form.fields[1].k] or "", cur = 0 } }
    S.form.ed.cur = #S.form.ed.text
    if s.form.grid then gridEnter() end
    go("form")
  else
    S.forced = s.id
    S.box.text, S.box.cur = "", 0
    S.focus = true
    go("home")
  end
end
S.openSolver = openSolver
S.push, S.pop = push, pop
function S.openNotes(id) N.open(id); push("notes") end
-- Open a solver by id from a note link (esc then goes home).
function S.openSolverId(id)
  local s = C.byId(id)
  if not s then return end
  S.stack, S.group = {}, nil
  for gi, g in ipairs(C.groups) do if g.name == s.group then S.group = gi end end
  openSolver(s)
end

local function formField() return C.byId(S.form.id).form.fields[S.form.idx] or { kind = "smart" } end
local function formStore()
  if S.form.idx == 0 then return end
  local f = formField()
  if f.kind == "grid" then return gridCommit() end
  if f.kind == "num" or f.kind == "expr" or not f.kind then S.form.vals[f.k] = S.form.ed.text; changed() end
end
local function formMove(d)
  local s = C.byId(S.form.id)
  local fields = s.form.fields
  formStore()
  local i = S.form.idx + d
  if i < (I.smart(s) and 0 or 1) or i > #fields then return false end
  S.form.idx = i
  if i == 0 then S.form.ed = S.form.smart; return true end
  local t = S.form.vals[fields[i].k]
  S.form.ed = { text = type(t) == "string" and t or "", cur = type(t) == "string" and #t or 0 }
  if fields[i].kind == "grid" then gridEnter() end
  return true
end

---------------------------------------------------------------- grid form
-- S.form.grid = { rows = { {x, y}, ... } (strings), r, c }; the current cell lives in S.form.ed.
-- The rows are saved in the form values as one string: "1,2;2,4".
local GRID_MAX = 50
local function isGrid() return S.mode == "form" and S.form and S.form.id and formField().kind == "grid" end
local function gridEd()
  local g = S.form.grid
  local t = g.rows[g.r][g.c]
  S.form.ed = { text = t, cur = #t }
end
function gridEnter()
  local g = S.form.grid or { r = 1, c = 1 }
  g.rows = {}
  for row in (S.form.vals[formField().k] or ""):gmatch("[^;]+") do
    local a, b = row:match("^([^,]*),([^,]*)$")
    if a then g.rows[#g.rows + 1] = { a, b } end
  end
  if #g.rows == 0 then g.rows[1] = { "", "" } end
  g.r = math.max(1, math.min(g.r, #g.rows))
  S.form.grid = g
  gridEd()
end
function gridCommit()
  local g = S.form.grid
  if not g then return end
  local t = S.form.ed.text
  if t:find("ans") then
    local lv = lastValue()
    if lv and pcall(I.num, lv) then t = t:gsub("%f[%a]ans%f[%A]", function() return lv end); S.form.ed.text, S.form.ed.cur = t, #t end
  end
  g.rows[g.r][g.c] = t
  local out = {}
  for _, row in ipairs(g.rows) do if row[1] ~= "" or row[2] ~= "" then out[#out + 1] = row[1] .. "," .. row[2] end end
  S.form.vals[formField().k] = table.concat(out, ";")
  changed()
end
local function gridGo(r, c)
  gridCommit()
  local g = S.form.grid
  g.r, g.c = r, c
  gridEd()
end
S.gridGo = gridGo
-- Keys in the grid. Returns true when the key was used here.
local function gridKey(kind, arg)
  local g = S.form.grid
  if kind == "char" then
    if arg == " " or arg == "," then gridGo(g.r, 3 - g.c)
    elseif arg:match("^[%d%.%-/ans]$") or arg == "ans" or arg:byte(1) >= 128 then edInsert(S.form.ed, arg); S.err = nil; gridCommit() end
  elseif kind == "enter" then
    if g.r == #g.rows then
      gridCommit()
      if S.form.ed.text == "" or #g.rows >= GRID_MAX then formMove(1)
      else g.rows[#g.rows + 1] = { "", "" }; gridGo(g.r + 1, g.c) end
    else gridGo(g.r + 1, g.c) end
  elseif kind == "tab" or kind == "left" or kind == "right" then gridGo(g.r, 3 - g.c)
  elseif kind == "up" then if g.r > 1 then gridGo(g.r - 1, g.c) end
  elseif kind == "down" then if g.r < #g.rows then gridGo(g.r + 1, g.c) else formMove(1) end
  elseif kind == "back" then
    if S.form.ed.text ~= "" then return false end
    if #g.rows > 1 then
      table.remove(g.rows, g.r)
      g.r = math.max(1, g.r - 1)
      gridEd(); gridCommit()
    end
  elseif kind == "clear" then
    g.rows, g.r, g.c = { { "", "" } }, 1, 1
    gridEd(); gridCommit()
  end
  return true
end
-- Fill the boxes from the type-it-all line, then rest on the last box so enter solves.
local function formFill()
  local s = C.byId(S.form.id)
  local ok, ctx = pcall(I.read, S.form.smart.text)
  local vals = ok and I.fill(s, ctx)
  if not vals then S.err = "Couldn't fill the boxes from that"; return end
  S.err = nil
  for k in pairs(S.form.vals) do S.form.vals[k] = nil end
  for k, v in pairs(vals) do S.form.vals[k] = v end
  formMove(#s.form.fields - S.form.idx)
end

local function formSolve()
  formStore()
  local s = C.byId(S.form.id)
  for _, f in ipairs(s.form.fields) do
    local v = S.form.vals[f.k]
    if (v == nil or v == "") and not f.optional then
      S.err = "Fill in " .. f.label
      return
    end
  end
  local ok, text = pcall(s.form.build, S.form.vals)
  if not ok then S.err = tostring(text); return end
  S.err = nil
  S.multi = nil
  S.origin = { kind = "form", id = s.id }
  addHistory(text)
  solveText(text, s.id)
end
S.formSolve = formSolve

-- Inbox: S.inbox is in arrival order; the screen shows newest first through this order list.
function S.inboxOrder()
  local o = {}
  for i = 1, #S.inbox do o[i] = i end
  table.sort(o, function(a, b)
    local da, db = S.inbox[a].date, S.inbox[b].date
    if da ~= db then return da > db end
    return a > b
  end)
  return o
end
function S.inboxNew()
  local n = 0
  for _, it in ipairs(S.inbox) do if not it.opened then n = n + 1 end end
  return n
end
local function openInbox(sel)
  local it = S.inbox[S.inboxOrder()[sel] or 0]
  if not it then return end
  it.opened = true
  changed()
  S.item = it
  push("inboxItem")
end

local OVERLAY = { help = 1, guide = 1, formula = 1, graph = 1, teach = 1, compare = 1, settings = 1, about = 1, news = 1, inbox = 1, inboxItem = 1, license = 1, credits = 1, notes = 1, ptable = 1, reason = 1, stats = 1 }
local function back()
  local m = S.mode
  if m == "notes" and N.back() then return end
  if OVERLAY[m] then pop()
  elseif m == "steps" then go("result")
  elseif m == "result" then
    if S.origin and S.origin.kind == "ptable" then S.origin = nil; go("ptable")
    elseif S.origin and S.origin.kind == "form" and S.form then go("form")
    else go("home") end
  elseif m == "form" then go(S.group and "group" or "home")
  elseif m == "group" or m == "pick" then go("home")
  elseif m == "home" then
    if S.forced then S.forced = nil
    elseif S.focus then S.focus = false end
  end
end

local function editProblem()
  if S.origin and S.origin.kind == "form" and S.form then go("form")
  else
    S.box.text = S.origin and S.origin.text or S.rawText or ""
    S.box.cur = #S.box.text
    S.forced = S.origin and S.origin.forced
    S.focus = true
    go("home")
  end
end

local function copyAnswer()
  local v = variant()
  if v and clipboard then clipboard.addText(v.answer) end
end

local function stepMax() local v = variant(); return v and #v.steps or 0 end

-- Focus view: move the open step, clamped.
local function focusGo(d)
  S.fi = math.max(1, math.min(stepMax(), (S.fi or 1) + d))
  S.scroll = 0
end

local function startCompare()
  S.cmp = { ed = { text = "", cur = 0 }, msg = nil }
  push("compare")
end

local function openGraph()
  if not (S.res and S.res.graph) then S.flash = "No graph for this one"; return end
  S.gview = { win = G.fit(S.res.graph) }
  push("graph")
end

local function openTeach()
  local v = variant()
  if not v then return end
  S.teach = { pages = TE.build(S.res, v, S.solverId and C.byId(S.solverId), S.rawText), page = 1 }
  push("teach")
end

---------------------------------------------------------------- settings
local SETTINGS = {
  { k = "lineForm", name = "Line form", opts = { "Slope-intercept", "Standard", "Point-slope" } },
  { k = "numbers", name = "Numbers", opts = { "Fractions", "Decimals" } },
  { k = "explain", name = "Steps open in", opts = { "Answer-key", "Explain" }, bool = true },
  { k = "stepMode", name = "Step mode", opts = { "All at once", "One at a time", "Focus" } },
  { k = "size", name = "Font size", opts = { "Small", "Normal", "Large" } },
  { k = "theme", name = "Theme", opts = { "Dark", "Light" } },
  { k = "sysMethod", name = "Systems method", opts = { "Auto", "Substitution", "Elimination" } },
  { k = "quadMethod", name = "Quadratic method", opts = { "Auto", "Factor", "Formula", "Complete square" } },
  { k = "places", name = "Decimal places", opts = { "Auto", "0", "1", "2", "3", "4", "5", "6" } },
  { k = "work", name = "Work style", opts = { "Paper", "Compact" } },
  { k = "arith", name = "Arithmetic steps", opts = { "Hide", "Show" } },
}
S.SETTINGS = SETTINGS
local function settingGet(row)
  local v = S.settings[row.k]
  if row.bool then return v and 2 or 1 end
  return v
end
local function settingCycle(row, d)
  local n = #row.opts
  local i = (settingGet(row) - 1 + d) % n + 1
  if row.bool then S.settings[row.k] = i == 2 else S.settings[row.k] = i end
  if row.k == "size" or row.k == "theme" then MD.clearCache() end
  if row.k == "theme" then T.setTheme(S.settings.theme) end
  changed()
end
S.settingGet = settingGet

---------------------------------------------------------------- subjects
local function setSubject(i)
  i = (i - 1) % #C.subjects + 1
  S.subject, S.rsel = i, 0
  T.setAccent(C.subjects[i].color)
  changed()
end
S.setSubject = setSubject

---------------------------------------------------------------- menu
local VERBS = { "Solve", "Simplify", "Factor", "Graph", "Find", "Write", "Evaluate" }
local function menuItem(s)
  return { s.name, function()
    S.stack = {}
    if s.card then S.openNotes(s.id); redraw(); return end
    if S.mode == "home" and S.box.text:find("%S") then S.forced = s.id; solveBox()
    else
      S.group = nil
      for gi, gg in ipairs(C.groups) do if gg.name == s.group then S.group = gi end end
      openSolver(s)
    end
    redraw()
  end }
end
-- "By task" (what the worksheet says: Factor, Find, ...) is an in-app list picked with digits (home: "."),
-- not native submenus: the calculator's toolpalette rejects big menus ("bad argument").
local function openTasks()
  local tasks = { name = "By task", color = { 230, 230, 230 }, list = {} }
  for _, verb in ipairs(VERBS) do
    local g = { name = verb, color = tasks.color, list = {} }
    for _, s in ipairs(C.solvers) do
      for _, v in ipairs(s.verbs or {}) do if v == verb then g.list[#g.list + 1] = s end end
    end
    if #g.list > 0 then tasks.list[#tasks.list + 1] = g end
  end
  S.stack = {}
  S.group, S.gsel = tasks, 1
  go("group")
end
local function buildMenu()
  local menu = {}
  -- Math only: the calculator refuses more than 12 menus of about 11 items; other subjects use the subject bar
  for _, g in ipairs(C.groups) do
    if #g.list > 0 and g.subject == 1 then
      local entry = { (g.key ~= "" and g.key .. " " or "") .. g.name }
      for _, s in ipairs(g.list) do if s.group == g.name then entry[#entry + 1] = menuItem(s) end end
      menu[#menu + 1] = entry
    end
  end
  table.insert(menu, 1, { "Solvr",
    { "Home", function() S.stack = {}; go("home"); redraw() end },
    { "Notes", function() S.openNotes(); redraw() end },
    { "Inbox", function() push("inbox"); S.isel = 1; redraw() end },
    { "Settings", function() push("settings"); S.ssel = 1; redraw() end },
    { "Help", function() push("guide"); redraw() end },
    { "About", function() push("about"); redraw() end },
    { "Clear history", function() S.hist, S.recent, S.memory = {}, {}, {}; SC.dirty(); changed(); redraw() end },
  })
  -- shortcut: the native menu's real size limit is unknown; if it refuses, keep only the Solvr menu
  if not pcall(toolpalette.register, menu) then toolpalette.register({ menu[1] }) end
  if toolpalette.enableCopy then toolpalette.enableCopy(true) end
  if toolpalette.enablePaste then toolpalette.enablePaste(true) end
end

---------------------------------------------------------------- paint
function on.paint(gc) SC.paint(gc) end

---------------------------------------------------------------- keys
local function scroll(d)
  S.scroll = math.max(0, math.min(S.scrollMax or 0, S.scroll + d))
end

local function newProblemWith(ch)
  S.stack, S.multi = {}, nil
  S.box.text, S.box.cur, S.forced, S.focus, S.err = "", 0, nil, true, nil
  go("home")
  edInsert(S.box, ch)
end

local resultKeys = {
  ["1"] = function() S.explain = not S.explain; S.scroll = 0 end,
  ["3"] = function() push("formula") end,
  ["4"] = function() copyAnswer(); S.flash = "Copied" end,
  ["5"] = openTeach,
  ["6"] = startCompare,
  ["7"] = openGraph,
  ["0"] = editProblem,
  ["8"] = function()
    if S.mode == "steps" and S.fv then focusGo(-1)
    elseif S.mode == "steps" and S.one then S.shown = math.max(1, S.shown - 1) else scroll(-30) end
  end,
  ["2"] = function()
    if S.mode == "result" then go("steps"); S.shown = S.one and 1 or 0; S.fi = 1; return end
    if S.fv then focusGo(1)
    elseif S.one then S.shown = math.min(stepMax(), S.shown + 1); S.scroll = S.scrollMax or 0 else scroll(30) end
  end,
  ["9"] = function()
    -- cycle Auto / 1 / 2 / 3 places for this solver and solve again
    local s = S.solverId and C.byId(S.solverId)
    if not s then return end
    local cur = S.places[s.id] or S.settings.places
    S.places[s.id] = ({ [1] = 3, [3] = 4, [4] = 5 })[cur] or 1
    local var, mode, scrollY = S.var, S.mode, S.scroll
    S.noStat = true -- same problem again, not a new solve
    runSolver(s, I.read(S.last.text), S.last.text)
    S.noStat = nil
    S.mode, S.scroll = mode, scrollY
    if S.res.variants[var] then S.var = var end
    local i = S.places[s.id]
    S.flash = "Decimal places: " .. (i == 1 and "Auto" or tostring(i - 2))
  end,
  ["("] = function() multiGo(-1) end,
  [")"] = function() multiGo(1) end,
}

function on.charIn(ch)
  S.flash = nil
  if isGrid() and gridKey("char", ch) then redraw() return end
  local m = S.mode
  if m == "splash" then go("home")
  elseif m == "home" then
    if not S.focus then
      if ch == "?" and not S.box.text:find("%S") then push("help")
      elseif S.subject == #C.subjects and ch:match("^%d$") and not S.box.text:find("%S") then N.homeKey(ch)
      elseif ch:match("^%d$") and not S.box.text:find("%S") then
        for _, g in ipairs(C.subjects[S.subject].groups) do if g.key == ch then openGroup(g) end end
      elseif ch == "." and not S.box.text:find("%S") and S.subject == 1 then openTasks()
      else S.focus = true; edInsert(S.box, ch); S.err = nil end
    else
      if ch == "?" and not S.box.text:find("%S") then push("help")
      else edInsert(S.box, ch); S.err = nil; S.hi = 0 end
    end
  elseif m == "group" then
    local g = S.curGroup()
    local n = tonumber(ch)
    if n then
      if n == 0 then n = 10 end
      if g.list[n] then openItem(g.list[n]) end
    elseif ch == "?" then push("help")
    end
  elseif m == "form" then
    local f = formField()
    if S.form.idx == 0 then edInsert(S.form.ed, ch); S.err = nil
    elseif f.kind == "sign" or f.kind == "choice" then
      local n = tonumber(ch)
      if n and f.options[n] then
        S.form.vals[f.k] = n
        if not formMove(1) then formSolve() end
      elseif ch == "?" then push("help") end
    elseif ch == " " or ch == "," then
      if not formMove(1) then formSolve() end
    else
      edInsert(S.form.ed, ch); S.err = nil
      formStore()
    end
  elseif m == "pick" then
    local n = tonumber(ch)
    if n and S.list[n] then S.mode = "home"; S.origin = S.origin or { kind = "box", text = S.ctxText }; runSolver(S.list[n], S.ctx, S.ctxText) end
  elseif m == "result" or m == "steps" then
    if resultKeys[ch] then resultKeys[ch]()
    elseif ch == "?" then push("help")
    elseif ch:match("^%d$") then -- unused digits do nothing
    else newProblemWith(ch) end
  elseif m == "graph" then
    if ch == "+" then G.zoom(S.gview, 0.7) elseif ch == "-" then G.zoom(S.gview, 1.4)
    elseif ch == "7" then pop() elseif ch == "?" then push("help") end
  elseif m == "reason" then
    if ch == "8" then focusGo(-1) elseif ch == "2" then focusGo(1) end
  elseif m == "formula" then
    if ch == "3" then pop() end
  elseif m == "teach" then
    if ch == "5" then pop() end
  elseif m == "compare" then
    edInsert(S.cmp.ed, ch); S.cmp.msg = nil
  elseif m == "about" then
    if ch == "1" then push("license") elseif ch == "2" then push("credits") elseif ch == "3" then push("stats") end
  elseif m == "notes" then N.char(ch)
  elseif m == "ptable" then if ch == "?" then push("help") else PT.char(ch) end
  elseif m == "inbox" then
    local n = tonumber(ch)
    if n and n >= 1 and S.inbox[n] then openInbox(n) end
  elseif m == "settings" then
    local n = tonumber(ch)
    if n == 0 then n = 10 end
    if n and SETTINGS[n] then S.ssel = n; settingCycle(SETTINGS[n], 1) end
  elseif m == "help" then
    if ch == "?" then S.mode = "guide"; S.scroll = 0 end
  end
  redraw()
end

function on.enterKey()
  S.flash = nil
  if isGrid() and gridKey("enter") then redraw() return end
  local m = S.mode
  if m == "splash" then go("home")
  elseif m == "home" then
    if S.subject == #C.subjects and not S.focus and S.rsel and S.rsel > 0 and N.pinned()[S.rsel] then
      local i = S.rsel; S.rsel = 0; N.homeOpen(i)
    elseif not S.focus and S.rsel and S.rsel > 0 and S.recent[S.rsel] then
      local s = C.byId(S.recent[S.rsel])
      S.rsel = 0
      if s then
        S.group = nil
        for gi, g in ipairs(C.groups) do if g.name == s.group then S.group = gi end end
        openSolver(s)
      end
    else solveBox() end
  elseif m == "group" then
    local g = S.curGroup()
    if g.list[S.gsel] then openItem(g.list[S.gsel]) end
  elseif m == "form" then
    if S.form.idx == 0 then formFill()
    elseif not formMove(1) then formSolve() end
  elseif m == "pick" then
    local s = S.list[S.sel]
    if s then S.mode = "home"; runSolver(s, S.ctx, S.ctxText) end
  elseif m == "result" then
    go("steps"); S.shown = S.one and 1 or 0; S.fi = 1
  elseif m == "steps" then
    if S.fv then push("reason")
    elseif S.one and S.shown < stepMax() then S.shown = S.shown + 1; S.scroll = S.scrollMax or 0 end
  elseif m == "teach" then
    if S.teach.page < #S.teach.pages then S.teach.page = S.teach.page + 1; S.scroll = 0 else pop() end
  elseif m == "compare" then
    local v = variant()
    if v then
      local same, msg = CM.check(v, S.cmp.ed.text)
      S.cmp.same, S.cmp.msg = same, msg
    end
  elseif m == "settings" then settingCycle(SETTINGS[S.ssel], 1)
  elseif m == "about" then push("news")
  elseif m == "notes" then N.enter()
  elseif m == "ptable" then if solveText("element " .. PT.selected().sym, nil) then S.origin = { kind = "ptable" } end
  elseif m == "inbox" then openInbox(S.isel)
  elseif m == "help" then S.mode = "guide"; S.scroll = 0
  end
  redraw()
end
on.returnKey = on.enterKey

function on.escapeKey()
  S.flash = nil
  if S.mode == "splash" then go("home") else back() end
  redraw()
end

function on.tabKey()
  if S.mode == "splash" then go("home"); redraw() return end
  if isGrid() and gridKey("tab") then redraw() return end
  local m = S.mode
  if m == "home" then
    local c = S.focus and SC.analyze(S.box.text)
    if c and c.vals then
      local vals = {}
      for k, v in pairs(c.vals) do vals[k] = v end
      S.group, S.err = nil, nil
      openSolver(c.solver, vals)
      if S.form then formMove(#c.solver.form.fields - 1) end
    else S.focus = not S.focus; S.rsel = 0 end
  elseif m == "notes" then N.tab()
  elseif m == "ptable" then PT.tab()
  elseif m == "form" then if not formMove(1) then formMove(1 - S.form.idx) end
  elseif m == "result" or m == "steps" then
    -- all at once -> one at a time -> focus -> all at once
    if S.fv then S.fv, S.one = false, false
    elseif S.one then S.one, S.fv, S.fi = false, true, 1
    else S.one = true end
    S.shown = S.one and 1 or 0
    S.scroll = 0
    if m == "result" then go("steps") end
  end
  redraw()
end
function on.backtabKey()
  if isGrid() and gridKey("tab") then redraw() return end
  if S.mode == "form" then formMove(-1) else on.tabKey() end
  redraw()
end

function on.backspaceKey()
  if S.mode == "splash" then go("home"); redraw() return end
  if isGrid() and gridKey("back") then redraw() return end
  local m = S.mode
  if m == "home" then
    if S.box.text ~= "" then S.focus = true; edBack(S.box); S.err = nil
    elseif S.forced then S.forced = nil end
  elseif m == "form" then
    local f = formField()
    if f.kind == "sign" or f.kind == "choice" then S.form.vals[f.k] = nil
    else edBack(S.form.ed); formStore() end
  elseif m == "compare" then edBack(S.cmp.ed); S.cmp.msg = nil
  elseif m == "notes" then N.backspace()
  else back() end
  redraw()
end

function on.clearKey()
  if S.mode == "splash" then go("home"); redraw() return end
  if isGrid() and gridKey("clear") then redraw() return end
  local m = S.mode
  if m == "home" then S.box.text, S.box.cur, S.err = "", 0, nil; S.hi = 0
  elseif m == "form" then
    local f = formField()
    if f.kind == "sign" or f.kind == "choice" then S.form.vals[f.k] = nil
    else S.form.ed.text, S.form.ed.cur = "", 0; formStore() end
  elseif m == "compare" then S.cmp.ed.text, S.cmp.ed.cur, S.cmp.msg = "", 0, nil
  elseif m == "notes" then N.clear()
  end
  redraw()
end

local function history(d)
  if #S.hist == 0 then return end
  if S.hi == 0 then S.histPrefix = S.box.text end
  local pre = S.histPrefix or ""
  local i = S.hi
  repeat
    i = i + d
    local t = S.hist[#S.hist - i + 1]
    if i <= 0 then S.hi = 0; S.box.text = pre; S.box.cur = #pre; return end
    if not t then return end
    if t:sub(1, #pre) == pre then
      S.hi = i
      S.box.text, S.box.cur = t, #t
      return
    end
  until false
end

function on.arrowKey(k)
  if S.mode == "splash" then go("home"); redraw() return end
  if isGrid() and gridKey(k) then redraw() return end
  local m = S.mode
  if m == "home" then
    if (k == "left" or k == "right") and (not S.focus or not S.box.text:find("%S")) then
      setSubject(S.subject + (k == "left" and -1 or 1))
    elseif S.focus then
      if k == "left" then S.box.cur = prevPos(S.box.text, S.box.cur)
      elseif k == "right" then S.box.cur = nextPos(S.box.text, S.box.cur)
      elseif k == "up" then history(1)
      elseif k == "down" then history(-1) end
    else
      local n = S.subject == #C.subjects and #N.pinned() or #S.recent
      if k == "down" then S.rsel = math.min(n, (S.rsel or 0) + 1)
      elseif k == "up" then S.rsel = math.max(0, (S.rsel or 0) - 1) end
    end
  elseif m == "group" then
    local n = #S.curGroup().list
    if k == "up" then S.gsel = math.max(1, S.gsel - 1) elseif k == "down" then S.gsel = math.max(1, math.min(n, S.gsel + 1)) end
  elseif m == "form" then
    local f = formField()
    if k == "up" then formMove(-1) elseif k == "down" then formMove(1)
    elseif f.kind == "sign" or f.kind == "choice" then
      local cur = S.form.vals[f.k] or 0
      local d = k == "left" and -1 or 1
      S.form.vals[f.k] = (cur - 1 + d) % #f.options + 1
    elseif k == "left" then S.form.ed.cur = prevPos(S.form.ed.text, S.form.ed.cur)
    elseif k == "right" then S.form.ed.cur = nextPos(S.form.ed.text, S.form.ed.cur) end
  elseif m == "pick" then
    if k == "up" then S.sel = math.max(1, S.sel - 1) elseif k == "down" then S.sel = math.min(#S.list, S.sel + 1) end
  elseif m == "result" or m == "steps" then
    if k == "left" or k == "right" then
      local n = #S.res.variants
      S.var = (S.var - 1 + (k == "left" and -1 or 1)) % n + 1
      S.scroll = 0
      if S.one then S.shown = 1 end
      S.fi = 1
    elseif S.fv and m == "steps" then focusGo(k == "up" and -1 or 1)
    elseif k == "up" then scroll(-30) else scroll(30) end
  elseif m == "reason" then
    if k == "left" then focusGo(-1) elseif k == "right" then focusGo(1)
    elseif k == "up" then scroll(-30) else scroll(30) end
  elseif m == "graph" then
    if k == "left" then G.pan(S.gview, -0.2, 0) elseif k == "right" then G.pan(S.gview, 0.2, 0)
    elseif k == "up" then G.pan(S.gview, 0, 0.2) else G.pan(S.gview, 0, -0.2) end
  elseif m == "teach" then
    if k == "right" and S.teach.page < #S.teach.pages then S.teach.page = S.teach.page + 1; S.scroll = 0
    elseif k == "left" and S.teach.page > 1 then S.teach.page = S.teach.page - 1; S.scroll = 0
    elseif k == "up" then scroll(-30) elseif k == "down" then scroll(30) end
  elseif m == "compare" then
    if k == "left" then S.cmp.ed.cur = prevPos(S.cmp.ed.text, S.cmp.ed.cur)
    elseif k == "right" then S.cmp.ed.cur = nextPos(S.cmp.ed.text, S.cmp.ed.cur) end
  elseif m == "notes" then N.arrow(k)
  elseif m == "ptable" then PT.arrow(k)
  elseif m == "inbox" then
    local n = #S.inbox
    if k == "up" then S.isel = math.max(1, S.isel - 1) elseif k == "down" then S.isel = math.max(1, math.min(n, S.isel + 1)) end
  elseif m == "settings" then
    if k == "up" then S.ssel = math.max(1, S.ssel - 1)
    elseif k == "down" then S.ssel = math.min(#SETTINGS, S.ssel + 1)
    else settingCycle(SETTINGS[S.ssel], k == "left" and -1 or 1) end
  else
    if k == "up" then scroll(-30) elseif k == "down" then scroll(30) end
  end
  redraw()
end

function on.help() push("help"); redraw() end
function on.contextMenu() push("help"); redraw() end
function on.copy() copyAnswer() end
function on.paste()
  if not clipboard then return end
  local t = clipboard.getText()
  if not t then return end
  t = t:gsub("[\r\n]", " ")
  if S.mode == "home" then S.focus = true; for ch in t:gmatch("[%z\1-\127\194-\244][\128-\191]*") do edInsert(S.box, ch) end
  elseif S.mode == "form" then for ch in t:gmatch("[%z\1-\127\194-\244][\128-\191]*") do edInsert(S.form.ed, ch) end; formStore()
  elseif S.mode == "notes" then N.paste(t)
  elseif S.mode == "compare" then for ch in t:gmatch("[%z\1-\127\194-\244][\128-\191]*") do edInsert(S.cmp.ed, ch) end end
  redraw()
end

---------------------------------------------------------------- touchpad
function on.mouseDown(x, y)
  local hit = SC.hit(x, y)
  local m = S.mode
  if hit then
    if m == "home" and hit.group then openGroup(hit.group)
    elseif m == "home" and hit.subject then setSubject(hit.subject)
    elseif m == "home" and hit.tasks then openTasks()
    elseif m == "home" and hit.notes then N.homeKey(tostring(hit.notes)); redraw(); return
    elseif m == "home" and hit.npin then N.homeOpen(hit.npin); redraw(); return
    elseif m == "home" and hit.recent then S.rsel = hit.recent; on.enterKey(); return
    elseif m == "home" and hit.box then S.focus = true
    elseif m == "group" and hit.row then S.gsel = hit.row; on.enterKey(); return
    elseif m == "form" and hit.cell then
      if not isGrid() then formStore(); formMove(1 - S.form.idx) end
      gridGo(hit.cell[1], hit.cell[2])
    elseif m == "form" and hit.field then
      formStore()
      formMove(hit.field - S.form.idx)
    elseif m == "pick" and hit.row then S.sel = hit.row; on.enterKey(); return
    elseif m == "inbox" and hit.row then S.isel = hit.row; on.enterKey(); return
    elseif m == "home" and hit.notice == "inbox" then push("inbox"); S.isel = 1
    elseif m == "settings" and hit.row then S.ssel = hit.row; settingCycle(SETTINGS[hit.row], 1)
    elseif (m == "result") and hit.variant then
      on.arrowKey(hit.variant); return
    elseif m == "steps" and hit.fstep then S.fi = hit.fstep; S.scroll = 0
    elseif m == "steps" and hit.fnext then focusGo(1)
    elseif hit.key then on.charIn(hit.key); return
    end
  elseif m == "result" then on.enterKey(); return
  elseif m == "steps" or m == "help" or m == "guide" or m == "teach" or m == "news" or m == "inboxItem" or (m == "notes" and N.reading()) or m == "license" or m == "credits" then
    local H = platform.window:height()
    if m == "steps" and S.fv then
      if y < H / 3 then focusGo(-1) elseif y > H * 2 / 3 then focusGo(1) else push("reason") end
    elseif y < H / 3 then scroll(-40) elseif y > H * 2 / 3 then scroll(40)
    elseif m == "steps" then on.enterKey(); return
    elseif m == "teach" then on.enterKey(); return end
  elseif m == "splash" then go("home")
  elseif y < 18 then push("help")
  end
  redraw()
end

---------------------------------------------------------------- timer (splash)
function on.timer()
  if S.mode == "splash" then
    S.splashT = (S.splashT or 0) + 1
    if S.splashT >= 10 then go("home"); timer.stop() end
    redraw()
  else
    timer.stop()
  end
end

---------------------------------------------------------------- save / restore
function on.save()
  local forms = {}
  for id, vals in pairs(S.forms) do
    local o = {}
    for k, v in pairs(vals) do if type(v) == "string" or type(v) == "number" then o[k] = v end end
    forms[id] = o
  end
  return { v = 3, inbox = S.inbox, link = S.link, hist = S.hist, text = S.box.text, settings = S.settings, recent = S.recent, memory = S.memory, forms = forms, lastAnswer = S.lastAnswer, places = S.places, subject = C.subjects[S.subject].name, notes = N.save(), stats = S.stats.n > 0 and S.stats or nil }
end

-- Saved-data size estimate in bytes (strings, 8 per number, 1 per boolean, 4 per table entry).
local function sizeOf(v)
  local ty = type(v)
  if ty == "string" then return #v + 2 end
  if ty == "number" then return 8 end
  if ty ~= "table" then return 1 end
  local n = 4
  for k, x in pairs(v) do n = n + sizeOf(k) + sizeOf(x) + 4 end
  return n
end
function S.saveSize() return sizeOf(on.save()) end

local INBOX_MAX, BODY_MAX, BODY_TOTAL = 50, 4000, 60000
local KINDS = { note = 1, doc = 1, problem = 1 }
local function str(v, max) if type(v) == "string" then return v:sub(1, max) end end
local function cleanInbox(list)
  local out, total = {}, 0
  for _, it in ipairs(list) do
    if #out >= INBOX_MAX then break end
    if type(it) == "table" and type(it.id) == "string" and KINDS[it.kind] and type(it.title) == "string" then
      local body = str(it.body, BODY_MAX) or ""
      if total + #body <= BODY_TOTAL then
        total = total + #body
        out[#out + 1] = { id = it.id:sub(1, 64), kind = it.kind, title = it.title:sub(1, 80), body = body,
          date = str(it.date, 20) or "", by = str(it.by, 20) or "", opened = it.opened == true }
      end
    end
  end
  return out
end
local function cleanLink(l)
  local o = {}
  for _, k in ipairs({ "lastBackup", "update", "synced" }) do o[k] = str(l[k], 20) end
  for _, k in ipairs({ "free", "total" }) do if type(l[k]) == "number" and l[k] >= 0 and l[k] < 2 ^ 40 then o[k] = l[k] end end
  return o
end

function on.restore(t)
  if type(t) ~= "table" then return end
  if type(t.notes) == "table" then N.restore(t.notes) end
  if type(t.inbox) == "table" then S.inbox = cleanInbox(t.inbox); S.isel = 1 end
  if type(t.link) == "table" then S.link = cleanLink(t.link) end
  if type(t.hist) == "table" then
    S.hist = {}
    for _, h in ipairs(t.hist) do if type(h) == "string" and #S.hist < 30 then S.hist[#S.hist + 1] = h end end
  end
  if type(t.text) == "string" then S.box.text = t.text; S.box.cur = #t.text end
  if type(t.settings) == "table" then
    local n = {}
    for _, row in ipairs(SETTINGS) do n[row.k] = #row.opts end
    for k, v in pairs(t.settings) do
      if S.settings[k] ~= nil and type(v) == type(S.settings[k]) and (type(v) ~= "number" or (v >= 1 and v <= (n[k] or v))) then S.settings[k] = v end
    end
  end
  if type(t.recent) == "table" then S.recent = {}; for _, id in ipairs(t.recent) do if C.byId(id) then S.recent[#S.recent + 1] = id end end end
  if type(t.memory) == "table" then for k, v in pairs(t.memory) do if type(v) == "number" then S.memory[k] = v end end end
  if type(t.forms) == "table" then for k, v in pairs(t.forms) do if type(v) == "table" and C.byId(k) then S.forms[k] = v end end end
  if type(t.subject) == "string" then
    for i, sub in ipairs(C.subjects) do if sub.name == t.subject then S.subject = i end end
  end
  T.setTheme(S.settings.theme)
  T.setAccent(C.subjects[S.subject].color)
  if type(t.lastAnswer) == "string" then S.lastAnswer = t.lastAnswer end
  S.stats = ST.clean(t.stats) -- a save without stats starts at zero
  if type(t.places) == "table" then for k, v in pairs(t.places) do if type(v) == "number" and v >= 1 and v <= 8 then S.places[k] = v end end end
end

function on.construction()
  buildMenu()
  T.setAccent(C.subjects[S.subject].color)
  S.mode = "splash"
  S.splashT = 0
  if timer then timer.start(0.1) end
end

function on.resize() MD.clearCache(); redraw() end
function on.activate() redraw() end

return true
