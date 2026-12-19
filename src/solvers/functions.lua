-- Functions: evaluate, composition, inverse, table of values, domain and range, is it a function.
local F = req("frac")
local P = req("poly")
local fmt = req("fmt")
local C = req("core")
local I = req("input")
local G = "Functions"

local function one(ctx)
  if not ctx.fnames or #ctx.fnames ~= 1 then return nil end
  return ctx.funcs[ctx.fnames[1]]
end
local function fname(f) return f.name .. "(" .. f.var .. ")" end
local function valueOf(f, x)
  if f.p then return P.constVal(P.subst(f.p, f.var, P.const(x))) end
  local v = P.evalAst(f.ast, { [f.var] = F.num(x) })
  return v
end
local function vtext(v)
  if type(v) == "number" then return v ~= v and "undefined" or F.round(v) end
  return tostring(v)
end

C.add {
  id = "fEval", verbs = { "Evaluate" }, group = G, name = "Evaluate a function", example = "f(x)=2x^2-3x+1 f(-2)",
  form = { fill = I.all(I.fns({ "f" }), I.at), fields = { { k = "f", label = "f(x) =", kind = "expr", hint = "like 2x^2-3x+1" }, { k = "x", label = "x =", kind = "num" } },
    build = function(v) return "f(x)=" .. v.f .. " f(" .. v.x .. ")" end },
  formula = { "f(3) means: put 3 in for x" },
  teach = { spot = "A function and a number in its parentheses, like f(3).",
    plan = { "Rewrite f(x) with ( ) where every x was.", "Put the number in the ( ).", "Work it out: powers, then multiply, then add and subtract." },
    warn = { "(-2)^2 = 4, but -2^2 = -4. Keep the parentheses." } },
  detect = function(ctx)
    local f = one(ctx)
    if f and f.ast and ctx.evalAt and ctx.evalAt[1] == f.name then return 120 end
  end,
  solve = function(ctx)
    local f = one(ctx)
    local x = ctx.evalAt[2]
    local st = C.steps()
    C.step(st, "Put " .. tostring(x) .. " in for " .. f.var, f.name .. "(" .. tostring(x) .. ") = " .. P.astText(C.subAst(f.ast, f.var, x)), "Everywhere you see " .. f.var .. ", write (" .. tostring(x) .. ").")
    local v = valueOf(f, x)
    C.step(st, "Work it out", f.name .. "(" .. tostring(x) .. ") = " .. vtext(v), "Powers first, then multiply, then add and subtract.").key = true
    local r = C.one("Evaluate " .. f.name .. "(" .. tostring(x) .. ")", nil, f.name .. "(" .. tostring(x) .. ") = " .. vtext(v), st)
    local fa = f.ast
    r.graph = { curves = { { f = function(t) return P.evalAst(fa, { [f.var] = t }) end } }, points = { { F.num(x), type(v) == "number" and v or F.num(v) } } }
    return r
  end,
}

C.add {
  id = "fComp", verbs = { "Evaluate", "Find" }, group = G, name = "Composition f(g(x))", example = "f(x)=x^2+1 g(x)=2x-3 f(g(x))",
  form = { fill = I.fns({ "f", "g" }), fields = { { k = "f", label = "f(x) =", kind = "expr", hint = "like x^2+1" }, { k = "g", label = "g(x) =", kind = "expr", hint = "like 2x-3" } },
    build = function(v) return "f(x)=" .. v.f .. " g(x)=" .. v.g .. " f(g(x))" end },
  formula = { "f(g(x)): put all of g(x) in for x in f", "Work from the inside out" },
  teach = { spot = "One function inside another, like f(g(x)) or (f o g)(x).",
    plan = { "Write the outside function with ( ) where every x was.", "Put the inside function in the ( ).", "Simplify." },
    warn = { "f(g(x)) and g(f(x)) are usually different. The inside one goes in first." } },
  detect = function(ctx)
    if ctx.comp and ctx.funcs[ctx.comp[1]] and ctx.funcs[ctx.comp[2]] then return 120 end
  end,
  solve = function(ctx)
    local fo, fi = ctx.funcs[ctx.comp[1]], ctx.funcs[ctx.comp[2]]
    local st = C.steps()
    local label = fo.name .. "(" .. fi.name .. "(" .. fo.var .. "))"
    local inner = P.astText(fi.ast)
    local function sub(e)
      if e[1] == "var" and e[2] == fo.var then return { "paren", fi.ast } end
      if e[1] == "num" or e[1] == "var" then return e end
      local o = { e[1] }
      for i = 2, #e do o[i] = type(e[i]) == "table" and e[i][1] and sub(e[i]) or e[i] end
      return o
    end
    local function subText(e) return P.astText(sub(e)) end
    C.step(st, "Put " .. fname(fi) .. " in for " .. fo.var, label .. " = " .. subText(fo.ast), "Replace every " .. fo.var .. " in " .. fname(fo) .. " with (" .. inner .. ").")
    if fo.p and fi.p then
      local res = P.subst(fo.p, fo.var, fi.p)
      C.step(st, "Simplify", label .. " = " .. fmt.poly(res), "Multiply out and combine like terms.").key = true
      return C.one("Composition", nil, label .. " = " .. fmt.poly(res), st)
    end
    return C.one("Composition", nil, label .. " = " .. subText(fo.ast), st)
  end,
}

C.add {
  id = "fInverse", verbs = { "Find", "Write" }, group = G, name = "Inverse function", example = "inverse f(x)=3x-2",
  form = { fill = I.fns({ "f" }), fields = { { k = "f", label = "f(x) =", kind = "expr", hint = "like 3x-2" } }, build = function(v) return "inverse f(x)=" .. v.f end },
  formula = { "Write y = f(x)", "Swap x and y", "Solve for y: that's the inverse" },
  teach = { spot = "The question asks for the inverse, f^-1(x).",
    plan = { "Replace f(x) with y.", "Switch x and y.", "Solve for y.", "Replace y with f^-1(x)." },
    warn = { "f^-1(x) is not 1/f(x)." } },
  detect = function(ctx)
    local f = one(ctx)
    if not f or not ctx.hints.inv then return nil end
    if f.p and P.degree(f.p, f.var) == 1 and #P.vars(f.p) == 1 then return 120 end
  end,
  solve = function(ctx)
    local f = one(ctx)
    local v = f.var
    local st = C.steps()
    C.step(st, "Write y =", "y = " .. fmt.poly(f.p), fname(f) .. " is the same as y.")
    local sw = P.subst(f.p, v, P.var("\2"))
    local swapped = fmt.poly(sw):gsub("\2", "y")
    C.step(st, "Swap " .. v .. " and y", v .. " = " .. swapped, "The inverse undoes the function, so the inputs and outputs trade places.").key = true
    local Lp = P.subst(sw, "\2", P.var("y"))
    local tmp = {}
    local _, R = C.isolate(Lp, P.var(v), "y", tmp)
    for _, s in ipairs(tmp) do st[#st + 1] = s end
    local ans = f.name .. "^(-1)(" .. v .. ") = " .. fmt.poly(R)
    C.step(st, "Name it", ans).key = true
    local r = C.one("Inverse", nil, ans, st)
    local fp, ip = f.p, R
    r.graph = { curves = { { f = function(t) return P.evalAt(fp, { [v] = t }) end }, { f = function(t) return P.evalAt(ip, { [v] = t }) end }, { f = function(t) return t end } } }
    return r
  end,
}

-- Function for tables: f(x)=..., y = ..., or an expression in x.
local function tableFn(ctx)
  local f = one(ctx)
  if f and f.ast then return f end
  if #ctx.eqs == 1 then
    local e = ctx.eqs[1]
    if fmt.poly(e.L) == "y" and #P.vars(e.R) <= 1 then return { name = "y", var = P.vars(e.R)[1] or "x", ast = e.ra, p = e.R, y = true } end
  end
  if #ctx.exprs == 1 and #P.vars(ctx.exprs[1].p) == 1 then return { name = "y", var = P.vars(ctx.exprs[1].p)[1], ast = ctx.exprs[1].ast, p = ctx.exprs[1].p, y = true } end
end

C.add {
  id = "fTable", verbs = { "Evaluate" }, group = G, name = "Table of values", example = "table f(x)=x^2-2x -2..3",
  form = { fill = I.all(I.fns({ "f" }), I.range), fields = { { k = "f", label = "y =", kind = "expr", hint = "like x^2-2x" }, { k = "a", label = "from x =", kind = "num" }, { k = "b", label = "to x =", kind = "num" } },
    build = function(v) return "table y=" .. v.f .. " " .. v.a .. ".." .. v.b end },
  formula = { "Pick x values, put each in, write down y" },
  teach = { spot = "Make a table, or find points to graph.",
    plan = { "Pick x values (like -2 to 2).", "Put each x into the rule.", "Write each answer as a point (x, y)." } },
  detect = function(ctx)
    if ctx.hints.table and tableFn(ctx) then return 120 end
  end,
  solve = function(ctx)
    local f = tableFn(ctx)
    local a, b = ctx.range and ctx.range[1] or F.new(-2), ctx.range and ctx.range[2] or F.new(2)
    if F.num(b) < F.num(a) then a, b = b, a end
    local st = C.steps()
    local pts, xs, ys = {}, {}, {}
    local x = a
    local n = 0
    while F.num(x) <= F.num(b) + 1e-9 and n < 21 do
      local v = valueOf(f, x)
      C.step(st, f.var .. " = " .. tostring(x), (f.y and "y" or (f.name .. "(" .. tostring(x) .. ")")) .. " = " .. P.astText(C.subAst(f.ast, f.var, x)) .. " = " .. vtext(v))
      pts[#pts + 1] = "(" .. tostring(x) .. ", " .. vtext(v) .. ")"
      xs[#xs + 1], ys[#ys + 1] = tostring(x), vtext(v)
      x = x + 1
      n = n + 1
    end
    local r = { title = "Table of values", variants = {
      { label = "Points", answer = table.concat(pts, " "), steps = st },
      { label = "Table", answer = f.var .. ": " .. table.concat(xs, "  ") .. "; " .. (f.y and "y" or fname(f)) .. ": " .. table.concat(ys, "  "), steps = st },
    } }
    local fa = f.ast
    local gp = {}
    for i = 1, #xs do local yv = tonumber(ys[i]) or (I.num(ys[i]) and F.num(I.num(ys[i]))); if yv then gp[#gp + 1] = { F.num(I.num(xs[i])), yv } end end
    r.graph = { curves = { { f = function(t) return P.evalAst(fa, { [f.var] = t }) end } }, points = gp }
    return r
  end,
}

---------------------------------------------------------------- domain and range
local function linearRoot(p, v)
  if P.degree(p, v) ~= 1 then return nil end
  return -P.coef(p, {}) / P.coef(p, { [v] = 1 })
end
-- Restrictions from an AST: excluded points and x >= / <= bounds.
local function restrictions(e, v, out, st)
  local k = e[1]
  if k == "div" then
    local ok, d = pcall(P.fromAst, e[3])
    if ok and P.degree(d, v) >= 1 then
      local g, list = C.factorPoly(d)
      for _, fct in ipairs(list) do
        local x = linearRoot(fct, v)
        if x then out.excl[#out.excl + 1] = x end
      end
      C.step(st, "Bottom can't be 0", fmt.poly(d) .. " " .. "\226\137\160" .. " 0", "You can't divide by zero.")
      local _ = g
    end
  elseif k == "sqrt" then
    local ok, inner = pcall(P.fromAst, e[2])
    local x = ok and linearRoot(inner, v)
    if x then
      local a = P.coef(inner, { [v] = 1 })
      out.bound = { x = x, ge = not F.neg(a) }
      C.step(st, "Inside the root", fmt.poly(inner) .. " " .. "\226\137\165" .. " 0", "You can't take the square root of a negative number.")
    elseif ok then out.unknown = true end
  end
  for i = 2, #e do if type(e[i]) == "table" and e[i][1] then restrictions(e[i], v, out, st) end end
end

C.add {
  id = "fDomain", verbs = { "Find" }, group = G, name = "Domain and range", example = "domain f(x)=1/(x-2)",
  form = { fill = I.fns({ "f" }), fields = { { k = "f", label = "f(x) =", kind = "expr", hint = "like sqrt(x-3)+1" } }, build = function(v) return "domain f(x)=" .. v.f end },
  formula = { "Domain: all x that are allowed", "No dividing by 0", "No square root of a negative", "Range: all y values that come out" },
  teach = { spot = "The question asks for the domain or range.",
    plan = { "Start with all real numbers.", "Take out x values that make a bottom 0.", "Keep only x values that make what's under a root 0 or more.", "Range: think about what y values the graph reaches." } },
  detect = function(ctx)
    if not ctx.hints.dom then return nil end
    local f = one(ctx) or tableFn(ctx)
    if f and f.ast then return 120 end
  end,
  solve = function(ctx)
    local f = one(ctx) or tableFn(ctx)
    local v = f.var
    local st = C.steps()
    C.sec(st, "Domain")
    local out = { excl = {} }
    restrictions(f.ast, v, out, st)
    local dom, domI
    if out.bound then
      local b = out.bound
      dom = v .. " " .. (b.ge and "\226\137\165" or "\226\137\164") .. " " .. tostring(b.x)
      domI = b.ge and ("[" .. tostring(b.x) .. ", inf)") or ("(-inf, " .. tostring(b.x) .. "]")
    elseif #out.excl > 0 then
      table.sort(out.excl, function(a, b) return F.num(a) < F.num(b) end)
      local t = {}
      for i, x in ipairs(out.excl) do t[i] = tostring(x) end
      dom = "all real numbers, " .. v .. " " .. "\226\137\160" .. " " .. table.concat(t, ", ")
      local parts, lo = {}, "-inf"
      for _, x in ipairs(out.excl) do parts[#parts + 1] = "(" .. lo .. ", " .. tostring(x) .. ")"; lo = tostring(x) end
      parts[#parts + 1] = "(" .. lo .. ", inf)"
      domI = table.concat(parts, " U ")
    else
      dom, domI = "all real numbers", "(-inf, inf)"
      C.step(st, "Nothing to avoid", "no fractions or roots", "No fractions with " .. v .. " on the bottom and no square roots, so every number works.")
    end
    C.step(st, "Domain", dom).key = true
    C.sec(st, "Range")
    local rng, rngI
    if f.p and P.degree(f.p, v) == 1 then
      rng, rngI = "all real numbers", "(-inf, inf)"
      C.step(st, "Line", rng, "A slanted line goes up and down forever.")
    elseif f.p and P.degree(f.p, v) == 0 then
      local c = tostring(P.constVal(f.p))
      rng, rngI = "y = " .. c, "{" .. c .. "}"
      C.step(st, "Flat line", rng, "It always gives the same number.")
    elseif f.p and P.degree(f.p, v) == 2 then
      local a, b, c = P.coef(f.p, { [v] = 2 }), P.coef(f.p, { [v] = 1 }), P.coef(f.p, {})
      local h = -b / (a * 2)
      local k = a * h * h + b * h + c
      local up = not F.neg(a)
      rng = "y " .. (up and "\226\137\165" or "\226\137\164") .. " " .. tostring(k)
      rngI = up and ("[" .. tostring(k) .. ", inf)") or ("(-inf, " .. tostring(k) .. "]")
      C.step(st, "Vertex", "(" .. tostring(h) .. ", " .. tostring(k) .. ")", "h = -b/(2a), then k = f(h).")
      C.step(st, up and "Opens up" or "Opens down", rng, up and "The vertex is the lowest point, so y starts there and goes up." or "The vertex is the highest point, so y starts there and goes down.")
    else
      -- a*sqrt(linear) + c
      local s = f.ast
      local add = F.new(0)
      if s[1] == "add" or s[1] == "sub" then
        local ok, cc = pcall(P.fromAst, s[3])
        if ok and P.constVal(cc) then add = s[1] == "add" and P.constVal(cc) or -P.constVal(cc); s = s[2] end
      end
      local sign = 1
      if s[1] == "neg" then sign = -1; s = s[2] end
      if s[1] == "mul" then
        local ok, cc = pcall(P.fromAst, s[2])
        if ok and P.constVal(cc) then sign = sign * (F.neg(P.constVal(cc)) and -1 or 1); s = s[3] end
      end
      if s[1] == "div" and #out.excl == 1 and P.constVal(P.fromAst(s[2])) then
        rng = "all real numbers, y " .. "\226\137\160" .. " " .. tostring(add)
        local at = tostring(add)
        rngI = "(-inf, " .. at .. ") U (" .. at .. ", inf)"
        C.step(st, "Never reaches " .. at, rng, "A number over (" .. v .. " - h) can never be 0, so y never equals " .. at .. ".")
      elseif s[1] == "sqrt" and out.bound then
        rng = "y " .. (sign > 0 and "\226\137\165" or "\226\137\164") .. " " .. tostring(add)
        rngI = sign > 0 and ("[" .. tostring(add) .. ", inf)") or ("(-inf, " .. tostring(add) .. "]")
        C.step(st, "Root starts at 0", rng, "The square root is 0 or more, so y starts at " .. tostring(add) .. ".")
      else
        rng, rngI = "see the graph", "see the graph"
        C.step(st, "Use the graph", rng, "Look at the lowest and highest y the graph reaches (press 7).")
      end
    end
    st[#st].key = true
    local fa = f.ast
    local r = { title = "Domain and range", variants = {
      { label = "Words", answer = "Domain: " .. dom .. "; Range: " .. rng, steps = st },
      { label = "Interval", answer = "D: " .. domI .. "; R: " .. rngI, steps = st },
    } }
    r.graph = { curves = { { f = function(t) return P.evalAst(fa, { [v] = t }) end } } }
    return r
  end,
}

C.add {
  id = "isFunction", verbs = { "Find" }, group = G, name = "Is it a function?", example = "function (1,2) (2,3) (1,4)",
  form = { fields = { { k = "e", label = "Points or equation", kind = "expr", hint = "like (1,2) (2,3) (1,4)" } }, build = function(v) return "function " .. v.e end },
  formula = { "A function: every x has only ONE y", "Points: no x repeats with a different y", "Graph: vertical line test" },
  teach = { spot = "The question asks if a relation (points, a graph or an equation) is a function.",
    plan = { "Look at the x values.", "If any x goes to two different y values, it's NOT a function.", "Equations: if y is squared (y^2), one x can give two y values." } },
  detect = function(ctx)
    if not ctx.hints.func then return nil end
    if #ctx.points >= 2 and #ctx.eqs == 0 then return 120 end
    if #ctx.eqs == 1 and #ctx.points == 0 then
      local p = I.side0(ctx.eqs[1])
      if P.degree(p, "y") >= 1 then return 120 end
    end
  end,
  solve = function(ctx)
    local st = C.steps()
    if #ctx.points >= 2 then
      local seen, bad = {}, nil
      for _, pt in ipairs(ctx.points) do
        local k = tostring(pt.x)
        if seen[k] and tostring(seen[k]) ~= tostring(pt.y) then bad = { pt.x, seen[k], pt.y } end
        seen[k] = seen[k] or pt.y
      end
      local xs = {}
      for i, pt in ipairs(ctx.points) do xs[i] = tostring(pt.x) end
      C.step(st, "List the x values", table.concat(xs, ", "), "A function can't send one x to two different y values.")
      if bad then
        local s = C.step(st, "x = " .. tostring(bad[1]) .. " repeats", "(" .. tostring(bad[1]) .. ", " .. tostring(bad[2]) .. ") and (" .. tostring(bad[1]) .. ", " .. tostring(bad[3]) .. ")", "The same x gives two different y values.")
        s.check = "bad"
        return C.one("Is it a function?", nil, "Not a function", st)
      end
      C.step(st, "No x goes to two y values", "every x has one y").check = "ok"
      return C.one("Is it a function?", nil, "Yes, it's a function", st)
    end
    local p = I.side0(ctx.eqs[1])
    local d = P.degree(p, "y")
    if d >= 2 then
      local s = C.step(st, "y is squared", fmt.eq(ctx.eqs[1].L, ctx.eqs[1].R), "Solving for y needs a +- square root, so one x gives two y values (it fails the vertical line test).")
      s.check = "bad"
      return C.one("Is it a function?", nil, "Not a function", st)
    end
    C.step(st, "y to the first power", fmt.eq(ctx.eqs[1].L, ctx.eqs[1].R), "You can solve for y and get only one y for each x.").check = "ok"
    return C.one("Is it a function?", nil, "Yes, it's a function", st)
  end,
}

return true
