-- Where new and moved windows go, and putting everything back.
return function(L)
  local options = L.options

  -- Windows taking another window's frame; their move event arrives after L.placing is reset.
  local copying = {}

  -- Hyprland adds a new window to the focused group by itself, and floating one member floats them all.
  local function float(w, on)
    if on then L.ungroup(w) end
    hl.dispatch(hl.dsp.window.float({ action = on and "enable" or "disable", window = w }))
  end

  local function unmaximize(w)
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 0, window = w }))
  end

  local function refreshed(w)
    return L.find(w.address) or w
  end

  function L.arrive(w)
    if L.placing or not w or not w.workspace or L.is_dialog(w) or copying[w.address] then return end
    local workspace = w.workspace.name
    if L.has_halves(workspace) then
      float(w, false)
      L.join_half(w, L.pick_half(w))
    elseif L.has_slots(workspace) then
      L.fill_slot(w)
    end
  end

  local function focus(w)
    hl.dispatch(hl.dsp.focus({ window = w }))
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w }))
  end

  -- Hyprland settles focus after window.open handlers run, so focusing from inside them can be undone.
  local function focus_soon(w)
    L.later(w, 150, focus)
  end

  local function float_centered(w)
    float(w, true)
    hl.dispatch(hl.dsp.window.center({ window = w }))
    focus_soon(w)
  end

  -- Settings and other extra windows share the app's class, so they would otherwise take the main window's place.
  L.on_role(function(w, role, promoted)
    if promoted then
      hl.dispatch(hl.dsp.window.tag({ tag = "-secondary", window = w }))
      L.arrive(refreshed(w))
      return
    end
    -- A window whose role waited for the settle time skipped its place at open.
    if role == "main" then
      if L.settled(w.address) and w.workspace and L.home(w) == w.workspace.name then L.arrive(w) end
      return
    end
    if role ~= "extra" or L.is_dialog(w) or not L.is_placed(w) then return end
    -- Proton games share their class with launchers left open beside them, so these never become extras.
    if (w.fullscreen or 0) ~= 0 or (w.workspace and L.games[w.workspace.name]) then return end
    hl.dispatch(hl.dsp.window.tag({ tag = "+secondary", window = w }))
    float_centered(w)
  end)

  local function go_home(w, home)
    if not home then return end
    if not (w.workspace and w.workspace.name == home) then
      L.move_to(w, home)
      if not L.has_slots(home) and not L.has_halves(home) then return float(w, false) end
      w = refreshed(w)
    end
    L.arrive(w)
  end

  local function place_exact(w, x, y, width, height)
    float(w, true)
    hl.dispatch(hl.dsp.window.resize({ x = width, y = height, window = w }))
    hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = w }))
  end

  local function copy_frame(w, source)
    local x, y = L.xy(source.at)
    local width, height = L.xy(source.size)
    local workspace, from, address = source.workspace and source.workspace.name, source.address, w.address
    copying[address] = true
    hl.timer(function() copying[address] = nil end, { timeout = 1000, type = "oneshot" })
    L.later(w, 120, function(new)
      if workspace then L.move_to(new, workspace) end
      if (new.fullscreen or 0) ~= 0 then unmaximize(new) end
      local src = L.find(from)
      -- A workspace holds one fullscreen window, so a maximized source floats at its frame and hands the mode to the new window.
      if src and (src.fullscreen or 0) ~= 0 and src.workspace and src.workspace.name == workspace then
        local mode = src.fullscreen
        local sx, sy = L.xy(src.at)
        local sw, sh = L.xy(src.size)
        unmaximize(src)
        place_exact(src, sx, sy, sw, sh)
        hl.dispatch(hl.dsp.window.fullscreen_state({ internal = mode, client = mode, window = new }))
      else
        place_exact(new, x, y, width, height)
      end
      focus(new)
    end)
  end

  -- When each copying app's window last had focus; a new window can pull focus elsewhere before window.open.
  local seen, sequence, focused = {}, 0, nil

  local function copies(w)
    local app = w and w.address and L.app(w)
    return app and app.copy and app or nil
  end

  hl.on("window.active", function(w)
    sequence = sequence + 1
    if focused then seen[focused] = { order = sequence, time = os.time() } end
    focused = copies(w) and w.address or nil
    if focused then seen[focused] = { order = sequence, time = os.time() } end
  end)

  -- Session restore opens several windows at once, so only a settled window counts as the source.
  local function copy_source(w)
    seen[w.address] = nil
    local best, best_order = nil, -1
    for address, entry in pairs(seen) do
      if (address == focused or os.time() - entry.time <= 2) and entry.order > best_order then
        local candidate = L.find(address)
        if candidate and L.app(candidate) == L.app(w) and L.settled(address) then best, best_order = candidate, entry.order end
      end
    end
    return best
  end

  -- Hyprland floats popups (share picker, fixed-size windows) only after window.open on some layouts, so decide a moment later.
  local function collect(w)
    if (w.fullscreen or 0) ~= 0 or not w.workspace or w.workspace.special then return end
    if w.floating or L.has_tag(w, "dialog") then
      hl.dispatch(hl.dsp.window.center({ window = w }))
      return focus_soon(w)
    end
    if L.is_dialog(w) or not options.collect or w.workspace.name == options.collect then return end
    local active = hl.get_active_workspace()
    local follow = active ~= nil and active.name == w.workspace.name
    hl.dispatch(hl.dsp.window.move({ workspace = options.collect, window = w, follow = follow }))
  end

  hl.on("window.open", function(w)
    if L.is_prompt(w) then
      hl.dispatch(hl.dsp.window.center({ window = w }))
      return
    end
    if copies(w) then
      local source = copy_source(w)
      if source then return copy_frame(w, source) end
      go_home(w, L.home(w))
      return focus_soon(w)
    end
    if w.floating and not L.is_placed(w) then return end
    -- Only an app that lives on this workspace takes a place; anything else is a popup or gets collected.
    if not w.workspace or L.home(w) ~= w.workspace.name then
      -- The halves layout tiles everything, so Hyprland never floats a popup there on its own.
      if w.workspace and L.has_halves(w.workspace.name) then return float_centered(w) end
      return L.later(w, 120, collect)
    end
    -- A second window of the app may be a settings popup; on_role places it once its role is known.
    if L.role(w.address) ~= "pending" then L.arrive(w) end
  end)

  -- Hyprland carries a floating window's relative position to the new monitor after this event, so place it once that's done.
  hl.on("window.move_to_workspace", function(w)
    if w and w.address then L.later(w, 120, L.arrive) end
  end)

  -- Browsers set a restored window's name a moment after opening it; other titles must not undo a manual move.
  hl.on("window.title", function(w)
    local app = w and w.mapped and L.app(w)
    if app and app.named and app.named[w.title] then go_home(w, app.named[w.title]) end
  end)

  local function home_of(w)
    return L.home(w) or (not w.floating and options.collect or nil)
  end

  -- Called by the Apps plugin's focus-app through hyprctl eval when an app key picks a hidden window.
  function unhide_window(address)
    local w = L.find(address)
    if not w then return end
    local home = home_of(w) or options.collect
    if home then L.move_to(w, home) end
    L.arrive(refreshed(w))
  end

  function L.put_back()
    local moved = {}
    for _, w in ipairs(hl.get_windows()) do
      if w.mapped and w.workspace and not w.workspace.special and not L.is_dialog(w) then
        local home = home_of(w)
        if home then
          L.move_to(w, home)
          if not L.has_slots(home) and not L.games[home] then
            L.placing = true
            float(w, false)
            L.placing = false
          end
          moved[#moved + 1] = w
        end
      end
    end
    for _, above in ipairs({ false, true }) do
      for _, w in ipairs(moved) do
        if (L.slot(w).above == true) == above then L.arrive(refreshed(w)) end
      end
    end
  end
end
