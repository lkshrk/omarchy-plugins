package.path = (arg[0]:match("^(.*)/tests/") or ".") .. "/plugins/frames/?.lua;" .. package.path

local file = os.tmpname()
local clock, windows, active, handlers, timers, rules, order = 1000000, {}, nil, {}, {}, {}, 0
---@diagnostic disable-next-line: duplicate-set-field
os.time = function() return clock end
local monitors = {
  { name = "main", x = 0, y = 0, width = 3840, height = 2160, scale = 1, transform = 0 },
  { name = "side", x = 3840, y = 0, width = 2560, height = 1440, scale = 1, transform = 1 },
}
---@diagnostic disable-next-line: lowercase-global
hl = {
  on = function(event, fn) handlers[event] = fn end,
  timer = function(fn, opts) timers[#timers + 1] = { fn = fn, at = clock * 1000 + opts.timeout, every = opts.type == "repeat" and opts.timeout } end,
  get_windows = function() return windows end,
  get_monitors = function() return monitors end,
  get_active_window = function() return active end,
  get_window = function(selector)
    for _, w in ipairs(windows) do if "address:" .. w.address == selector then return w end end
  end,
  window_rule = function(rule)
    if rule.enabled == false then rules[rule.name] = nil return end
    if not rules[rule.name] then order = order + 1; rule.order = order else rule.order = rules[rule.name].order end
    rules[rule.name] = rule
  end,
}

local function pass(seconds)
  for _ = 1, seconds do
    clock = clock + 1
    local due = {}
    for i = #timers, 1, -1 do
      local t = timers[i]
      if t.at <= clock * 1000 then
        due[#due + 1] = t.fn
        if t.every then t.at = clock * 1000 + t.every else table.remove(timers, i) end
      end
    end
    for _, fn in ipairs(due) do fn() end
  end
end

local ids = 0
local function open(class, title, x, y, w, h, extra)
  ids = ids + 1
  local win = { address = "0x" .. ids, stable_id = ids, class = class, title = title, mapped = true, floating = true, fullscreen = 0,
    workspace = { name = "1" }, at = { x = x, y = y }, size = { x = w, y = h } }
  for k, v in pairs(extra or {}) do win[k] = v end
  windows[#windows + 1], active = win, win
  handlers["window.open"](win)
  handlers["window.active"](win)
  return win
end
local function close(win)
  for i, w in ipairs(windows) do if w == win then table.remove(windows, i) end end
  win.mapped = false
  if active == win then active = nil end
  handlers["window.close"](win)
  handlers["window.active"]({})
  pass(1)
end

-- The rule Hyprland would apply: the newest one that matches.
local function rule(class, title)
  local function plain(pattern) return (pattern:gsub("^%^", ""):gsub("%$$", ""):gsub("\\(.)", "%1")) end
  local best
  for _, r in pairs(rules) do
    if plain(r.match.class) == class and (not r.match.title or plain(r.match.title) == title) and (not best or r.order > best.order) then best = r end
  end
  return best
end
local function expect(class, title, x, y, w, h, what)
  local r = rule(class, title)
  assert(r, what .. ": no rule")
  local got = table.concat({ r.move[1], r.move[2], r.size[1], r.size[2] }, ",")
  local want = table.concat({ x, y, w, h }, ",")
  assert(got == want, what .. ": " .. got .. " instead of " .. want)
end
local function fresh()
  package.loaded.frames, handlers, timers, rules = nil, {}, {}, {}
  return require("frames")
end
local setup = { file = file, several = { term = true }, ignore = { ["game|Menu"] = true },
  skip = function(w) return w.workspace.name == "slots" end, dialog = function(w) return w.title == "Prompt" end }

local frames = fresh()
assert(not next(handlers), "loading the module alone must not listen to anything")
assert(not pcall(frames.setup, { forget = 3 }), "a misspelled option is reported")
frames.setup(setup)

local app = open("app.one", "Notes (1)", 100, 100, 800, 600)
pass(1)
close(app)
assert(not rule("app.one", "Notes (1)"), "a splash is not remembered")

app = open("app.one", "Login", 700, 300, 300, 200)
pass(5)
close(app)
expect("app.one", "Login", 700, 300, 300, 200, "a short-lived window keeps its own frame")
assert(not rule("app.one", "Other"), "a login box does not set the app's frame")

app = open("app.one", "Notes (1)", 100, 100, 800, 600)
pass(20)
app.at, app.size = { x = 200, y = 150 }, { x = 900, y = 700 }
local second = open("app.one", "Settings", 50, 60, 400, 300)
expect("app.one", "Notes (1)", 200, 150, 900, 700, "leaving a moved window saves it")
expect("app.one", "Anything", 200, 150, 900, 700, "the main window sets the frame for new titles")
expect("app.one", "Login", 700, 300, 300, 200, "a title's own frame wins over the app's")
pass(20)
close(second)
expect("app.one", "Settings", 50, 60, 400, 300, "an extra window keeps its own frame")
expect("app.one", "Anything", 200, 150, 900, 700, "an extra window does not set the app's frame")
active = app
app.at = { x = 4000, y = 500 }
pass(6)
expect("app.one", "Notes (1)", 160, 500, 900, 700, "the focused window is saved regularly, relative to its screen")

local splash = open("slow", "Loading", 10, 10, 100, 100)
pass(3)
local real = open("slow", "Real", 300, 300, 1000, 800)
pass(3)
close(splash)
pass(20)
close(real)
expect("slow", "Next", 300, 300, 1000, 800, "the real window takes over once a slow splash is gone")

for what, w in pairs({
  ["tiled"] = { "t1", "a", { floating = false } }, ["fullscreen"] = { "t2", "a", { fullscreen = 2 } },
  ["special workspace"] = { "t3", "a", { workspace = { name = "special:x", special = true } } },
  ["picture-in-picture"] = { "t4", "a", { tags = { "pip*" } } }, ["skipped"] = { "t5", "a", { workspace = { name = "slots" } } },
  ["dialog"] = { "t6", "Prompt" }, ["ignored title"] = { "game", "Menu" }, ["title with a tab"] = { "te\trm", "a\tb" },
}) do
  local win = open(w[1], w[2], 10, 10, 500, 500, w[3])
  pass(20)
  close(win)
  assert(not rule(w[1], w[2]), what .. " window is remembered")
end

local term = open("term", "one", 10, 20, 500, 400)
pass(20)
close(term)
expect("term", "one", 10, 20, 500, 400, "an app with several windows is remembered per title")
assert(not rule("term", "two"), "an app with several windows has no frame of its own")

frames.suspend("app.one", 2000)
assert(not rule("app.one", "Login") and rule("term", "one"), "suspend lifts only that app's rules")
pass(3)
expect("app.one", "Login", 700, 300, 300, 200, "suspended rules come back, title before app")

fresh().setup(setup)
expect("app.one", "Login", 700, 300, 300, 200, "a reload restores title frames")
expect("app.one", "Anything", 160, 500, 900, 700, "a reload restores app frames")

table.remove(monitors, 2)
fresh().setup(setup)
assert(not rule("app.one", "Notes (1)"), "a frame on a missing screen is not used")

clock = clock + 61 * 86400
app = open("new", "x", 1, 2, 300, 300)
pass(20)
close(app)
fresh().setup(setup)
assert(not rule("term", "one") and rule("new", "x"), "unused frames are forgotten")

os.remove(file)
print("frames works")
