-- Writes docs/solver-catalog.md from the solver registry. Run: lua5.1 tools/catalog.lua
local root = arg[0]:match("^(.*)/tools/") or "."
package.path = root .. "/src/?.lua;" .. package.path
req = require
for _, m in ipairs(dofile(root .. "/src/modules.lua").solvers) do require(m) end
local C = require("core")
local out = { "# Solver catalog", "",
  "Generated from the code by `tools/catalog.lua`. Every example here is tested: it must pick its solver and solve (`test/bank.lua`).", "",
  "On the calculator, press the group's digit on the home screen, then the solver's digit, and fill in the boxes. Or press tab and type the example the worksheet way.", "" }
for _, g in ipairs(C.groups) do
  local rows = g.list -- in list order, so the keys match the calculator (cards, screens and shared solvers too)
  if #rows > 0 then
    out[#out + 1] = "## " .. (g.key ~= "" and g.key .. " " or "") .. g.name
    out[#out + 1] = ""
    out[#out + 1] = "| Key | Solver | Type in the box | Formulas (key 3) |"
    out[#out + 1] = "|---|---|---|---|"
    for i, s in ipairs(rows) do
      local f = s.formula and table.concat(s.formula, "; ") or ""
      local key = i <= 9 and tostring(i) or (i == 10 and "0" or "arrows")
      local name = s.name .. (s.card and " (card)" or (s.screen and " (screen)" or (s.group ~= g.name and " (also in " .. s.group .. ")" or "")))
      local ex = s.example and ("`" .. s.example:gsub("|", "\\|") .. "`") or ""
      out[#out + 1] = string.format("| %s | %s | %s | %s |", key, name, ex, (f:gsub("|", "\\|")))
    end
    out[#out + 1] = ""
  end
end
local fh = assert(io.open(root .. "/docs/solver-catalog.md", "w"))
fh:write(table.concat(out, "\n"))
fh:close()
print("wrote docs/solver-catalog.md (" .. #C.solvers .. " solvers)")
