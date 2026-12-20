-- 2D math: draws the plain-text math solvers produce with stacked fractions,
-- superscripts, subscripts and radical signs. Anything it can't read is drawn as text.
local MD = {}

local SIZES = { 7, 9, 10, 11, 12, 16, 24 }
local function smaller(s)
  for i = #SIZES, 1, -1 do if SIZES[i] < s then return SIZES[i] end end
  return SIZES[1]
end
MD.smaller = smaller

local PRETTY = {
  { "<=", "\226\137\164" }, { ">=", "\226\137\165" }, { "!=", "\226\137\160" },
  { "%+%-", "\194\177" }, { "%*", "\194\183" }, { "sqrt", "\226\136\154" },
  { "%f[%a]inf%f[%A]", "\226\136\158" }, { "%f[%a]pi%f[%A]", "\207\128" },
}
function MD.pretty(s)
  for _, r in ipairs(PRETTY) do s = s:gsub(r[1], r[2]) end
  return s
end

-- Characters a fraction's top can't reach past.
local STOP = {
  ["+"] = 1, ["-"] = 1, ["="] = 1, [","] = 1, [":"] = 1, [";"] = 1, ["<"] = 1, [">"] = 1,
  ["\194\177"] = 1, ["\226\137\164"] = 1, ["\226\137\165"] = 1, ["\226\137\160"] = 1, ["\226\137\136"] = 1,
  ["\194\183"] = 1, ["\226\136\146"] = 1, ["|"] = 1, ["["] = 1, ["]"] = 1,
}

local function tokens(s)
  local t, i = {}, 1
  while i <= #s do
    local c = s:sub(i, i)
    local num = s:match("^%d+%.?%d*", i)
    local sp = s:match("^ +", i)
    local word = s:match("^%a%a+", i)
    -- chemical formulas: "CO2", "NaCl2" split at each capital when a count follows
    if word and word:match("^%u") and word:sub(2):find("%u") and s:match("^%a+%d", i) then
      word = word:match("^%u%l") or nil
    end
    local sub = s:match("^%a%d+", i)
    local esub = s:match("^%u%l%d+", i) -- element symbol + count: Fe2O3
    local nxt = sub and s:sub(i + #sub, i + #sub) or ""
    if sp then t[#t + 1] = { k = "sp", s = sp, p = i }; i = i + #sp
    elseif num then t[#t + 1] = { k = "num", s = num, p = i }; i = i + #num
    elseif sub and (not s:sub(i - 1, i - 1):match("%a") or sub:match("^%u")) and not nxt:match("[%l%d%.]") and (not nxt:match("%u") or sub:match("^%u")) then
      t[#t + 1] = { k = "sub", s = sub:sub(1, 1), sub = sub:sub(2), p = i }; i = i + #sub
    elseif esub and not s:sub(i + #esub, i + #esub):match("[%l%d%.]") then
      t[#t + 1] = { k = "sub", s = esub:sub(1, 2), sub = esub:sub(3), p = i }; i = i + #esub
    elseif word then t[#t + 1] = { k = "word", s = word, p = i }; i = i + #word
    elseif c:match("%a") then t[#t + 1] = { k = "var", s = c, p = i }; i = i + 1
    else
      local ch = s:match("^[%z\1-\127\194-\244][\128-\191]*", i)
      local k = ch == "\226\136\154" and "sqrt" or (ch:match("^[%(%)%^/]$") and ch) or "sym"
      t[#t + 1] = { k = k, s = ch, p = i }; i = i + #ch
    end
  end
  return t
end

local function leaf(tk) return { k = "t", s = tk.s, p = tk.p, q = tk.p + #tk.s - 1, var = tk.k == "var" } end

local parseSeq
-- Index of the ")" matching the "(" at i, within [i, j].
local function match(t, i, j)
  local d = 0
  for x = i, j do
    if t[x].k == "(" then d = d + 1 elseif t[x].k == ")" then d = d - 1; if d == 0 then return x end end
  end
end

-- One atom starting at i: node, next index. inline = fractions stay as text.
local function atom(t, i, j, inline)
  local tk = t[i]
  if not tk or i > j then return nil, i end
  if tk.k == "(" then
    local m = match(t, i, j)
    if m then return { k = "g", items = parseSeq(t, i + 1, m - 1, inline), p = tk.p, q = t[m].p }, m + 1 end
    return leaf(tk), i + 1
  end
  if tk.k == "num" or tk.k == "var" then return leaf(tk), i + 1 end
  if tk.k == "sub" then
    return { k = "sub", base = { k = "t", s = tk.s, p = tk.p, q = tk.p, var = true }, sub = { k = "t", s = tk.sub, p = tk.p + 1, q = tk.p + #tk.sub } }, i + 1
  end
  if tk.k == "sqrt" then
    local nxt = t[i + 1]
    if nxt and nxt.k == "(" and i + 1 <= j then
      local m = match(t, i + 1, j)
      if m then return { k = "sqrt", body = { k = "g", items = parseSeq(t, i + 2, m - 1, inline), bare = true }, p = tk.p }, m + 1 end
    end
    local b, n = atom(t, i + 1, j, inline)
    if b and b.k ~= "sqrt" then return { k = "sqrt", body = b, p = tk.p }, n end
    return leaf(tk), i + 1
  end
  return nil, i
end

local function isAtomNode(n)
  if n.k ~= "t" then return true end
  return not STOP[n.s] and n.s ~= " " and (n.var or n.s:match("^[%d%.]+$") ~= nil)
end

parseSeq = function(t, i, j, inline)
  local out = {}
  while i <= j do
    local tk = t[i]
    if tk.k == "^" and #out > 0 and out[#out].k ~= "t" or (tk.k == "^" and #out > 0 and isAtomNode(out[#out])) then
      -- exponent: a group (shown without parens), a signed atom, or one atom
      local ex, n
      local nx = t[i + 1]
      if nx and nx.k == "(" then
        local m = match(t, i + 1, j)
        if m then ex, n = { k = "g", items = parseSeq(t, i + 2, m - 1, true), bare = true }, m + 1 end
      end
      if not ex and nx and nx.s == "-" then
        local a, n2 = atom(t, i + 2, j, true)
        if a then ex, n = { k = "g", items = { leaf(nx), a }, bare = true }, n2 end
      end
      if not ex then ex, n = atom(t, i + 1, j, true) end
      if ex then
        out[#out] = { k = "pow", base = out[#out], ex = ex }
        i = n
      else
        out[#out + 1] = leaf(tk); i = i + 1
      end
    elseif tk.k == "/" and not inline then
      local s = #out
      while s >= 1 and isAtomNode(out[s]) do s = s - 1 end
      local den, n = atom(t, i + 1, j)
      if den and t[n] and t[n].k == "^" then
        local ex, n2 = atom(t, n + 1, j, true)
        if ex then den, n = { k = "pow", base = den, ex = ex }, n2 end
      end
      if s < #out and den then
        local top = {}
        for x = s + 1, #out do top[#top + 1] = out[x]; out[x] = nil end
        if #top == 1 and top[1].k == "g" then top[1].bare = true end
        if den.k == "g" then den.bare = true end
        out[#out + 1] = { k = "frac", n = { k = "g", items = top, bare = true }, d = den }
        i = n
      else
        out[#out + 1] = leaf(tk); i = i + 1
      end
    else
      local a, n = atom(t, i, j, inline)
      if a then out[#out + 1] = a; i = n
      else out[#out + 1] = leaf(tk); i = i + 1 end
    end
  end
  return out
end

---------------------------------------------------------------- measuring
local style = "r"
local function setf(gc, size) gc:setFont("sansserif", style, size) end
local function metrics(gc, size)
  setf(gc, size)
  local h = gc:getStringHeight("X")
  local asc = math.floor(h * 0.72 + 0.5)
  return asc, h - asc
end

local function desc(n) return n.desc or n.d end
local fdepth = 0
local measure
local function measureSeq(gc, items, size)
  local w, a, d = 0, 0, 0
  for _, n in ipairs(items) do
    measure(gc, n, size)
    w = w + n.w
    if n.a > a then a = n.a end
    if desc(n) > d then d = desc(n) end
  end
  if #items == 0 then a, d = metrics(gc, size) end
  return w, a, d
end

measure = function(gc, n, size)
  n.size = size
  if n.k == "t" then
    setf(gc, size)
    n.w = gc:getStringWidth(n.s)
    n.a, n.d = metrics(gc, size)
  elseif n.k == "g" then
    local w, a, d = measureSeq(gc, n.items, size)
    n.cw, n.ca, n.cd = w, a, d
    if n.bare then n.w, n.a, n.d = w, a, d
    else
      local ta, td = metrics(gc, size)
      n.tall = a + d > ta + td + 2
      setf(gc, size)
      local pw = n.tall and 5 or gc:getStringWidth("(")
      n.pw = pw
      n.w, n.a, n.d = w + 2 * pw, math.max(a, ta) + (n.tall and 1 or 0), math.max(d, td) + (n.tall and 1 or 0)
    end
  elseif n.k == "frac" then
    local s2 = fdepth > 0 and smaller(size) or size
    fdepth = fdepth + 1
    measure(gc, n.n, s2); measure(gc, n.d, s2)
    fdepth = fdepth - 1
    n.axis = math.floor(size * 0.33 + 0.5)
    n.w = math.max(n.n.w, n.d.w) + 8
    n.a = n.axis + 2 + n.n.a + desc(n.n)
    n.dd = n.d.a + desc(n.d) + 2 - n.axis
  elseif n.k == "pow" then
    measure(gc, n.base, size)
    local s2 = smaller(size)
    measure(gc, n.ex, s2)
    n.raise = math.floor(size * 0.5 + 0.5)
    n.w = n.base.w + n.ex.w + 1
    n.a = math.max(n.base.a, n.raise + n.ex.a)
    n.dd = desc(n.base)
  elseif n.k == "sub" then
    measure(gc, n.base, size)
    measure(gc, n.sub, smaller(size))
    n.lower = math.floor(size * 0.3 + 0.5)
    n.w = n.base.w + n.sub.w
    n.a = n.base.a
    n.dd = math.max(n.base.d, n.lower + n.sub.d)
  elseif n.k == "sqrt" then
    measure(gc, n.body, size)
    n.w = n.body.w + 10
    n.a = n.body.a + 3
    n.dd = desc(n.body)
  end
  -- uniform descent field
  if n.k ~= "t" and n.k ~= "g" then n.desc = n.dd else n.desc = n.d end
end

---------------------------------------------------------------- drawing
local function inHl(hl, p, q)
  if not hl or not p then return false end
  for _, r in ipairs(hl) do if p <= r[2] and (q or p) >= r[1] then return true end end
  return false
end

local draw
local function drawSeq(gc, items, x, base, o)
  for _, n in ipairs(items) do draw(gc, n, x, base, o); x = x + n.w end
end

local function col(gc, c) gc:setColorRGB(c[1], c[2], c[3]) end

-- Strike-through (paper-style cancelling): a line through struck text; remembers its x extent in o.sx1/o.sx2.
local function strike(gc, n, x, base, o)
  col(gc, o.strikeColor or o.color)
  local y = base - math.floor(n.a * 0.38 + 0.5)
  gc:fillRect(x, y, n.w, 1)
  o.sx1 = math.min(o.sx1 or x, x)
  o.sx2 = math.max(o.sx2 or 0, x + n.w)
end

draw = function(gc, n, x, base, o)
  if n.k == "t" then
    setf(gc, n.size)
    col(gc, inHl(o.hl, n.p, n.q) and o.hlColor or o.color)
    gc:drawString(n.s, x, base, "baseline")
    if inHl(o.strike, n.p, n.q) then strike(gc, n, x, base, o) end
  elseif n.k == "g" then
    if n.bare then drawSeq(gc, n.items, x, base, o); return end
    local c = inHl(o.hl, n.p, n.q) and o.hlColor or o.color
    if n.tall then
      col(gc, c)
      local top, h = base - n.a + 1, n.a + desc(n) - 2
      gc:drawArc(x + 1, top, 8, h, 90, 180)
      gc:drawArc(x + n.w - 9, top, 8, h, 270, 180)
    else
      setf(gc, n.size); col(gc, c)
      gc:drawString("(", x, base, "baseline")
      gc:drawString(")", x + n.w - n.pw, base, "baseline")
    end
    drawSeq(gc, n.items, x + n.pw, base, o)
    if o.strike and n.p and n.q then
      for _, r in ipairs(o.strike) do if r[1] <= n.p and r[2] >= n.q then strike(gc, n, x, base, o) end end
    end
  elseif n.k == "frac" then
    local bar = base - n.axis
    col(gc, o.color)
    gc:fillRect(x + 3, bar, n.w - 6, 1)
    draw(gc, n.n, x + math.floor((n.w - n.n.w) / 2), bar - 2 - desc(n.n), o)
    draw(gc, n.d, x + math.floor((n.w - n.d.w) / 2), bar + 2 + n.d.a, o)
  elseif n.k == "pow" then
    draw(gc, n.base, x, base, o)
    draw(gc, n.ex, x + n.base.w + 1, base - n.raise, o)
  elseif n.k == "sub" then
    draw(gc, n.base, x, base, o)
    draw(gc, n.sub, x + n.base.w, base + n.lower, o)
  elseif n.k == "sqrt" then
    local top, bot = base - n.a + 1, base + desc(n.body)
    col(gc, inHl(o.hl, n.p, n.p) and o.hlColor or o.color)
    gc:drawLine(x, base - 3, x + 2, base - 4)
    gc:drawLine(x + 2, base - 4, x + 4, bot)
    gc:drawLine(x + 4, bot, x + 7, top)
    gc:drawLine(x + 7, top, x + n.w - 1, top)
    draw(gc, n.body, x + 9, base, o)
  end
end

---------------------------------------------------------------- layout API
local cache, cacheN = {}, 0
function MD.clearCache() cache, cacheN = {}, 0 end

-- Lay out text at a font size, wrapping at spaces to maxW. Returns { lines, w, h }.
function MD.layout(gc, text, size, bold, maxW)
  local key = text .. "\0" .. size .. (bold and "b" or "r") .. (maxW or 0)
  local c = cache[key]
  if c then return c end
  style = bold and "b" or "r"
  local s = MD.pretty(text)
  local t = tokens(s)
  local items = parseSeq(t, 1, #t)
  for _, n in ipairs(items) do measure(gc, n, size) end
  local lines, cur, w = {}, {}, 0
  local function flush()
    while #cur > 0 and cur[#cur].k == "t" and cur[#cur].s:match("^ +$") do w = w - cur[#cur].w; cur[#cur] = nil end
    if #cur > 0 then
      local a, d = 0, 0
      for _, n in ipairs(cur) do a = math.max(a, n.a); d = math.max(d, desc(n)) end
      lines[#lines + 1] = { items = cur, w = w, a = a, d = d }
    end
    cur, w = {}, 0
  end
  -- break into words at spaces, then fill lines greedily
  local word, ww = {}, 0
  local function addWord()
    if #word == 0 then return end
    if maxW and w > 0 and w + ww > maxW then flush() end
    for _, n in ipairs(word) do
      if not (#cur == 0 and n.k == "t" and n.s:match("^ +$")) then cur[#cur + 1] = n; w = w + n.w end
    end
    word, ww = {}, 0
  end
  for _, n in ipairs(items) do
    if n.k == "t" and n.s:match("^ +$") then addWord() end
    word[#word + 1] = n
    ww = ww + n.w
  end
  addWord()
  flush()
  local L = { lines = lines, w = 0, h = 0, bold = bold }
  for _, l in ipairs(lines) do
    L.w = math.max(L.w, l.w)
    L.h = L.h + l.a + l.d + 2
  end
  if #lines > 0 then L.h = L.h - 2 end
  style = "r"
  if cacheN > 300 then MD.clearCache() end
  cache[key] = L
  cacheN = cacheN + 1
  return L
end

-- Draw a layout with its top-left at x, y. o = { color, hl = {{from,to}}, hlColor, strike = {{from,to}}, strikeColor,
-- align = "left"|"right"|"center", width }. Ranges are byte positions in MD.pretty(text).
function MD.draw(gc, L, x, y, o)
  style = L.bold and "b" or "r"
  for _, l in ipairs(L.lines) do
    local lx = x
    if o.align == "right" then lx = x + (o.width or L.w) - l.w
    elseif o.align == "center" then lx = x + math.floor(((o.width or L.w) - l.w) / 2) end
    drawSeq(gc, l.items, lx, y + l.a, o)
    y = y + l.a + l.d + 2
  end
  style = "r"
end

-- Baseline offset of the first line (to line up text beside it).
function MD.ascent(L) return L.lines[1] and L.lines[1].a or 0 end

-- Byte ranges of each whole occurrence of sub in text (both prettied), for o.strike.
-- sub may be a list of strings.
function MD.find(text, sub)
  text = MD.pretty(text)
  local out = {}
  for _, one in ipairs(type(sub) == "table" and sub or { sub }) do
    one = MD.pretty(one)
    local i = 1
    while true do
      local a, b = text:find(one, i, true)
      if not a then break end
      out[#out + 1] = { a, b }
      i = b + 1
    end
  end
  return #out > 0 and out or nil
end

-- Character ranges of text that differ from prev (both prettied), or nil.
local function chars(s)
  local l = {}
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do l[#l + 1] = ch end
  return l
end
function MD.diff(prev, text)
  if not prev or prev == "" then return nil end
  local a, b = chars(MD.pretty(prev)), chars(MD.pretty(text))
  local i = 0
  while i < #a and i < #b and a[i + 1] == b[i + 1] do i = i + 1 end
  local j = 0
  while j < #a - i and j < #b - i and a[#a - j] == b[#b - j] do j = j + 1 end
  local from, to = i + 1, #b - j
  if to < from or (to - from + 1) > #b * 0.8 then return nil end
  -- character index -> byte position
  local p, pos = 1, {}
  for k, ch in ipairs(b) do pos[k] = p; p = p + #ch end
  pos[#b + 1] = p
  return { { pos[from], pos[to + 1] - 1 } }
end

return MD
