-- TI-Nspire screen, keys, touchpad, menus and save/restore.
local C = req("core")
local I = req("input")

local BLUE, LIGHT, SEL = { 31, 78, 140 }, { 214, 230, 248 }, { 190, 215, 245 }
local GRAY, RED, ORANGE, BLACK = { 110, 110, 110 }, { 190, 40, 40 }, { 190, 100, 0 }, { 0, 0, 0 }
local BAR, PAD = 20, 6

local S = {
  mode = "input", text = "", cur = 0, hist = {}, hi = 0,
  err = nil, forced = nil, list = nil, sel = 1,
  res = nil, var = 1, scroll = 0, one = false, shown = 0, help = 0, last = nil,
}

local function redraw() platform.window:invalidate() end
local function W() return platform.window:width() end
local function H() return platform.window:height() end
local function color(gc, c) gc:setColorRGB(c[1], c[2], c[3]) end
local function font(gc, size, style) gc:setFont("sansserif", style or "r", size) end

---------------------------------------------------------------- text helpers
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

local NORM = {
  ["\226\136\146"] = "-", ["\195\151"] = "*", ["\194\183"] = "*", ["\195\183"] = "/",
  ["\194\178"] = "^2", ["\194\179"] = "^3",
}
local function insert(ch)
  ch = NORM[ch] or ch
  S.text = S.text:sub(1, S.cur) .. ch .. S.text:sub(S.cur + 1)
  S.cur = S.cur + #ch
  S.err = nil
end

-- Word-wrap text to a pixel width.
local function wrap(gc, text, width)
  if gc:getStringWidth(text) <= width then return { text } end
  local lines, line = {}, ""
  for word in text:gmatch("%S+") do
    local try = line == "" and word or (line .. " " .. word)
    if gc:getStringWidth(try) > width and line ~= "" then
      lines[#lines + 1] = line
      line = word
    else
      line = try
    end
  end
  if line ~= "" then lines[#lines + 1] = line end
  return lines
end

---------------------------------------------------------------- solving
local function variant() return S.res and S.res.variants[S.var] end

local function fallback(ctx, why)
  if not math.evalStr then return nil end
  local cmd
  if #ctx.eqs == 1 then
    local vars = I.eqVars(ctx.eqs[1])
    local v = ctx.solvefor or (#vars == 1 and vars[1]) or "y"
    cmd = "solve(" .. ctx.eqs[1].text .. "," .. v .. ")"
  elseif #ctx.eqs == 2 then
    cmd = "solve(" .. ctx.eqs[1].text .. " and " .. ctx.eqs[2].text .. ",{x,y})"
  elseif #ctx.exprs == 1 then
    cmd = (ctx.hints.factor and "factor(" or (ctx.hints.expand or ctx.hints.simplify) and "expand(" or "factor(") .. ctx.exprs[1].text .. ")"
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

local function show(res, text, id)
  S.res, S.var, S.scroll, S.shown = res, res.default or 1, 0, 0
  S.mode = "result"
  S.last = { text = text, id = id, var = S.var }
end

local function runSolver(s, ctx, text)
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
  while #S.hist > 25 do table.remove(S.hist, 1) end
  S.hi = 0
end

local function solve()
  local text = S.text
  if not text:find("%S") then return end
  addHistory(text)
  local ctx = I.read(text)
  if S.forced then
    local s = C.byId(S.forced)
    S.forced = nil
    runSolver(s, ctx, text)
    return
  end
  local ch = C.choose(ctx)
  if ch.auto then
    runSolver(ch.auto, ctx, text)
  elseif ch.list then
    S.list, S.sel, S.mode, S.ctx, S.ctxText = ch.list, 1, "pick", ctx, text
  else
    local fb = fallback(ctx, #ctx.errors > 0 and ctx.errors[1] or nil)
    if fb then show(fb, text, nil)
    else S.err = #ctx.errors > 0 and ("Couldn't read that: " .. ctx.errors[1]) or "Not sure what to do - try menu to pick a solver" end
  end
end

local function pickChosen(i)
  local s = S.list[i]
  if not s then return end
  S.mode = "input"
  runSolver(s, S.ctx, S.ctxText)
end

local function copyAnswer()
  local v = variant()
  if v and clipboard then clipboard.addText(v.answer) end
end

---------------------------------------------------------------- menu
local function buildMenu()
  local menu = {}
  for _, g in ipairs(C.groups) do
    local entry = { g.name }
    for _, s in ipairs(g.list) do
      entry[#entry + 1] = { s.name, function()
        S.forced = s.id
        if S.text:find("%S") then S.mode = "input"; solve() else S.mode = "input" end
        redraw()
      end }
    end
    menu[#menu + 1] = entry
  end
  menu[#menu + 1] = { "Solver",
    { "Help", function() S.mode, S.help = "help", 0; redraw() end },
    { "Clear history", function() S.hist = {}; redraw() end },
  }
  toolpalette.register(menu)
  if toolpalette.enableCopy then toolpalette.enableCopy(true) end
  if toolpalette.enablePaste then toolpalette.enablePaste(true) end
end

---------------------------------------------------------------- drawing
local function titleBar(gc, right)
  color(gc, BLUE); gc:fillRect(0, 0, W(), BAR)
  gc:setColorRGB(255, 255, 255); font(gc, 11, "b")
  gc:drawString("Solver", PAD, 2, "top")
  if right then
    font(gc, 9)
    gc:drawString(right, W() - PAD - gc:getStringWidth(right), 4, "top")
  end
end

local HELP = {
  { "Type it like the worksheet:", true },
  { "(-8,5) (-4,0)   slope / line through 2 points" },
  { "2x+y=6 (4,-4)   parallel / perpendicular line" },
  { "slope 3 (2,1)   line from slope + point" },
  { "3x+6y=-30   slope-intercept, standard, slope" },
  { "intercepts 2x+3y=6   x- and y-intercepts" },
  { "3(x-2)=x+4   solve an equation" },
  { "x^2+2x=3   quadratic" },
  { "solve for h A=1/2bh   solve for a letter" },
  { "y=2x+1, 3x+y=11   system of equations" },
  { "(x+2)(x+3)   expand" },
  { "x^2+5x+6   factor" },
  { "Words like parallel, slope, factor, standard, elimination help it choose." },
  { "Keys:", true },
  { "enter   solve / show steps / next step" },
  { "esc   back, or clear the input" },
  { "menu   pick a solver yourself" },
  { "tab   steps: all at once / one at a time" },
  { "left/right   other form or method" },
  { "up/down   scroll; history in the input box" },
  { "ctrl+c   copy the answer" },
  { "?   this help (when the input box is empty)" },
}

local function drawHelp(gc)
  titleBar(gc, "esc back")
  local y = BAR + 4 - S.help
  for _, h in ipairs(HELP) do
    font(gc, h[2] and 10 or 9, h[2] and "b" or "r")
    color(gc, h[2] and BLUE or BLACK)
    for _, l in ipairs(wrap(gc, h[1], W() - 2 * PAD)) do
      if y > BAR - 12 then gc:drawString(l, PAD, y, "top") end
      y = y + 13
    end
    if h[2] then y = y + 1 end
  end
  S.helpMax = math.max(0, y + S.help - H() + 4)
end

local function drawInput(gc)
  titleBar(gc, "? help")
  local bx, by, bw, bh = PAD, BAR + 8, W() - 2 * PAD, 24
  gc:setColorRGB(255, 255, 255); gc:fillRect(bx, by, bw, bh)
  color(gc, BLUE); gc:drawRect(bx, by, bw, bh)
  font(gc, 12)
  local before = S.text:sub(1, S.cur)
  local inner = bw - 22
  local off = math.max(0, gc:getStringWidth(before) - inner)
  gc:clipRect("set", bx + 1, by + 1, bw - 2, bh - 2)
  color(gc, GRAY); gc:drawString(">", bx + 4 - (off > 0 and 100 or 0), by + 4, "top")
  color(gc, BLACK); gc:drawString(S.text, bx + 16 - off, by + 4, "top")
  local cx = bx + 16 - off + gc:getStringWidth(before)
  color(gc, BLUE); gc:fillRect(cx, by + 4, 2, 16)
  gc:clipRect("reset")

  local y = by + bh + 8
  font(gc, 10)
  if S.forced then
    color(gc, BLUE)
    gc:drawString("Using: " .. C.byId(S.forced).name .. "  (esc to undo)", PAD, y, "top")
    y = y + 15
  elseif S.text:find("%S") then
    local ok, ch = pcall(function() return C.choose(I.read(S.text)) end)
    color(gc, GRAY)
    local msg = "Not sure yet - enter tries the calculator"
    if ok and ch.auto then msg = "Detected: " .. ch.auto.name
    elseif ok and ch.list then msg = #ch.list .. " possible problems - enter to pick" end
    gc:drawString(msg, PAD, y, "top")
    y = y + 15
  else
    color(gc, GRAY)
    for _, l in ipairs({ "Type a problem, like  (-8,5) (-4,0)", "or  2x+y=6 (4,-4)  or  x^2+5x+6", "Press ? for more examples." }) do
      gc:drawString(l, PAD, y, "top"); y = y + 14
    end
  end
  if S.err then
    color(gc, RED); font(gc, 10)
    for _, l in ipairs(wrap(gc, S.err, W() - 2 * PAD)) do gc:drawString(l, PAD, y, "top"); y = y + 13 end
  end
end

local function drawPick(gc)
  titleBar(gc, "esc back")
  font(gc, 11, "b"); color(gc, BLACK)
  gc:drawString("What do you want?", PAD, BAR + 6, "top")
  local y = BAR + 28
  S.rows = {}
  for i, s in ipairs(S.list) do
    if i == S.sel then color(gc, SEL); gc:fillRect(PAD - 2, y - 2, W() - 2 * PAD + 4, 20) end
    font(gc, 11); color(gc, BLACK)
    gc:drawString(i .. "  " .. s.name, PAD + 2, y, "top")
    S.rows[i] = { y - 2, y + 18 }
    y = y + 22
  end
end

-- Answer header shared by the result and steps screens. Returns the next y.
local function drawAnswer(gc, y)
  local r, v = S.res, variant()
  font(gc, 9); color(gc, GRAY)
  local head = r.title
  if #r.variants > 1 then head = head .. "   < " .. v.label .. " >  " .. S.var .. "/" .. #r.variants end
  gc:drawString(head, PAD, y, "top")
  y = y + 13
  if r.key and r.key ~= v.answer then
    font(gc, 10); color(gc, BLACK)
    gc:drawString(r.key, PAD, y, "top")
    y = y + 15
  end
  font(gc, 12, "b")
  local lines = wrap(gc, v.answer, W() - 2 * PAD - 12)
  local bh = #lines * 17 + 8
  color(gc, LIGHT); gc:fillRect(PAD, y, W() - 2 * PAD, bh)
  color(gc, BLUE); gc:drawRect(PAD, y, W() - 2 * PAD, bh)
  color(gc, BLACK)
  for i, l in ipairs(lines) do gc:drawString(l, PAD + 6, y + 4 + (i - 1) * 17, "top") end
  S.answerBox = { y, y + bh }
  return y + bh + 6
end

local function drawResult(gc)
  titleBar(gc, "esc new")
  local y = drawAnswer(gc, BAR + 5)
  local v = variant()
  font(gc, 10)
  if S.res.note then
    color(gc, ORANGE)
    for _, l in ipairs(wrap(gc, S.res.note, W() - 2 * PAD)) do gc:drawString(l, PAD, y, "top"); y = y + 13 end
  end
  color(gc, GRAY)
  gc:drawString("[enter] show steps (" .. #v.steps .. ")", PAD, y + 2, "top")
end

local function drawSteps(gc)
  local v = variant()
  titleBar(gc, (#S.res.variants > 1 and ("< " .. v.label .. " >  ") or "") .. (S.one and "one at a time" or "all steps"))
  local labW = math.floor(W() * 0.36)
  local y = BAR + 5 - S.scroll
  local top = y
  gc:clipRect("set", 0, BAR, W(), H() - BAR)
  local count = S.one and S.shown or #v.steps
  for i = 1, count do
    local s = v.steps[i]
    font(gc, 9); color(gc, GRAY)
    local lab = wrap(gc, s[1], labW - 4)
    font(gc, 11)
    local mathW = W() - PAD - labW - 4
    local fits = gc:getStringWidth(s[2]) <= mathW
    local ml = wrap(gc, s[2], fits and mathW or (W() - 2 * PAD - 8))
    font(gc, 9); color(gc, GRAY)
    for j, l in ipairs(lab) do gc:drawString(l, PAD, y + (j - 1) * 11, "top") end
    font(gc, 11); color(gc, BLACK)
    local my = fits and y or (y + #lab * 11)
    for j, l in ipairs(ml) do gc:drawString(l, fits and (PAD + labW) or (PAD + 8), my + (j - 1) * 15, "top") end
    local h = fits and math.max(#lab * 11, #ml * 15) or (#lab * 11 + #ml * 15)
    y = y + h + 4
    color(gc, { 225, 225, 225 }); gc:drawLine(PAD, y - 2, W() - PAD, y - 2)
  end
  if S.one and S.shown < #v.steps then
    font(gc, 9); color(gc, GRAY)
    gc:drawString("[enter] next step (" .. S.shown .. "/" .. #v.steps .. ")", PAD, y + 2, "top")
    y = y + 16
  else
    y = y + 2
    font(gc, 12, "b")
    local lines = wrap(gc, v.answer, W() - 2 * PAD - 12)
    local bh = #lines * 17 + 8
    color(gc, LIGHT); gc:fillRect(PAD, y, W() - 2 * PAD, bh)
    color(gc, BLUE); gc:drawRect(PAD, y, W() - 2 * PAD, bh)
    color(gc, BLACK)
    for i, l in ipairs(lines) do gc:drawString(l, PAD + 6, y + 4 + (i - 1) * 17, "top") end
    y = y + bh + 4
  end
  gc:clipRect("reset")
  S.stepsMax = math.max(0, (y - top) - (H() - BAR - 4))
end

function on.paint(gc)
  gc:setColorRGB(255, 255, 255); gc:fillRect(0, 0, W(), H())
  if S.mode == "input" then drawInput(gc)
  elseif S.mode == "pick" then drawPick(gc)
  elseif S.mode == "result" then drawResult(gc)
  elseif S.mode == "steps" then drawSteps(gc)
  elseif S.mode == "help" then drawHelp(gc) end
end

---------------------------------------------------------------- keys
local function switchVariant(d)
  if not S.res then return end
  local n = #S.res.variants
  S.var = (S.var - 1 + d) % n + 1
  if S.last then S.last.var = S.var end
  S.scroll = 0
  if S.one then S.shown = 0 end
end

local function scroll(d)
  if S.mode == "steps" then S.scroll = math.max(0, math.min(S.stepsMax or 0, S.scroll + d))
  elseif S.mode == "help" then S.help = math.max(0, math.min(S.helpMax or 0, S.help + d)) end
end

function on.charIn(ch)
  if S.mode == "pick" then
    local n = tonumber(ch)
    if n then pickChosen(n) end
  elseif S.mode == "input" then
    if ch == "?" and not S.text:find("%S") then S.mode, S.help = "help", 0 else insert(ch) end
  elseif S.mode == "result" or S.mode == "steps" then
    -- typing starts a new problem
    S.mode, S.text, S.cur = "input", "", 0
    insert(ch)
  end
  redraw()
end

function on.enterKey()
  if S.mode == "input" then solve()
  elseif S.mode == "pick" then pickChosen(S.sel)
  elseif S.mode == "result" then
    S.mode, S.scroll = "steps", 0
    S.shown = S.one and 1 or 0
  elseif S.mode == "steps" then
    local v = variant()
    if S.one and S.shown < #v.steps then
      S.shown = S.shown + 1
      S.scroll = S.stepsMax or 0
    end
  end
  redraw()
end
on.returnKey = on.enterKey

function on.escapeKey()
  if S.mode == "input" then
    if S.forced then S.forced = nil
    else S.text, S.cur, S.err = "", 0, nil end
  elseif S.mode == "steps" then S.mode = "result"
  elseif S.mode == "result" or S.mode == "pick" or S.mode == "help" then S.mode = "input" end
  redraw()
end

function on.tabKey()
  if S.mode == "steps" or S.mode == "result" then
    S.one = not S.one
    S.shown = S.one and 1 or 0
    S.scroll = 0
    if S.mode == "result" then S.mode = "steps" end
  end
  redraw()
end
on.backtabKey = on.tabKey

function on.backspaceKey()
  if S.mode == "input" and S.cur > 0 then
    local p = prevPos(S.text, S.cur)
    S.text = S.text:sub(1, p) .. S.text:sub(S.cur + 1)
    S.cur = p
  elseif S.mode ~= "input" then
    on.escapeKey()
  end
  redraw()
end

function on.clearKey()
  if S.mode == "input" then S.text, S.cur = "", 0 end
  redraw()
end

function on.arrowKey(k)
  if S.mode == "input" then
    if k == "left" then S.cur = prevPos(S.text, S.cur)
    elseif k == "right" then S.cur = nextPos(S.text, S.cur)
    elseif k == "up" and #S.hist > 0 then
      S.hi = math.min(#S.hist, S.hi + 1)
      S.text = S.hist[#S.hist - S.hi + 1]; S.cur = #S.text
    elseif k == "down" then
      S.hi = math.max(0, S.hi - 1)
      S.text = S.hi == 0 and "" or S.hist[#S.hist - S.hi + 1]; S.cur = #S.text
    end
  elseif S.mode == "pick" then
    if k == "up" then S.sel = math.max(1, S.sel - 1)
    elseif k == "down" then S.sel = math.min(#S.list, S.sel + 1) end
  elseif S.mode == "result" or S.mode == "steps" then
    if k == "left" then switchVariant(-1)
    elseif k == "right" then switchVariant(1)
    elseif k == "up" then scroll(-30)
    elseif k == "down" then scroll(30) end
  elseif S.mode == "help" then
    if k == "up" then scroll(-30) elseif k == "down" then scroll(30) end
  end
  redraw()
end

function on.help() S.mode, S.help = "help", 0; redraw() end
function on.contextMenu() on.help() end
function on.copy() copyAnswer() end
function on.paste()
  if clipboard and S.mode == "input" then
    local t = clipboard.getText()
    if t then insert((t:gsub("[\r\n]", " "))) end
    redraw()
  end
end

---------------------------------------------------------------- touchpad
function on.mouseDown(x, y)
  if S.mode == "pick" and S.rows then
    for i, r in ipairs(S.rows) do if y >= r[1] and y <= r[2] then pickChosen(i) end end
  elseif S.mode == "result" then
    if S.answerBox and y >= S.answerBox[1] and y <= S.answerBox[2] and #S.res.variants > 1 then
      switchVariant(x < W() / 2 and -1 or 1)
    else
      on.enterKey()
    end
  elseif S.mode == "steps" or S.mode == "help" then
    if y < BAR + (H() - BAR) / 3 then scroll(-40)
    elseif y > H() - (H() - BAR) / 3 then scroll(40)
    elseif S.mode == "steps" then on.enterKey() end
  elseif S.mode == "input" and y < BAR then
    on.help()
  end
  redraw()
end

---------------------------------------------------------------- save / restore
function on.save()
  return { hist = S.hist, text = S.text, last = S.last, one = S.one }
end

function on.restore(t)
  if type(t) ~= "table" then return end
  S.hist = type(t.hist) == "table" and t.hist or {}
  S.text = type(t.text) == "string" and t.text or ""
  S.cur = #S.text
  S.one = t.one and true or false
  local l = t.last
  if type(l) == "table" and type(l.text) == "string" then
    local ctx = I.read(l.text)
    local s = l.id and C.byId(l.id)
    if s then
      local ok, res = pcall(s.solve, ctx)
      if ok and res then
        show(res, l.text, l.id)
        if tonumber(l.var) and res.variants[l.var] then S.var = l.var; S.last.var = l.var end
      end
    end
  end
end

function on.construction()
  buildMenu()
end

function on.resize() redraw() end
function on.activate() redraw() end

return true
