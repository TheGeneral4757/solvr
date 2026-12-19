-- Word problems: consecutive integers, distance = rate * time, mixtures, percents, simple interest.
-- These read numbers and key words from the typed text (or the guided form).
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local G = "Word problems"

local function nums(raw)
  local out = {}
  local s = raw:gsub("\226\136\146", "-")
  for n in s:gmatch("%-?%d+%.?%d*/?%d*") do
    local ok, v = pcall(F.parse, n)
    if ok and v then out[#out + 1] = v end
  end
  return out
end
local function low(ctx) return " " .. ctx.raw:lower() .. " " end
local function has(ctx, ...)
  local s = low(ctx)
  for _, w in ipairs({ ... }) do if s:find(w) then return true end end
  return false
end
local function t(x) return tostring(x) end
local function dec(x) local v = F.num(x); return F.isInt(x) and t(x) or F.round(v) end

C.add {
  id = "consecutive", verbs = { "Solve", "Find" }, group = G, name = "Consecutive integers", example = "consecutive odd 3 sum 72",
  form = { fields = { { k = "kind", label = "Kind", kind = "choice", options = { "integers", "even", "odd" } }, { k = "n", label = "How many", kind = "num" }, { k = "s", label = "Sum", kind = "num" } },
    build = function(v) return "consecutive " .. ({ "", "even ", "odd " })[v.kind] .. v.n .. " sum " .. v.s end },
  formula = { "Integers: n, n + 1, n + 2, ...", "Even or odd: n, n + 2, n + 4, ..." },
  teach = { spot = "Numbers in a row (consecutive) that add up to something.",
    plan = { "Let n be the first number.", "Next ones: n + 1, n + 2 (or n + 2, n + 4 for even/odd).", "Add them, set equal to the total, solve for n.", "List all the numbers." },
    warn = { "Odd numbers still go up by 2: n, n + 2, n + 4." } },
  detect = function(ctx) if has(ctx, "consecutive") and #nums(ctx.raw) >= 1 then return 130 end end,
  solve = function(ctx)
    local ns = nums(ctx.raw)
    local count = #ns >= 2 and ns[1].n or 3
    local sum = ns[#ns]
    local step = (has(ctx, "even", "odd")) and 2 or 1
    local kind = has(ctx, "even") and "even" or (has(ctx, "odd") and "odd" or "")
    if count < 2 or count > 10 then error("how many numbers? (2 to 10)", 0) end
    local st = C.steps()
    local names = {}
    for i = 0, count - 1 do names[#names + 1] = i == 0 and "n" or ("(n + " .. i * step .. ")") end
    C.step(st, "Let n = the first number", table.concat(names, ", "):gsub("[()]", ""), "Each " .. (step == 2 and kind .. " number" or "number") .. " is " .. step .. " more than the one before.")
    local total = count * (count - 1) / 2 * step
    C.step(st, "Add them up", table.concat(names, " + ") .. " = " .. t(sum), "Their sum is " .. t(sum) .. ".")
    C.step(st, "Combine like terms", count .. "n + " .. total .. " = " .. t(sum))
    C.step(st, "Subtract " .. total, count .. "n = " .. t(sum - total)).change = "-" .. total
    local n = (sum - total) / count
    C.step(st, "Divide by " .. count, "n = " .. t(n)).change = "/" .. count
    if not F.isInt(n) or (step == 2 and ((kind == "even") ~= (n.n % 2 == 0))) then
      C.step(st, "Doesn't work", "no " .. (kind ~= "" and kind .. " " or "") .. "integers add to " .. t(sum), "n has to be a whole " .. (kind ~= "" and kind .. " " or "") .. "number.").check = "bad"
      return C.one("Consecutive integers", nil, "No solution", st)
    end
    local list = {}
    for i = 0, count - 1 do list[#list + 1] = t(n + i * step) end
    C.step(st, "List them", table.concat(list, ", ")).key = true
    return C.one("Consecutive integers", nil, table.concat(list, ", "), st)
  end,
}

-- d, r, t from "d=150 r=60" or "distance 150 rate 60" (one missing).
local function drt(ctx)
  local s = low(ctx):gsub("speed", "rate")
  local vals = {}
  for k, n in s:gmatch("([drt])%s*=%s*(%-?[%d%./]+)") do vals[k] = F.parse(n) end
  for w, n in s:gmatch("(%a+)%s*=?%s*(%-?[%d%./]+)") do
    local k = ({ distance = "d", rate = "r", time = "t", hours = "t" })[w]
    if k and not vals[k] then vals[k] = F.parse(n) end
  end
  local c = 0
  for _ in pairs(vals) do c = c + 1 end
  if c == 2 then return vals end
end

C.add {
  id = "drt", verbs = { "Solve", "Find" }, group = G, name = "Distance = rate * time", example = "distance 150 rate 60",
  form = { fields = { { k = "f", label = "Find", kind = "choice", options = { "distance", "rate", "time" } }, { k = "a", label = "First known", kind = "num" }, { k = "b", label = "Second known", kind = "num", note = "Known values in order: distance, rate, time (skip the one you're finding)." } },
    build = function(v)
      local names = { "distance", "rate", "time" }
      local known = {}
      for i = 1, 3 do if i ~= v.f then known[#known + 1] = names[i] end end
      return known[1] .. " " .. v.a .. " " .. known[2] .. " " .. v.b
    end },
  formula = { "d = r * t", "r = d / t", "t = d / r" },
  teach = { spot = "Speed, distance and time: two are given, find the third.",
    plan = { "Write d = r * t.", "Put in the two numbers you know.", "Solve for the missing one." },
    warn = { "Units must match: miles per hour with hours, not minutes." } },
  detect = function(ctx)
    if drt(ctx) and has(ctx, "distance", "rate", "speed", "time", " d%s*=", " r%s*=", " t%s*=", "drt") then return 130 end
  end,
  solve = function(ctx)
    local v = drt(ctx)
    local st = C.steps()
    C.step(st, "Formula", "d = r * t", "Distance equals rate (speed) times time.")
    local ans
    if not v.d then
      local d = v.r * v.t
      C.step(st, "Substitute", "d = " .. t(v.r) .. " * " .. t(v.t))
      C.step(st, "Multiply", "d = " .. dec(d)).key = true
      ans = "d = " .. dec(d)
    elseif not v.r then
      C.step(st, "Substitute", t(v.d) .. " = r * " .. t(v.t))
      local r = v.d / v.t
      C.step(st, "Divide by " .. t(v.t), "r = " .. dec(r), "r is multiplied by " .. t(v.t) .. ", so divide.").change = "/" .. t(v.t)
      st[#st].key = true
      ans = "r = " .. dec(r)
    else
      C.step(st, "Substitute", t(v.d) .. " = " .. t(v.r) .. " * t")
      local tm = v.d / v.r
      C.step(st, "Divide by " .. t(v.r), "t = " .. dec(tm), "t is multiplied by " .. t(v.r) .. ", so divide.").change = "/" .. t(v.r)
      st[#st].key = true
      ans = "t = " .. dec(tm)
    end
    return C.one("Distance, rate, time", nil, ans, st)
  end,
}

C.add {
  id = "mixture", verbs = { "Solve", "Find" }, group = G, name = "Mixture", example = "mixture 10 at 50% with 20% to make 30%",
  form = { fields = { { k = "a", label = "Amount you have", kind = "num" }, { k = "p1", label = "Its %", kind = "num" }, { k = "p2", label = "Adding %", kind = "num" }, { k = "p3", label = "Want %", kind = "num" } },
    build = function(v) return "mixture " .. v.a .. " at " .. v.p1 .. "% with " .. v.p2 .. "% to make " .. v.p3 .. "%" end },
  formula = { "amount * percent + amount * percent = total * percent" },
  teach = { spot = "Two solutions (or mixes) with different percents combined into one.",
    plan = { "Let x = the amount you're adding.", "Pure part from each: amount * percent (as a decimal).", "Pure parts add up: a*p1 + x*p2 = (a + x)*p3.", "Solve for x." },
    warn = { "The total amount is a + x, not just a." } },
  detect = function(ctx) if has(ctx, "mix") and #nums(ctx.raw) == 4 then return 130 end end,
  solve = function(ctx)
    local n = nums(ctx.raw)
    local a, p1, p2, p3 = n[1], n[2] / 100, n[3] / 100, n[4] / 100
    local st = C.steps()
    C.step(st, "Let x = amount added", "x", "That's what we're finding.")
    C.step(st, "Pure parts add up", dec(p1) .. "(" .. t(a) .. ") + " .. dec(p2) .. "x = " .. dec(p3) .. "(" .. t(a) .. " + x)", "Change each percent to a decimal (divide by 100).")
    if F.num(p3) == F.num(p2) then error("the adding % can't equal the wanted %", 0) end
    local L = P.add(P.const(p1 * a), P.scale(P.var("x"), p2))
    local R = P.add(P.const(p3 * a), P.scale(P.var("x"), p3))
    C.step(st, "Distribute", fmt.eq(L, R))
    local _, R2 = C.isolate(L, R, "x", st)
    local x = P.constVal(R2)
    st[#st].key = true
    if F.neg(x) then C.step(st, "Negative amount", "not possible", "The wanted % has to be between the other two.").check = "bad" end
    return C.one("Mixture", nil, "x = " .. dec(x) .. " (amount to add)", st)
  end,
}

C.add {
  id = "percent", verbs = { "Solve", "Find" }, group = G, name = "Percent problems", example = "what is 15% of 80",
  form = { fields = { { k = "k", label = "Type", kind = "choice", options = { "P% of N", "A is what % of B", "A is P% of what", "% change A to B" } }, { k = "a", label = "First number", kind = "num" }, { k = "b", label = "Second number", kind = "num" } },
    build = function(v)
      if v.k == 1 then return v.a .. "% of " .. v.b end
      if v.k == 2 then return v.a .. " is what percent of " .. v.b end
      if v.k == 3 then return v.a .. " is " .. v.b .. "% of what" end
      return "percent change " .. v.a .. " to " .. v.b
    end },
  formula = { "part = percent * whole", "percent = part / whole * 100", "% change = (new - old) / old * 100" },
  teach = { spot = "Find a percent of something, the percent, the whole, or a percent change.",
    plan = { "Write part = percent * whole (percent as a decimal).", "Put in what you know.", "Solve for the missing one." },
    warn = { "15% = 0.15, not 15." } },
  detect = function(ctx)
    local s = low(ctx)
    local n = #nums(ctx.raw)
    if n ~= 2 then return nil end
    if s:find("change") or s:find("increase") or s:find("decrease") then return 130 end
    if s:find("%%") or s:find("percent") then return 130 end
  end,
  solve = function(ctx)
    local s = low(ctx)
    local n = nums(ctx.raw)
    local a, b = n[1], n[2]
    local st = C.steps()
    if s:find("change") or s:find("increase") or s:find("decrease") then
      C.step(st, "Formula", "% change = (new - old)/old * 100", "Compare the change to where you started.")
      C.step(st, "Substitute", "(" .. t(b) .. " - " .. fmt.paren(a) .. ")/" .. fmt.paren(a) .. " * 100", "old = " .. t(a) .. ", new = " .. t(b) .. ".")
      if F.isZero(a) then error("the old value is 0, so percent change is undefined", 0) end
      local pc = (b - a) / a * 100
      C.step(st, "Work it out", dec(pc) .. "%").key = true
      return C.one("Percent change", nil, dec(F.abs(pc)) .. "% " .. (F.neg(pc) and "decrease" or "increase"), st)
    end
    if s:find("what percent") or s:find("what %%") then
      C.step(st, "Formula", "percent = part/whole * 100")
      C.step(st, "Substitute", t(a) .. "/" .. t(b) .. " * 100", "part = " .. t(a) .. ", whole = " .. t(b) .. ".")
      local pc = a / b * 100
      C.step(st, "Work it out", dec(pc) .. "%").key = true
      return C.one("Percent", nil, dec(pc) .. "%", st)
    end
    if s:find("of what") then
      C.step(st, "Formula", "part = percent * whole")
      C.step(st, "Substitute", t(a) .. " = " .. dec(b / 100) .. "w", t(b) .. "% = " .. dec(b / 100) .. " as a decimal.")
      local w = a / (b / 100)
      C.step(st, "Divide by " .. dec(b / 100), "w = " .. dec(w)).key = true
      return C.one("Find the whole", nil, dec(w), st)
    end
    -- P% of N: the number with % is the percent
    local pct, whole = a, b
    if s:find("of%s+%-?[%d%.]+%s*%%") then pct, whole = b, a end
    C.step(st, "Percent to decimal", t(pct) .. "% = " .. dec(pct / 100), "Divide by 100.")
    local part = pct / 100 * whole
    C.step(st, "Multiply", dec(pct / 100) .. " * " .. t(whole) .. " = " .. dec(part), "\"Of\" means multiply.").key = true
    return C.one("Percent of a number", nil, dec(part), st)
  end,
}

C.add {
  id = "interest", verbs = { "Solve", "Find" }, group = G, name = "Simple interest", example = "interest 500 at 4% for 3 years",
  form = { fields = { { k = "p", label = "Principal (start)", kind = "num" }, { k = "r", label = "Rate %", kind = "num" }, { k = "t", label = "Years", kind = "num" } },
    build = function(v) return "interest " .. v.p .. " at " .. v.r .. "% for " .. v.t .. " years" end },
  formula = { "I = P * r * t", "Total A = P + I", "r as a decimal: 4% = 0.04" },
  teach = { spot = "Money that earns interest: principal, rate, time.",
    plan = { "Change the rate to a decimal.", "I = P * r * t.", "Total = P + I." },
    warn = { "Time must be in years: 6 months = 0.5." } },
  detect = function(ctx) if has(ctx, "interest") and #nums(ctx.raw) == 3 then return 130 end end,
  solve = function(ctx)
    local n = nums(ctx.raw)
    local p, r, tm = n[1], n[2] / 100, n[3]
    local st = C.steps()
    C.step(st, "Formula", "I = P * r * t", "Interest = principal * rate * time.")
    C.step(st, "Rate as a decimal", t(n[2]) .. "% = " .. dec(r))
    C.step(st, "Substitute", "I = " .. t(p) .. " * " .. dec(r) .. " * " .. t(tm))
    local I = p * r * tm
    C.step(st, "Interest", "I = " .. dec(I)).key = true
    C.step(st, "Total", "A = " .. t(p) .. " + " .. dec(I) .. " = " .. dec(p + I), "The total is what you started with plus the interest.").key = true
    return C.one("Simple interest", "I = " .. dec(I), "I = " .. dec(I) .. ", total = " .. dec(p + I), st)
  end,
}

return true
