-- Teach mode: a short paged lesson built from a solved problem and its steps.
local TE = {}

local WORDS = {
  { "slope", "How steep a line is: rise over run, the change in y divided by the change in x." },
  { "intercept", "Where a graph crosses an axis. The y-intercept has x = 0; the x-intercept has y = 0." },
  { "coefficient", "The number multiplied by a letter, like the 3 in 3x." },
  { "like terms", "Terms with the same letter part, like 3x and 5x. You can add them." },
  { "distribute", "Multiply the outside number by every term inside the parentheses." },
  { "factor", "Write as a product (things multiplied together)." },
  { "gcf", "Greatest common factor: the biggest thing that divides every term." },
  { "discriminant", "b^2 - 4ac. It tells how many real solutions a quadratic has." },
  { "vertex", "The turning point of a parabola: its lowest or highest point." },
  { "axis of symmetry", "The vertical line through the vertex that splits the parabola in half." },
  { "extraneous", "An answer that comes out of the algebra but does not work in the original problem." },
  { "domain", "All the x values you are allowed to put in." },
  { "range", "All the y values that can come out." },
  { "inverse", "The function that undoes the original one (swap x and y)." },
  { "composition", "Putting one function inside another, like f(g(x))." },
  { "interval", "A stretch of numbers written with brackets, like (-2, 3]. [ ] includes the end, ( ) doesn't." },
  { "reciprocal", "Flip a fraction upside down: the reciprocal of 2/3 is 3/2." },
  { "perpendicular", "Lines that meet at a right angle. Their slopes are negative reciprocals." },
  { "parallel", "Lines that never meet. They have the same slope." },
  { "standard form", "A line written as Ax + By = C with whole numbers and A positive." },
  { "slope-intercept", "A line written as y = mx + b: m is the slope, b is the y-intercept." },
  { "point-slope", "A line written as y - y1 = m(x - x1) using a point and the slope." },
  { "quadratic", "An equation or expression with x^2 as the highest power." },
  { "binomial", "A polynomial with 2 terms." },
  { "trinomial", "A polynomial with 3 terms." },
  { "degree", "The highest power of the variable." },
  { "leading coefficient", "The number in front of the highest power term." },
  { "radical", "A root sign, like the square root." },
  { "exponent", "The small raised number: how many times to multiply the base by itself." },
  { "lcd", "Least common denominator: the smallest bottom that every fraction can share." },
  { "excluded value", "An x value that makes a denominator 0, so it is not allowed." },
  { "substitution", "Solve one equation for a letter, then plug that into the other equation." },
  { "elimination", "Add or subtract the equations so one letter cancels out." },
  { "inequality", "Like an equation but with <, >, <= or >= instead of =." },
  { "absolute value", "Distance from 0, so it is never negative: |-3| = 3." },
  { "zero product", "If a times b = 0, then a = 0 or b = 0." },
}
TE.WORDS = WORDS

local function hasLetters(s) return s:find("%a") ~= nil end

-- Calculator keystrokes for a step whose right side is plain arithmetic.
function TE.keys(math)
  local rhs = math:match("=%s*([^=]+)$")
  if not rhs or hasLetters(rhs) or rhs:find("\194\177") then return nil end
  if not rhs:find("[%+%*/%^\226]") and not rhs:find("%d%s*%-") then return nil end
  local k = rhs:gsub("%s", ""):gsub("/", "\195\183"):gsub("%*", "\195\151")
  return k
end

local function warnings(res, v, solver)
  local out, seen = {}, {}
  local function add(s) if not seen[s] then seen[s] = true; out[#out + 1] = s end end
  for _, s in ipairs(v.steps) do
    local m, l = s[2] or "", s[1] or ""
    local a, b = m:match("(%-?%d+) %- %((%-%d+)%)")
    if a then add("Minus a negative is a plus: " .. a .. " - (" .. b .. ") = " .. a .. " + " .. b:sub(2) .. ".") end
    if l:find("Divide by %-") or l:find("Multiply by %-") then
      if res.ineq then add("You divided by a negative, so the inequality sign flips.")
      else add("Dividing by a negative changes every sign on that side.") end
    end
    if l:find("Negative reciprocal") then add("Perpendicular slope: flip the fraction AND change its sign.") end
    if l:find("Square root") then add("A square root gives two answers: positive and negative (the +- sign).") end
    if l:find("Distribute") and m:find("%-") then add("When you distribute a negative, every term inside changes sign.") end
    if s.check == "bad" then add("Always check answers in the original problem. Some answers don't work.") end
    if s.warn then add(type(s.warn) == "string" and s.warn or s.why) end
  end
  if solver and solver.teach and solver.teach.warn then for _, w in ipairs(solver.teach.warn) do add(w) end end
  if (v.answer or ""):find("%d/%d") then add("Leave fractions simplified unless the worksheet asks for decimals.") end
  if #out == 0 then add("Check your answer by putting it back into the original problem.") end
  return out
end

-- Pages: { title, items = { {k="text"|"math"|"step"|"head", ...} } }
function TE.build(res, v, solver, raw)
  local pages = {}
  local name = solver and solver.name or res.title
  local spot = (solver and solver.teach and solver.teach.spot) or ("This is a \"" .. name .. "\" problem.")
  pages[1] = { title = "What kind of problem", items = {
    { k = "text", s = spot },
    { k = "head", s = "You typed" }, { k = "math", s = raw or "" },
    { k = "head", s = "It asks for" }, { k = "text", s = res.title },
  } }
  local plan = {}
  if solver and solver.teach and solver.teach.plan then
    for i, p in ipairs(solver.teach.plan) do plan[#plan + 1] = { k = "text", s = i .. ". " .. p } end
  else
    local seen, n = {}, 0
    for _, s in ipairs(v.steps) do
      local l = (s[1] or ""):gsub("^%(%d%) ", "")
      if not seen[l] then seen[l] = true; n = n + 1; plan[#plan + 1] = { k = "text", s = n .. ". " .. l } end
    end
  end
  pages[2] = { title = "The plan", items = plan }
  local doit = {}
  local keyNote = false
  for i, s in ipairs(v.steps) do
    local keys = TE.keys(s[2] or "")
    doit[#doit + 1] = { k = "step", n = i, label = s[1], math = s[2], why = s.why, keys = keys }
    if keys and keys:find("%-") then keyNote = true end
  end
  doit[#doit + 1] = { k = "head", s = "Answer" }
  doit[#doit + 1] = { k = "math", s = v.answer }
  if keyNote then doit[#doit + 1] = { k = "text", s = "On the calculator, use the (-) key for a negative number and - for subtracting." } end
  pages[3] = { title = "Do it", items = doit }
  local warn = {}
  for _, w in ipairs(warnings(res, v, solver)) do warn[#warn + 1] = { k = "text", s = "- " .. w } end
  pages[4] = { title = "Watch out", items = warn }
  local text = (spot .. " " .. res.title .. " " .. name):lower()
  for _, s in ipairs(v.steps) do text = text .. " " .. (s[1] or ""):lower() .. " " .. (s.why or ""):lower() end
  local words = {}
  for _, w in ipairs(WORDS) do
    if text:find(w[1], 1, true) then
      words[#words + 1] = { k = "head", s = w[1]:sub(1, 1):upper() .. w[1]:sub(2) }
      words[#words + 1] = { k = "text", s = w[2] }
    end
  end
  if #words == 0 then words[1] = { k = "text", s = "No special words in this one." } end
  pages[5] = { title = "Words", items = words }
  return pages
end

return TE
