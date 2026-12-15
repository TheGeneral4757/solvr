-- 2D math layout: every answer and step the solvers make must lay out without errors
-- and fit the screen when it can wrap. Run: lua5.1 test/mathdraw.lua
local root = arg[0]:match("^(.*)/test/") or "."
package.path = root .. "/src/?.lua;" .. package.path
req = require
for _, m in ipairs(dofile(root .. "/src/modules.lua").solvers) do require(m) end
local C, I, MD = require("core"), require("input"), require("mathdraw")

local size = 11
local gc = {}
gc.setFont = function(_, _, _, s) size = s end
gc.getStringWidth = function(_, s) local n = 0; for _ in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end; return n * math.floor(size * 0.55 + 0.5) end
gc.getStringHeight = function() return math.floor(size * 1.5) end
gc.setColorRGB = function() end
gc.drawString = function(_, s) assert(type(s) == "string") end
gc.fillRect = function() end
gc.drawLine = function() end
gc.drawArc = function() end

local fails, count = 0, 0
local function ok(c, what) if not c then fails = fails + 1; print("FAIL: " .. what) end end

local function kinds(L)
  local seen = {}
  local function walk(n)
    seen[n.k] = true
    for _, f in ipairs({ "items" }) do if n[f] then for _, x in ipairs(n[f]) do walk(x) end end end
    for _, f in ipairs({ "n", "d", "base", "ex", "sub", "body" }) do if type(n[f]) == "table" and n[f].k then walk(n[f]) end end
  end
  for _, l in ipairs(L.lines) do for _, n in ipairs(l.items) do walk(n) end end
  return seen
end

local function check(text)
  count = count + 1
  local good, L = pcall(MD.layout, gc, text, 11, false, 280)
  ok(good, "layout '" .. text .. "': " .. tostring(L))
  if not good then return end
  local g2 = pcall(MD.draw, gc, L, 0, 0, { color = { 0, 0, 0 }, hl = { { 1, 3 } }, hlColor = { 1, 1, 1 } })
  ok(g2, "draw '" .. text .. "'")
  return L
end

-- structure
local L = check("y = -5/4x - 5"); ok(kinds(L).frac, "fraction in y = -5/4x - 5")
L = check("m = (y2 - y1)/(x2 - x1)"); ok(kinds(L).frac and kinds(L).sub, "fraction + subscripts")
L = check("x = (-3 \194\177 \226\136\15413)/2"); ok(kinds(L).sqrt and kinds(L).frac, "sqrt inside fraction")
L = check("x^2 + 5x + 6"); ok(kinds(L).pow, "power")
L = check("(-inf, -2]"); ok(not kinds(L).g, "half-open interval stays text")

-- everything the solvers produce for a spread of inputs
local inputs = {
  "(-8,5) (-4,0)", "line (-8,5) (-4,0)", "perp 2x+y=6 (4,-4)", "std y=2/3x+1", "intercepts 2x+3y=6", "slope 3 (2,1)",
  "3(x-2)=x+4", "|2x-3|=7", "solve for h A=1/2bh", "solve for w: P=2l+2w",
  "x^2-4x+1=0", "x^2+2x+5=0", "6x^2+x-2=0", "disc x^2+2x+5", "vtx 2x^2-4x+1", "y=2(x+1)^2-8", "x^2-5x+6<0",
  "y=2x+1, 3x+y=11", "2x+3y=12 4x-3y=6", "(x+2)(x+3)", "factor 6x^2+x-2", "x^4-16",
}
for _, t in ipairs(inputs) do
  local ctx = I.read(t)
  local ch = C.choose(ctx)
  local s = ch.auto or (ch.list and ch.list[1])
  ok(s, "solver for " .. t)
  if s then
    local good, r = pcall(s.solve, ctx)
    ok(good, "solve " .. t .. ": " .. tostring(r))
    if good then
      for _, v in ipairs(r.variants) do
        check(v.answer)
        for _, st in ipairs(v.steps) do check(st[2] or "") end
      end
    end
  end
end

print(string.format("mathdraw: %d layouts, %d failures", count, fails))
os.exit(fails == 0 and 0 or 1)
