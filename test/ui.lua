-- Drives dist/solver.lua with a fake Nspire (screen, keys, menu) to catch crashes. Run: lua5.1 test/ui.lua
local root = arg[0]:match("^(.*)/test/") or "."
local drawn = {}
local gc = {
  setColorRGB = function() end, fillRect = function() end, drawRect = function() end, drawLine = function() end,
  setFont = function(_, _, _, size) assert(({ [7] = 1, [9] = 1, [10] = 1, [11] = 1, [12] = 1, [16] = 1, [24] = 1 })[size], "bad font size " .. tostring(size)) end,
  getStringWidth = function(_, s) return #s * 6 end,
  getStringHeight = function() return 12 end,
  clipRect = function() end,
  drawString = function(_, s) assert(type(s) == "string", "drawString needs a string"); drawn[#drawn + 1] = s end,
}
local menu
platform = { window = { width = function() return 318 end, height = function() return 212 end, invalidate = function() end } }
toolpalette = { register = function(m) menu = m end, enableCopy = function() end, enablePaste = function() end }
local clip = ""
clipboard = { addText = function(t) clip = t end, getText = function() return clip end }
on = {}
math.evalStr = function(cmd) return "CAS(" .. cmd .. ")" end

dofile(root .. "/dist/solver.lua")
on.construction()

local fails = 0
local function paint()
  drawn = {}
  local ok, err = pcall(on.paint, gc)
  if not ok then fails = fails + 1; print("PAINT FAIL: " .. err) end
  return table.concat(drawn, " | ")
end
local function key(k, ...)
  local ok, err = pcall(on[k], ...)
  if not ok then fails = fails + 1; print("KEY FAIL " .. k .. ": " .. err) end
  return paint()
end
local function typeText(s)
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do key("charIn", ch) end
end
local function expect(screen, what)
  if not screen:find(what, 1, true) then fails = fails + 1; print("MISSING '" .. what .. "' in: " .. screen) end
end

paint()
-- user's example with the calculator's minus sign and a pick list
typeText("2x+y=6 (4,\226\136\1464)")
expect(paint(), "possible problems")
expect(key("enterKey"), "What do you want?")
expect(key("charIn", "1"), "y = -2x + 4")
expect(key("enterKey"), "Point-slope")
expect(key("arrowKey", "right"), "2x + y = 4")
key("arrowKey", "down"); key("arrowKey", "up")
key("tabKey"); expect(key("enterKey"), "next step")
key("copy"); assert(clip ~= "", "copy did nothing")
key("escapeKey"); key("escapeKey")
-- history
key("clearKey"); key("arrowKey", "up")
expect(paint(), "2x+y=6")
-- direct solve
key("clearKey"); typeText("(x+2)(x+3)")
expect(key("enterKey"), "x^2 + 5x + 6")
-- typing on result screen starts a new problem
typeText("x^2+x+1"); expect(key("enterKey"), "Prime")
-- nothing detected -> calculator fallback
key("escapeKey"); key("clearKey"); typeText("x^3+1=0")
expect(key("enterKey"), "answer only")
-- garbage input shows an error, no crash
key("escapeKey"); key("clearKey"); typeText("((((")
key("enterKey")
-- menu: every solver on a problem it doesn't fit must not crash
for _, g in ipairs(menu) do
  for i = 2, #g do
    key("escapeKey"); key("clearKey"); typeText("(1,2) (3,4)")
    local ok, err = pcall(g[i][2])
    if not ok then fails = fails + 1; print("MENU FAIL " .. g[i][1] .. ": " .. err) end
    paint()
  end
end
-- help + mouse
key("escapeKey"); key("clearKey"); expect(key("charIn", "?"), "Type it like the worksheet")
key("arrowKey", "down"); key("mouseDown", 10, 200); key("escapeKey")
-- save / restore round trip
typeText("slope 3 (2,1)"); key("enterKey")
local saved = on.save()
on.restore(saved)
expect(paint(), "y = 3x - 5")
on.restore("junk"); on.restore({ last = { text = 5 } }); paint()

print(fails == 0 and "UI ok" or (fails .. " UI failures"))
os.exit(fails == 0 and 0 or 1)
