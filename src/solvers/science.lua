-- Shared science tools: sig figs, scientific notation, unit conversion, constants card.
-- Listed in Chem and Physics (and Math where it fits) through `also`.
local C = req("core")
local X = req("sci")
local APPROX = "\226\137\136"

local function words(raw, list)
  local s = " " .. raw:lower() .. " "
  for _, w in ipairs(list) do s = s:gsub(w, " ") end
  return s
end

---------------------------------------------------------------- sig figs
local SFWORDS = { "significant figures?", "significant digits?", "significant", "sig%.? ?figs?", "sigfigs?", "%f[%a]sf%f[%A]",
  "how many", "%f[%a]in%f[%A]", "%f[%a]count%f[%A]", "%f[%a]does%f[%A]", "%f[%a]has%f[%A]", "%f[%a]have%f[%A]", "%?" }

-- "12.1 + 3.456" -> { "12.1", "3.456" }, { "+" } (after X.clean, so 3e-5 stays one number)
local function terms(e)
  e = X.clean(e)
  local nums, ops, cur = {}, {}, ""
  for i = 1, #e do
    local c = e:sub(i, i)
    if c:match("[%+%-%*/]") and cur ~= "" and not cur:match("e$") then
      nums[#nums + 1] = cur; ops[#ops + 1] = c; cur = ""
    else cur = cur .. c end
  end
  nums[#nums + 1] = cur
  for _, n in ipairs(nums) do if not X.num(n) then return nil end end
  return nums, ops
end

local function sfRead(raw)
  local s = words(raw, SFWORDS)
  local e, n = s:match("^%s*round%s+(.-)%s+to%s+(%d+)%s*$")
  if not e then e, n = s:match("^(.-)%s+round%s+(%d+)%s*$") end
  if not e then e, n = s:match("^(.-)%s+to%s+(%d+)%s*$") end
  e = (e or s):gsub("round", ""):gsub("^%s+", ""):gsub("%s+$", "")
  local nums, ops = terms(e)
  if not nums then return nil end
  return { e = e, nums = nums, ops = ops, n = tonumber(n) }
end

local function countSteps(st, t)
  local m = X.clean(t):gsub("^[%+%-]", ""):match("^[^e]*")
  local dot = m:find("%.") ~= nil
  local d = m:gsub("%.", "")
  local lead = #(d:match("^0*"))
  if lead == #d then lead = #d - 1 end
  local body = d:sub(lead + 1)
  local trail = dot and 0 or #(body:match("0*$"))
  if trail == #body then trail = #body - 1 end
  local mid = body:sub(1, #body - trail)
  local nz = #(mid:gsub("0", ""))
  local cz = #mid - nz
  C.step(st, "Nonzero digits count", "nonzero: " .. nz, "Digits 1-9 are always significant.")
  if lead > 0 then C.step(st, "Leading zeros don't count", "leading zeros: " .. lead, "Zeros in front only hold the place of the decimal point.") end
  if cz > 0 then C.step(st, "Zeros in the middle or after the decimal count", "counted zeros: " .. cz,
    dot and "Zeros between digits, or at the end after a decimal point, are measured." or "Zeros between nonzero digits are measured.") end
  if trail > 0 then C.step(st, "Trailing zeros without a decimal point don't count", "trailing zeros: " .. trail, "With no decimal point they only hold place. Write " .. t .. ". to make them count.") end
  if X.clean(t):find("e") then C.step(st, "Only the front part counts", m, "In scientific notation the power of 10 is not counted.") end
  local n = X.sigfigs(t)
  C.step(st, "Total", t .. ": " .. n .. " sig fig" .. (n == 1 and "" or "s")).key = true
  return n
end

C.add {
  id = "sigfig", verbs = { "Find", "Evaluate" }, group = "Chem", also = { "Physics", "Exponents & radicals" }, name = "Sig figs",
  example = "sig figs 0.004050",
  form = { fields = { { k = "a", label = "Number or calculation", kind = "expr", hint = "like 0.00340 or 2.5*3.42" },
    { k = "n", label = "Round to (sig figs)", kind = "num", optional = true, hint = "blank: count, or apply the rule" } },
    build = function(v) return "sig figs " .. v.a .. ((v.n and v.n ~= "") and (" round " .. v.n) or "") end,
    fill = function(ctx) local r = sfRead(ctx.raw); return r and { a = r.e, n = r.n and tostring(r.n) or nil } end },
  formula = { "Nonzero digits count", "Zeros between digits count", "Leading zeros don't count",
    "Trailing zeros count only with a decimal point", "x and /: fewest sig figs", "+ and -: fewest decimal places" },
  teach = { spot = "A measured number, or a calculation with measured numbers, and the words sig figs.",
    plan = { "Count each number's sig figs (or decimal places for + and -).", "Do the math with all the digits.", "Round the answer to the fewest." },
    warn = { "+ and - go by decimal places, not sig figs.", "Exact counts (like 3 trials) don't limit sig figs." } },
  detect = function(ctx)
    if X.has(ctx, "sig", "%f[%a]sf%f[%A]", "significant") and sfRead(ctx.raw) then return 150 end
  end,
  solve = function(ctx)
    local r = sfRead(ctx.raw)
    if not r then error("type a number, like sig figs 0.0340", 0) end
    local st = C.steps()
    if #r.nums == 1 and not r.n then
      local n = countSteps(st, r.nums[1])
      return C.one("Sig figs", nil, r.nums[1] .. " has " .. n .. " sig fig" .. (n == 1 and "" or "s"), st)
    end
    if #r.nums == 1 then
      local v = X.num(r.nums[1])
      if r.n < 1 then error("round to at least 1 sig fig", 0) end
      local out = X.round(v, r.n)
      C.step(st, "Keep " .. r.n .. " digit" .. (r.n == 1 and "" or "s") .. " from the first nonzero one", r.nums[1],
        "Look at the next digit: 5 or more rounds up, less than 5 stays.")
      C.step(st, "Round", r.nums[1] .. " " .. APPROX .. " " .. out, "Write it in scientific notation if zeros would hide the sig figs.").key = true
      return C.one("Round to " .. r.n .. " sig figs", nil, out, st)
    end
    local add, mul = false, false
    for _, o in ipairs(r.ops) do if o == "+" or o == "-" then add = true else mul = true end end
    if add and mul then error("do one kind of step at a time: + and -, or x and /", 0) end
    local v = X.num(r.nums[1])
    for i, o in ipairs(r.ops) do
      local w = X.num(r.nums[i + 1])
      if o == "+" then v = v + w elseif o == "-" then v = v - w elseif o == "*" then v = v * w
      else if w == 0 then error("can't divide by 0", 0) end v = v / w end
    end
    local expr = r.e:gsub("%s+", " ")
    local out
    if mul then
      local low, who
      for _, t in ipairs(r.nums) do
        local n = X.sigfigs(t)
        C.step(st, t .. " has " .. n .. " sig fig" .. (n == 1 and "" or "s"), t)
        if not low or n < low then low, who = n, t end
      end
      C.step(st, "Calculate", expr .. " = " .. X.show(v, 10), "Use every digit first; round only at the end.")
      if r.n then low = r.n end
      out = X.round(v, low)
      C.step(st, "Round to " .. low .. " sig fig" .. (low == 1 and "" or "s"), X.show(v, 10) .. " " .. APPROX .. " " .. out,
        r.n and "You asked for " .. low .. "." or ("For x and /, the answer keeps the fewest sig figs (" .. who .. ").")).key = true
    else
      local low, who
      for _, t in ipairs(r.nums) do
        local _, p = X.sigfigs(t)
        C.step(st, t .. " goes to " .. (p > 0 and (p .. " decimal place" .. (p == 1 and "" or "s")) or (p == 0 and "the ones place" or ("the " .. string.format("%d", 10 ^ -p) .. "s place"))), t)
        if not low or p < low then low, who = p, t end
      end
      C.step(st, "Calculate", expr .. " = " .. X.show(v, 10), "Use every digit first; round only at the end.")
      if r.n then
        out = X.round(v, r.n)
        C.step(st, "Round to " .. r.n .. " sig figs", X.show(v, 10) .. " " .. APPROX .. " " .. out, "You asked for " .. r.n .. ".").key = true
      else
        out = X.roundPlaces(v, low)
        C.step(st, "Round to the least precise place", X.show(v, 10) .. " " .. APPROX .. " " .. out,
          "For + and -, the answer stops at the fewest decimal places (" .. who .. ").").key = true
      end
    end
    return C.one("Sig figs", nil, out, st)
  end,
}

---------------------------------------------------------------- scientific notation
local SCIWORDS = { "scientific notation", "scientific", "%f[%a]sci%f[%A]", "standard notation", "standard form", "standard",
  "decimal form", "decimal", "expanded", "write", "in", "as", "convert", "to", "%f[%a]into%f[%A]" }
local function sciRead(ctx)
  local s = words(ctx.raw, SCIWORDS):gsub("^%s+", ""):gsub("%s+$", "")
  local v = X.num(s)
  if not v then return nil end
  local isSci = X.clean(s):find("e") ~= nil
  return { t = s, v = v, toSci = not isSci or X.has(ctx, "sci") and not X.has(ctx, "standard", "decimal", "expand") }
end

C.add {
  id = "scinot", verbs = { "Write" }, group = "Exponents & radicals", also = { "Chem", "Physics" }, name = "Scientific notation",
  example = "sci 0.000520",
  form = { fields = { { k = "a", label = "Number", kind = "expr", hint = "like 45000 or 3.2x10^-4" } },
    build = function(v) return "sci " .. v.a end,
    fill = function(ctx) local r = sciRead(ctx); return r and { a = r.t } end },
  formula = { "a * 10^n with 1 <= a < 10", "Big numbers: n > 0. Small numbers: n < 0", "Move the point n places" },
  teach = { spot = "A very big or very small number, or one with x10^.",
    plan = { "Move the decimal point until one nonzero digit is in front.", "Count the places you moved: that's the power of 10.", "Moved left: positive power. Moved right: negative." },
    warn = { "Keep the sig figs: 0.000520 is 5.20 * 10^-4, not 5.2." } },
  detect = function(ctx)
    local r = sciRead(ctx)
    if r and (X.has(ctx, "sci") or (X.has(ctx, "standard", "decimal", "expand") and not r.toSci)) then return 150 end
  end,
  solve = function(ctx)
    local r = sciRead(ctx)
    if not r then error("type a number, like sci 45000", 0) end
    local st = C.steps()
    local n = X.sigfigs(r.t)
    if r.v == 0 then error("0 has no scientific form", 0) end
    local _, m, e = X.sci(r.v, n)
    local out = X.sci(r.v, n)
    if r.toSci then
      local dir = e > 0 and "left" or "right"
      C.step(st, "Put the point after the first nonzero digit", string.format("%." .. (n - 1) .. "f", m), "That gives a number from 1 to 10.")
      if e ~= 0 then C.step(st, "Count the places moved", math.abs(e) .. " places " .. dir,
        dir == "left" and "Moved left: the number was big, so the power is positive." or "Moved right: the number was small, so the power is negative.") end
      C.step(st, "Write it", r.t .. " = " .. out, "Keep all " .. n .. " sig figs.").key = true
      return C.one("Scientific notation", nil, out, st)
    end
    local plain = X.round(r.v, n):find("%*") and string.format("%." .. math.max(0, n - 1 - e) .. "f", r.v) or X.round(r.v, n)
    C.step(st, "Look at the power of 10", "10^" .. e, e > 0 and ("Positive: move the point " .. e .. " places right.") or ("Negative: move the point " .. -e .. " places left."))
    C.step(st, "Move the point", out .. " = " .. plain, "Fill empty places with zeros.").key = true
    return C.one("Standard notation", nil, plain, st)
  end,
}

---------------------------------------------------------------- unit conversion
local function convRead(raw)
  local q = X.quantities(raw)[1]
  if not q or not q.unit then return nil end
  local rest = raw:sub(q.b + 1)
  local to = rest:match("^%s*to%s+(.-)%s*$") or rest:match("^%s*in%s+(.-)%s*$") or rest:match("^%s*%->%s*(.-)%s*$")
    or rest:match("^%s*into%s+(.-)%s*$")
  local u = to and X.unit(to)
  if not u then return nil end
  return { q = q, to = to, u = u }
end

local TEMP = { C = "C", K = "K", F = "F" }
local function tname(u) return TEMP[(u.text:gsub("^\194\176", ""):gsub("^deg", ""))] end

C.add {
  id = "convert", verbs = { "Find" }, group = "Physics", also = { "Chem" }, name = "Unit conversion",
  example = "5.0 km to m",
  form = { fields = { { k = "v", label = "Value", kind = "num" }, { k = "a", label = "From unit", kind = "expr", hint = "like km, g/mL, mi/h, C" },
    { k = "b", label = "To unit", kind = "expr", hint = "like m, kg/L, m/s, F" } },
    build = function(v) return v.v .. " " .. v.a .. " to " .. v.b end,
    fill = function(ctx) local r = convRead(ctx.raw); return r and { v = r.q.text, a = r.q.ut, b = r.to } end },
  formula = { "Multiply by a factor equal to 1: (new unit)/(old unit)", "Old units cancel", "F = 9/5 C + 32, K = C + 273.15" },
  teach = { spot = "A number with a unit and \"to\" another unit of the same kind.",
    plan = { "Find how many new units make one old unit.", "Multiply by that factor, old unit on the bottom.", "The old units cancel; round to the starting sig figs." },
    warn = { "Squared or cubed units need the factor squared or cubed.", "Temperatures add an offset, not just a factor." } },
  detect = function(ctx)
    local r = convRead(ctx.raw)
    if r and r.q.unit.key == r.u.key then return 150 end
  end,
  solve = function(ctx)
    local r = convRead(ctx.raw)
    if not r then error("type it like 5 km to m", 0) end
    local q, ua, ub = r.q, r.q.unit, r.u
    local v, err = X.convert(q.v, ua, ub)
    if not v then error(err, 0) end
    local st = C.steps()
    local out = X.round(v, q.sf) .. " " .. r.to
    local a, b = tname(ua), tname(ub)
    if a and b then
      local K = X.toSI(q.v, ua)
      local f = { C = "C = K - 273.15", K = "K = C + 273.15", F = "F = 9/5 C + 32" }
      if a == "F" then C.step(st, "Formula", "C = 5/9 (F - 32)", "Change Fahrenheit to Celsius first.")
        C.step(st, "Substitute", "C = 5/9 (" .. q.text .. " - 32) = " .. X.show(K - 273.15)) end
      if a == "K" then C.step(st, "Formula", "C = K - 273.15") ; C.step(st, "Substitute", "C = " .. q.text .. " - 273.15 = " .. X.show(K - 273.15)) end
      local c = K - 273.15
      if b == "F" then C.step(st, "Formula", f.F); C.step(st, "Substitute", "F = 9/5 * " .. X.show(c) .. " + 32 = " .. X.show(v)) end
      if b == "K" then C.step(st, "Formula", f.K); C.step(st, "Substitute", "K = " .. X.show(c) .. " + 273.15 = " .. X.show(v)) end
      st[#st].key = true
      return C.one("Temperature", nil, out, st)
    end
    local ratio = ua.f / ub.f
    local fac = ratio >= 1 and ("1 " .. q.ut .. " = " .. X.show(ratio, 6) .. " " .. r.to) or ("1 " .. r.to .. " = " .. X.show(1 / ratio, 6) .. " " .. q.ut)
    C.step(st, "Conversion factor", fac, "Both sides are the same amount, so the fraction equals 1.")
    local frac = ratio >= 1 and ("(" .. X.show(ratio, 6) .. " " .. r.to .. ")/(1 " .. q.ut .. ")") or ("(1 " .. r.to .. ")/(" .. X.show(1 / ratio, 6) .. " " .. q.ut .. ")")
    C.step(st, "Multiply so " .. q.ut .. " cancels", q.text .. " " .. q.ut .. " * " .. frac, "Old unit on the bottom, so it cancels.")
    C.step(st, "Calculate", X.show(v, 8) .. " " .. r.to)
    C.step(st, "Round to " .. q.sf .. " sig fig" .. (q.sf == 1 and "" or "s"), out, "Same sig figs as the starting value; the factor is exact.").key = true
    return C.one("Unit conversion", nil, out, st)
  end,
}

---------------------------------------------------------------- constants card
local KEYS = { "c", "g", "G", "h", "NA", "R", "RJ", "kB", "e", "ke", "me", "mp", "Kw", "Vm", "vs" }
local lines = { "# Constants", "" }
for _, k in ipairs(KEYS) do
  local c = X.const[k]
  lines[#lines + 1] = "- **" .. k .. "** " .. c[3] .. ": " .. X.show(c[1], 4) .. (c[2] ~= "" and (" " .. c[2]) or "")
end
C.card { id = "card-constants", group = "Physics", name = "Constants", body = table.concat(lines, "\n") }

-- Periodic table: a screen (src/ptable.lua), first in the Chem list.
table.insert(C.groups.Chem.list, 1, { id = "ptable", name = "Periodic table", screen = "ptable", group = "Chem" })
