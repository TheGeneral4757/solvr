-- Drives viewer/viewer.lua with a fake Nspire and a tiny DOC. Run: lua5.1 test/viewer.lua
local root = arg[0]:match("^(.*)/test/") or "."
local imgs, drawn = {}, {}
image = { new = function(s) imgs[#imgs + 1] = s; return #imgs end }
platform = { window = { invalidate = function() end } }
on = {}
local gc = setmetatable({ drawImage = function(_, i) drawn[#drawn + 1] = i end,
  getStringWidth = function(_, s) return #s * 5 end, drawString = function(_, s) drawn[#drawn + 1] = s end },
  { __index = function() return function() end end })
local function esc(s) return (s:gsub(".", function(c) return string.format("\\%03d", c:byte()) end)) end
-- page: fit 320x240 @4 bits (all black), zoom 640x480 @2 bits (all white)
local function page(t)
  return { fw = 320, fh = 240, fb = 4, f = string.rep("\0", 320 * 240 / 2), zw = 640, zh = 480, zb = 2, z = string.rep("\255", 640 * 480 / 4), t = t }
end
DOC = { first = 1, total = 3, part = 1, parts = 2, files = { "a-1of2.tns", "a-2of2.tns" }, pages = { page("hello world"), page(nil), page("x") } }
dofile(root .. "/viewer/viewer.lua")
local fails = 0
local function check(c, m) if not c then fails = fails + 1; print("FAIL: " .. m) end end
local function w32(s, o) return s:byte(o) + s:byte(o + 1) * 256 end

on.paint(gc)
local s = imgs[1]
check(w32(s, 1) == 320 and w32(s, 5) == 200, "fit view size")
check(w32(s, 13) == 640 and s:byte(17) == 16 and s:byte(19) == 1, "stride, 16 bpp, 1 plane")
check(#s == 20 + 320 * 200 * 2, "fit view length")
check(s:byte(21) == 0 and s:byte(22) == 128, "black pixel = 0x8000 little endian")
on.charIn("+"); on.paint(gc)
s = imgs[#imgs]
check(#s == 20 + 320 * 200 * 2, "zoom view length")
check(s:byte(21) == 255 and s:byte(22) == 255, "white pixel = 0xFFFF")
on.charIn("-")
for _ = 1, 2 do on.arrowKey("down"); on.paint(gc) end -- 240 rows, 200 visible: 1 step, then page 2
check(w32(imgs[#imgs], 1) == 320, "page 2 shown"); on.paint(gc)
on.enterKey(); on.paint(gc)
check(drawn[#drawn - 1] == "(no text on this page)" or drawn[#drawn - 2] == "(no text on this page)", "empty text page notice")
on.escapeKey(); on.tabKey(); on.paint(gc)
on.arrowKey("down"); on.arrowKey("down"); on.paint(gc)
local st = on.save(); on.restore(st); on.restore("junk"); on.paint(gc)
on.backtabKey(); on.backtabKey(); on.backtabKey(); on.paint(gc)
check(st.cur == 3, "saved page")
print(fails == 0 and "viewer ok" or fails .. " viewer failures")
os.exit(fails == 0 and 0 or 1)
