-- Runs dist/solvr.lua on a fake Nspire and writes each named screen's drawing calls for render.py.
-- Usage: lua5.1 tools/shots/shots.lua <metrics.lua> <out.txt>
local root = arg[0]:match("^(.*)/tools/shots/") or "."
local M = dofile(arg[1])
local out = assert(io.open(arg[2], "w"))
local font = { "r", 11 }
local function width(s)
  local t, w = M[font[1]][font[2]], 0
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do w = w + (t[ch] or font[2] * 0.6) end
  return math.floor(w + 0.5)
end
local ops = {}
local function op(...) local t = { ... }; for i, v in ipairs(t) do t[i] = tostring(v) end; ops[#ops + 1] = table.concat(t, "\t") end
local gc = {
  setColorRGB = function(_, r, g, b) op("C", r, g, b) end,
  setFont = function(_, _, st, sz) font = { st, sz }; op("F", st, sz) end,
  getStringWidth = function(_, s) return width(s) end,
  getStringHeight = function() return math.floor(font[2] * 1.45 + 0.5) end,
  drawString = function(_, s, x, y, a) op("T", math.floor(x), math.floor(y), a or "top", s) end,
  fillRect = function(_, x, y, w, h) op("R", x, y, w, h) end,
  drawRect = function(_, x, y, w, h) op("D", x, y, w, h) end,
  drawLine = function(_, a, b, c, d) op("L", a, b, c, d) end,
  drawArc = function(_, x, y, w, h, s, e) op("A", x, y, w, h, s, e) end,
  fillArc = function(_, x, y, w, h, s, e) op("AF", x, y, w, h, s, e) end,
  setPen = function(_, p) op("P", p) end,
  clipRect = function(_, m, x, y, w, h) if m == "set" then op("CLIP", x, y, w, h) else op("CLIPR") end end,
}
platform = { window = { width = function() return 318 end, height = function() return 212 end, invalidate = function() end } }
local menu
toolpalette = { register = function(m) menu = m end, enableCopy = function() end, enablePaste = function() end }
clipboard = { addText = function() end, getText = function() return "" end }
timer = { start = function() end, stop = function() end }
on = {}
math.evalStr = function(cmd) return "CAS(" .. cmd .. ")" end
dofile(root .. "/dist/solvr.lua")
on.construction()

local function shot(name)
  ops = {}
  on.paint(gc)
  out:write("SCREEN\t" .. name .. "\n" .. table.concat(ops, "\n") .. "\n")
end
local function k(name, ...) on[name](...) end
local function typ(s) for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do on.charIn(ch) end end
local function home() for _ = 1, 6 do on.escapeKey() end; on.clearKey() end
local function menuItem(name) for _, g in ipairs(menu) do for i = 2, #g do if g[i][1] == name then g[i][2]() end end end end
local function solve(t) home(); k("tabKey"); typ(t); k("enterKey") end

local S = arg[3] and arg[3] ~= "" and arg[3] or nil
shot("01-splash")
for _ = 1, 10 do on.timer() end
shot("02-home")
typ("1"); shot("03-group-lines")
typ("2"); typ("\226\136\1468 5 \226\136\1464 0"); shot("04-form")
k("enterKey"); shot("05-result")
k("enterKey"); shot("06-steps")
typ("1"); shot("07-steps-explain")
k("arrowKey", "down"); k("arrowKey", "down"); shot("08-steps-explain-scrolled")
typ("7"); shot("09-graph"); k("escapeKey")
typ("3"); shot("10-formula"); k("escapeKey")
typ("5"); shot("11-teach-1"); k("enterKey"); shot("12-teach-2"); k("enterKey"); shot("13-teach-3"); k("enterKey"); shot("14-teach-4"); k("enterKey"); shot("15-teach-5"); k("escapeKey")
typ("6"); typ("5x+4y=-20"); k("enterKey"); shot("16-compare")
home(); k("tabKey"); typ("2x+y=6 (4,-4)"); shot("17-typing"); k("enterKey"); shot("18-pick")
solve("x^2-4x+1=0"); shot("19-quadratic"); k("enterKey"); shot("20-quadratic-steps")
solve("3(x-2)=x+4"); k("enterKey"); typ("1"); shot("21-linear-steps")
solve("|2x-3|=7"); k("enterKey"); shot("22-abs-steps")
solve("x^2-5x+6<0"); typ("7"); shot("23-numline"); k("escapeKey")
solve("y=2x+1, 3x+y=11"); k("enterKey"); shot("24-system-steps")
solve("vtx 2x^2-4x+1"); shot("25-vertex"); k("enterKey"); shot("26-vertex-steps")
solve("factor 6x^2+x-2"); k("enterKey"); shot("27-factor-steps")
home(); menuItem("Settings"); shot("28-settings")
home(); menuItem("About"); shot("29-about")
home(); typ("?"); shot("30-help"); typ("?"); shot("31-guide")
solve("x+3=5; 2x-1=7"); shot("32-multi")
home(); typ("5"); typ("1"); typ("1 -4 1"); shot("33-form-abc")
home(); k("tabKey"); typ("x^2-4x+1=0"); shot("34-hint-quadratic")
k("tabKey"); shot("35-form-filled")
k("arrowKey", "up"); k("arrowKey", "up"); k("arrowKey", "up"); typ("3x^2+5x-2"); shot("36-smart-line")
k("enterKey"); shot("37-smart-filled")
home(); k("tabKey"); typ("y=2x+1, 3x+y=11"); shot("38-hint-system"); k("tabKey"); k("arrowKey", "up"); k("arrowKey", "up"); k("arrowKey", "up"); shot("39-system-smart")
local function scrolled(name, n) for _ = 1, n do k("arrowKey", "down") end; shot(name) end
solve("syn (x^3-2x+5)/(x-1)"); k("enterKey"); shot("40-polydiv-synthetic-top"); scrolled("40-polydiv-synthetic-table", 6)
solve("div (x^3-2x+5)/(x-1)"); k("enterKey"); scrolled("41-polydiv-long-table", 10); scrolled("41-polydiv-long-table-b", 4)
solve("simplify (x^2-4)/(x^2-5x+6)"); k("enterKey"); shot("42-rational-simplify")
-- regression: grid editor, result, each variant's steps, graph
home(); typ("0"); typ("1"); shot("34-grid-empty")
for _, p in ipairs({ { "1", "2" }, { "2", "4.5" }, { "3", "5" }, { "4", "8" }, { "5", "9.5" }, { "6", "10" }, { "7", "13" } }) do
  typ(p[1]); k("tabKey"); typ(p[2]); k("enterKey"); k("tabKey")
end
shot("35-grid-filled")
k("arrowKey", "down")
typ("9"); k("enterKey"); typ("25"); shot("36-grid-boxes")
k("enterKey"); shot("37-reg-result")
k("enterKey"); shot("38-reg-steps")
k("escapeKey"); k("arrowKey", "right"); k("enterKey"); shot("39-reg-short")
k("arrowKey", "down"); k("arrowKey", "down"); k("arrowKey", "down"); shot("40-reg-short-scrolled")
k("escapeKey"); k("arrowKey", "right"); k("enterKey"); shot("41-reg-sums")
k("escapeKey"); k("arrowKey", "right"); k("enterKey"); shot("42-reg-residuals")
k("escapeKey"); k("arrowKey", "right"); k("enterKey"); shot("43-reg-predictions"); k("escapeKey"); typ("7"); shot("44-reg-graph"); k("escapeKey")
-- link: home notices, Inbox list and reader, About with backup info
on.restore({ v = 3, inbox = {
  { id = "a", kind = "note", title = "Test on Friday", body = "Chapter 5: quadratics.\nPractice 2x^2-5x-3=0 and x^2+6x+9=0.", date = "2026-12-18 19:05", by = "james", opened = true },
  { id = "b", kind = "problem", title = "Worked problem: 3x-5=10", body = "3x - 5 = 10\n3x = 15\nx = 5", date = "2026-12-19 16:40", by = "claude", opened = false } },
  link = { lastBackup = "2026-12-19 16:52", synced = "2026-12-19 16:52", free = 87943168, total = 96862208, update = "3.0.1" } })
home(); shot("45-home-notices")
menuItem("Inbox"); shot("46-inbox"); k("enterKey"); shot("47-inbox-read")
home(); menuItem("About"); shot("48-about-linked")
-- subjects, By task, light theme
on.restore({ v = 3 }); home(); shot("49-home-math")
k("arrowKey", "right"); shot("50-home-science"); typ("1"); shot("51-group-empty"); k("escapeKey")
k("arrowKey", "right"); shot("52-home-earth"); k("arrowKey", "right"); k("arrowKey", "right"); shot("53-home-notes")
k("arrowKey", "right"); typ("."); shot("54-by-task"); home()
on.restore({ settings = { theme = 2 } }); shot("55-light-home"); typ("1"); shot("56-light-group"); home(); menuItem("About"); shot("57-light-about")
home(); menuItem("Settings"); shot("58-light-settings"); home(); solve("x^2-4x+1=0"); k("enterKey"); shot("59-light-steps")
on.restore({ settings = { theme = 1 } })
on.construction(); shot("60-splash-logo"); for _ = 1, 10 do on.timer() end
-- notes: home, folder, reader, quick note, search
on.restore({ v = 3, subject = "Notes", notes = { list = {
  { id = "math/quad", f = "math", t = "Quadratic formula", p = true, b = "# Quadratic formula\nFor ax^2 + bx + c = 0:\n- Find the **discriminant** b^2 - 4ac first\n- If it is negative there are no real roots\n- Otherwise x = (-b \194\177 \226\136\154D) / 2a\n\n## Steps\n1. Write a, b and c\n2. Put them in the formula\n3. Simplify\n\n[Solve a quadratic](solvr:quadratic)\n[Discriminant](solvr:discriminant)" },
  { id = "math/sheet", f = "math", t = "Algebra 1 formulas", k = "f", p = true, b = "## Lines\n- Discriminant: [Discriminant](solvr:discriminant)\n- Vertex form: [Vertex](solvr:vertex)" },
  { id = "science/moles", f = "science", t = "Moles", b = "n = m / M" },
  { id = "q1", f = "other", t = "ask Ms. K about the lab report", b = "ask Ms. K about the lab report", u = true } } } })
home(); shot("61-notes-home")
typ("1"); shot("62-notes-folder"); k("arrowKey", "down"); k("enterKey"); shot("63-notes-read")
k("arrowKey", "down"); k("arrowKey", "down"); shot("64-notes-read-scrolled")
home(); typ("9"); typ("finish lab report by Friday"); shot("65-notes-quick")
home(); typ("8"); typ("lab"); shot("66-notes-search")
home(); on.restore({ subject = "Math" })
-- science: subject home, Chem list, periodic table views, a card
home(); on.restore({ subject = "Science" }); home(); shot("70-science-home")
typ("1"); shot("71-chem-group")
typ("1"); shot("72-ptable"); typ("2"); shot("73-ptable-en"); typ("7"); for _ = 1, 8 do k("arrowKey", "right") end; shot("74-ptable-state")
k("escapeKey"); k("escapeKey"); typ("3"); for _ = 1, 3 do k("arrowKey", "down") end; shot("75-physics-group")
home(); on.restore({ subject = "Math" })
if S then for line in S:gmatch("[^;]+") do solve(line); shot("x-" .. line:gsub("[^%w]", "_")); k("enterKey"); typ("1"); shot("x-" .. line:gsub("[^%w]", "_") .. "-steps") end end
out:close()
