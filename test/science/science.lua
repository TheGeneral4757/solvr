-- Tests for src/sci.lua and src/solvers/science.lua. h = { ok, run, ans, stepsHold, C, I, X, CD }
local h = ...
local ok, run, ans, X = h.ok, h.run, h.ans, h.X

-- sig fig counting
for _, c in ipairs({ { "0.004050", 4 }, { "100", 1 }, { "100.", 3 }, { "3.0x10^8", 2 }, { "6.02e23", 3 }, { "1.60*10^-19", 3 },
  { "2500", 2 }, { "12.30", 4 }, { "7", 1 }, { "0.0", 1 }, { "1005", 4 }, { "-0.20", 2 } }) do
  ok(X.sigfigs(c[1]) == c[2], "sigfigs " .. c[1] .. " = " .. tostring(X.sigfigs(c[1])) .. " (want " .. c[2] .. ")")
end
for _, c in ipairs({ { 1234, 2, "1200" }, { 120, 3, "120." }, { 100, 1, "100" }, { 1000, 2, "1.0 * 10^3" }, { 0.000456, 2, "4.6 * 10^-4" },
  { 3.14159, 3, "3.14" }, { 299792458, 3, "3.00 * 10^8" }, { 12, 3, "12.0" }, { 0.5, 1, "0.5" }, { 9.96, 2, "10." } }) do
  ok(X.round(c[1], c[2]) == c[3], "round " .. c[1] .. " to " .. c[2] .. " = " .. X.round(c[1], c[2]) .. " (want " .. c[3] .. ")")
end
-- round-trip: rounding to n sig figs gives a number with n sig figs
math.randomseed(77)
for _ = 1, 2000 do
  local n = math.random(1, 6)
  local v = (math.random() * 9 + 1) * 10 ^ math.random(-8, 9) * (math.random(2) == 1 and -1 or 1)
  local r = X.round(v, n)
  ok(X.sigfigs(r) == n, "round " .. v .. " to " .. n .. " gives " .. r .. " with " .. X.sigfigs(r))
  local back = X.num(r)
  ok(back and math.abs(back - v) <= 0.5 * 10 ^ (math.floor(math.log10(math.abs(v))) - n + 1) * 1.0001 + 1e-300, "round value " .. v .. " -> " .. r)
end

-- units
local function near(a, b) return a and math.abs(a - b) <= 1e-9 * math.max(1, math.abs(b)) end
for _, c in ipairs({ { 5, "km", "m", 5000 }, { 25, "C", "F", 77 }, { 0, "C", "K", 273.15 }, { 212, "F", "C", 100 }, { 1, "atm", "kPa", 101.325 },
  { 1, "atm", "mmHg", 760.0 }, { 3, "g/mL", "kg/L", 3 }, { 1, "m^3", "L", 1000 }, { 60, "mi/h", "m/s", 26.8224 }, { 1, "kWh", "J", 3.6e6 },
  { 1, "cal", "J", 4.184 }, { 9.8, "m/s^2", "ft/s^2", 32.152230971 }, { 2, "M", "mol/L", 2 }, { 1, "L*atm", "J", 101.325 } }) do
  local v = X.convert(c[1], c[2], c[3])
  ok(near(v, c[4]) or (c[3] == "mmHg" and math.abs(v - 760) < 0.01), "convert " .. c[1] .. " " .. c[2] .. " to " .. c[3] .. " = " .. tostring(v))
end
ok(X.convert(2, "m", "s") == nil, "m to s refused")
ok(X.unit("furlong") == nil, "unknown unit")
local a = X.assigns("P = 2.0 atm, V=3.50 L T = 25 C v0 = 4 m/s")
ok(a.P and a.P.v == 2 and a.P.ut == "atm" and a.V.v == 3.5 and a.V.sf == 3 and a.T.ut == "C" and a.v0.ut == "m/s", "assigns")
local q = X.quantities("6.02x10^23 atoms in 3.0 g of H2O")
ok(#q == 2 and q[1].v == 6.02e23 and q[1].sf == 3 and q[2].ut == "g", "quantities skip H2O")

-- solvers
local fixed = {
  { "sig figs 0.004050", "0.004050 has 4 sig figs" },
  { "how many sig figs in 100", "100 has 1 sig fig" },
  { "sig figs 2.5 * 3.42", "8.6" },
  { "sig figs 12.1 + 3.456", "15.6" },
  { "sig figs 1200 + 34.5", "1200" }, { "sig figs 1200. + 34.5", "1235" }, { "sig figs 12.11 - 3.2", "8.9" },
  { "sig figs 3.4567 round 2", "3.5" },
  { "round 0.0045678 to 3 sig figs", "0.00457" },
  { "sig figs 6.02x10^23 / 2.0", "3.0 * 10^23" },
  { "sci 0.000520", "5.20 * 10^-4" },
  { "sci 45000", "4.5 * 10^4" },
  { "standard 4.5x10^4", "45000" },
  { "standard 3.2x10^-3", "0.0032" },
  { "5.0 km to m", "5.0 * 10^3 m" }, { "5.000 km to m", "5000. m" },
  { "5.0 km to cm", "5.0 * 10^5 cm" },
  { "25 C to F", "77 F" },
  { "300. K to C", "26.9 C" },
  { "60. mi/h to m/s", "27 m/s" },
  { "2.50 atm to kPa", "253 kPa" },
  { "1.00 L to mL", "1.00 * 10^3 mL" },
}
for _, c in ipairs(fixed) do
  local r, _, e = run(c[1])
  ok(r and ans(r) == c[2], c[1] .. " -> " .. (r and ans(r) or ("no result: " .. tostring(e and (e.list and "pick list" or e) or ""))) .. " (want " .. c[2] .. ")")
end
-- mixing + and x is refused
ok(not pcall(h.C.byId("sigfig").solve, h.I.read("sig figs 2.5 * 3 + 1")), "sigfig mixed refused")
-- math inputs stay with math solvers
for _, t in ipairs({ "2x+5=17", "standard form y=2/3x+1", "x^2+2x=3" }) do
  local ch = h.C.choose(h.I.read(t))
  local id = ch.auto and ch.auto.id or (ch.list and ch.list[1].id)
  ok(id ~= "sigfig" and id ~= "scinot" and id ~= "convert", t .. " not taken by science (" .. tostring(id) .. ")")
end
-- random: conversion there and back
for _ = 1, 300 do
  local pairs_ = { { "km", "m" }, { "g", "kg" }, { "mL", "L" }, { "atm", "kPa" }, { "C", "K" }, { "F", "C" }, { "ft", "m" }, { "J", "cal" } }
  local p = pairs_[math.random(#pairs_)]
  local v = math.random(1, 999) / 10
  local w = X.convert(v, p[1], p[2])
  ok(near(X.convert(w, p[2], p[1]), v), "round trip " .. v .. " " .. p[1])
end
