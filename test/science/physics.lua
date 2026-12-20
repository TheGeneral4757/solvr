-- Tests for src/solvers/physics.lua. h = { ok, run, ans, stepsHold, C, I, X, CD }
local h = ...
local ok, run, ans, X, C, I = h.ok, h.run, h.ans, h.X, h.C, h.I

local IDS = {}
for _, id in ipairs({ "kinematics", "projectile", "forces", "incline", "energy", "circuits", "resistors", "waves", "snell", "lens", "momentum", "collision", "thermal" }) do IDS[id] = true end

-- fixed cases: input -> answer
local fixed = {
  { "kinematics v0 = 0 m/s a = 9.8 m/s^2 t = 3.0 s find d", "44 m" },
  { "kinematics v0 = 0 m/s a = 9.8 m/s^2 t = 3.0 s find v", "29 m/s" },
  { "kinematics v0 = 25 m/s v = 5.0 m/s t = 10. s find a", "-2.0 m/s^2" },
  { "kinematics v0 = 90. km/h d = 100. m a = -2.0 m/s^2 find t", "5.0 s" },
  { "kinematics v0 = 5.0 m/s v = 15 m/s a = 2.0 m/s^2 find d", "50. m" },
  { "kinematics v0 = 5.0 m/s v = 15 m/s t = 4.0 s find d", "40. m" },
  { "dropped d = 20. m find t", "2.0 s" },
  { "free fall t = 3.0 s find v", "29 m/s" },
  { "kinematics d = 150 m t = 10. s find v", "15 m/s" },
  { "projectile v0 = 20. m/s theta = 30. deg find R", "35 m" },
  { "projectile v0 = 20. m/s theta = 30. deg find H", "5.1 m" },
  { "projectile v0 = 20. m/s theta = 30. deg find t", "2.0 s" },
  { "projectile horizontally v0 = 10. m/s h = 20. m find t", "2.0 s" },
  { "projectile horizontally v0 = 10. m/s h = 20. m find R", "20. m" },
  { "F = 12 N m = 3.0 kg find a", "4.0 m/s^2" },
  { "F = 12 N a = 3.0 m/s^2 find m", "4.0 kg" },
  { "m = 3.0 kg a = 4.0 m/s^2 find F", "12 N" },
  { "m = 70. kg weight", "690 N" },
  { "F = 20. N m = 5.0 kg mu = 0.20 find a", "2.0 m/s^2" },
  { "mu = 0.30 N = 50. N find f", "15 N" },
  { "incline theta = 30. deg m = 5.0 kg find N", "42 N" },
  { "incline theta = 30. deg m = 5.0 kg find Fp", "25 N" },
  { "incline theta = 30. deg find a", "4.9 m/s^2" },
  { "incline theta = 30. deg mu = 0.20 find a", "3.2 m/s^2" },
  { "incline theta = 20. deg mu = 0.90 find a", "0.0 m/s^2" },
  { "m = 2.0 kg v = 3.0 m/s find KE", "9.0 J" },
  { "m = 2.0 kg h = 5.0 m find PE", "98 J" },
  { "m = 2.0 kg h = 5.0 m find v", "9.9 m/s" },
  { "F = 10. N d = 3.0 m theta = 60. deg find W", "15 J" },
  { "F = 10. N d = 3.0 m find W", "30. J" },
  { "W = 6.0e2 J t = 20. s find P", "30. W" },
  { "k = 200. N/m x = 0.10 m find PEs", "1.0 J" },
  { "V = 12 V R = 4.0 ohm find I", "3.0 A" },
  { "P = 60. W V = 12 V find I", "5.0 A" },
  { "I = 2.0 A R = 5.0 ohm find P", "20. W" },
  { "V = 5.0 V I = 20. mA find R", "250 ohm" },
  { "V = 9.0 V R = 3.0 kohm find I", "0.0030 A" },
  { "R1 = 4.0 ohm R2 = 6.0 ohm series", "10. ohm" },
  { "R1 = 4.0 ohm R2 = 6.0 ohm parallel", "2.4 ohm" },
  { "R1 = 10. ohm R2 = 20. ohm R3 = 30. ohm parallel", "5.5 ohm" },
  { "light f = 5.0e14 Hz find lambda", "6.0 * 10^-7 m" },
  { "wave f = 440 Hz lambda = 0.78 m find v", "340 m/s" },
  { "wave f = 50. Hz find T", "0.020 s" },
  { "sound f = 256 Hz find lambda", "1.34 m" },
  { "wave lambda = 500. nm v = 3.00e8 m/s find f", "6.00 * 10^14 Hz" },
  { "snell n1 = 1.00 n2 = 1.50 theta1 = 30. deg find theta2", "19\194\176" },
  { "snell n1 = 1.50 n2 = 1.00 theta1 = 50. deg find theta2", "Total internal reflection" },
  { "snell n1 = 1.50 n2 = 1.00", "41.8\194\176" },
  { "snell n1 = 1.00 theta1 = 30. deg theta2 = 19.5 deg find n2", "1.5" },
  { "lens f = 10. cm do = 30. cm", "0.15 m" },
  { "lens f = 10. cm di = 15 cm find do", "0.30 m" },
  { "mirror f = 10. cm do = 5.0 cm find di", "-0.10 m" },
  { "m = 5.0 kg v = 3.0 m/s find p", "15 kg*m/s" },
  { "F = 10. N t = 2.0 s find J", "20. N*s" },
  { "momentum F = 10. N t = 2.0 s m = 5.0 kg v0 = 0 find v", "4.0 m/s" },
  { "collision m1 = 2.0 kg v1 = 3.0 m/s m2 = 1.0 kg stick", "2.0 m/s" },
  { "collision m1 = 2.0 kg v1 = 3.0 m/s m2 = 1.0 kg v2 = -1.0 m/s stick", "1.7 m/s" },
  { "water m = 250. g T1 = 20. C T2 = 80. C find Q", "63000 J" },
  { "water m = 250. g T1 = 68 F T2 = 176 F find Q", "63000 J" },
  { "melting m = 50. g", "17000 J" },
  { "boiling m = 10. g", "23000 J" },
  { "Q = 5.0e3 J m = 0.10 kg dT = 12 C find c", "4200 J/(kg*K)" },
}
for _, c in ipairs(fixed) do
  local r, _, e = run(c[1])
  ok(r and ans(r) == c[2], c[1] .. " -> " .. (r and ans(r) or ("no result: " .. tostring(e and (e.list and "pick list" or e) or ""))) .. " (want " .. c[2] .. ")")
end

-- variants and extra steps
local function variants(t) local r = run(t); local o = {}; for _, v in ipairs(r and r.variants or {}) do o[#o + 1] = v.answer end; return table.concat(o, " | ") end
ok(variants("collision m1 = 2.0 kg v1 = 3.0 m/s m2 = 1.0 kg v2 = 0 m/s elastic") == "1.0 m/s | 4.0 m/s", "elastic gives both speeds")
ok(variants("R1 = 4.0 ohm R2 = 6.0 ohm series V = 12 V") == "10. ohm | I = 1.2 A; V1 = 4.8 V; V2 = 7.2 V", "series current and voltages")
ok(variants("R1 = 4.0 ohm R2 = 6.0 ohm parallel V = 12 V") == "2.4 ohm | I1 = 3.0 A; I2 = 2.0 A; I = 5.0 A", "parallel currents")
ok(variants("V = 12 V R = 4.0 ohm") == "3.0 A | 36 W", "ohm gives I and P")
ok(variants("projectile v0 = 20. m/s theta = 30. deg") == "2.0 s | 35 m | 5.1 m", "projectile gives t, R, H")
local function steps(t, want)
  local r = run(t)
  local s = {}
  for _, v in ipairs(r and r.variants or {}) do for _, st in ipairs(v.steps) do s[#s + 1] = st[1] .. " " .. st[2] end end
  return table.concat(s, "\n"):find(want, 1, true) ~= nil
end
ok(steps("kinematics v0 = 90. km/h d = 100 m a = -2.0 m/s^2 find t", "v0 = 90. km/h = 25 m/s"), "km/h change step")
ok(steps("m = 250 g a = 2.0 m/s^2 find F", "m = 250 g = 0.25 kg"), "g change step")
ok(steps("lens f = 10. cm do = 30. cm", "real, inverted, reduced"), "lens real inverted reduced")
ok(steps("mirror f = 10. cm do = 5.0 cm find di", "virtual, upright, enlarged"), "lens virtual upright enlarged")
ok(steps("snell n1 = 1.50 n2 = 1.00 theta1 = 50. deg find theta2", "tc = asin(n2/n1) = 41.81"), "critical angle step")
ok(steps("water m = 250. g T1 = 68 F T2 = 176 F find Q", "T1 = 68 F = 20 C"), "F to C step")
ok(steps("collision m1 = 2.0 kg v1 = 3.0 m/s m2 = 1.0 kg stick", "Check: momentum before = after 6 = 6"), "momentum check")
for _, t in ipairs({ "kinematics v0 = 0 m/s a = 9.8 m/s^2 t = 3.0 s find d", "F = 20. N m = 5.0 kg mu = 0.20 find a", "incline theta = 30. deg mu = 0.20 find a" }) do
  local r = run(t)
  ok(r and #r.variants[1].steps >= 4 and r.variants[1].steps[#r.variants[1].steps].key, t .. " ends with a key rounded step")
end

-- errors
for _, t in ipairs({ "kinematics v0 = 0 m/s t = 3.0 s find d", "F = 12 kg m = 3.0 kg find a", "R1 = 4 ohm R2 = 6 kg series", "snell n1 = 1.00 n2 = 1.50 theta1 = 30. deg find n1" }) do
  local r, _, e = run(t, ({ "kinematics", "forces", "resistors", "snell" })[({ ["kinematics v0"] = 1 })[t:sub(1, 13)] or (t:find("^F") and 2) or (t:find("^R1") and 3) or 4])
  ok(not r, "refused: " .. t)
end

-- math inputs must not be taken, and physics inputs must be
for _, t in ipairs({ "v=5", "F=ma", "d=rt", "P=2l+2w", "2x+5=17", "solve for h: A=1/2bh", "distance 150 rate 60", "x^2+2x=3", "y=2x+1", "d = 150 t = 3",
  "v = 20 find t", "F = 12 find m", "A = 1/2bh", "V=lwh", "h = 5 find A", "t = 4 d = 20", "R = 5 find P" }) do
  local ch = C.choose(I.read(t))
  local id = ch.auto and ch.auto.id
  ok(not (id and IDS[id]), t .. " not taken by physics (" .. tostring(id) .. ")")
  for _, s in ipairs(ch.list or {}) do ok(not IDS[s.id], t .. " not in the pick list (" .. s.id .. ")") end
end
for _, c in ipairs({ { "2x+5=17", "x = 6" }, { "distance 150 rate 60", nil } }) do
  local r = run(c[1])
  ok(r, c[1] .. " still solved by math")
  if c[2] and r then ok(ans(r) == c[2], c[1] .. " still " .. c[2]) end
end
for _, c in ipairs({ { "F = 12 N m = 3.0 kg find a", "forces" }, { "V = 12 V R = 4.0 ohm find I", "circuits" }, { "m = 2.0 kg v = 3.0 m/s find KE", "energy" }, { "m = 5.0 kg v = 3.0 m/s find p", "momentum" },
  { "R1 = 4 ohm R2 = 6 ohm series", "resistors" }, { "kinematics v0 = 0 a = 9.8 t = 3 find d", "kinematics" }, { "lens f = 10 cm do = 30 cm", "lens" } }) do
  local ch = C.choose(I.read(c[1]))
  ok(ch.auto and ch.auto.id == c[2], c[1] .. " goes to " .. c[2] .. " (" .. tostring(ch.auto and ch.auto.id) .. ")")
end
local pl = C.choose(I.read("m = 2.0 kg v = 3.0 m/s"))
ok(pl.list and #pl.list == 2, "m and v alone: pick list of energy and momentum")

-- random self-checks: solve every letter, compare with the formulas
local function num(a)
  local m = a:match("^([%-%d%.]+ %* 10%^%-?%d+)") or a:match("^[%-%d%.]+")
  return m and X.num(m)
end
local function f5(v) return string.format("%.5f", v) end
local function near(a, b, tol) return a and math.abs(a - b) <= (tol or 1.5e-3) * math.max(math.abs(b), 1e-9) end
local function rnd(a, b) return a + math.random() * (b - a) end
math.randomseed(2026)

-- kinematics: any 3 of v0, v, a, d, t give the other 2; put the answers back into all four formulas
local names = { "v0", "v", "a", "d", "t" }
local units = { v0 = "m/s", v = "m/s", a = "m/s^2", d = "m", t = "s" }
local triples = {}
for i = 1, 5 do for j = i + 1, 5 do for k = j + 1, 5 do triples[#triples + 1] = { names[i], names[j], names[k] } end end end
for rep = 1, 12 do
  for _, tr in ipairs(triples) do
    local v0, a, t = rnd(10, 30), rnd(1, 3), rnd(2, 6)
    local tv = { v0 = v0, a = a, t = t, v = v0 + a * t, d = v0 * t + a * t * t / 2 }
    local text, given = "kinematics", {}
    for _, n in ipairs(tr) do text = text .. " " .. n .. " = " .. f5(tv[n]) .. " " .. units[n]; given[n] = true end
    for _, n in ipairs(names) do
      if not given[n] then
        local r, _, e = run(text .. " find " .. n)
        local x = r and num(ans(r))
        ok(near(x, tv[n]), text .. " find " .. n .. " = " .. tostring(r and ans(r) or e) .. " (want " .. tv[n] .. ")")
      end
    end
  end
end
-- one run without find gives the two unknowns
do
  local r = run("kinematics v0 = 12.000 m/s a = 2.0000 m/s^2 t = 3.0000 s")
  ok(r and #r.variants == 2 and num(r.variants[1].answer) == 18 and num(r.variants[2].answer) == 45, "kinematics without find gives v and d")
end

-- circuits and energy and waves and momentum and thermal: one formula, every letter
local function every(formula, vars, units2, lo, hi, extra)
  for _ = 1, 25 do
    local tv = formula(function() return rnd(lo or 1.5, hi or 40) end)
    for _, n in ipairs(vars) do
      local text = ""
      for _, m in ipairs(extra or {}) do text = text .. m .. " = " .. f5(tv[m]) .. " " .. units2[m] .. " " end
      for _, m in ipairs(vars) do if m ~= n then text = text .. m .. " = " .. f5(tv[m]) .. " " .. units2[m] .. " " end end
      local r, _, e = run(text .. "find " .. n)
      local x = r and num(ans(r))
      ok(near(x, tv[n]), text .. "find " .. n .. " = " .. tostring(r and ans(r) or e) .. " (want " .. tv[n] .. ")")
    end
  end
end
every(function(g) local V, R = g(), g(); return { V = V, R = R, I = V / R } end, { "V", "I", "R" }, { V = "V", I = "A", R = "ohm" })
every(function(g) local I, R = g(), g(); return { I = I, R = R, P = I * I * R } end, { "P", "I", "R" }, { P = "W", I = "A", R = "ohm" })
every(function(g) local V, R = g(), g(); return { V = V, R = R, P = V * V / R } end, { "P", "V", "R" }, { P = "W", V = "V", R = "ohm" })
every(function(g) local m, a = g(), g(); return { F = m * a, m = m, a = a } end, { "F", "m", "a" }, { F = "N", m = "kg", a = "m/s^2" })
every(function(g) local m, v = g(), g(); return { KE = m * v * v / 2, m = m, v = v } end, { "KE", "m", "v" }, { KE = "J", m = "kg", v = "m/s" })
every(function(g) local m, h = g(), g(); return { PE = m * 9.8 * h, m = m, h = h } end, { "PE", "m", "h" }, { PE = "J", m = "kg", h = "m" })
every(function(g) local k, x = g(), g(); return { PEs = k * x * x / 2, k = k, x = x } end, { "PEs", "k", "x" }, { PEs = "J", k = "N/m", x = "m" })
every(function(g) local F, d = g(), g(); local th = rnd(10, 70); return { W = F * d * math.cos(th * math.pi / 180), F = F, d = d, theta = th } end, { "W", "F", "d" },
  { W = "J", F = "N", d = "m", theta = "deg" }, 1.5, 40, { "theta" })
every(function(g) local W, t = g(), g(); return { P = W / t, W = W, t = t } end, { "P", "W", "t" }, { P = "W", W = "J", t = "s" })
every(function(g) local f, l = g(), g(); return { v = f * l, f = f, lambda = l } end, { "v", "f", "lambda" }, { v = "m/s", f = "Hz", lambda = "m" })
every(function(g) local m, v = g(), g(); return { p = m * v, m = m, v = v } end, { "p", "m", "v" }, { p = "kg*m/s", m = "kg", v = "m/s" })
every(function(g) local F, t = g(), g(); return { J = F * t, F = F, t = t } end, { "J", "F", "t" }, { J = "N*s", F = "N", t = "s" })
every(function(g) local m, c, d = g(), g(), g(); return { Q = m * c * d, m = m, c = c, dT = d } end, { "Q", "m", "c", "dT" }, { Q = "J", m = "kg", c = "J/(kg*K)", dT = "C" })
every(function(g) local m, L = g(), g(); return { Q = m * L, m = m, L = L } end, { "Q", "m", "L" }, { Q = "J", m = "kg", L = "J/kg" })
-- lens: 1/f = 1/do + 1/di
for _ = 1, 40 do
  local d0, di = rnd(5, 60), rnd(5, 60)
  local f = 1 / (1 / d0 + 1 / di)
  local tv = { f = f, ["do"] = d0, di = di }
  for _, n in ipairs({ "f", "do", "di" }) do
    local text = "lens"
    for _, m in ipairs({ "f", "do", "di" }) do if m ~= n then text = text .. " " .. m .. " = " .. f5(tv[m]) .. " cm" end end
    local r, _, e = run(text .. " find " .. n)
    local x = r and num(ans(r))
    ok(near(x, tv[n] / 100), text .. " find " .. n .. " = " .. tostring(r and ans(r) or e) .. " (want " .. tv[n] / 100 .. ")")
  end
end
-- Snell: every letter, no total reflection
for _ = 1, 40 do
  local n1, t1 = rnd(1, 1.6), rnd(10, 60)
  local s2 = n1 * math.sin(t1 * math.pi / 180) / 1.8
  local tv = { n1 = n1, n2 = 1.8, theta1 = t1, theta2 = math.asin(s2) * 180 / math.pi }
  for _, n in ipairs({ "n1", "n2", "theta1", "theta2" }) do
    local text = "snell"
    for _, m in ipairs({ "n1", "n2", "theta1", "theta2" }) do if m ~= n then text = text .. " " .. m .. " = " .. f5(tv[m]) .. (m:find("theta") and " deg" or "") end end
    local r, _, e = run(text .. " find " .. n)
    local x = r and num(ans(r))
    ok(near(x, tv[n]), text .. " find " .. n .. " = " .. tostring(r and ans(r) or e) .. " (want " .. tv[n] .. ")")
  end
end
-- projectile against the direct formulas
for _ = 1, 40 do
  local v0, th, h0 = rnd(5, 40), rnd(10, 80), rnd(0, 30)
  local vx, vy = v0 * math.cos(th * math.pi / 180), v0 * math.sin(th * math.pi / 180)
  local t = (vy + math.sqrt(vy * vy + 2 * 9.8 * h0)) / 9.8
  local text = "projectile v0 = " .. f5(v0) .. " m/s theta = " .. f5(th) .. " deg h = " .. f5(h0) .. " m"
  for _, c in ipairs({ { "t", t }, { "R", vx * t }, { "H", h0 + vy * vy / 19.6 } }) do
    local r, _, e = run(text .. " find " .. c[1])
    ok(near(r and num(ans(r)), c[2]), text .. " find " .. c[1] .. " = " .. tostring(r and ans(r) or e) .. " (want " .. c[2] .. ")")
  end
end
-- incline against the direct formulas
for _ = 1, 30 do
  local th, m, mu = rnd(20, 70), rnd(1, 20), rnd(0, 0.3)
  local r = th * math.pi / 180
  local text = "incline theta = " .. f5(th) .. " deg m = " .. f5(m) .. " kg mu = " .. f5(mu)
  for _, c in ipairs({ { "N", m * 9.8 * math.cos(r) }, { "Fp", m * 9.8 * math.sin(r) }, { "a", 9.8 * (math.sin(r) - mu * math.cos(r)) } }) do
    local res, _, e = run(text .. " find " .. c[1])
    ok(near(res and num(ans(res)), c[2]), text .. " find " .. c[1] .. " = " .. tostring(res and ans(res) or e) .. " (want " .. c[2] .. ")")
  end
end
-- friction on a flat surface: a = (F - mu m g)/m
for _ = 1, 30 do
  local F, m, mu = rnd(30, 80), rnd(1, 5), rnd(0.05, 0.4)
  local res = run("F = " .. f5(F) .. " N m = " .. f5(m) .. " kg mu = " .. f5(mu) .. " find a")
  ok(near(res and num(ans(res)), (F - mu * m * 9.8) / m), "friction a for F=" .. F .. " m=" .. m .. " mu=" .. mu)
end
-- collisions: conservation holds in the answers
for _ = 1, 40 do
  local m1, m2, v1, v2 = rnd(1, 9), rnd(1, 9), rnd(1, 9), rnd(-6, -0.5)
  local base = "collision m1 = " .. f5(m1) .. " kg v1 = " .. f5(v1) .. " m/s m2 = " .. f5(m2) .. " kg v2 = " .. f5(v2) .. " m/s"
  local r = run(base .. " stick")
  ok(near(r and num(ans(r)), (m1 * v1 + m2 * v2) / (m1 + m2)), base .. " stick")
  local e = run(base .. " elastic")
  local u1, u2 = e and num(e.variants[1].answer), e and num(e.variants[2].answer)
  ok(u1 and u2 and near(m1 * u1 + m2 * u2, m1 * v1 + m2 * v2, 4e-3) and near(m1 * u1 ^ 2 + m2 * u2 ^ 2, m1 * v1 ^ 2 + m2 * v2 ^ 2, 4e-3), base .. " elastic conserves p and KE")
end
-- resistors against the direct sums
for _ = 1, 40 do
  local n = math.random(2, 4)
  local rs, text, s, p = {}, "", 0, 0
  for i = 1, n do rs[i] = rnd(2, 90); text = text .. "R" .. i .. " = " .. f5(rs[i]) .. " ohm "; s = s + rs[i]; p = p + 1 / rs[i] end
  local a = run(text .. "series")
  local b = run(text .. "parallel")
  ok(near(a and num(ans(a)), s), text .. "series")
  ok(near(b and num(ans(b)), 1 / p), text .. "parallel")
end
-- unit changes inside a formula
for _ = 1, 30 do
  local m, a = rnd(100, 900), rnd(1, 9)
  local r = run("m = " .. f5(m) .. " g a = " .. f5(a) .. " m/s^2 find F")
  ok(near(r and num(ans(r)), m / 1000 * a), "g to kg: F for m=" .. m .. " g")
  local v, t = rnd(10, 120), rnd(2, 9)
  local r2 = run("kinematics v0 = 0 km/h v = " .. f5(v) .. " km/h t = " .. f5(t) .. " s find a")
  ok(near(r2 and num(ans(r2)), v / 3.6 / t), "km/h to m/s: a for v=" .. v)
  local f, d0 = rnd(5, 20), rnd(21, 80)
  local r3 = run("lens f = " .. f5(f) .. " cm do = " .. f5(d0) .. " cm find di")
  ok(near(r3 and num(ans(r3)), 1 / (1 / f - 1 / d0) / 100), "cm to m: lens f=" .. f)
  local T1, T2 = rnd(0, 30), rnd(40, 90)
  local r4 = run("water m = 100.00 g T1 = " .. f5(T1) .. " C T2 = " .. f5(T2) .. " C find Q")
  ok(near(r4 and num(ans(r4)), 0.1 * 4184 * (T2 - T1)), "water Q, C range")
end
