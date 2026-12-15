-- Usage: lua5.1 test/try.lua "problem text" [solver-id]
local root = arg[0]:match("^(.*)/test/") or "."
package.path = root .. "/src/?.lua;" .. package.path
req = require
for _, m in ipairs(dofile(root .. "/src/modules.lua").solvers) do require(m) end
local C, I = require("core"), require("input")

local function show(r)
  print("  [" .. r.title .. "]" .. (r.key and ("  " .. r.key) or ""))
  for i, v in ipairs(r.variants) do
    print(string.format("  %s%s: %s", i == (r.default or 1) and "*" or " ", v.label, v.answer))
  end
  local v = r.variants[r.default or 1]
  for _, s in ipairs(v.steps) do print(string.format("      %-24s %s", s[1], s[2])) end
end

local text, id = arg[1], arg[2]
local ctx = I.read(text)
print("> " .. text)
if #ctx.errors > 0 then print("  errors: " .. table.concat(ctx.errors, "; ")) end
if id then show(C.byId(id).solve(ctx)) return end
local ch = C.choose(ctx)
if ch.auto then show(ch.auto.solve(ctx))
elseif ch.list then
  for i, s in ipairs(ch.list) do print("  " .. i .. " " .. s.name) end
else print("  nothing detected") end
