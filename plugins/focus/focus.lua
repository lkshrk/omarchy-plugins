local M = {}
local options = { mouse = true, raise = true, cover = true, game_tag = "game", hold_ms = 50 }

-- Where a shortcut last left the mouse on each screen, and in the game.
local left, in_game = {}, nil
local generation = 0

local function is_game(w)
  for _, t in ipairs(type(w.tags) == "table" and w.tags or {}) do
    if t == options.game_tag or t == options.game_tag .. "*" then return true end
  end
  return false
end

local function bounds(monitor)
  local w, h = monitor.width, monitor.height
  if monitor.transform % 2 == 1 then w, h = h, w end
  return { x = monitor.x, y = monitor.y, w = w / monitor.scale, h = h / monitor.scale }
end

local function on(monitor, pos)
  local b = bounds(monitor)
  return pos.x >= b.x and pos.x < b.x + b.w and pos.y >= b.y and pos.y < b.y + b.h
end

-- Read before the focus changes; returns where the mouse belongs afterwards, or nil to leave it alone.
local function plan(monitor, w)
  if not options.mouse then return end
  local from, pos = hl.get_monitor_at_cursor(), hl.get_cursor_pos()
  if not monitor or not from or not pos then return end
  local active = hl.get_active_window()
  local leaving = active and is_game(active) and active.monitor and active.monitor.name == from.name
  local entering = w and is_game(w)
  if leaving and entering then return end
  if leaving then in_game = { x = pos.x, y = pos.y } end
  if from.name == monitor.name and not (entering and in_game) then return end
  left[from.name] = { x = pos.x, y = pos.y }
  local b, spot = bounds(monitor), entering and in_game or left[monitor.name]
  if not spot or not on(monitor, spot) then spot = { x = b.x + b.w / 2, y = b.y + b.h / 2 } end
  return { x = math.floor(spot.x), y = math.floor(spot.y), monitor = monitor }
end

local function move(spot)
  if spot then hl.dispatch(hl.dsp.cursor.move({ x = spot.x, y = spot.y })) end
end

-- A game confines the mouse until it has really lost focus, and crossing screens can hand focus on, so both are checked once more.
local function hold(target, spot)
  generation = generation + 1
  local current = generation
  hl.timer(function()
    if current ~= generation then return end
    local w, active, pos = target(), hl.get_active_window(), hl.get_cursor_pos()
    if w and w.mapped and (not active or active.address ~= w.address) then hl.dispatch(hl.dsp.focus({ window = w })) end
    if spot and pos and not on(spot.monitor, pos) then move(spot) end
  end, { timeout = options.hold_ms, type = "oneshot" })
end

local function top_window(workspace)
  local best
  for _, w in ipairs(hl.get_windows()) do
    if w.mapped and not w.hidden and not w.pinned and w.workspace and w.workspace.name == workspace then
      local game, best_game = is_game(w), best and is_game(best)
      if not best or (game and not best_game) or (game == best_game and w.focus_history_id < best.focus_history_id) then best = w end
    end
  end
  return best
end

function M.workspace(name)
  return function()
    local w, workspace = top_window(name), hl.get_workspace(name)
    local spot = plan(w and w.monitor or workspace and workspace.monitor, w)
    hl.dispatch(hl.dsp.focus({ workspace = name }))
    if w then hl.dispatch(hl.dsp.focus({ window = w })) end
    -- A workspace without windows only gets its screen once it opens.
    if not w and not workspace then spot = plan(hl.get_active_monitor()) end
    move(spot)
    hold(function() return top_window(name) end, spot)
  end
end

-- Global so scripts and shell plugins can call it through hyprctl dispatch, which needs a dispatcher back.
function switch_window(selector)
  local w = hl.get_window(selector)
  local spot = plan(w and w.monitor, w)
  hl.dispatch(hl.dsp.focus({ window = selector }))
  move(spot)
  hold(function() return hl.get_window(selector) end, spot)
  return hl.dsp.no_op()
end

-- Hyprland lets a focused floating window stay drawn over a fullscreen one; refocusing the fullscreen window sends them back under it.
local function cover(w)
  if not w or w.fullscreen == 0 or not w.workspace then return end
  for _, other in ipairs(hl.get_workspace_windows(w.workspace.name)) do
    if other.address ~= w.address and other.floating and not other.pinned and other.allowed_over_fullscreen then
      hl.dispatch(hl.dsp.window.alter_zorder({ mode = "bottom", window = other }))
    end
  end
end

-- Hyprland raises a floating window only when it is clicked, so one focused any other way stays covered.
local function raise(w)
  if not w or not w.mapped or not w.floating or (w.fullscreen or 0) ~= 0 then return end
  hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w }))
end

function M.setup(user)
  for key, value in pairs(user or {}) do
    if type(value) ~= type(options[key]) then error("focus: unknown or wrong option: " .. tostring(key), 2) end
    options[key] = value
  end
  if options.cover then hl.on("window.active", cover) end
  if options.raise then hl.on("window.active", raise) end
end

return M
