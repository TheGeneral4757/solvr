-- physics solvers. Run with the bank: lua5.1 test/bank.lua
-- One engine: each topic lists its formulas (E) and the variables it knows (cat). Given values are read as
-- "name = value unit", changed to SI, and solved by chaining formulas until the wanted letter is known.
local C, I, X = req("core"), req("input"), req("sci")
local G = "Physics"
local APPROX, DEG, PI = "\226\137\136", "\194\176", math.pi

---------------------------------------------------------------- tiny expression evaluator
local FN = { sqrt = math.sqrt, sin = math.sin, cos = math.cos, tan = math.tan, asin = math.asin, acos = math.acos, atan = math.atan }
local function evalx(s, env)
  local pos, expr = 1
  local function peek() pos = s:find("%S", pos) or #s + 1; return s:sub(pos, pos) end
  local function prim()
    local c = peek()
    if c == "(" then pos = pos + 1; local v = expr(); peek(); pos = pos + 1; return v end
    local n = s:match("^%d*%.?%d+", pos)
    if n then pos = pos + #n; return tonumber(n) end
    local id = s:match("^[%a_][%w_]*", pos)
    pos = pos + #id
    if peek() == "(" then pos = pos + 1; local v = expr(); peek(); pos = pos + 1; return FN[id](v) end
    return env[id]
  end
  local function unary()
    if peek() == "-" then pos = pos + 1; return -unary() end
    local b = prim()
    if peek() == "^" then pos = pos + 1; return b ^ unary() end
    return b
  end
  local function term()
    local v = unary()
    while true do
      local c = peek()
      if c == "*" then pos = pos + 1; v = v * unary()
      elseif c == "/" then pos = pos + 1; v = v / unary()
      else return v end
    end
  end
  expr = function()
    local v = term()
    while true do
      local c = peek()
      if c == "+" then pos = pos + 1; v = v + term()
      elseif c == "-" then pos = pos + 1; v = v - term()
      else return v end
    end
  end
  return expr()
end

---------------------------------------------------------------- formulas and variables
-- E(text, { letter = "rearranged expression" or { "root 1", "root 2" } }, { constants used })
local function E(text, rhs, k)
  local e = { text = text, rhs = rhs, use = {}, k = {} }
  for t, r in pairs(rhs) do
    e.use[t] = {}
    for id in (type(r) == "table" and r[1] or r):gmatch("[%a_][%w_]*") do if not FN[id] then e.use[t][id] = true end end
  end
  for _, v in ipairs(k or {}) do e.k[v] = true end
  return e
end
local CONST = { g = X.const.g, vs = X.const.vs, c = X.const.c }

-- cat: { { name, SI unit, words, "ang" | "abs" | "diff" } ... }
local function mk(list)
  local c, o = {}, {}
  for _, e in ipairs(list) do c[e[1]] = { u = e[2], l = e[3], ang = e[4] == "ang", temp = (e[4] == "abs" or e[4] == "diff") and e[4] or nil }; o[#o + 1] = e[1] end
  return c, o
end

local function unitOf(c) return c.ang and DEG or (c.u ~= "" and (" " .. c.u) or "") end
local function dval(q) return q.deg and q.v * 180 / PI or q.v end
local function showQ(q) return X.show(dval(q), 6) .. (q.deg and DEG or (q.u ~= "" and (" " .. q.u) or "")) end
local function disp(q)
  local s = q.text or X.show(dval(q), 6)
  if q.deg then return s .. DEG end
  if q.u ~= "" then return "(" .. s .. " " .. q.u .. ")" end
  return q.v < 0 and "(" .. s .. ")" or s
end
local function sub(expr, vals)
  return (expr:gsub("([%a_][%w_]*)(%(?)", function(id, p)
    if p == "(" or not vals[id] then return id .. p end
    return disp(vals[id])
  end))
end
local function cap(s) return (s:gsub("^%l", string.upper)) end

---------------------------------------------------------------- reading the typed text
local function resolve(S, w)
  if S.cat[w] then return w end
  if S.alias and S.alias[w] then return S.alias[w] end
  w = w:lower()
  if #w < 3 then return nil end
  for _, n in ipairs(S.names) do if S.cat[n].l:find(w, 1, true) then return n end end
end

local function note(S, r, name, q, why)
  r.vals[name] = q
  C.step(r.pre, "Use " .. name, name .. " = " .. showQ(q), why)
end

local function read(ctx, S)
  local A, r = X.assigns(ctx.raw), { vals = {}, pre = C.steps(), nu = 0, raw = ctx.raw }
  local got = {}
  for k, q in pairs(A) do
    local n = S.cat[k] and k or (S.alias and S.alias[k])
    if not n then return nil end
    got[n] = { q = q, k = k }
  end
  for _, nm in ipairs(S.names) do
    local g = got[nm]
    if g then
      local q, c = g.q, S.cat[nm]
      local text = q.text:find("e") and X.sci(q.v, q.sf) or q.text
      local Q = { sf = q.v ~= 0 and q.sf or nil, u = c.u, text = text }
      local eu = c.u ~= "" and not c.ang and X.unit(c.u)
      if c.ang then
        local rad = ctx.raw:find(g.k .. "%s*[=:]%s*[%+%-]?[%d%.]+%s*rad%f[%A]")
        Q.v, Q.deg, Q.u = rad and q.v or q.v * PI / 180, true, DEG
        if Q.sf and Q.sf < 2 then Q.sf = 2 end -- "30 deg" is read as 2 sig figs
        if rad then Q.text = nil end
      else
        local u = q.unit
        if u and (not eu or (u.key ~= eu.key and S.cat[q.ut])) then u = nil end -- "mu = 0.2 m = 5 kg": the m is the next name
        if u and u.key ~= eu.key then error(nm .. " needs a unit like " .. c.u, 0) end
        if u then
          r.nu = r.nu + 1
          local v
          if c.temp == "abs" then v = X.convert(q.v, u, "C") elseif c.temp == "diff" then v = q.v * u.f else v = X.toSI(q.v, u) / eu.f end
          Q.v = v
          if math.abs(v - q.v) > 1e-9 * math.max(1, math.abs(v)) then
            Q.text = nil
            C.step(r.pre, "Change " .. nm .. " to SI", nm .. " = " .. q.text .. " " .. q.ut .. " = " .. X.show(v, 6) .. " " .. c.u,
              "Work in SI units (" .. c.u .. ") so the formulas fit.")
          end
        else Q.v = q.v end
      end
      r.vals[nm] = Q
    end
  end
  local fw = ctx.raw:match("[Ff]ind%s+(.*)$") or ctx.raw:match("[Ss]olve%s+for%s+(.*)$") or ctx.raw:match("[Cc]alculate%s+(.*)$")
  if fw then
    fw = fw:gsub("^the%s+", ""):gsub("^its%s+", "")
    fw = fw:match("^%a[%w_]*")
    r.find = fw and resolve(S, fw)
    if not r.find then return nil end
  end
  if S.defaults then S.defaults(r, ctx) end
  if not r.find and S.dfind then r.find = S.dfind(r, ctx) end
  return r
end

---------------------------------------------------------------- planning: chain formulas to reach a letter
local function chain(S, r, T)
  local known, der, eqs = {}, {}, S.eqs(r)
  for k in pairs(r.vals) do known[k] = true end
  if known[T] then return nil end
  local function usable(e, t)
    if known[t] or not e.rhs[t] then return false end
    for v in pairs(e.use[t]) do if not known[v] and not e.k[v] then return false end end
    return true
  end
  for _ = 1, 10 do
    local hit
    for _, e in ipairs(eqs) do if usable(e, T) then der[T], known[T], hit = e, true, true; break end end
    if hit then break end
    for _, e in ipairs(eqs) do
      for _, t in ipairs(S.names) do
        if not hit and usable(e, t) then der[t], known[t], hit = e, true, true end
      end
    end
    if not hit then return nil end
  end
  if not der[T] then return nil end
  local list, done = {}, {}
  local function emit(t)
    if done[t] then return end
    done[t] = true
    local ids = {}
    for v in pairs(der[t].use[t]) do ids[#ids + 1] = v end
    table.sort(ids)
    for _, v in ipairs(ids) do if der[v] then emit(v) end end
    list[#list + 1] = { t, der[t] }
  end
  emit(T)
  return list
end

-- letters that one formula gives from the values typed (no constants), or the topic's own list
local function targets(S, r)
  local out = {}
  if S.auto then
    local want = S.auto(r)
    for _, t in ipairs(S.names) do if want[t] and not r.vals[t] and chain(S, r, t) then out[#out + 1] = t end end
    return out
  end
  local eqs = S.eqs(r)
  for _, t in ipairs(S.names) do
    if not r.vals[t] then
      for _, e in ipairs(eqs) do
        if e.rhs[t] then
          local ok = true
          for v in pairs(e.use[t]) do if not r.vals[v] then ok = false end end
          if ok then out[#out + 1] = t; break end
        end
      end
    end
  end
  return out
end

---------------------------------------------------------------- one formula, with steps
local function calc(S, st, e, t, vals)
  for v in pairs(e.use[t]) do
    if not vals[v] and e.k[v] then
      local k = CONST[v]
      vals[v] = { v = k[1], u = k[2] }
      C.step(st, "Use " .. v, v .. " = " .. X.show(k[1], 6) .. " " .. k[2], "Known value: " .. k[3] .. ".")
    end
  end
  local rhs = e.rhs[t]
  local alts = type(rhs) == "table" and rhs or { rhs }
  C.step(st, "Formula", e.text, e.why)
  if e.text ~= t .. " = " .. alts[1] then
    C.step(st, "Solve for " .. t, t .. " = " .. table.concat(alts, " or " .. t .. " = "), "Rearrange so " .. t .. " is alone.")
  end
  local env, sf = {}, nil
  for v in pairs(e.use[t]) do
    local q = vals[v]
    env[v] = q.v
    if q.sf and (not sf or q.sf < sf) then sf = q.sf end
  end
  local best, bi
  for i, a in ipairs(alts) do
    local ok, x = pcall(evalx, a, env)
    if ok and x == x and math.abs(x) < 1e300 and (#alts == 1 or x >= -1e-12) and (not best or x < best) then best, bi = x, i end
  end
  if not best then return nil, "no real answer: check the numbers (no dividing by 0, no root of a negative)" end
  C.step(st, "Substitute", t .. " = " .. sub(alts[bi], vals), #alts > 1 and "Two answers fit; keep the smallest one that is not negative." or "Put in the numbers with their units.")
  local c = S.cat[t]
  local q = { v = best, sf = sf, u = c.ang and DEG or c.u, deg = c.ang }
  vals[t] = q
  C.step(st, "Calculate", t .. " = " .. showQ(q))
  return q
end

local function finish(S, st, t, q)
  local n = q.sf or 3
  local out = X.round(dval(q), n) .. unitOf(S.cat[t])
  C.step(st, "Round to " .. n .. " sig fig" .. (n == 1 and "" or "s"), t .. " = " .. showQ(q) .. " " .. APPROX .. " " .. out,
    "Keep as many sig figs as the least precise value given.").key = true
  return out
end

local function solveS(S, ctx)
  local r = read(ctx, S)
  if not r then error("type it like " .. S.example, 0) end
  local ts = r.find and { r.find } or targets(S, r)
  if #ts == 0 then error(S.hint or "not enough values: add more, or say what to find (find x)", 0) end
  local vs = {}
  for _, T in ipairs(ts) do
    local list = chain(S, r, T)
    if not list then error("can't find " .. T .. " from these values. " .. (S.hint or ""), 0) end
    local st, vals = C.steps(), {}
    for _, s in ipairs(r.pre) do st[#st + 1] = s end
    for k, v in pairs(r.vals) do vals[k] = v end
    local q, msg, ans
    for _, p in ipairs(list) do
      q, msg = calc(S, st, p[2], p[1], vals)
      if not q then break end
    end
    if not q then
      ans = S.nan and S.nan(T, vals, st, r)
      if not ans then error(msg, 0) end
    else
      if S.fix then S.fix(T, q, st) end
      ans = finish(S, st, T, q)
      if S.post then ans = S.post(T, q, st, vals, r) or ans end
    end
    vs[#vs + 1] = { label = #ts > 1 and cap(S.cat[T].l) or "", answer = ans, steps = st }
  end
  return { title = S.name, variants = vs }
end

local function detect(S, ctx)
  local ok, r = pcall(read, ctx, S)
  if not ok or not r or (S.req and not r.vals[S.req]) then return nil end
  local kw = S.kw and X.has(ctx, unpack(S.kw))
  if not (kw or (r.find and r.nu >= 1) or r.nu >= 2) then return nil end
  if r.find then
    if not chain(S, r, r.find) then return nil end
  elseif #targets(S, r) == 0 then return nil end
  return (kw or r.find) and 150 or 120
end

local function form(word, hint, find)
  return { fields = { { k = "g", label = "Givens", kind = "expr", hint = hint }, { k = "f", label = "Find", kind = "expr", optional = true, hint = find or "a letter, or blank" } },
    build = function(v) return word .. " " .. v.g .. ((v.f and v.f ~= "") and (" find " .. v.f) or "") end,
    fill = function(ctx)
      local g = (ctx.raw:gsub("%s*[Ff]ind%s+%S+", ""):gsub("^%s*" .. word .. "%s*", ""))
      return { g = g, f = ctx.raw:match("[Ff]ind%s+(%S+)") }
    end }
end

-- add a topic: S = { id, name, word, hint, kw, cat, eqs(r), defaults?, auto?, ... , example, formula, teach }
local function topic(S)
  S.cat, S.names = mk(S.vars)
  S.form = form(S.word, S.ghint, S.fhint)
  S.verbs = S.verbs or { "Solve", "Find" }
  S.group = G
  S.detect = function(ctx) return detect(S, ctx) end
  S.solve = function(ctx) return solveS(S, ctx) end
  C.add(S)
  return S
end

---------------------------------------------------------------- kinematics
local KIN = topic {
  id = "kinematics", name = "Motion (kinematics)", word = "kinematics", ghint = "like v0 = 0 m/s, a = 9.8 m/s^2, t = 3.0 s", fhint = "d, v, a, t or v0",
  example = "kinematics v0 = 0 m/s a = 9.8 m/s^2 t = 3.0 s find d",
  hint = "Give 3 of v0, v, a, d, t.",
  kw = { "kinematic", "free fall", "freefall", "dropped", "constant acceleration", "from rest" },
  vars = { { "v0", "m/s", "initial speed" }, { "v", "m/s", "final speed" }, { "a", "m/s^2", "acceleration" }, { "d", "m", "distance" }, { "t", "s", "time" }, { "g", "m/s^2", "gravity" } },
  alias = { vi = "v0", vf = "v", x = "d", s = "d" },
  defaults = function(r, ctx)
    local fall = X.has(ctx, "free fall", "freefall", "dropped", "falls", "%f[%a]drop")
    if fall and not r.vals.a then
      local g = r.vals.g or { v = CONST.g[1], u = "m/s^2" }
      note(KIN, r, "a", { v = g.v, u = "m/s^2", sf = g.sf }, "Free fall: gravity pulls down at g, with down as positive.")
    end
    if not r.vals.v0 and r.find ~= "v0" and X.has(ctx, "dropped", "from rest", "at rest", "free fall", "freefall", "%f[%a]drop") then note(KIN, r, "v0", { v = 0, u = "m/s" }, "Dropped or from rest: it starts at 0 m/s.") end
  end,
  eqs = function(r)
    local az = r.vals.a and r.vals.a.v == 0
    local l = {
      E("v = v0 + a*t", { v = "v0 + a*t", v0 = "v - a*t", a = "(v - v0)/t", t = "(v - v0)/a" }),
      E("d = v0*t + 1/2*a*t^2", { d = "v0*t + 1/2*a*t^2", v0 = "(d - 1/2*a*t^2)/t", a = "2*(d - v0*t)/t^2",
        t = az and "d/v0" or { "(-v0 + sqrt(v0^2 + 2*a*d))/a", "(-v0 - sqrt(v0^2 + 2*a*d))/a" } }),
      E("v^2 = v0^2 + 2*a*d", { v = { "sqrt(v0^2 + 2*a*d)", "-sqrt(v0^2 + 2*a*d)" }, v0 = { "sqrt(v^2 - 2*a*d)", "-sqrt(v^2 - 2*a*d)" }, a = "(v^2 - v0^2)/(2*d)", d = "(v^2 - v0^2)/(2*a)" }),
      E("d = (v0 + v)/2*t", { d = "(v0 + v)/2*t", v0 = "2*d/t - v", v = "2*d/t - v0", t = "2*d/(v0 + v)" }),
    }
    if not r.vals.a and not r.vals.v0 then l[#l + 1] = E("d = v*t", { d = "v*t", v = "d/t", t = "d/v" }) end
    return l
  end,
  verbs = { "Solve", "Find" },
  formula = { "v = v0 + a t", "d = v0 t + 1/2 a t^2", "v^2 = v0^2 + 2 a d", "d = (v0 + v)/2 t", "Free fall: a = g = 9.8 m/s^2 (down +)" },
  teach = { spot = "Motion with steady acceleration: three of v0, v, a, d, t are known.",
    plan = { "Change every value to SI (m, s, m/s).", "Pick the formula that leaves out the letter you don't know and don't want.", "Rearrange, substitute with units, calculate, round." },
    warn = { "Down is positive when a = 9.8; use a = -9.8 for up-is-positive.", "t from d needs the positive root of a quadratic." } },
}

---------------------------------------------------------------- projectile
local PRJ
PRJ = topic {
  id = "projectile", name = "Projectile", word = "projectile", ghint = "like v0 = 20 m/s, theta = 30 deg, h = 0 m", fhint = "t, R or H",
  example = "projectile v0 = 20 m/s theta = 30 deg find R",
  hint = "Give the launch speed v0 and angle theta (and height h if it starts above the ground).",
  kw = { "projectile", "launched", "thrown", "trajectory", "horizontally" },
  vars = { { "t", "s", "time of flight" }, { "R", "m", "range" }, { "H", "m", "maximum height" }, { "v0", "m/s", "launch speed" }, { "theta", "", "launch angle", "ang" },
    { "h", "m", "launch height" }, { "vx", "m/s", "horizontal speed" }, { "vy", "m/s", "vertical speed" } },
  auto = function() return { t = 1, R = 1, H = 1 } end,
  defaults = function(r, ctx)
    if X.has(ctx, "horizontal") and not r.vals.theta then note(PRJ, r, "theta", { v = 0, deg = true, u = DEG }, "Launched horizontally: the angle is 0.") end
    if not r.vals.h and r.vals.theta then note(PRJ, r, "h", { v = 0, u = "m" }, "No height given: it launches from the ground.") end
  end,
  eqs = function()
    return {
      E("vx = v0*cos(theta)", { vx = "v0*cos(theta)" }), E("vy = v0*sin(theta)", { vy = "v0*sin(theta)" }),
      E("t = (vy + sqrt(vy^2 + 2*g*h))/g", { t = "(vy + sqrt(vy^2 + 2*g*h))/g" }, { "g" }),
      E("R = vx*t", { R = "vx*t" }), E("H = h + vy^2/(2*g)", { H = "h + vy^2/(2*g)" }, { "g" }),
    }
  end,
  formula = { "vx = v0 cos(theta), vy = v0 sin(theta)", "t = (vy + sqrt(vy^2 + 2 g h))/g", "R = vx t", "H = h + vy^2/(2 g)" },
  teach = { spot = "Something launched at an angle, or sideways off a height; asks for time, range or max height.",
    plan = { "Split the launch speed into vx and vy.", "Vertical motion gives the time in the air (and max height).", "Horizontal motion at constant vx gives the range." },
    warn = { "Angle is from the horizontal, in degrees.", "Horizontal launch: theta = 0 and give the height h." } },
}

---------------------------------------------------------------- forces
local FOR
FOR = topic {
  id = "forces", name = "Forces (Newton)", word = "force", ghint = "like F = 12 N, m = 3.0 kg", fhint = "a, F, m, W, f, N",
  example = "F = 12 N m = 3.0 kg find a",
  hint = "Try F = m a, W = m g, or f = mu N.",
  kw = { "newton", "friction", "net force", "weight" },
  vars = { { "a", "m/s^2", "acceleration" }, { "F", "N", "force" }, { "m", "kg", "mass" }, { "W", "N", "weight" }, { "f", "N", "friction force" },
    { "mu", "", "friction coefficient" }, { "N", "N", "normal force" }, { "Fnet", "N", "net force" }, { "g", "m/s^2", "gravity" } },
  dfind = function(r, ctx)
    if r.vals.mu and r.vals.F and r.vals.m then return "a" end
    if X.has(ctx, "weight") and r.vals.m and not r.vals.W then return "W" end
  end,
  eqs = function(r)
    local fr = r.vals.mu or r.vals.f or r.vals.N or r.vals.Fnet or (r.find and ({ mu = 1, f = 1, N = 1, Fnet = 1 })[r.find]) or (r.vals.F and r.vals.mu)
    local l = {}
    if fr then
      l[1] = E("Fnet = m*a", { Fnet = "m*a", m = "Fnet/a", a = "Fnet/m" })
      l[2] = E("Fnet = F - f", { Fnet = "F - f", F = "Fnet + f", f = "F - Fnet" })
    else l[1] = E("F = m*a", { F = "m*a", m = "F/a", a = "F/m" }) end
    l[#l + 1] = E("f = mu*N", { f = "mu*N", mu = "f/N", N = "f/mu" })
    l[#l + 1] = E("W = m*g", { W = "m*g", m = "W/g" }, { "g" })
    l[#l + 1] = E("N = m*g", { N = "m*g", m = "N/g" }, { "g" })
    l[#l].why = "On a flat surface the normal force equals the weight."
    return l
  end,
  formula = { "F = m a", "W = m g (g = 9.8 m/s^2)", "f = mu N", "Fnet = F - f" },
  teach = { spot = "A force, mass and acceleration; or weight, or friction on a surface.",
    plan = { "Write F = m a (net force).", "Friction: f = mu N, then Fnet = pull - f.", "Solve for the unknown in SI units." },
    warn = { "F = m a uses the NET force.", "Mass is in kg, not g." } },
}

---------------------------------------------------------------- incline
local INC
INC = topic {
  id = "incline", name = "Incline", word = "incline", ghint = "like theta = 30 deg, m = 5.0 kg, mu = 0.20", fhint = "a, N, Fp or f",
  example = "incline theta = 30 deg m = 5.0 kg mu = 0.20",
  hint = "Give the angle theta, and the mass m for forces (mu if there is friction).",
  kw = { "incline", "ramp" }, req = "theta",
  vars = { { "a", "m/s^2", "acceleration" }, { "N", "N", "normal force" }, { "Fp", "N", "force down the slope" }, { "f", "N", "friction force" },
    { "theta", "", "angle", "ang" }, { "m", "kg", "mass" }, { "mu", "", "friction coefficient" }, { "g", "m/s^2", "gravity" } },
  alias = { Fpar = "Fp" },
  auto = function() return { a = 1, N = 1, Fp = 1 } end,
  eqs = function(r)
    return {
      r.vals.mu and E("a = g*(sin(theta) - mu*cos(theta))", { a = "g*(sin(theta) - mu*cos(theta))" }, { "g" })
        or E("a = g*sin(theta)", { a = "g*sin(theta)" }, { "g" }),
      E("N = m*g*cos(theta)", { N = "m*g*cos(theta)", m = "N/(g*cos(theta))" }, { "g" }),
      E("Fp = m*g*sin(theta)", { Fp = "m*g*sin(theta)", m = "Fp/(g*sin(theta))" }, { "g" }),
      E("f = mu*N", { f = "mu*N", mu = "f/N", N = "f/mu" }),
    }
  end,
  fix = function(T, q, st)
    if T == "a" and q.v < 0 then
      C.step(st, "Friction holds it", "a = 0", "The slope pulls less than friction can hold, so it stays at rest.")
      q.v = 0
    end
  end,
  formula = { "N = m g cos(theta)", "Fp = m g sin(theta)", "f = mu N", "a = g (sin(theta) - mu cos(theta))" },
  teach = { spot = "A mass on a slope with an angle; maybe friction.",
    plan = { "Split the weight: m g cos(theta) into the surface, m g sin(theta) down the slope.", "Friction is mu times the normal force.", "Net force down the slope over m gives a." },
    warn = { "The angle is from the flat ground.", "If friction wins, a is 0 (it doesn't slide)." } },
}

---------------------------------------------------------------- energy
local ENG = topic {
  id = "energy", name = "Energy, work, power", word = "energy", ghint = "like m = 2.0 kg, v = 3.0 m/s", fhint = "KE, PE, W, P, v, h",
  example = "m = 2.0 kg v = 3.0 m/s find KE",
  hint = "Try KE = 1/2 m v^2, PE = m g h, W = F d cos(theta), P = W/t.",
  kw = { "energy", "kinetic", "potential", "work done", "power", "joule", "conservation", "spring" },
  vars = { { "KE", "J", "kinetic energy" }, { "PE", "J", "potential energy" }, { "W", "J", "work" }, { "P", "W", "power" }, { "PEs", "J", "spring energy" },
    { "m", "kg", "mass" }, { "v", "m/s", "speed" }, { "h", "m", "height" }, { "F", "N", "force" }, { "d", "m", "distance" }, { "theta", "", "angle", "ang" },
    { "t", "s", "time" }, { "k", "N/m", "spring constant" }, { "x", "m", "stretch" }, { "g", "m/s^2", "gravity" } },
  eqs = function()
    local f = E("v^2 = 2*g*h", { v = "sqrt(2*g*h)", h = "v^2/(2*g)" }, { "g" })
    f.why = "From rest: all the PE (m g h) turns into KE (1/2 m v^2), so m cancels."
    return {
      E("KE = 1/2*m*v^2", { KE = "1/2*m*v^2", m = "2*KE/v^2", v = "sqrt(2*KE/m)" }),
      E("PE = m*g*h", { PE = "m*g*h", m = "PE/(g*h)", h = "PE/(m*g)" }, { "g" }),
      f,
      E("W = F*d*cos(theta)", { W = "F*d*cos(theta)", F = "W/(d*cos(theta))", d = "W/(F*cos(theta))", theta = "acos(W/(F*d))" }),
      E("W = F*d", { W = "F*d", F = "W/d", d = "W/F" }),
      E("P = W/t", { P = "W/t", W = "P*t", t = "W/P" }),
      E("PEs = 1/2*k*x^2", { PEs = "1/2*k*x^2", k = "2*PEs/x^2", x = "sqrt(2*PEs/k)" }),
      E("KE = PE", { KE = "PE", PE = "KE" }),
    }
  end,
  formula = { "KE = 1/2 m v^2", "PE = m g h", "W = F d cos(theta)", "P = W/t", "Spring: PE = 1/2 k x^2", "Conserved: v = sqrt(2 g h)" },
  teach = { spot = "Mass, speed, height, force or time with joules or watts.",
    plan = { "Pick the energy formula that has your letters.", "Change units to SI (kg, m, s).", "Solve, then round." },
    warn = { "Work uses the part of the force along the motion: cos(theta).", "Speed is squared in KE, so double speed means 4 times the energy." } },
}

---------------------------------------------------------------- circuits
local CIR = topic {
  id = "circuits", name = "Ohm's law and power", word = "circuit", ghint = "like V = 12 V, R = 4.0 ohm", fhint = "V, I, R or P",
  example = "V = 12 V R = 4.0 ohm find I",
  hint = "Give two of V, I, R, P.",
  kw = { "ohm's law", "circuit", "electric power" },
  vars = { { "V", "V", "voltage" }, { "I", "A", "current" }, { "R", "ohm", "resistance" }, { "P", "W", "power" } },
  eqs = function()
    return {
      E("V = I*R", { V = "I*R", I = "V/R", R = "V/I" }),
      E("P = V*I", { P = "V*I", V = "P/I", I = "P/V" }),
      E("P = I^2*R", { P = "I^2*R", I = "sqrt(P/R)", R = "P/I^2" }),
      E("P = V^2/R", { P = "V^2/R", V = "sqrt(P*R)", R = "V^2/P" }),
    }
  end,
  formula = { "V = I R", "P = V I", "P = I^2 R", "P = V^2 / R" },
  teach = { spot = "Volts, amps, ohms or watts for one resistor or device.",
    plan = { "Write V = I R and the power formulas.", "Pick the one with your two known letters.", "Solve in SI: V, A, ohm, W." },
    warn = { "mA and kohm must change to A and ohm.", "Power has three forms: use the one that avoids the letter you lack." } },
}

---------------------------------------------------------------- series and parallel resistors
local OHM = X.unit("ohm")
local function rRead(ctx)
  local s = X.low(ctx)
  local mode = s:find("parallel") and "parallel" or s:find("series") and "series"
  if not mode then return nil end
  local R, V = {}, nil
  for n, q in pairs(X.assigns(ctx.raw)) do
    local i = n:match("^R(%d+)$")
    local isV = n == "V" or n == "Vs"
    if not (i or isV) then return nil end
    if q.unit and q.unit.key ~= (isV and X.unit("V").key or OHM.key) then error(n .. " has the wrong unit", 0) end
    local v = q.unit and X.toSI(q.v, q.unit) or q.v
    local rec = { n = n, i = tonumber(i), q = q, v = v, sf = q.sf, conv = q.unit and math.abs(v - q.v) > 1e-9 * math.abs(v) }
    if isV then V = rec else R[#R + 1] = rec end
  end
  if #R < 2 then return nil end
  table.sort(R, function(a, b) return a.i < b.i end)
  return { mode = mode, R = R, V = V }
end

local function minsf(l, V)
  local n = V and V.sf
  for _, r in ipairs(l) do if not n or r.sf < n then n = r.sf end end
  return n
end

local function rOut(v, n, u) return X.round(v, n) .. " " .. u end

C.add {
  id = "resistors", verbs = { "Solve", "Find" }, group = G, name = "Series and parallel",
  example = "R1 = 4 ohm R2 = 6 ohm series",
  form = { fields = { { k = "k", label = "Circuit", kind = "choice", options = { "series", "parallel" } },
    { k = "g", label = "Resistors (and battery V)", kind = "expr", hint = "like R1 = 4 ohm, R2 = 6 ohm, V = 12 V" } },
    build = function(v) return v.k .. " " .. v.g end,
    fill = function(ctx) local m = X.low(ctx):find("parallel") and "parallel" or "series"
      return { k = m, g = (ctx.raw:gsub("%s*[Ss]eries%s*", " "):gsub("%s*[Pp]arallel%s*", " "):gsub("^%s+", ""):gsub("%s+$", "")) } end },
  formula = { "Series: Rt = R1 + R2 + ...", "Parallel: 1/Rt = 1/R1 + 1/R2 + ...", "Series: same I, voltages add", "Parallel: same V, currents add" },
  teach = { spot = "Two or more resistors (R1, R2, ...) and the word series or parallel, maybe with a battery V.",
    plan = { "Series: add the resistances. Parallel: add the reciprocals, then flip.", "Current: I = V / Rt.", "Series: each V = I R. Parallel: each I = V / R." },
    warn = { "Parallel Rt is smaller than the smallest resistor.", "Name the resistors R1, R2, R3 ..." } },
  detect = function(ctx)
    local ok, r = pcall(rRead, ctx)
    return ok and r and 150 or nil
  end,
  solve = function(ctx)
    local r = rRead(ctx)
    if not r then error("type it like R1 = 4 ohm R2 = 6 ohm series", 0) end
    local R, V, ser = r.R, r.V, r.mode == "series"
    local pre = C.steps()
    for _, x in ipairs(R) do
      if x.conv then C.step(pre, "Change " .. x.n .. " to SI", x.n .. " = " .. x.q.text .. " " .. x.q.ut .. " = " .. X.show(x.v, 6) .. " ohm") end
    end
    if V and V.conv then C.step(pre, "Change V to SI", "V = " .. V.q.text .. " " .. V.q.ut .. " = " .. X.show(V.v, 6) .. " V") end
    local n = minsf(R, V)
    local names, vals, sum = {}, {}, 0
    for i, x in ipairs(R) do names[i], vals[i] = x.n, x.v; sum = sum + (ser and x.v or 1 / x.v) end
    local Rt = ser and sum or 1 / sum
    local st = C.steps()
    for _, s in ipairs(pre) do st[#st + 1] = s end
    if ser then
      C.step(st, "Formula", "Rt = " .. table.concat(names, " + "), "In series the resistances add.")
      C.step(st, "Substitute", "Rt = " .. table.concat((function() local t = {} for i, v in ipairs(vals) do t[i] = X.show(v, 6) end return t end)(), " + "))
    else
      local inv, fr = {}, {}
      for i, v in ipairs(vals) do inv[i] = "1/" .. names[i]; fr[i] = "1/" .. X.show(v, 6) end
      C.step(st, "Formula", "1/Rt = " .. table.concat(inv, " + "), "In parallel the reciprocals add.")
      C.step(st, "Substitute", "1/Rt = " .. table.concat(fr, " + "))
      C.step(st, "Add the fractions", "1/Rt = " .. X.show(sum, 6))
      C.step(st, "Flip it", "Rt = 1/" .. X.show(sum, 6), "Take the reciprocal to get Rt.")
    end
    C.step(st, "Calculate", "Rt = " .. X.show(Rt, 6) .. " ohm")
    local out = rOut(Rt, n, "ohm")
    C.step(st, "Round to " .. n .. " sig fig" .. (n == 1 and "" or "s"), "Rt = " .. X.show(Rt, 6) .. " ohm " .. APPROX .. " " .. out, "Keep as many sig figs as the least precise value given.").key = true
    local vs = { { label = V and "Total resistance" or "", answer = out, steps = st } }
    if V then
      local s2, I = C.steps(), V.v / Rt
      for _, s in ipairs(pre) do s2[#s2 + 1] = s end
      C.step(s2, "Total current", "I = V/Rt", "Ohm's law for the whole circuit.")
      C.step(s2, "Substitute", "I = (" .. X.show(V.v, 6) .. " V)/(" .. X.show(Rt, 6) .. " ohm)")
      C.step(s2, "Calculate", "I = " .. X.show(I, 6) .. " A")
      local parts, tot = {}, 0
      if ser then
        parts[1] = "I = " .. rOut(I, n, "A")
        C.step(s2, "Same current everywhere", "I = " .. rOut(I, n, "A"), "In series the same current flows through every resistor.")
        for _, x in ipairs(R) do
          local vi = I * x.v
          tot = tot + vi
          C.step(s2, "Voltage across " .. x.n, "V" .. x.i .. " = " .. X.show(I, 6) .. " A * " .. X.show(x.v, 6) .. " ohm", "V = I R for this resistor.")
          C.step(s2, "Calculate", "V" .. x.i .. " = " .. rOut(vi, n, "V")).key = true
          parts[#parts + 1] = "V" .. x.i .. " = " .. rOut(vi, n, "V")
        end
        C.step(s2, "Check: the drops add up to the battery", X.show(tot, 6) .. " = " .. X.show(V.v, 6) .. " V").check = math.abs(tot - V.v) < 1e-9 * V.v and "ok" or "bad"
      else
        for _, x in ipairs(R) do
          local ii = V.v / x.v
          tot = tot + ii
          C.step(s2, "Current through " .. x.n, "I" .. x.i .. " = " .. X.show(V.v, 6) .. " V / " .. X.show(x.v, 6) .. " ohm", "Each branch has the full battery voltage: I = V / R.")
          C.step(s2, "Calculate", "I" .. x.i .. " = " .. rOut(ii, n, "A")).key = true
          parts[#parts + 1] = "I" .. x.i .. " = " .. rOut(ii, n, "A")
        end
        parts[#parts + 1] = "I = " .. rOut(tot, n, "A")
        C.step(s2, "Check: branch currents add up", X.show(tot, 6) .. " = " .. X.show(I, 6) .. " A").check = math.abs(tot - I) < 1e-9 * I and "ok" or "bad"
      end
      vs[2] = { label = "Current and voltage", answer = table.concat(parts, "; "), steps = s2 }
    end
    return { title = "Series and parallel", variants = vs }
  end,
}

---------------------------------------------------------------- waves
local WAV
WAV = topic {
  id = "waves", name = "Waves and light", word = "wave", ghint = "like f = 5.0e14 Hz, lambda = 600 nm", fhint = "v, f, lambda or T",
  example = "wave f = 440 Hz lambda = 0.78 m find v",
  hint = "Give two of v, f, lambda (or T). Say light or sound for the speed.",
  kw = { "wave", "wavelength", "frequency", "period", "speed of light", "speed of sound" },
  vars = { { "v", "m/s", "wave speed" }, { "f", "Hz", "frequency" }, { "lambda", "m", "wavelength" }, { "T", "s", "period" } },
  alias = { lam = "lambda", c = "v" },
  defaults = function(r, ctx)
    if r.vals.v or r.find == "v" or (r.vals.f and r.vals.lambda) then return end
    if X.has(ctx, "light", "photon") then note(WAV, r, "v", { v = CONST.c[1], u = "m/s" }, "Light in a vacuum travels at c.")
    elseif X.has(ctx, "sound") then note(WAV, r, "v", { v = CONST.vs[1], u = "m/s" }, "Sound in air travels at about 343 m/s.") end
  end,
  eqs = function()
    return { E("v = f*lambda", { v = "f*lambda", f = "v/lambda", lambda = "v/f" }), E("T = 1/f", { T = "1/f", f = "1/T" }) }
  end,
  formula = { "v = f lambda", "T = 1/f", "Light: c = 2.998*10^8 m/s", "Sound in air: 343 m/s" },
  teach = { spot = "A wave's speed, frequency, wavelength or period.",
    plan = { "Change nm, cm, kHz ... to m and Hz.", "Use v = f lambda (or T = 1/f).", "Solve and round." },
    warn = { "nm = 10^-9 m.", "Say light or sound if you don't type the speed." } },
}

---------------------------------------------------------------- Snell's law
local SNL
SNL = topic {
  id = "snell", name = "Snell's law (refraction)", word = "snell", ghint = "like n1 = 1.00, n2 = 1.50, theta1 = 30 deg", fhint = "theta2, theta1, n2, n1 or tc",
  example = "snell n1 = 1.00 n2 = 1.50 theta1 = 30 deg find theta2",
  hint = "Give three of n1, n2, theta1, theta2. For the critical angle give n1 and n2.",
  kw = { "snell", "refract", "critical angle", "total internal" },
  vars = { { "theta2", "", "angle of refraction", "ang" }, { "theta1", "", "angle of incidence", "ang" }, { "n1", "", "index 1" }, { "n2", "", "index 2" },
    { "tc", "", "critical angle", "ang" } },
  alias = { thetac = "tc" },
  eqs = function()
    local sn = E("n1*sin(theta1) = n2*sin(theta2)", { theta2 = "asin(n1*sin(theta1)/n2)", theta1 = "asin(n2*sin(theta2)/n1)",
      n1 = "n2*sin(theta2)/sin(theta1)", n2 = "n1*sin(theta1)/sin(theta2)" })
    sn.why = "Light bends toward the normal in the slower (higher n) material."
    return { sn, E("tc = asin(n2/n1)", { tc = "asin(n2/n1)", n2 = "n1*sin(tc)", n1 = "n2/sin(tc)" }) }
  end,
  nan = function(T, vals, st, r)
    if T == "theta2" and vals.n1.v > vals.n2.v then
      local s = vals.n1.v * math.sin(vals.theta1.v) / vals.n2.v
      C.step(st, "No refracted ray", "sin(theta2) = " .. X.show(s, 4), "A sine can't be more than 1, so no angle fits.")
      local tc = math.asin(vals.n2.v / vals.n1.v) * 180 / PI
      C.step(st, "Critical angle", "tc = asin(n2/n1) = " .. X.show(tc, 4) .. DEG, "Past this angle in the denser material, light can't get out.")
      C.step(st, "Total internal reflection", "theta1 = " .. X.show(vals.theta1.v * 180 / PI, 4) .. DEG .. " > tc", "All the light reflects back; none refracts.").key = true
      return "Total internal reflection"
    end
  end,
  formula = { "n1 sin(theta1) = n2 sin(theta2)", "n = c/v", "Critical angle: sin(tc) = n2/n1 (n1 > n2)", "Total internal reflection past tc" },
  teach = { spot = "Light going from one material into another: indexes n and angles.",
    plan = { "Write n1 sin(theta1) = n2 sin(theta2).", "Solve for the unknown (take asin for an angle).", "If sin would be over 1, it is total internal reflection." },
    warn = { "Angles are measured from the normal, not the surface.", "Total internal reflection needs n1 > n2." } },
}

---------------------------------------------------------------- lenses and mirrors
local LEN
LEN = topic {
  id = "lens", name = "Lenses and mirrors", word = "lens", ghint = "like f = 10 cm, do = 30 cm", fhint = "di, do or f",
  example = "lens f = 10 cm do = 30 cm",
  hint = "Give two of f, do, di (f is negative for a diverging lens or convex mirror).",
  kw = { "lens", "mirror", "focal" },
  vars = { { "di", "m", "image distance" }, { "do", "m", "object distance" }, { "f", "m", "focal length" }, { "M", "", "magnification" }, { "ho", "m", "object height" }, { "hi", "m", "image height" } },
  alias = { s = "do" },
  eqs = function()
    return { E("1/f = 1/do + 1/di", { f = "1/(1/do + 1/di)", ["do"] = "1/(1/f - 1/di)", di = "1/(1/f - 1/do)" }),
      E("M = -di/do", { M = "-di/do" }), E("hi = M*ho", { hi = "M*ho" }) }
  end,
  post = function(T, q, st, vals, r)
    if not (vals.di and vals["do"]) then return end
    local m = -vals.di.v / vals["do"].v
    local M = { v = m, u = "", sf = q.sf }
    vals.M = M
    C.step(st, "Magnification", "M = -di/do", "Negative M means the image is upside down.")
    C.step(st, "Substitute", "M = -" .. disp(vals.di) .. "/" .. disp(vals["do"]))
    C.step(st, "Calculate", "M = " .. X.show(m, 4))
    local what = { vals.di.v > 0 and "real" or "virtual", m > 0 and "upright" or "inverted", math.abs(m) > 1 and "enlarged" or (math.abs(m) < 1 and "reduced" or "same size") }
    C.step(st, "The image is", table.concat(what, ", "), "di > 0: real (can be caught on a screen). M < 0: inverted.").key = true
    if vals.ho then C.step(st, "Image height", "hi = " .. X.show(m * vals.ho.v, 4) .. " m", "hi = M ho.") end
  end,
  formula = { "1/f = 1/do + 1/di", "M = -di/do = hi/ho", "di > 0: real. di < 0: virtual", "M < 0: inverted" },
  teach = { spot = "A lens or mirror with a focal length and an object distance.",
    plan = { "Change cm to m.", "Use 1/f = 1/do + 1/di and solve for the unknown.", "M = -di/do tells real or virtual, upright or inverted, bigger or smaller." },
    warn = { "Add the reciprocals, not the distances.", "Diverging lens and convex mirror: f is negative." } },
}

---------------------------------------------------------------- momentum and impulse
local MOM = topic {
  id = "momentum", name = "Momentum and impulse", word = "momentum", ghint = "like m = 5.0 kg, v = 3.0 m/s", fhint = "p, J, v or m",
  example = "m = 5.0 kg v = 3.0 m/s find p",
  hint = "Try p = m v, J = F t, J = m (v - v0).",
  kw = { "momentum", "impulse" },
  vars = { { "p", "kg*m/s", "momentum" }, { "J", "N*s", "impulse" }, { "m", "kg", "mass" }, { "v", "m/s", "speed" }, { "v0", "m/s", "starting speed" },
    { "F", "N", "force" }, { "t", "s", "time" } },
  eqs = function()
    return { E("p = m*v", { p = "m*v", m = "p/v", v = "p/m" }), E("J = F*t", { J = "F*t", F = "J/t", t = "J/F" }),
      E("J = m*(v - v0)", { J = "m*(v - v0)", m = "J/(v - v0)", v = "v0 + J/m", v0 = "v - J/m" }) }
  end,
  formula = { "p = m v", "J = F t", "J = change in p = m (v - v0)" },
  teach = { spot = "Mass and speed (momentum), or a force acting for a time (impulse).",
    plan = { "p = m v in kg*m/s.", "Impulse J = F t equals the change in momentum.", "Chain them: F t = m (v - v0)." },
    warn = { "Direction matters: use negative for the opposite way.", "1 N*s = 1 kg*m/s." } },
}

-- 1D collisions
local COL
COL = topic {
  id = "collision", name = "Collisions (1D)", word = "collision", ghint = "like m1 = 2.0 kg, v1 = 3.0 m/s, m2 = 1.0 kg, v2 = 0 m/s", fhint = "vf, u1 or u2",
  example = "collision m1 = 2.0 kg v1 = 3.0 m/s m2 = 1.0 kg v2 = 0 m/s stick",
  hint = "Give m1, v1, m2 (and v2 if it moves). Say stick (inelastic) or elastic.",
  kw = { "collision", "collide", "inelastic", "elastic", "stick", "bounce" },
  vars = { { "vf", "m/s", "speed after (stuck together)" }, { "u1", "m/s", "speed of object 1 after" }, { "u2", "m/s", "speed of object 2 after" },
    { "m1", "kg", "mass 1" }, { "v1", "m/s", "speed 1 before" }, { "m2", "kg", "mass 2" }, { "v2", "m/s", "speed 2 before" } },
  defaults = function(r) if r.vals.m2 and not r.vals.v2 then note(COL, r, "v2", { v = 0, u = "m/s" }, "No v2 given: object 2 starts at rest.") end end,
  auto = function(r)
    local s = r.raw:lower()
    if s:find("stick") or s:find("inelastic") or s:find("together") then return { vf = 1 } end
    if s:find("elastic") or s:find("bounce") then return { u1 = 1, u2 = 1 } end
    return { vf = 1, u1 = 1, u2 = 1 }
  end,
  eqs = function()
    local a = E("m1*v1 + m2*v2 = (m1 + m2)*vf", { vf = "(m1*v1 + m2*v2)/(m1 + m2)" })
    a.why = "Stuck together: momentum is conserved and both move at vf."
    local b = E("u1 = ((m1 - m2)*v1 + 2*m2*v2)/(m1 + m2)", { u1 = "((m1 - m2)*v1 + 2*m2*v2)/(m1 + m2)" })
    b.why = "Elastic: momentum and kinetic energy are both conserved."
    return { a, b, E("u2 = ((m2 - m1)*v2 + 2*m1*v1)/(m1 + m2)", { u2 = "((m2 - m1)*v2 + 2*m1*v1)/(m1 + m2)" }) }
  end,
  post = function(T, q, st, vals)
    local m1, m2, v1, v2 = vals.m1.v, vals.m2.v, vals.v1.v, vals.v2.v
    local pb = m1 * v1 + m2 * v2
    local function good(a, b) return math.abs(a - b) <= 1e-9 * math.max(1, math.abs(a)) and "ok" or "bad" end
    if T == "vf" then
      C.step(st, "Check: momentum before = after", X.show(pb, 6) .. " = " .. X.show((m1 + m2) * q.v, 6)).check = good(pb, (m1 + m2) * q.v)
    else
      local u1 = ((m1 - m2) * v1 + 2 * m2 * v2) / (m1 + m2)
      local u2 = ((m2 - m1) * v2 + 2 * m1 * v1) / (m1 + m2)
      C.step(st, "Check: momentum before = after", X.show(pb, 6) .. " = " .. X.show(m1 * u1 + m2 * u2, 6)).check = good(pb, m1 * u1 + m2 * u2)
      local kb, ka = (m1 * v1 ^ 2 + m2 * v2 ^ 2) / 2, (m1 * u1 ^ 2 + m2 * u2 ^ 2) / 2
      C.step(st, "Check: kinetic energy before = after", X.show(kb, 6) .. " = " .. X.show(ka, 6)).check = good(kb, ka)
    end
  end,
  formula = { "Momentum is conserved: m1 v1 + m2 v2 = m1 u1 + m2 u2", "Stick together: vf = (m1 v1 + m2 v2)/(m1 + m2)",
    "Elastic: u1 = ((m1 - m2) v1 + 2 m2 v2)/(m1 + m2)", "Elastic: u2 = ((m2 - m1) v2 + 2 m1 v1)/(m1 + m2)" },
  teach = { spot = "Two objects hit each other along a line; asks for speeds after.",
    plan = { "Total momentum before = total after.", "Stick together: one final speed vf.", "Elastic: kinetic energy is also conserved; use the two speed formulas." },
    warn = { "Give velocities a sign: opposite directions are negative.", "Stuck together loses kinetic energy; elastic keeps it." } },
}

---------------------------------------------------------------- thermal
local THM
THM = topic {
  id = "thermal", name = "Heat (Q = m c dT)", word = "heat", ghint = "like m = 250 g, T1 = 20 C, T2 = 80 C, water", fhint = "Q, m, c, dT or L",
  example = "water m = 250 g T1 = 20 C T2 = 80 C find Q",
  hint = "Give Q = m c dT letters (say water for c), or m and L for a phase change (say melting or boiling).",
  kw = { "specific heat", "heat", "latent", "melt", "boil", "freez", "fusion", "vaporization", "calorimetry" },
  vars = { { "Q", "J", "heat" }, { "m", "kg", "mass" }, { "c", "J/(kg*K)", "specific heat" }, { "dT", "C", "temperature change", "diff" },
    { "T1", "C", "starting temperature", "abs" }, { "T2", "C", "final temperature", "abs" }, { "L", "J/kg", "latent heat" } },
  defaults = function(r, ctx)
    local fus = X.has(ctx, "melt", "fusion", "freez")
    local vap = X.has(ctx, "boil", "vapor", "condens", "evaporat")
    r.phase = fus or vap
    if r.phase then
      if not r.vals.L and r.find ~= "L" then
        note(THM, r, "L", { v = fus and 3.34e5 or 2.26e6, u = "J/kg" }, "Water: " .. (fus and "fusion 334 J/g" or "vaporization 2260 J/g") .. " = " .. (fus and "334000" or "2260000") .. " J/kg.")
      end
    elseif X.has(ctx, "water", "ice", "steam") and not r.vals.c and r.find ~= "c" then
      note(THM, r, "c", { v = 4184, u = "J/(kg*K)" }, "Liquid water: 4.184 J/(g*C) = 4184 J/(kg*K).")
    end
  end,
  eqs = function(r)
    local a = E("Q = m*c*dT", { Q = "m*c*dT", m = "Q/(c*dT)", c = "Q/(m*dT)", dT = "Q/(m*c)" })
    local b = E("Q = m*L", { Q = "m*L", m = "Q/L", L = "Q/m" })
    local d = E("dT = T2 - T1", { dT = "T2 - T1", T2 = "T1 + dT", T1 = "T2 - dT" })
    if r.phase then return { b, a, d } end
    return { a, d, b }
  end,
  formula = { "Q = m c dT", "dT = T2 - T1", "Phase change: Q = m L", "Water: c = 4.184 J/(g C); fusion 334 J/g; vaporization 2260 J/g" },
  teach = { spot = "Heat added to a mass, a temperature change, or melting or boiling.",
    plan = { "Change g to kg and F or K to C where needed.", "Use Q = m c dT while the temperature changes, Q = m L while it melts or boils.", "Solve and round." },
    warn = { "During a phase change the temperature stays put.", "c of water is 4184 J/(kg*K)." } },
}

---------------------------------------------------------------- cards
local function card(id, name, body) C.card { id = "card-" .. id, group = G, name = name, body = body } end

card("phys-kinematics", "Motion formulas", [[
# Kinematics
Constant acceleration, SI units.
- **v = v0 + a t** (no d)
- **d = v0 t + 1/2 a t^2** (no v)
- **v^2 = v0^2 + 2 a d** (no t)
- **d = (v0 + v)/2 t** (no a)

## Letters
- **v0** start speed, m/s
- **v** end speed, m/s
- **a** acceleration, m/s^2
- **d** distance, m
- **t** time, s
- **g** 9.8 m/s^2 (free fall, down +)

## Projectile
- **vx = v0 cos(theta)**, **vy = v0 sin(theta)**
- **t = (vy + sqrt(vy^2 + 2 g h))/g**
- **R = vx t**, **H = h + vy^2/(2 g)**

Try [Motion](solvr:kinematics) and [Projectile](solvr:projectile).]])

card("phys-forces", "Force formulas", [[
# Forces
- **F = m a** (net force)
- **W = m g** weight
- **f = mu N** friction
- **Fnet = F - f**

## Letters
- **F, W, f, N** force, N
- **m** mass, kg
- **a** acceleration, m/s^2
- **mu** friction coefficient (no unit)
- **g** 9.8 m/s^2

## Incline
- **N = m g cos(theta)**
- **Fp = m g sin(theta)**
- **a = g (sin(theta) - mu cos(theta))**

Try [Forces](solvr:forces) and [Incline](solvr:incline).]])

card("phys-energy", "Energy and power formulas", [[
# Energy, work, power
- **KE = 1/2 m v^2**
- **PE = m g h**
- **W = F d cos(theta)**
- **P = W/t**
- **PEs = 1/2 k x^2** spring
- Conserved: **v = sqrt(2 g h)** from rest

## Letters
- **KE, PE, W** energy, J
- **P** power, W
- **m** kg, **v** m/s, **h** m, **d** m
- **F** N, **t** s
- **k** N/m, **x** m

Try [Energy, work, power](solvr:energy).]])

card("phys-circuits", "Circuit formulas", [[
# Circuits
- **V = I R**
- **P = V I = I^2 R = V^2/R**
- Series: **Rt = R1 + R2 + ...**
- Parallel: **1/Rt = 1/R1 + 1/R2 + ...**

## Letters
- **V** voltage, V
- **I** current, A
- **R** resistance, ohm
- **P** power, W

Series: same current, voltages add. Parallel: same voltage, currents add.

Try [Ohm's law and power](solvr:circuits) and [Series and parallel](solvr:resistors).]])

card("phys-waves", "Waves and optics formulas", [[
# Waves
- **v = f lambda**
- **T = 1/f**
- Light: **c = 2.998*10^8 m/s**

## Refraction
- **n1 sin(theta1) = n2 sin(theta2)**
- Critical angle: **sin(tc) = n2/n1**

## Lenses and mirrors
- **1/f = 1/do + 1/di**
- **M = -di/do = hi/ho**
- di > 0 real, di < 0 virtual, M < 0 inverted

## Letters
- **v** m/s, **f** Hz, **lambda** m, **T** s
- **n** index (no unit), angles in degrees
- **f, do, di, ho, hi** m

Try [Waves and light](solvr:waves), [Snell's law](solvr:snell), [Lenses and mirrors](solvr:lens).]])

card("phys-momentum", "Momentum formulas", [[
# Momentum
- **p = m v**
- **J = F t = m (v - v0)**
- Conserved: **m1 v1 + m2 v2 = m1 u1 + m2 u2**
- Stick: **vf = (m1 v1 + m2 v2)/(m1 + m2)**
- Elastic: **u1 = ((m1 - m2) v1 + 2 m2 v2)/(m1 + m2)**
- Elastic: **u2 = ((m2 - m1) v2 + 2 m1 v1)/(m1 + m2)**

## Letters
- **p** kg*m/s, **J** N*s
- **m** kg, **v** m/s
- **F** N, **t** s

Try [Momentum and impulse](solvr:momentum) and [Collisions](solvr:collision).]])

card("phys-thermal", "Heat formulas", [[
# Heat
- **Q = m c dT**
- **dT = T2 - T1**
- **Q = m L** (phase change)

## Letters
- **Q** heat, J
- **m** mass, kg
- **c** specific heat, J/(kg*K)
- **L** latent heat, J/kg
- **dT** change in C or K

## Water
- **c** 4.184 J/(g C) = 4184 J/(kg*K)
- **fusion** 334 J/g
- **vaporization** 2260 J/g

Try [Heat](solvr:thermal).]])

card("phys-si", "SI units and prefixes", [[
# SI base units
- **m** metre (length)
- **kg** kilogram (mass)
- **s** second (time)
- **A** ampere (current)
- **K** kelvin (temperature)
- **mol** mole (amount)

## Derived
- **N** = kg*m/s^2 (force)
- **J** = N*m (energy, work)
- **W** = J/s (power)
- **Pa** = N/m^2 (pressure)
- **Hz** = 1/s (frequency)
- **V** = J/C (voltage)
- **ohm** = V/A (resistance)

## Prefixes
- **G** 10^9, **M** 10^6, **k** 10^3
- **c** 10^-2, **m** 10^-3
- **u** 10^-6, **n** 10^-9, **p** 10^-12

Remember: g is 10^-3 kg. Change units first, then use the formulas.]])
