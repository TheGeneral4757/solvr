-- Tests for src/solvers/bio.lua. h = { ok, run, ans, stepsHold, C, I, X, CD }
local h = ...
local ok, run, ans, C = h.ok, h.run, h.ans, h.C

local fixed = {
  { "Aa x Aa", "1 AA : 2 Aa : 1 aa; 3 dominant : 1 recessive" },
  { "Aa x aa", "1 Aa : 1 aa; 1 dominant : 1 recessive" },
  { "cross Aa x aa", "1 Aa : 1 aa; 1 dominant : 1 recessive" },
  { "punnett Aa Aa", "1 AA : 2 Aa : 1 aa; 3 dominant : 1 recessive" },
  { "AA x aa", "all Aa; all dominant" },
  { "AaBb x AaBb", "9 A_B_ : 3 A_bb : 3 aaB_ : 1 aabb" },
  { "AaBb x aabb", "1 AaBb : 1 Aabb : 1 aaBb : 1 aabb; 1 A_B_ : 1 A_bb : 1 aaB_ : 1 aabb" },
  { "Aa x Aa aa", "chance of aa = 1/4 = 25%" },
  { "Aa x Aa recessive", "chance of recessive = 1/4 = 25%" },
  { "AaBb x AaBb aabb", "chance of aabb = 1/16 = 6.25%" },
  { "XAXa x XAY", "1 XAXA : 1 XAXa : 1 XAY : 1 XaY; female: all dominant; male: 1 dominant : 1 recessive" },
  { "X^A X^a x X^A Y", "1 XAXA : 1 XAXa : 1 XAY : 1 XaY; female: all dominant; male: 1 dominant : 1 recessive" },
  { "XAY x XaXa", "1 XAXa : 1 XaY; female: all dominant; male: all recessive" },
  { "Aa x Aa incomplete dominance", "1 AA : 2 Aa : 1 aa; 1 dominant : 2 blend : 1 recessive" },
}
for i, c in ipairs(fixed) do
  local r, _, e = run(c[1])
  ok(r and ans(r) == c[2], c[1] .. " -> " .. (r and ans(r) or tostring(e and (e.list and "pick list" or e) or "")) .. " (want " .. c[2] .. ")")
end
local g = C.byId("punnett")
-- test cross and dihybrid counts
local gc, pc, t = g.cross("AaBb x AaBb")
ok(t == 16 and pc["A_B_"] == 9 and pc["A_bb"] == 3 and pc["aaB_"] == 3 and pc.aabb == 1, "dihybrid 9:3:3:1")
ok(gc.AaBb == 4 and gc.AABB == 1 and gc.aabb == 1, "dihybrid genotype counts")

-- random: compare with counting every gamete pair directly
local function rnd(n)
  local out = {}
  for _ = 1, n do
    local a, b = math.random(2) == 1, math.random(2) == 1
    out[#out + 1] = a and b and "AA" or (a or b) and "Aa" or "aa"
  end
  return out
end
math.randomseed(31)
for _ = 1, 300 do
  local ng = math.random(2)
  local genes, p1, p2 = { "A", "B" }, {}, {}
  local function mk()
    local s = ""
    for j = 1, ng do
      local a, b = math.random(2) == 1 and genes[j] or genes[j]:lower(), math.random(2) == 1 and genes[j] or genes[j]:lower()
      if math.random(2) == 1 then a, b = b, a end
      s = s .. a .. b
    end
    return s
  end
  local s1, s2 = mk(), mk()
  local gam = function(s)
    local l = { "" }
    for j = 1, #s, 2 do
      local nx = {}
      for _, x in ipairs(l) do nx[#nx + 1] = x .. s:sub(j, j); nx[#nx + 1] = x .. s:sub(j + 1, j + 1) end
      l = nx
    end
    return l
  end
  local want, wp = {}, {}
  for _, x in ipairs(gam(s1)) do
    for _, y in ipairs(gam(s2)) do
      local k, pk = "", ""
      for j = 1, #x do
        local a, b = x:sub(j, j), y:sub(j, j)
        if a:match("%l") and b:match("%u") then a, b = b, a end
        k = k .. a .. b
        pk = pk .. ((a:match("%u") or b:match("%u")) and "D" or "r")
      end
      want[k] = (want[k] or 0) + 1
      wp[pk] = (wp[pk] or 0) + 1
    end
  end
  local text = "cross " .. s1 .. " x " .. s2
  local gc2, pc2, total = g.cross(text)
  ok(gc2 and total == (ng == 1 and 4 or 16), text .. " total")
  local same = gc2 ~= nil
  for k, v in pairs(want) do if not gc2 or gc2[k] ~= v then same = false end end
  for k, v in pairs(gc2 or {}) do if want[k] ~= v then same = false end end
  ok(same, text .. " genotype counts match direct count")
  local np, sum = 0, 0
  for _, v in pairs(pc2 or {}) do np = np + 1; sum = sum + v end
  ok(sum == total, text .. " phenotypes sum")
  local r = run(text)
  ok(r and ans(r) ~= "", text .. " solves")
end
-- sex-linked: sons take mom's X, daughters get dad's X
for _, mom in ipairs({ "XAXA", "XAXa", "XaXa" }) do
  for _, dad in ipairs({ "XAY", "XaY" }) do
    local gc2, _, total = g.cross(mom .. " x " .. dad)
    local n = 0
    for _, v in pairs(gc2 or {}) do n = n + v end
    ok(total == 4 and n == 4, mom .. " x " .. dad .. " has 4 boxes")
  end
end

-- cards
local seen = {}
local nb = 0
for _, c in ipairs(C.cards) do
  if c.group == "Bio" then
    nb = nb + 1
    ok(c.id:find("^card%-") and not seen[c.id], "bio card id " .. c.id)
    seen[c.id] = true
    ok(#c.body > 100 and #c.body < 2600, "bio card " .. c.id .. " body size " .. #c.body)
  end
end
ok(nb >= 14, "bio cards present: " .. nb)
-- math inputs are not taken
for _, t in ipairs({ "2x * 3x", "x*x", "Ax+B", "2x+5=17", "x^2+2x=3", "ab x ab", "a x b", "3 x 4" }) do
  local ch = C.choose(h.I.read(t))
  local id = ch.auto and ch.auto.id or (ch.list and ch.list[1].id)
  ok(id ~= "punnett", t .. " not taken by punnett (" .. tostring(id) .. ")")
end
