-- Drives dist/solvr.lua with a fake Nspire (screen, keys, menu, timer) to catch crashes. Run: lua5.1 test/ui.lua
local root = arg[0]:match("^(.*)/test/") or "."
SOLVR_TEST = true
local drawn = {}
local size = 11
local W, H = 318, 212
local offscreen = 0
local gc = {
  setColorRGB = function() end, fillRect = function() end, drawRect = function() end, drawLine = function() end,
  drawArc = function() end, fillArc = function() end, setPen = function() end, drawPolyLine = function() end,
  setFont = function(_, _, style, s)
    assert(({ [7] = 1, [9] = 1, [10] = 1, [11] = 1, [12] = 1, [16] = 1, [24] = 1 })[s], "bad font size " .. tostring(s))
    assert(({ r = 1, b = 1, i = 1, bi = 1 })[style], "bad font style " .. tostring(style))
    size = s
  end,
  getStringWidth = function(_, s) local n = 0; for _ in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end; return n * math.floor(size * 0.55 + 0.5) end,
  getStringHeight = function() return math.floor(size * 1.5) end,
  clipRect = function() end,
  drawString = function(_, s, x, y)
    assert(type(s) == "string", "drawString needs a string, got " .. type(s) .. " " .. debug.traceback())
    assert(type(x) == "number" and type(y) == "number", "drawString needs x, y")
    drawn[#drawn + 1] = s
  end,
}
local menu
platform = { window = { width = function() return W end, height = function() return H end, invalidate = function() end } }
toolpalette = { register = function(m) menu = m end, enableCopy = function() end, enablePaste = function() end }
local clip = ""
clipboard = { addText = function(t) clip = t end, getText = function() return clip end }
timer = { start = function() end, stop = function() end }
on = {}
local marked = 0
document = { markChanged = function() marked = marked + 1 end }
math.evalStr = function(cmd) return "CAS(" .. cmd .. ")" end

-- solver examples from the source modules (before the bundle defines its own)
package.path = root .. "/src/?.lua;" .. package.path
req = require
for _, m in ipairs(dofile(root .. "/src/modules.lua").solvers) do require(m) end
EXAMPLES = {}
for _, sv in ipairs(require("core").solvers) do EXAMPLES[#EXAMPLES + 1] = (sv.example:gsub("%s%s+or%s%s+.*$", "")) end

dofile(root .. "/dist/solvr.lua")
on.construction()

local fails = 0
local function paint()
  drawn = {}
  local ok, err = pcall(on.paint, gc)
  if not ok then fails = fails + 1; print("PAINT FAIL: " .. err) end
  return table.concat(drawn, "|")
end
local function key(k, ...)
  local ok, err = pcall(on[k], ...)
  if not ok then fails = fails + 1; print("KEY FAIL " .. k .. ": " .. tostring(err)) end
  return paint()
end
local function typeText(s)
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do key("charIn", ch) end
end
local function expect(screen, what)
  if not screen:find(what, 1, true) then fails = fails + 1; print("MISSING '" .. what .. "' in: " .. screen:sub(1, 400)) end
end
local function home() for _ = 1, 6 do key("escapeKey") end; key("clearKey") end

-- splash, then home after the timer
expect(paint(), "James Thiessen")
for _ = 1, 10 do on.timer() end
expect(paint(), "Lines")

-- guided: 1 Lines > 2 Line through 2 points, fill boxes with enter / space
key("charIn", "1"); expect(paint(), "Line through 2 points")
key("charIn", "2"); expect(paint(), "x1")
typeText("\226\136\1468"); key("enterKey"); typeText("5 "); typeText("\226\136\1464"); key("enterKey"); typeText("0")
local res = key("enterKey")
expect(res, "4") -- slope -5/4 drawn as a stacked fraction
expect(res, "enter steps")
-- steps, explain, one at a time
local st = key("enterKey"); expect(st, "Slope formula")
st = key("charIn", "1"); expect(st, "rise over run")
key("tabKey"); st = key("charIn", "2"); expect(st, "next step")
key("charIn", "8")
key("arrowKey", "right"); key("arrowKey", "left")
-- focus view: counter moves with the arrows, enter opens the step's reasoning, tab goes back to all at once
st = key("tabKey"); expect(st, "1 of")
st = key("charIn", "2"); expect(st, "2 of")
st = key("arrowKey", "down"); expect(st, "3 of")
expect(key("enterKey"), "Why")
expect(key("arrowKey", "left"), "step 2 of")
key("escapeKey"); expect(paint(), "2 of")
expect(key("arrowKey", "up"), "1 of")
key("tabKey"); expect(paint(), "all steps")
-- formula, graph, teach, compare, copy
key("escapeKey")
expect(key("charIn", "3"), "Slope")
key("escapeKey")
key("charIn", "7"); key("charIn", "+"); key("arrowKey", "left"); key("charIn", "-"); key("escapeKey")
expect(key("charIn", "5"), "What kind of problem")
for _ = 1, 5 do key("enterKey") end
expect(key("charIn", "6"), "Type your answer")
typeText("5x+4y=-20"); expect(key("enterKey"), "Match")
key("clearKey"); typeText("y=5/4x-5"); expect(key("enterKey"), "No match")
key("escapeKey")
key("charIn", "4"); assert(clip ~= "", "copy did nothing")
-- edit and re-solve goes back to the form with the values kept
expect(key("charIn", "0"), "x1")
home()

-- smart box: tab, type, pick list, digit pick
key("tabKey"); typeText("2x+y=6 (4,\226\136\1464)")
expect(paint(), "possible problems")
expect(key("enterKey"), "What do you want?")
expect(key("charIn", "1"), "Parallel line")
home()
-- typing a letter on home starts the box; ctrl+del clears; esc only leaves the box
typeText("x^2-5x+6<0"); expect(key("enterKey"), "Inequality")
key("arrowKey", "right")
key("charIn", "7"); key("escapeKey")
-- letter on result starts a new problem
typeText("x"); typeText("^2+x+1"); expect(key("enterKey"), "Prime")
home()
key("tabKey"); typeText("abc"); key("escapeKey"); expect(paint(), "abc")
key("clearKey"); expect(paint(), "tab: type a problem")
-- multi-problem
key("tabKey"); typeText("x+3=5; 2x-1=7; x^2=9"); local m = key("enterKey"); expect(m, "1/3")
expect(key("charIn", ")"), "2/3"); key("charIn", ")"); key("charIn", "("); home()
-- nothing detected -> calculator fallback
key("tabKey"); typeText("x^3+1=0"); expect(key("enterKey"), "answer only")
home()
-- garbage input shows an error, no crash
key("tabKey"); typeText("(((("); key("enterKey"); home()
key("tabKey"); typeText("2x+="); key("enterKey"); home()
-- recent list + arrows
key("arrowKey", "down"); key("enterKey"); home()
-- every group, every solver form opens and solves its example without crashing
for gi = 0, 9 do
  for si = 1, 9 do
    home()
    key("charIn", tostring(gi))
    key("charIn", tostring(si))
    key("enterKey"); key("enterKey"); key("enterKey"); key("enterKey") -- empty boxes: error hint, no crash
    key("escapeKey")
  end
end
-- grid form: x column, y column, boxes, solve, come back with the table kept, del removes a row
home(); key("charIn", "0"); expect(key("charIn", "1"), "Predict y at x")
typeText("1"); key("enterKey"); typeText("2"); key("enterKey"); typeText("3"); key("tabKey"); typeText("7")
key("arrowKey", "up"); typeText("4"); key("arrowKey", "up"); typeText("2")
key("arrowKey", "down"); key("arrowKey", "down"); key("arrowKey", "down") -- last row, then the boxes
typeText("5"); key("enterKey"); typeText("10")
expect(key("enterKey"), "enter steps")
key("charIn", "7"); key("arrowKey", "left"); key("escapeKey")
expect(key("enterKey"), "Predicted y") -- Predictions is the default variant
key("escapeKey"); key("escapeKey")
expect(paint(), "3 points")
key("arrowKey", "up"); key("arrowKey", "up"); key("arrowKey", "up") -- back in the grid
key("backspaceKey"); key("tabKey"); key("backspaceKey"); key("backspaceKey"); expect(paint(), "2 points")
key("clearKey"); expect(paint(), "0 points")
expect(key("enterKey"), "Predict y at x"); key("enterKey"); key("enterKey"); expect(paint(), "at least 2 points")
local saved0 = on.save(); on.restore(saved0)
home()
-- every solver's example through every screen
for _, ex in ipairs(EXAMPLES) do
  home(); key("tabKey"); typeText(ex)
  local scr = key("enterKey")
  if scr:find("What do you want", 1, true) then scr = key("enterKey") end
  if not scr:find("enter steps", 1, true) then fails = fails + 1; print("NO RESULT for " .. ex .. ": " .. scr:sub(1, 200)) end
  key("arrowKey", "right"); key("arrowKey", "left")
  key("charIn", "3"); key("escapeKey")
  key("charIn", "7"); key("arrowKey", "up"); key("charIn", "+"); key("escapeKey")
  key("charIn", "5"); for _ = 1, 5 do key("enterKey") end
  key("charIn", "6"); typeText("x=1"); key("enterKey"); key("escapeKey")
  key("enterKey"); key("charIn", "1"); for _ = 1, 8 do key("arrowKey", "down") end
  key("tabKey"); key("charIn", "2"); key("charIn", "2"); key("charIn", "8"); key("escapeKey")
  key("charIn", "0"); key("enterKey")
end
-- menu: every solver on a problem it doesn't fit must not crash
for _, g in ipairs(menu) do
  for i = 2, #g do
    home(); key("tabKey"); typeText("(1,2) (3,4)")
    local ok, err = pcall(g[i][2])
    if not ok then fails = fails + 1; print("MENU FAIL " .. g[i][1] .. ": " .. err) end
    paint()
    key("enterKey"); key("enterKey"); key("escapeKey")
  end
end
-- settings: change every option
home()
for _, g in ipairs(menu) do if g[1] == "Solvr" then for i = 2, #g do if g[i][1] == "Settings" then g[i][2]() end end end end
expect(paint(), "Line form")
for i = 1, 7 do key("charIn", tostring(i)); key("arrowKey", "right") end
key("charIn", "5") -- font size back around
home()
-- help per screen, then the full guide
key("charIn", "?"); expect(paint(), "open a topic"); expect(key("charIn", "?"), "Type it like the worksheet")
key("arrowKey", "down"); key("mouseDown", 10, 200); home()
-- about + what's new
for _, g in ipairs(menu) do if g[1] == "Solvr" then for i = 2, #g do if g[i][1] == "About" then g[i][2]() end end end end
expect(paint(), "GPL-3.0"); key("enterKey"); home()
-- touchpad on home grid
key("mouseDown", 20, 60); home()
-- save / restore round trip
key("tabKey"); typeText("slope 3 (2,1)"); key("enterKey")
local saved = on.save()
on.restore(saved)
on.restore("junk"); on.restore({ settings = { size = "big" }, recent = { "nope" }, forms = 5 }); paint()
-- every screen paints at every font size
for sz = 1, 3 do
  on.restore({ settings = { size = sz } })
  home(); key("tabKey"); typeText("line (-8,5) (-4,0)"); key("enterKey"); key("enterKey"); key("charIn", "1"); paint()
end

-- hint under the box, tab opens the filled form, smart line fills the boxes
home(); key("tabKey"); expect(typeText("x^2-4x+1=0") or paint(), "a=1  b=-4  c=1"); expect(paint(), "tab form")
expect(key("tabKey"), "type it all here")
key("enterKey"); expect(paint(), "Quadratic equation")
home(); key("charIn", "5"); key("charIn", "1"); key("arrowKey", "up")
expect(paint(), "type it all here")
typeText("x^2+6x+9"); key("enterKey"); key("enterKey"); expect(paint(), "Quadratic equation")
home()
-- native menu limits: v2.1's 19-menu palette gave "bad argument" in toolpalette.register on the calculator.
-- v2.0 worked with 12 menus of up to 11 items; stay within that.
if #menu > 12 then fails = fails + 1; print("MENU too many top-level entries: " .. #menu) end
for _, g in ipairs(menu) do if #g - 1 > 11 then fails = fails + 1; print("MENU " .. g[1] .. " has " .. (#g - 1) .. " items") end end
-- By task opens a digit-picked list of that verb's solvers
home(); key("charIn", "."); expect(paint(), "Factor"); key("charIn", "3"); expect(paint(), "Factor"); key("charIn", "1"); paint(); home()

-- subjects: left/right switches when the box is empty, digits open that subject's groups, remembered in state
home(); on.restore({ subject = "Math", settings = { theme = 1 } })
expect(paint(), "Computer"); expect(paint(), "By task")
key("arrowKey", "right"); expect(paint(), "Chem"); expect(paint(), "Physics")
key("charIn", "1"); expect(paint(), "Periodic table"); expect(key("charIn", "1"), "Iron")
expect(key("arrowKey", "right"), "Cobalt"); key("arrowKey", "up"); key("arrowKey", "down"); key("arrowKey", "down"); key("arrowKey", "down")
for _ = 1, 20 do key("arrowKey", "left") end; for _ = 1, 9 do key("arrowKey", "down") end; for _ = 1, 9 do key("arrowKey", "up") end
for v = 1, 8 do key("charIn", tostring(v)) end; key("tabKey"); key("charIn", "?"); key("escapeKey")
key("enterKey"); key("escapeKey"); expect(paint(), "Periodic table"); key("escapeKey"); expect(paint(), "Sig figs"); key("escapeKey")
key("charIn", "3"); expect(paint(), "Unit conversion")
key("charIn", "4"); expect(paint(), "light:"); key("tabKey"); expect(paint(), "card"); key("escapeKey"); expect(paint(), "Unit conversion"); key("escapeKey")
key("arrowKey", "right"); expect(paint(), "No Earth tools yet")
key("arrowKey", "right"); key("arrowKey", "right"); expect(paint(), "Quick note")
assert(on.save().subject == "Notes", "subject not saved")
key("arrowKey", "right"); expect(paint(), "Lines") -- wraps to Math
key("arrowKey", "left"); expect(paint(), "Quick note"); key("arrowKey", "left"); key("arrowKey", "left"); key("arrowKey", "left")
on.restore({ subject = "Science" }); expect(paint(), "Bio"); on.restore({ subject = "nope" }); expect(paint(), "Bio")
on.restore({ v = 2 }); key("arrowKey", "left"); expect(paint(), "Lines")
-- typing keeps the arrows for the cursor; a non-empty box does not switch subjects
key("tabKey"); typeText("x+1"); key("arrowKey", "left"); expect(paint(), "x+1"); key("clearKey"); key("escapeKey")
-- search covers every subject: the menu lists each group that has solvers; by task is on home
for _, g in ipairs(menu) do assert(g[1] ~= "By task", "By task still in the native menu") end
home(); key("charIn", "."); key("charIn", "3"); expect(paint(), "Factor"); home()
-- light theme: every main screen paints, the setting is saved and restored
on.restore({ settings = { theme = 2 } }); assert(on.save().settings.theme == 2)
for sub = 1, 5 do
  key("arrowKey", "right"); paint(); key("charIn", "1"); paint(); key("escapeKey")
end
key("tabKey"); typeText("x^2-4x+1=0"); key("enterKey"); key("enterKey"); key("charIn", "1"); paint(); home()
for _, g in ipairs(menu) do if g[1] == "Solvr" then for i = 2, #g do if g[i][1] == "About" then g[i][2]() end end end end
expect(paint(), "James Thiessen"); home()
on.restore({ settings = { theme = 1 } }); paint()
-- splash: any key skips it
on.construction(); expect(paint(), "James Thiessen"); key("arrowKey", "up"); expect(paint(), "Lines")
on.construction(); key("tabKey"); expect(paint(), "Lines")

-- state v3: save layout, v2 loads, round trip, garbage ignored
home()
local sv = on.save()
assert(sv.v == 3 and type(sv.inbox) == "table" and type(sv.link) == "table", "save is not v3")
on.restore({ v = 2, hist = { "x+1=2" }, settings = { size = 2 } }); assert(#on.save().hist == 1, "v2 save did not load")
local long = string.rep("a", 9000)
local v3 = { v = 3,
  inbox = { { id = "a", kind = "note", title = "Old note", body = "line1\nline2", date = "2026-12-01 10:00", by = "james", opened = true },
            { id = "b", kind = "problem", title = "Worked problem", body = long, date = "2026-12-19 09:30", by = "claude", opened = false },
            { id = "c", kind = "bogus", title = "bad kind" }, { id = 5, kind = "note", title = "bad id" }, "junk" },
  link = { lastBackup = "2026-12-18 20:00", free = 1500000, total = 3000000, update = "3.0.1", synced = 5 } }
on.restore(v3)
local back = on.save()
assert(#back.inbox == 2 and back.inbox[2].opened == false and #back.inbox[2].body == 4000, "inbox not cleaned")
assert(back.link.lastBackup == "2026-12-18 20:00" and back.link.free == 1500000 and back.link.update == "3.0.1" and back.link.synced == nil, "link not kept")
local again = on.save(); on.restore(again); assert(#on.save().inbox == 2 and on.save().link.update == "3.0.1", "round trip")
local many = {}
for i = 1, 200 do many[i] = { id = "i" .. i, kind = "note", title = "t" .. i, body = "x" } end
on.restore({ inbox = many, link = "junk" }); assert(#on.save().inbox == 50, "inbox not capped")
on.restore({ inbox = "junk" }); on.restore({ link = { free = -5, lastBackup = 7 } }); assert(on.save().link.free == nil and on.save().link.lastBackup == nil, "bad link kept")
on.restore(v3)
-- home notices, inbox list (newest first, new marked), reader marks opened
local h = paint(); expect(h, "1 new in Inbox"); expect(h, "Update ready, plug in to install")
for _, g in ipairs(menu) do if g[1] == "Solvr" then for i = 2, #g do if g[i][1] == "Inbox" then g[i][2]() end end end end
local ib = paint(); expect(ib, "* Worked problem"); expect(ib, "  Old note")
assert(ib:find("Worked problem", 1, true) < ib:find("Old note", 1, true), "inbox not newest first")
expect(key("enterKey"), "from claude"); expect(paint(), "aaaa")
key("arrowKey", "down"); key("arrowKey", "up")
key("escapeKey"); expect(paint(), "  Worked problem")
expect(key("charIn", "2"), "line2"); key("escapeKey"); key("escapeKey")
assert(not paint():find("new in Inbox", 1, true), "notice stays after all opened")
on.restore({ inbox = {} });
for _, g in ipairs(menu) do if g[1] == "Solvr" then for i = 2, #g do if g[i][1] == "Inbox" then g[i][2]() end end end end
expect(paint(), "Nothing here yet"); home()
-- About: last backup, saved size, room left
local function about() for _, g in ipairs(menu) do if g[1] == "Solvr" then for i = 2, #g do if g[i][1] == "About" then g[i][2]() end end end end end
on.restore(v3); about(); local ab = paint()
expect(ab, "Last backup: 2026-12-18 20:00"); expect(ab, "Saved data: "); expect(ab, "room left: 1.4 MB"); home()
on.restore({ link = {} })
about(); ab = paint(); expect(ab, "James Thiessen. GPL-3.0. No warranty."); expect(ab, "Not affiliated with Texas Instruments")
expect(key("charIn", "1"), "Free software"); expect(paint(), "trademark of Texas Instruments"); key("arrowKey", "down"); key("escapeKey")
expect(key("charIn", "2"), "Olivier Armand"); expect(paint(), "libnspire"); key("escapeKey"); expect(paint(), "enter: what")
expect(ab, "Last backup: never"); expect(ab, "unknown, plug in to"); home()

-- study stats: solves are counted, saved, restored, and shown from About (3)
on.restore({ stats = { n = 3, s = { linreg = 2, quadratic = 1 }, g = { Statistics = 2, Quadratics = 1 }, w = { ["2026-W50"] = { linreg = 2, quadratic = 1 } } } })
about(); expect(key("charIn", "3"), "3 solved"); expect(paint(), "By topic"); expect(paint(), "2026-W50"); home()
on.restore({}); on.restore({ stats = "junk" })
about(); expect(key("charIn", "3"), "0 solved"); expect(paint(), "Nothing yet"); home()
on.restore({ stats = { n = 1, s = { quadratic = 1 }, g = { Quadratics = 1 }, w = {} } })
typeText("x^2-5x+6=0"); key("enterKey"); key("charIn", "9") -- rounding re-solve is not a new solve
assert(on.save().stats.n == 2 and on.save().stats.s.quadratic == 2, "solve counted once, got " .. tostring(on.save().stats and on.save().stats.n))
home()
on.restore({ stats = { n = 0, s = {}, g = {}, w = {} } }); assert(on.save().stats == nil, "empty stats saved")
-- notes: restore (old saves still load), home, folders, reader, solver link, pin, quick note, search
on.restore({ v = 3, hist = { "x+1=2" } }); assert(type(on.save().notes) == "table" and #on.save().notes.list == 0, "no notes in old save")
on.restore({ subject = "Notes", notes = { list = {
  { id = "math/quad", f = "math", t = "Quadratic formula", b = "# Quadratics\n- Use **b^2-4ac** first\n- Then [solve it](solvr:quadratic) here\n1. one\n2. two\n\nPlain words that go on long enough to wrap around the screen width at least once or twice more.", p = true },
  { id = "math/sheet", f = "math", t = "Algebra formulas", k = "f", b = "- [Vertex](solvr:vertex)\n- [Disc](solvr:discriminant)" },
  { id = "q1", f = "other", t = "buy graph paper", b = "buy graph paper", u = true },
  { id = "q1", f = "other", t = "dup", b = "x" }, { id = 4, f = "math", t = "bad" }, "junk" } } })
assert(#on.save().notes.list == 3, "notes not cleaned")
local nh = paint(); expect(nh, "Pinned"); expect(nh, "Quadratic formula")
key("arrowKey", "down"); expect(key("enterKey"), "Quadratics") -- pinned entry on the home screen opens the note
key("escapeKey"); expect(paint(), "Quick note")
expect(key("charIn", "1"), "Algebra formulas"); expect(paint(), "formulas")
local rd = key("enterKey"); expect(rd, "[1]"); expect(rd, "Vertex"); expect(rd, "2 solver")
expect(key("charIn", "2"), "Discriminant") -- link 2 opens that solver's form
home(); key("charIn", "1"); key("arrowKey", "down"); key("enterKey"); expect(paint(), "Quadratics"); expect(paint(), "b^2-4ac"); expect(paint(), "[1]")
key("arrowKey", "down"); key("arrowKey", "up")
expect(key("tabKey"), "Unpinned"); expect(key("tabKey"), "pinned")
home(); key("charIn", "9"); expect(paint(), "Quick note"); typeText("check ch 5 homework"); key("enterKey")
assert(#on.save().notes.list == 4 and on.save().notes.list[4].u == true, "capture not stored")
home(); key("charIn", "5"); expect(paint(), "unsynced")
key("enterKey"); key("backspaceKey"); expect(paint(), "again"); key("backspaceKey"); assert(#on.save().notes.list == 3, "delete")
home(); key("charIn", "8"); typeText("homework"); expect(paint(), "check ch 5 homework"); typeText("zzz"); expect(paint(), "No match"); key("clearKey"); key("escapeKey")
home(); key("charIn", "7"); key("escapeKey"); home()
on.restore({ subject = "Math" })

-- state changes flag the document so closing it asks to save
home(); marked = 0
for ch in ("2x+3=11"):gmatch(".") do key("charIn", ch) end
key("enterKey")
if marked == 0 then fails = fails + 1; print("solving did not call document.markChanged") end

print(fails == 0 and "UI ok" or (fails .. " UI failures"))
os.exit(fails == 0 and 0 or 1)
