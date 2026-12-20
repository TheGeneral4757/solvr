-- Shared app state (app.lua changes it, screens.lua draws it).
return {
  mode = "home", stack = {}, subject = 1,
  box = { text = "", cur = 0 }, focus = false, hist = {}, hi = 0, rsel = 0,
  err = nil, forced = nil, list = nil, sel = 1,
  res = nil, var = 1, scroll = 0, one = false, fv = false, fi = 1, shown = 0, explain = false,
  group = nil, gsel = 1, form = nil, forms = {},
  recent = {}, memory = {}, ssel = 1, places = {},
  inbox = {}, link = {}, notes = {}, isel = 1,
  stats = req("study").new(),
  settings = { lineForm = 1, numbers = 1, explain = false, stepMode = 1, size = 2, sysMethod = 1, quadMethod = 1, places = 1, work = 1, arith = 1, theme = 1 },
}
