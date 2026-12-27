-- Usage: lua tests/layout.lua; runs App Layout against a small stand-in for Hyprland.
local root = arg[0]:match("^(.*)/tests/") or "."
package.path = root .. "/?.lua;" .. package.path

local calls, handlers, timers, windows, rules, workspace_rules, layouts = {}, {}, {}, {}, {}, {}, {}
local active, settings = nil, { ["general.border_size"] = 2 }

local function monitor(name, x, y, width, height, workspace)
  return { name = name, x = x, y = y, width = width, height = height, scale = 1, transform = 0,
    reserved = { left = 0, top = 0, right = 0, bottom = 0 }, active_workspace = { name = workspace } }
end
local monitors = { monitor("main", 0, 1000, 2000, 1000, "1"), monitor("top", 0, 0, 2000, 1000, "10"), monitor("side", 2000, 0, 900, 1800, "6") }
local home_of = { ["10"] = monitors[2], ["6"] = monitors[3] }

local function emit(event, w) for _, fn in ipairs(handlers[event] or {}) do fn(w) end end

local function leave_group(w)
  if not w.group then return end
  for i, m in ipairs(w.group.members) do if m == w then table.remove(w.group.members, i) break end end
  w.group = nil
end

local function new_group(w)
  w.group = { members = { w }, add = function(self, other) self.members[#self.members + 1] = other; other.group = self end }
end

local run = {
  float = function(a)
    for _, w in ipairs(a.window.group and a.window.group.members or { a.window }) do w.floating = a.action == "enable" end
  end,
  resize = function(a) a.window.size = { x = a.x, y = a.y } end,
  center = function() end, alter_zorder = function() end, pin = function() end,
  fullscreen_state = function(a) a.window.fullscreen = a.internal end,
  toggle = function(a) new_group(a.window) end,
  focus = function(a) active = a.window; emit("window.active", active) end,
  tag = function(a)
    local tag = a.tag:sub(2)
    for i, t in ipairs(a.window.tags) do if t == tag then table.remove(a.window.tags, i) break end end
    if a.tag:sub(1, 1) == "+" then a.window.tags[#a.window.tags + 1] = tag end
  end,
  move = function(a)
    if a.out_of_group then return leave_group(a.window) end
    if not a.workspace then a.window.at = { x = a.x, y = a.y } return end
    a.window.workspace, a.window.monitor = { name = a.workspace }, home_of[a.workspace] or monitors[1]
    emit("window.move_to_workspace", a.window)
  end,
}
local function dsp(kind) return function(args) return { kind = kind, args = args } end end

---@diagnostic disable-next-line: lowercase-global
hl = {
  on = function(event, fn) handlers[event] = handlers[event] or {}; table.insert(handlers[event], fn) end,
  timer = function(fn, opts)
    local t = { fn = fn, ms = opts.timeout, kind = opts.type, enabled = true }
    function t:set_enabled(value) self.enabled = value end
    timers[#timers + 1] = t
    return t
  end,
  workspace_rule = function(rule) workspace_rules[rule.workspace] = rule end,
  window_rule = function(rule) rules[#rules + 1] = rule end,
  layout = { register = function(name, layout) layouts[name] = layout end },
  get_config = function(name) return settings[name] end,
  get_windows = function() return windows end,
  get_workspace_windows = function(name)
    local list = {}
    for _, w in ipairs(windows) do if w.workspace.name == name then list[#list + 1] = w end end
    return list
  end,
  get_window = function(spec)
    for _, w in ipairs(windows) do if "address:" .. w.address == spec then return w end end
  end,
  get_active_window = function() return active end,
  get_active_workspace = function() return active and active.workspace end,
  get_monitors = function() return monitors end,
  get_monitor = function(name) for _, m in ipairs(monitors) do if m.name == name then return m end end end,
  dsp = { focus = dsp("focus"), group = { toggle = dsp("toggle") }, window = {
    move = dsp("move"), float = dsp("float"), resize = dsp("resize"), center = dsp("center"), tag = dsp("tag"),
    alter_zorder = dsp("alter_zorder"), fullscreen_state = dsp("fullscreen_state"), pin = dsp("pin") } },
  dispatch = function(c) calls[#calls + 1] = c; run[c.kind](c.args) end,
}

-- Runs every one-shot timer due within ms, in order of time.
local function pass(ms)
  while true do
    local due
    for i, t in ipairs(timers) do
      if t.kind == "oneshot" and t.ms <= ms and (not due or t.ms < timers[due].ms) then due = i end
    end
    if not due then return end
    table.remove(timers, due).fn()
  end
end

local id = 0
local function open(class, workspace, extra)
  id = id + 1
  local w = { address = "0x" .. id, stable_id = id, class = class, title = class, mapped = true, floating = false, fullscreen = 0, tags = {},
    workspace = { name = workspace }, monitor = home_of[workspace] or monitors[1], at = { x = 10, y = 10 }, size = { x = 300, y = 200 } }
  for key, value in pairs(extra or {}) do w[key] = value end
  windows[#windows + 1] = w
  if w.join then w.join.group:add(w) end
  active = w
  emit("window.active", w)
  emit("window.open", w)
  return w
end
local function close(w)
  leave_group(w)
  for i, o in ipairs(windows) do if o == w then table.remove(windows, i) break end end
  emit("window.close", w)
  pass(1)
end
local function clear() while windows[1] do close(windows[1]) end; pass(9999); calls = {} end
local function focus(w) hl.dispatch(hl.dsp.focus({ window = w })) end
local function has(w, tag) for _, t in ipairs(w.tags) do if t == tag then return true end end return false end
local function together(a, b) return a.group ~= nil and a.group == b.group end

local state = os.tmpname()
local M = require("plugins/layout/layout")
local older, newer = open("signal", "6"), open("signal", "6", { tags = { "secondary" } })
M.setup({
  state = state,
  collect = "1",
  games = { "9" },
  workspaces = {
    ["1"] = { monitor = "main", default = true },
    ["10"] = { monitor = "top", persistent = true, halves = true },
    ["6"] = { monitor = "side", slots = true },
  },
  apps = {
    { "chat", "mail", "notes", "music", "cal", workspace = "10" },
    { "signal", workspace = "6", slot = { row = 3 } },
    { "tw", workspace = "6", slot = { row = 3, column = 3, columns = 1, above = true } },
    { "foot.app", "foot", workspace = "2", several = true },
    { "steam", workspace = "9" },
    { "browser", workspace = "6", slot = { row = 2 }, several = true, copy = true, named = { Main = "3" } },
    { "Caps", workspace = "10" },
    { "roaming", copy = true },
    { "viewer", workspace = "6", slot = { row = 1 }, copy = true },
  },
  alias = function(w) return w.class:match("^steam_app_") and "steam" or w.class:match("^foot%-") and "foot" or nil end,
  locked = function(w) return w.class == "game" end,
})

close(older)
assert(not has(newer, "secondary") and newer.at.y == 1202, "windows from before a config reload keep their roles")
clear()

assert(workspace_rules["10"].layout == "lua:omarchy-halves" and workspace_rules["1"].default and not workspace_rules["6"].layout)
local by_class = {}
for _, rule in ipairs(rules) do by_class[rule.match.class] = rule end
assert(by_class["(?i)^(foot\\.app|foot)$"].workspace == "2", "app names are matched literally")
assert(by_class["(?i)^(signal)$"].float and by_class["(?i)^(foot\\.app|foot)$"].float == nil, "only apps with slots float")
assert(not by_class["(?i)^(browser)$"], "a copying app opens where it was asked for")

local function placed(w, ctx_windows)
  local at = {}
  layouts["omarchy-halves"].recalculate({ area = "full", column = function(_, i) return i end, targets = (function()
    local list = {}
    for _, t in ipairs(ctx_windows) do list[#list + 1] = { window = t, place = function(_, box) at[t] = box end } end
    return list
  end)() })
  return at[w]
end

-- Halves
local chat = open("chat", "10")
assert(has(chat, "half-left") and placed(chat, { chat }) == "full", "a lone window takes the full width")
local mail = open("mail", "10")
assert(has(mail, "half-right") and placed(chat, { chat, mail }) == 1 and placed(mail, { chat, mail }) == 2)
local notes = open("notes", "10")
assert(together(notes, mail) and has(notes, "half-right"), "a new app becomes a tab on the half used last")
focus(chat)
local music = open("music", "10")
assert(together(music, chat) and has(music, "half-left"), "a new app follows focus to the other half")
M.half("right")()
assert(together(music, mail) and has(music, "half-right") and not has(music, "half-left"), "a key moves a tab across")
close(music)
focus(mail)
music = open("music", "10", { join = mail })
assert(together(music, mail) and has(music, "half-right"), "a tab Hyprland grouped by itself still gets its half")
close(mail); close(notes); close(chat)
chat = open("chat", "10")
assert(has(chat, "half-left") and not together(chat, music) and placed(music, { chat, music }) == 2, "a reopened app keeps its half")
close(music); close(chat); music = open("music", "10"); chat = open("chat", "10")
assert(has(music, "half-right") and has(chat, "half-left"), "the saved half counts, not the order of opening")
local popup = open("popup", "10")
assert(popup.floating and popup.workspace.name == "10" and not popup.group, "an unlisted window floats over the halves")
mail = open("mail", "10"); assert(together(mail, music))
popup = open("popup", "10", { join = mail })
assert(popup.floating and not popup.group and not mail.floating and not music.floating, "a popup grouped by Hyprland leaves the tabs alone")
close(mail); close(popup)
focus(chat); chat.fullscreen = 2; calls = {}
M.half("right")()
assert(#calls == 0, "a fullscreen window keeps its place")
chat.fullscreen = 1; M.half("right")()
assert(chat.fullscreen == 0 and has(chat, "half-right"), "a maximized window leaves that mode first")
clear()

-- Slots, extra windows and promotion
local signal = open("signal", "6")
assert(signal.floating and signal.at.x == 2002 and signal.at.y == 1202 and signal.size.x == 896 and signal.size.y == 596)
local tw = open("tw", "6")
assert(tw.at.x == 2602 and tw.size.x == 296 and calls[#calls].kind == "alter_zorder", "a narrow slot on top of the others")
local extra = open("signal", "6")
assert(not has(extra, "secondary"), "a second window waits, as the first may be a splash")
pass(1500)
assert(has(extra, "secondary") and extra.floating, "a second window of an app floats beside it")
extra.at = { x = 5, y = 5 }; M.put_back()
assert(extra.at.x == 5, "putting back leaves extra windows alone")
close(signal)
assert(not has(extra, "secondary") and extra.at.y == 1202, "it takes the place once the first is gone")
local splash = open("cal", "10")
local real = open("cal", "10")
close(splash); pass(1500)
assert(not has(real, "secondary") and has(real, "half-left"), "a window that outlives its splash is the app's main one")
clear()
open("foot", "2"); local second = open("foot", "2"); pass(1500)
assert(not has(second, "secondary"), "apps with several windows have no extras")
open("steam_app_1", "9"); second = open("steam_app_1", "9"); pass(1500)
assert(not has(second, "secondary"), "games have no extras")
second.floating = true; M.put_back()
assert(second.floating, "putting back keeps games floating")
clear()

-- Collecting and prompts
local stray = open("stray", "3"); pass(120)
assert(stray.workspace.name == "1", "an app without a home is collected")
assert(calls[#calls].args.follow, "and the view follows it")
open("foot", "2"); stray = open("late", "3"); focus(windows[#windows - 1]); pass(120)
assert(stray.workspace.name == "1" and not calls[#calls].args.follow, "unless another workspace is in view by then")
stray = open("stray2", "3", { floating = true }); pass(120)
assert(stray.workspace.name == "3", "a popup stays where it opened")
calls = {}; local prompt = open("pinentry-gtk", "10")
assert(#calls == 1 and calls[1].kind == "center" and not prompt.group, "a password prompt is only centered")
clear()

-- Copying apps
local main = open("browser", "3", { title = "Main" }); pass(1500)
assert(main.workspace.name == "3" and not main.floating, "a named window has its own home")
local tab = open("browser", "1"); pass(120)
assert(tab.workspace.name == "3" and tab.floating, "a new window opens on the one it came from")
clear()
open("browser", "3", { title = "Main" }); tab = open("browser", "3"); pass(120)
assert(tab.workspace.name == "6", "windows restored together don't copy each other")
clear()
tab = open("browser", "3"); pass(120)
assert(tab.workspace.name == "6" and tab.at.y == 602, "without a source it goes to its slot")
tab.title = "Main"; emit("window.title", tab)
assert(tab.workspace.name == "3" and not tab.floating, "a late name still moves it")
clear()

-- Keys
signal = open("signal", "6"); M.send_to("2")()
assert(signal.workspace.name == "2" and not signal.floating, "a window leaving its slot tiles again")
M.send("up")()
assert(signal.workspace.name == "10", "sent to the screen above")
local game = open("game", "1", { fullscreen = 2 }); calls = {}
M.send_to("2")(); M.send("up")()
assert(#calls == 0 and game.workspace.name == "1", "a locked window is not sent away")
pass(150); M.put_back()
assert(signal.workspace.name == "6" and signal.at.y == 1202, "putting back returns windows to their place")
signal.workspace = { name = "special:minimized", special = true }
unhide_window(signal.address)
assert(signal.workspace.name == "6", "a hidden window comes back to its place")
clear()

-- Less common app settings
open("foot-a", "2"); local second = open("foot-a", "2"); pass(9999)
assert(not has(second, "secondary") and not second.floating, "an alias takes over several")
local caps = open("caps", "10"); pass(9999)
assert(not caps.floating and has(caps, "half-left"), "app names ignore upper and lower case")
clear()
local roaming = open("roaming", "2"); pass(9999)
assert(roaming.workspace.name == "2", "an app that copies needs no workspace")
for _, c in ipairs(calls) do assert(c.kind ~= "move" or c.args.workspace or c.args.x or c.args.out_of_group, "a move needs a target") end
clear()
open("viewer", "6"); pass(9999)
local copy = open("viewer", "6"); pass(9999)
assert(not has(copy, "secondary"), "a copied window is not an extra")
clear()

-- Screens waking
local snapshot
for _, t in ipairs(timers) do if t.kind == "repeat" then snapshot = t end end
signal = open("signal", "6")
signal.at, signal.size = { x = 2100, y = 100 }, { x = 500, y = 600 }
snapshot.fn()
for cycle = 1, 2 do
  local side = table.remove(monitors, 3)
  signal.at = { x = 50, y = 50 }
  emit("monitor.removed"); pass(5000)
  assert(signal.at.x == 50, "nothing moves while a screen is missing")
  monitors[3] = side
  emit("monitor.added"); assert(not snapshot.enabled, "no snapshots while screens settle"); pass(5000)
  assert(signal.at.x == 2100 and signal.size.y == 600 and snapshot.enabled, "a moved window returns to its own frame, cycle " .. cycle)
end
signal.at = { x = 2030, y = 30 }
require("plugins/layout/wake")(M)
assert(signal.at.x == 2100 and signal.at.y == 100, "a config reload during the wake keeps the saved places")
signal.at.x = 2700; snapshot.fn()
assert(signal.at.x == 2100, "a window pushed off its screen is put back")
signal.size = { x = 500, y = 1900 }; snapshot.fn()
assert(signal.size.y == 1796 and signal.at.y == 2, "a window resized past the edge is trimmed, not reset")
os.remove(state); os.remove(state .. "sides.tsv"); os.remove(state .. "wake.tsv")

local roles = require("plugins/layout/roles")
local function win(address, stable_id, more)
  local w = { address = address, class = "app", stable_id = stable_id }
  for key, value in pairs(more or {}) do w[key] = value end
  return w
end
assert(roles.of(win("b", 7), { win("a", 3, { dialog = true }) }) == "main", "a dialog does not make the next window an extra")
assert(roles.promote("app", { win("a", 5), win("b", 9, { extra = true }) }) == nil)
assert(roles.promote("app", { win("a", 9, { extra = true }), win("b", 6, { extra = true }) }) == "b", "only the oldest extra is promoted")
print("layout works")
