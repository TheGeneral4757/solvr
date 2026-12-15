-- Bundle src/ into dist/solvr.lua (one file, as the Nspire needs). Run: lua5.1 build.lua
local root = arg[0]:match("^(.*)/build%.lua$") or "."
local mods = dofile(root .. "/src/modules.lua")
local out = {
  'platform.apilevel = "2.4"',
  "-- Solvr for TI-Nspire CX II CAS. Copyright (c) 2026 James Thiessen. GPL-3.0.",
  "-- Built from src/ by build.lua; do not edit.",
  "local __m, __c = {}, {}",
  "local function req(n) local v = __c[n]; if v == nil then v = __m[n](); __c[n] = v end; return v end",
}
local function add(name)
  local f = assert(io.open(root .. "/src/" .. name .. ".lua"))
  out[#out + 1] = "__m[\"" .. name .. "\"] = function()\n" .. f:read("*a") .. "\nend"
  f:close()
end

-- build info: date, commit, test count, what's new
local function sh(cmd)
  local p = io.popen(cmd)
  local s = p and p:read("*a") or ""
  if p then p:close() end
  return (s:gsub("%s+$", ""))
end
local commit = sh("git -C '" .. root .. "' rev-parse --short HEAD 2>/dev/null")
local tests = sh("cat '" .. root .. "/dist/tests.txt' 2>/dev/null")
local news, version = {}, nil
local cl = io.open(root .. "/src/core.lua"):read("*a")
version = cl:match('VERSION = "([^"]+)"')
local sections, cur = {}, nil
for line in io.lines(root .. "/CHANGELOG.md") do
  local h = line:match("^## %[([^%]]+)%]")
  if h then cur = {}; sections[h] = cur
  elseif cur and line:match("^%- ") then cur[#cur + 1] = line:sub(3) end
end
news = (sections[version] and #sections[version] > 0) and sections[version] or sections.Unreleased or {}
local function q(s) return string.format("%q", s) end
local nl = {}
for _, n in ipairs(news) do nl[#nl + 1] = q(n) end
out[#out + 1] = "__m[\"buildinfo\"] = function() return { date = " .. q(os.date("%Y-%m-%d")) .. ", commit = " .. q(commit ~= "" and commit or "dev") ..
  ", tests = " .. q(tests ~= "" and tests or "?") .. ", news = { " .. table.concat(nl, ", ") .. " } } end"

for _, m in ipairs(mods.core) do add(m) end
for _, m in ipairs(mods.solvers) do add(m) end
for _, m in ipairs(mods.ui) do add(m) end
add("app")
for _, m in ipairs(mods.core) do out[#out + 1] = 'req("' .. m .. '")' end
for _, m in ipairs(mods.solvers) do out[#out + 1] = 'req("' .. m .. '")' end
out[#out + 1] = 'req("app")'
os.execute("mkdir -p '" .. root .. "/dist'")
local o = assert(io.open(root .. "/dist/solvr.lua", "w"))
o:write(table.concat(out, "\n"), "\n")
o:close()
print("wrote dist/solvr.lua")
