-- Compare my answer: is a typed answer the same as the solver's, and if not, where it likely went wrong.
local P = req("poly")
local CM = {}

local PM, SQRT = "\194\177", "\226\136\154"

local function clean(s)
  s = s:gsub("\226\136\146", "-"):gsub("sqrt", SQRT):gsub("%+%-", PM):gsub("\195\151", "*"):gsub("\195\183", "/")
  return s
end

local function evalText(t, env)
  local ok, ast = pcall(P.parse, t)
  if not ok then return nil end
  local ok2, v = pcall(P.evalAst, ast, env or {})
  if ok2 and v == v then return v end
end

-- Numbers in a value-style answer: "x = 5 or x = -2", "(2, 5)", "x = 2 +- sqrt3", "5".
local function values(s)
  s = clean(s)
  if s:find("%a%a%a") then return nil end
  local out = {}
  for piece in (s:gsub("%sor%s", ";"):gsub("%sand%s", ";") .. ";"):gmatch("([^;]*);") do
    piece = piece:gsub("^%s*%(", ""):gsub("%)%s*$", "")
    for part in (piece .. ","):gmatch("([^,]*),") do
      local rhs = part:match("=([^=]*)$") or part
      if rhs:find("%S") then
        if rhs:find(PM) then
          local a = evalText((rhs:gsub(PM, "+")))
          local b = evalText((rhs:gsub(PM, "-")))
          if not a or not b then return nil end
          out[#out + 1], out[#out + 1] = a, b
        else
          local v = evalText(rhs)
          if not v then return nil end
          out[#out + 1] = v
        end
      end
    end
  end
  return #out > 0 and out or nil
end

local function sameSet(a, b)
  if #a ~= #b then return false end
  local used = {}
  for _, x in ipairs(a) do
    local hit = false
    for j, y in ipairs(b) do
      if not used[j] and math.abs(x - y) < 1e-6 * math.max(1, math.abs(x)) then used[j] = true; hit = true; break end
    end
    if not hit then return false end
  end
  return true
end

-- Equations / expressions in letters: compare at random points.
local ENVS = { { x = 1.3, y = -0.7, a = 2.1, b = 0.4 }, { x = -2.2, y = 1.9, a = -1.1, b = 3.3 }, { x = 0.6, y = 2.5, a = 0.9, b = -2.7 } }
local function withVars(env, s)
  for v in s:gmatch("%a") do if env[v] == nil then env[v] = (v:byte() % 7) / 3 + 0.37 end end
  return env
end
local function symbolic(a, b)
  a, b = clean(a), clean(b)
  local la, ra = a:match("^([^=]+)=([^=]+)$")
  local lb, rb = b:match("^([^=]+)=([^=]+)$")
  if la and lb then
    local ratio
    for _, e in ipairs(ENVS) do
      local env = withVars(withVars({ x = e.x, y = e.y, a = e.a, b = e.b }, a), b)
      local A1, A2, B1, B2 = evalText(la, env), evalText(ra, env), evalText(lb, env), evalText(rb, env)
      if not (A1 and A2 and B1 and B2) then return nil end
      local fa, fb = A1 - A2, B1 - B2
      if math.abs(fa) < 1e-9 and math.abs(fb) < 1e-9 then -- both zero here, fine
      elseif math.abs(fb) < 1e-9 then return false
      else
        local r = fa / fb
        if ratio and math.abs(r - ratio) > 1e-6 * math.max(1, math.abs(ratio)) then return false end
        ratio = r
      end
    end
    return ratio ~= 0
  end
  if not la and not lb then
    for _, e in ipairs(ENVS) do
      local env = withVars(withVars({ x = e.x, y = e.y, a = e.a, b = e.b }, a), b)
      local A, B = evalText(a, env), evalText(b, env)
      if not A or not B then return nil end
      if math.abs(A - B) > 1e-6 * math.max(1, math.abs(A)) then return false end
    end
    return true
  end
end

local function findStep(steps, pats)
  for i, s in ipairs(steps) do
    for _, p in ipairs(pats) do if (s[1] or ""):find(p) then return i end end
  end
end

-- Returns same (bool), message.
function CM.check(v, typed)
  if not typed:find("%S") then return false, "Type your answer first." end
  local want = v.answer
  local norm = function(s) return clean(s):lower():gsub("%s", "") end
  if norm(want) == norm(typed) then return true, "Same answer. Nice work!" end
  local hasLetters = clean(typed):gsub("^%s*%a%s*=", ""):find("%a")
  local wv, tv = values(want), (not hasLetters) and values(typed)
  if wv and tv then
    if sameSet(wv, tv) then return true, "Same answer (just written differently)." end
    if #tv < #wv then return false, "Close: there should be " .. #wv .. " values. Did you forget one (like the +- or the other factor)?" end
    local neg, inv, dbl = {}, {}, {}
    for i, x in ipairs(tv) do neg[i] = -x; inv[i] = x ~= 0 and 1 / x or 0; dbl[i] = x / 2 end
    if sameSet(neg, wv) then
      local n = findStep(v.steps, { "^Add", "^Subtract", "Substitute" })
      return false, "Sign mix-up: your answer has the opposite sign." .. (n and (" Check step " .. n .. ".") or "")
    end
    if sameSet(inv, wv) then
      local n = findStep(v.steps, { "Slope formula", "Divide", "reciprocal" })
      return false, "Looks upside down (flipped)." .. (n and (" Check step " .. n .. ".") or "")
    end
    if sameSet(dbl, wv) or sameSet(tv, (function() local d = {} for i, x in ipairs(wv) do d[i] = x * 2 end return d end)()) then
      local n = findStep(v.steps, { "Divide", "formula" })
      return false, "Off by a factor of 2." .. (n and (" Check step " .. n .. ".") or "")
    end
    return false, "Not the same. Go through the steps and find the first line that differs from your work."
  end
  local same = symbolic(want, typed)
  if same == nil and want:find("^%a = ") then same = symbolic(want:match("^%a = (.*)$"), typed) end
  if same == true then return true, "Same answer (an equivalent form)." end
  if same == false then return false, "Not the same. Go through the steps and find the first line that differs from your work." end
  return false, "Couldn't compare that form. Check it against the answer and steps."
end

return CM
