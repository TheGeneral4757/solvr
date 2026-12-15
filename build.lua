-- Bundle src/ into dist/solver.lua (one file, as the Nspire needs). Run: lua5.1 build.lua
local root = arg[0]:match("^(.*)/build%.lua$") or "."
local mods = dofile(root .. "/src/modules.lua")
local out = {
  'platform.apilevel = "2.4"',
  "-- Solver for TI-Nspire CX II CAS. Built from src/ by build.lua; do not edit.",
  "local __m, __c = {}, {}",
  "local function req(n) local v = __c[n]; if v == nil then v = __m[n](); __c[n] = v end; return v end",
}
local function add(name)
  local f = assert(io.open(root .. "/src/" .. name .. ".lua"))
  out[#out + 1] = "__m[\"" .. name .. "\"] = function()\n" .. f:read("*a") .. "\nend"
  f:close()
end
for _, m in ipairs(mods.core) do add(m) end
for _, m in ipairs(mods.solvers) do add(m) end
add("app")
for _, m in ipairs(mods.core) do out[#out + 1] = 'req("' .. m .. '")' end
for _, m in ipairs(mods.solvers) do out[#out + 1] = 'req("' .. m .. '")' end
out[#out + 1] = 'req("app")'
os.execute("mkdir -p '" .. root .. "/dist'")
local f = assert(io.open(root .. "/dist/solver.lua", "w"))
f:write(table.concat(out, "\n"), "\n")
f:close()
print("wrote dist/solver.lua")
