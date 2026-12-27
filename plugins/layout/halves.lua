-- Two fixed halves; more windows on a half become tabs instead of new tiles.
return function(L)
  local LEFT, RIGHT = "half-left", "half-right"
  local last = {}

  local function marked(w)
    return L.has_tag(w, RIGHT) and "right" or L.has_tag(w, LEFT) and "left" or nil
  end

  local function side_of(w)
    return marked(w) or "left"
  end

  -- The side each app last took, so windows reopened in any order after a restart return to their half.
  local function stored(class)
    local row = L.load("sides")[class]
    local side = row and row[1]
    return (side == "left" or side == "right") and side or nil
  end

  local function remember(class, side)
    if not class or class == "" then return end
    local sides = L.load("sides")
    if sides[class] and sides[class][1] == side then return end
    sides[class] = { side }
    L.save("sides", sides)
  end

  -- A lone window takes the full width.
  hl.layout.register("omarchy-halves", {
    recalculate = function(ctx)
      local used = {}
      for _, target in ipairs(ctx.targets) do
        if target.window then used[side_of(target.window)] = true end
      end
      local split = used.left and used.right
      for _, target in ipairs(ctx.targets) do
        local side = target.window and side_of(target.window) or "left"
        target:place(split and ctx:column(side == "left" and 1 or 2, 2) or ctx.area)
      end
    end,
  })

  local function tiled_beside(w)
    local list = {}
    for _, other in ipairs(hl.get_workspace_windows(w.workspace.name)) do
      if other ~= w and not other.floating then list[#list + 1] = other end
    end
    return list
  end

  local function in_group(group, w)
    local members = group and group.members
    if type(members) ~= "table" then return members == w end
    for _, m in ipairs(members) do
      if m == w then return true end
    end
    return false
  end

  -- An opening window may already have focus, so only windows that have a half count as the last one used.
  hl.on("window.active", function(w)
    if w and w.address and w.workspace and not w.floating and L.has_halves(w.workspace.name) then
      last[w.workspace.name] = marked(w) or last[w.workspace.name]
    end
  end)

  function L.pick_half(w)
    local side = marked(w) or stored(w.class)
    if side then return side end
    local taken = {}
    for _, other in ipairs(tiled_beside(w)) do taken[side_of(other)] = true end
    if not taken.left then return "left" end
    if not taken.right then return "right" end
    return last[w.workspace.name] or "left"
  end

  local function mark(w, side)
    hl.dispatch(hl.dsp.window.tag({ tag = "-" .. (side == "left" and RIGHT or LEFT), window = w }))
    hl.dispatch(hl.dsp.window.tag({ tag = "+" .. (side == "left" and LEFT or RIGHT), window = w }))
    last[w.workspace.name] = side
  end

  function L.join_half(w, side)
    remember(w.class, side)
    for _, other in ipairs(tiled_beside(w)) do
      if side_of(other) == side then
        -- Hyprland adds a new window to the focused group by itself; without its mark it would pull the group to the left.
        if in_group(other.group, w) then return mark(w, side) end
        L.ungroup(w)
        mark(w, side)
        if not other.group then hl.dispatch(hl.dsp.group.toggle({ window = other })) end
        other.group:add(w)
        return
      end
    end
    L.ungroup(w)
    mark(w, side)
    -- A tag change does not re-run the layout, and no layout message does either; leaving and re-entering tiling does.
    hl.dispatch(hl.dsp.window.float({ action = "enable", window = w }))
    hl.dispatch(hl.dsp.window.float({ action = "disable", window = w }))
  end
end
