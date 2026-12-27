-- Actions for your own keys.
return function(L)
  local function unlocked()
    local w = hl.get_active_window()
    return w and not L.options.locked(w) and w or nil
  end

  function L.half(side)
    return function()
      local w = hl.get_active_window()
      if not w or not w.workspace or not L.has_halves(w.workspace.name) then return end
      local mode = w.fullscreen or 0
      if mode >= 2 then return end
      if mode ~= 0 then hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 0, window = w })) end
      if w.floating then
        L.ungroup(w)
        hl.dispatch(hl.dsp.window.float({ action = "disable", window = w }))
      end
      L.join_half(w, side)
    end
  end

  -- The screen whose centre lies furthest in the arrow's direction from this one, preferring the closest on the cross axis.
  local function neighbour(from, dir)
    local fa = L.area(from)
    local fx, fy = fa.x + fa.w / 2, fa.y + fa.h / 2
    local best, best_score
    for _, m in ipairs(hl.get_monitors()) do
      if m ~= from then
        local a = L.area(m)
        local dx, dy = a.x + a.w / 2 - fx, a.y + a.h / 2 - fy
        local along = ({ left = -dx, right = dx, up = -dy, down = dy })[dir]
        local across = (dir == "left" or dir == "right") and math.abs(dy) or math.abs(dx)
        if along > 0 then
          local score = along + across * 2
          if not best_score or score < best_score then best, best_score = m, score end
        end
      end
    end
    return best
  end

  local function relocate(w, workspace)
    local from_slots = w.floating and w.workspace and L.has_slots(w.workspace.name)
    L.ungroup(w)
    -- Hyprland refuses to move a pinned window to another workspace.
    local pinned = w.pinned
    if pinned then hl.dispatch(hl.dsp.window.pin({ window = w })) end
    hl.dispatch(hl.dsp.window.move({ workspace = workspace, window = w }))
    if pinned then hl.dispatch(hl.dsp.window.pin({ window = w })) end
    -- Slots float everything; elsewhere the window should tile again.
    if from_slots and not L.has_slots(workspace) and not L.is_dialog(w) then
      hl.dispatch(hl.dsp.window.float({ action = "disable", window = w }))
    elseif w.floating then
      hl.dispatch(hl.dsp.window.center({ window = w }))
    end
  end

  function L.send(dir)
    return function()
      local w = unlocked()
      if not w or not w.monitor then return end
      local target = neighbour(w.monitor, dir)
      local workspace = target and target.active_workspace
      if workspace then relocate(w, workspace.name) end
    end
  end

  function L.send_to(workspace)
    return function()
      local w = unlocked()
      if w then relocate(w, workspace) end
    end
  end
end
