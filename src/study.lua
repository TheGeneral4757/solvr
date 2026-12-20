-- Study stats: what was solved, by solver, topic (group) and ISO week. Kept in state.stats (docs/state.md).
local M = {}

local KEEP_WEEKS = 8

-- Seconds since 1970 from the clock, or nil when it is not set (the calculator may have no date).
function M.now()
  local ok, t = pcall(function() return os.time() end)
  if ok and type(t) == "number" and t > 1.5e9 then return t end
end

-- Days since 1970-01-01 -> year (civil calendar).
local function yearOf(days)
  local z = days + 719468
  local era = math.floor(z / 146097)
  local doe = z - era * 146097
  local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
  local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
  local mp = math.floor((5 * doy + 2) / 153)
  local m = mp < 10 and mp + 3 or mp - 9
  return yoe + era * 400 + (m <= 2 and 1 or 0)
end
local function daysOfJan1(y)
  y = y - 1
  return 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) - 719162
end

-- "2026-W51" for epoch seconds t (ISO 8601 week, Monday first).
function M.weekKey(t)
  if not t then return nil end
  local days = math.floor(t / 86400)
  local wd = (days + 3) % 7 -- Monday = 0
  local thu = days - wd + 3 -- the Thursday of this week decides the year
  local y = yearOf(thu)
  return string.format("%d-W%02d", y, math.floor((thu - daysOfJan1(y)) / 7) + 1)
end

function M.new() return { n = 0, s = {}, g = {}, w = {} } end

-- Count one solve. group = the solver's group name; t = epoch seconds (nil: no week).
function M.count(st, id, group, t)
  st.n = st.n + 1
  st.s[id] = (st.s[id] or 0) + 1
  if group then st.g[group] = (st.g[group] or 0) + 1 end
  local wk = M.weekKey(t)
  if wk then
    local w = st.w[wk] or {}
    st.w[wk] = w
    w[id] = (w[id] or 0) + 1
    local keys = {}
    for k in pairs(st.w) do keys[#keys + 1] = k end
    table.sort(keys)
    for i = 1, #keys - KEEP_WEEKS do st.w[keys[i]] = nil end
  end
end

-- Keep only well-formed saved stats (older saves have none).
function M.clean(t)
  local st = M.new()
  if type(t) ~= "table" then return st end
  local function cnt(v) return type(v) == "number" and v >= 1 and v < 1e7 and math.floor(v) or nil end
  st.n = cnt(t.n) or 0
  for _, k in ipairs({ "s", "g" }) do
    if type(t[k]) == "table" then
      for name, v in pairs(t[k]) do if type(name) == "string" and cnt(v) then st[k][name] = cnt(v) end end
    end
  end
  if type(t.w) == "table" then
    for wk, row in pairs(t.w) do
      if type(wk) == "string" and wk:match("^%d%d%d%d%-W%d%d$") and type(row) == "table" then
        local r = {}
        for id, v in pairs(row) do if type(id) == "string" and cnt(v) then r[id] = cnt(v) end end
        st.w[wk] = r
      end
    end
  end
  return st
end

-- Sorted { {name, count}, ... } from a name -> count table, biggest first.
function M.ranked(map)
  local l = {}
  for k, v in pairs(map) do l[#l + 1] = { k, v } end
  table.sort(l, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
  return l
end

-- Weeks newest first: { {week, total}, ... }.
function M.weeks(st)
  local l = {}
  for wk, row in pairs(st.w) do
    local n = 0
    for _, v in pairs(row) do n = n + v end
    l[#l + 1] = { wk, n }
  end
  table.sort(l, function(a, b) return a[1] > b[1] end)
  return l
end

return M
