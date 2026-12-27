package.path = (arg[0]:match("^(.*)/tests/") or ".") .. "/plugins/tray/?.lua;" .. package.path

local windows, rules, handlers, timers, tagged = {}, {}, {}, {}, {}

---@diagnostic disable-next-line: lowercase-global
hl = {
  get_windows = function() return windows end,
  window_rule = function(rule) rules[rule.name] = rule end,
  on = function(event, fn) handlers[event] = fn end,
  timer = function(fn, options) timers[#timers + 1] = { fn = fn, ms = options.timeout } end,
  dispatch = function(action) tagged[#tagged + 1] = action.window.address .. " " .. action.tag end,
  dsp = { window = { tag = function(args) return args end } },
}

local function is(actual, expected, what)
  if actual ~= expected then error(("%s: expected %s, got %s"):format(what, tostring(expected), tostring(actual)), 2) end
end

local told
require("tray").setup({ before_menu = function(class, ms) told = class .. " " .. ms end })
local open = handlers["window.open_early"]

windows = {
  { address = "0x1", pid = 7, class = "steam_app.exe (x86)" },
  { address = "0x2", pid = 8, class = "foot" },
}
open({ address = "0x9", pid = 7 })
is(#tagged, 0, "windows are left alone without a click in the tray")

tray_menu_expected(99)
is(next(rules), nil, "an app without windows needs no rule")

tray_menu_expected(7)
local rule = rules["tray-menu-1"]
is(rule.match.class, "^steam_app\\.exe \\(x86\\)$", "the rule matches exactly this app")
is(rule.float, true, "the menu floats")
is(rule.workspace, "unset", "the menu stays on the current workspace")
is(told, "steam_app.exe (x86) 3000", "before_menu gets the app and the time")
open({ address = "0x1", pid = 7 })
open({ address = "0x3", pid = 8 })
is(#tagged, 0, "neither an open window nor another app's is the menu")
open({ address = "0x4", pid = 7 })
open({ address = "0x5", pid = 7 })
is(table.concat(tagged, ","), "0x4 +tray-menu", "only the first new window is the menu")
timers[1].fn()
is(rules["tray-menu-1"].enabled, false, "the rule ends")

tray_menu_expected(7)
tray_menu_expected(8)
timers[2].fn()
open({ address = "0x6", pid = 8 })
is(tagged[2], "0x6 +tray-menu", "an older click running out does not cancel a newer one")
tray_menu_expected(7)
timers[4].fn()
open({ address = "0x7", pid = 7 })
is(#tagged, 2, "a window after the time is not the menu")

require("tray").setup()
tray_menu_expected(7)
is(rules["tray-menu-5"].float, true, "works without options")
print("tray menus work")
