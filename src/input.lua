-- Reads what the user typed (worksheet style) into a problem context.
local F = req("frac")
local P = req("poly")
local M = {}

local NUM = "%-?%d*%.?%d+"

local function num(s)
  local a, b = s:match("^(%-?[%d%.]+)/([%d%.]+)$")
  if a then return F.parse(a:gsub("^%-", "")) * (a:sub(1, 1) == "-" and -1 or 1) / F.parse(b) end
  local neg = s:sub(1, 1) == "-"
  local v = F.parse(neg and s:sub(2) or s)
  return neg and -v or v
end
M.num = num

local REPL = {
  { "\226\136\146", "-" }, -- minus sign
  { "\226\128\147", "-" }, { "\226\128\148", "-" }, -- dashes
  { "\195\151", "*" }, { "\194\183", "*" }, { "\226\128\162", "*" }, { "\226\136\153", "*" },
  { "\195\183", "/" },
  { "\194\178", "^2" }, { "\194\179", "^3" },
  { "\226\128\139", "" },
}

local HINTS = {
  { "slope%-intercept", "si" }, { "slope intercept", "si" }, { "y%s*=%s*mx%s*%+%s*b", "si" },
  { "point%-slope", "ps" }, { "point slope", "ps" },
  { "x%-intercepts?", "xint" }, { "y%-intercepts?", "yint" }, { "intercepts?", "int" },
  { "perpendicular", "perp" }, { "perp", "perp" },
  { "parallel", "par" }, { "par", "par" },
  { "standard", "std" },
  { "factori?[sz]?e?d?", "factor" },
  { "expand", "expand" }, { "distribute", "expand" }, { "foil", "expand" }, { "multiply", "expand" }, { "product", "expand" },
  { "simplify", "simplify" }, { "combine", "simplify" },
  { "substitution", "subs" }, { "substitute", "subs" }, { "elimination", "elim" }, { "eliminate", "elim" },
  { "system", "system" },
  { "slope", "slope" },
  { "line", "line" },
  { "solve", "solve" },
}

local STOP2 = { to = 1, of = 1, is = 1, an = 1, at = 1, by = 1, ["in"] = 1, on = 1, ["if"] = 1, be = 1, as = 1, ["or"] = 1, it = 1, so = 1, ["do"] = 1, me = 1 }

-- Split "y = 2x + 1 3x + y = 5" into two equations at the space that gives one '=' each side.
local function splitEqs(chunk)
  local _, n = chunk:gsub("=", "")
  if n < 2 then return { chunk } end
  for i = 2, #chunk - 1 do
    if chunk:sub(i, i):match("%s") then
      local a, b = chunk:sub(1, i - 1), chunk:sub(i + 1)
      local _, na = a:gsub("=", "")
      local _, nb = b:gsub("=", "")
      local la, rb = a:match("(%S)%s*$"), b:match("^%s*(%S)")
      if na == 1 and nb == 1 and la and rb and la:match("[%w%)]") and rb:match("[%w%(%-]")
        and not a:match("=%s*$") and not b:match("^%s*=") then
        local rest = splitEqs(b)
        table.insert(rest, 1, a)
        return rest
      end
    end
  end
  return { chunk }
end

function M.read(raw)
  local ctx = { raw = raw, points = {}, eqs = {}, exprs = {}, hints = {}, errors = {} }
  local s = raw
  for _, r in ipairs(REPL) do s = s:gsub(r[1], r[2]) end
  -- lowercase words only; single letters keep case (A and a are different variables)
  s = " " .. s:gsub("%a%a+", string.lower) .. " "

  -- "solve for y", slope values, then hint words
  s = s:gsub("solve%s+for%s+(%a)[^%a]", function(v) ctx.solvefor = v; ctx.hints.solve = true; return " ; " end)
  s = s:gsub("slope%s+of%s+(" .. NUM .. "/?%d*)", function(v) ctx.slope = num(v); return " ; " end)
  s = s:gsub("slope%s*[=:]?%s*(" .. NUM .. "/?%d*)(%s*,?)", function(v, after)
    if after:find(",") then return nil end -- "slope -2,-4 3,-9" is points, not a slope value
    ctx.slope = num(v)
    return " ; "
  end)
  s = s:gsub("%sand%s", " ; ")
  local wordy = false
  for _, h in ipairs(HINTS) do
    s = s:gsub("%f[%a]" .. h[1] .. "%f[%A]", function() ctx.hints[h[2]] = true; wordy = true; return " " end)
  end

  -- points in parentheses
  s = s:gsub("%(%s*(" .. NUM .. "/?%d*)%s*,%s*(" .. NUM .. "/?%d*)%s*%)", function(a, b)
    ctx.points[#ctx.points + 1] = { x = num(a), y = num(b) }
    return " ; "
  end)

  -- points without parentheses next to other things: "2x+y=6 4,-4" (needs spaces around it)
  s = s:gsub("%s(" .. NUM .. "/?%d*),%s?(" .. NUM .. "/?%d*)%f[%s]", function(a, b)
    ctx.points[#ctx.points + 1] = { x = num(a), y = num(b) }
    return " ; "
  end)

  -- drop leftover words and punctuation
  s = s:gsub("%a%a%a+", function() wordy = true; return " " end)
  s = s:gsub("%f[%a]%a%a%f[%A]", function(w) if STOP2[w] then wordy = true; return " " end end)
  if wordy then s = s:gsub("%s[ai]%s", " ") end
  s = s:gsub("[%?!:\"']", " "):gsub("%.(%D)", " %1")

  -- bare points: "-8,5 -4,0"
  if #ctx.points == 0 and not s:find("=") and not s:find("%a") then
    local nums = {}
    for v in s:gmatch(NUM .. "/?%d*") do nums[#nums + 1] = v end
    local _, commas = s:gsub(",", "")
    if #nums >= 2 and #nums % 2 == 0 and commas >= 1 then
      for i = 1, #nums, 2 do ctx.points[#ctx.points + 1] = { x = num(nums[i]), y = num(nums[i + 1]) } end
      s = ""
    end
  end

  for chunk in s:gmatch("[^;,]+") do
    if chunk:find("%S") then
      for _, part in ipairs(splitEqs(chunk)) do
        local ok, err = pcall(function()
          local l, r = part:match("^(.-)=(.*)$")
          if l then
            if not l:find("%S") or not r:find("%S") then error("one side of = is empty", 0) end
            local la, ra = P.parse(l), P.parse(r)
            local e = { la = la, ra = ra, L = P.fromAst(la), R = P.fromAst(ra), text = part }
            local lv = P.vars(e.L)
            local rc = P.constVal(e.R)
            if #lv == 1 and lv[1] == "m" and P.degree(e.L) == 1 and rc then
              ctx.slope = rc / P.coef(e.L, { m = 1 })
            else
              ctx.eqs[#ctx.eqs + 1] = e
            end
          else
            local a = P.parse(part)
            ctx.exprs[#ctx.exprs + 1] = { ast = a, p = P.fromAst(a), text = part }
          end
        end)
        if not ok then ctx.errors[#ctx.errors + 1] = err end
      end
    end
  end
  return ctx
end

-- Helpers for solvers.
function M.linearIn(p, vars)
  for _, t in pairs(p.t) do
    local d = P.mdeg(t.v)
    if d > 1 then return false end
    for n in pairs(t.v) do
      local ok = false
      for _, v in ipairs(vars) do if v == n then ok = true end end
      if not ok then return false end
    end
  end
  return true
end

-- Equation as one polynomial (lhs - rhs).
function M.side0(e) return P.sub(e.L, e.R) end

-- Variables used in an equation.
function M.eqVars(e)
  local s, l = {}, {}
  for _, v in ipairs(P.vars(e.L)) do s[v] = true end
  for _, v in ipairs(P.vars(e.R)) do s[v] = true end
  for v in pairs(s) do l[#l + 1] = v end
  table.sort(l)
  return l
end

return M
