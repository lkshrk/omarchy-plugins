-- Entry point: options, workspace and window rules, and the functions for your own keys.
local base = (...):match("^(.*[/.])") or ""

local L = {
  options = {
    workspaces = {},
    apps = {},
    collect = nil,
    games = {},
    rows = 3,
    columns = 3,
    settle_ms = 1500,
    state = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/omarchy-layout-",
    alias = function() end,
    dialog = function() return false end,
    locked = function() return false end,
  },
  -- True while the plugin moves windows itself, so its workspace-change handler leaves them alone.
  placing = false,
  apps = {},
  monitors = {},
}

local function regex(class)
  return (class:gsub("[%.%(%)%[%]%+%?%*%^%$%|%{%}\\]", "\\%0"))
end

local function add_workspaces()
  local names = {}
  for name in pairs(L.options.workspaces) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    local ws = L.options.workspaces[name]
    hl.workspace_rule({
      workspace = name, monitor = ws.monitor, default = ws.default, persistent = ws.persistent,
      layout = ws.halves and "lua:omarchy-halves" or nil,
    })
    if ws.monitor then L.monitors[ws.monitor] = true end
  end
end

-- Omarchy's helper also records which apps float, for its floating workspaces.
local function add_rule(class, rule)
  if o and o.window then return o.window(class, rule) end
  rule.match = { class = class }
  hl.window_rule(rule)
end

local function add_apps()
  for _, app in ipairs(L.options.apps) do
    local classes = {}
    for i, class in ipairs(app) do
      L.apps[class:lower()] = app
      classes[i] = regex(class)
    end
    -- An app that copies frames opens where it was asked for and is placed from there.
    if not app.copy then
      local rule = { workspace = app.workspace, float = L.has_slots(app.workspace) or nil }
      add_rule("(?i)^(" .. table.concat(classes, "|") .. ")$", rule)
    end
  end
end

function L.setup(options)
  for key, value in pairs(options or {}) do L.options[key] = value end
  local games = {}
  for _, name in ipairs(L.options.games) do games[name] = true end
  L.games = games
  for _, part in ipairs({ "windows", "halves", "slots", "place", "move" }) do require(base .. part)(L) end
  add_workspaces()
  add_apps()
  L.adopt()
  require(base .. "wake")(L)
end

return L
