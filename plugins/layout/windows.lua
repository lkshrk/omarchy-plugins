-- What a window is: its app, whether it is a dialog, and which window of an app is the real one.
local roles = require((...):match("^(.*[/.])") .. "roles")

return function(L)
  local options = L.options

  function L.has_tag(w, tag)
    for _, t in ipairs(type(w.tags) == "table" and w.tags or {}) do
      if t == tag or t == tag .. "*" then return true end
    end
    return false
  end

  function L.app(w)
    return L.apps[(options.alias(w) or w.class or ""):lower()]
  end

  -- The workspace this window belongs on, or nil for an app that isn't listed.
  function L.home(w)
    local app = L.app(w)
    return app and (app.named and app.named[w.title] or app.workspace)
  end

  function L.has_slots(workspace)
    return (options.workspaces[workspace] or {}).slots == true
  end

  function L.has_halves(workspace)
    return (options.workspaces[workspace] or {}).halves == true
  end

  function L.is_prompt(w)
    local class = w.class or ""
    return class == "gcr-prompter" or class:match("^[Pp]inentry") ~= nil or class:match("^org%.gnupg%.[Pp]inentry") ~= nil
  end

  function L.is_dialog(w)
    return L.has_tag(w, "dialog") or L.has_tag(w, "pip") or L.has_tag(w, "floating-window") or L.has_tag(w, "secondary")
      or (w.class or ""):match("^org%.omarchy%.") ~= nil or options.dialog(w) == true
  end

  -- True when the layout decides where this window goes, so nothing else should.
  function L.is_placed(w)
    local name = w.workspace and w.workspace.name
    return not w.floating or L.has_slots(name) or L.has_halves(name)
  end

  function L.xy(v)
    if type(v) ~= "table" then return 0, 0 end
    return v.x or v[1] or 0, v.y or v[2] or 0
  end

  function L.bounds(monitor)
    local w, h = monitor.width, monitor.height
    if monitor.transform % 2 == 1 then w, h = h, w end
    return { x = monitor.x, y = monitor.y, w = w / monitor.scale, h = h / monitor.scale }
  end

  function L.area(monitor)
    local b, r = L.bounds(monitor), monitor.reserved
    return { x = b.x + r.left, y = b.y + r.top, w = b.w - r.left - r.right, h = b.h - r.top - r.bottom }
  end

  function L.move_to(w, workspace)
    if w.workspace and w.workspace.name == workspace then return end
    L.placing = true
    hl.dispatch(hl.dsp.window.move({ workspace = workspace, window = w, follow = false }))
    L.placing = false
  end

  function L.ungroup(w)
    if w.group then hl.dispatch(hl.dsp.window.move({ out_of_group = true, window = w })) end
  end

  function L.find(address)
    local w = hl.get_window("address:" .. address)
    return w and w.mapped and w or nil
  end

  -- Runs fn with the window as it is after a delay, if it still exists.
  function L.later(w, ms, fn)
    local address = w.address
    hl.timer(function()
      local now = L.find(address)
      if now then fn(now) end
    end, { timeout = ms, type = "oneshot" })
  end

  -- Small tab-separated state files keyed by their first field.
  function L.load(name)
    local rows = {}
    local f = io.open(options.state .. name .. ".tsv", "r")
    if not f then return rows end
    for line in f:lines() do
      local fields = {}
      for field in (line .. "\t"):gmatch("(.-)\t") do fields[#fields + 1] = field end
      if #fields > 1 then rows[table.remove(fields, 1)] = fields end
    end
    f:close()
    return rows
  end

  function L.save(name, rows)
    local f = io.open(options.state .. name .. ".tsv", "w")
    if not f then return end
    for key, fields in pairs(rows) do f:write(key, "\t", table.concat(fields, "\t"), "\n") end
    f:close()
  end

  local known, settled, generation, listeners = {}, {}, {}, {}

  function L.role(address) return known[address] end
  function L.settled(address) return settled[address] == true end
  function L.on_role(fn) listeners[#listeners + 1] = fn end

  local function describe(w)
    return { address = w.address, class = w.class, stable_id = w.stable_id, dialog = L.is_dialog(w), extra = known[w.address] == "extra" }
  end

  local function mapped()
    local list = {}
    for _, w in ipairs(hl.get_windows()) do
      if w.mapped then list[#list + 1] = describe(w) end
    end
    return list
  end

  local function classify(w)
    local app = L.app(w)
    return roles.of(w, mapped(), app and (app.several or app.copy))
  end

  local function announce(w, role, promoted)
    known[w.address] = role
    for _, fn in ipairs(listeners) do fn(w, role, promoted) end
  end

  -- An app's first window is decided at open; one opened beside an older window waits, since that may be a closing splash.
  -- Addresses are reused after a window closes, so each timer only acts on the open it was started for.
  hl.on("window.open", function(w)
    local address = w.address
    local gen = (generation[address] or 0) + 1
    generation[address], settled[address] = gen, nil
    if classify(w) == "main" then announce(w, "main") else known[address] = "pending" end
    L.later(w, options.settle_ms, function(now)
      if generation[address] ~= gen then return end
      settled[address] = true
      if known[address] == "pending" then announce(now, classify(now)) end
    end)
  end)

  -- Cleared after the other close handlers have run, so they can still ask for its role.
  hl.on("window.close", function(w)
    if not w or not w.address then return end
    local address, gen, class = w.address, generation[w.address], w.class
    hl.timer(function()
      if generation[address] ~= gen then return end
      known[address], settled[address] = nil, nil
      local promoted = class and roles.promote(class, mapped())
      local now = promoted and L.find(promoted)
      if now then announce(now, "main", true) end
    end, { timeout = 1, type = "oneshot" })
  end)

  -- A config reload starts with empty tables; windows already open count as long settled.
  function L.adopt()
    for _, w in ipairs(hl.get_windows()) do
      if w.mapped and w.address then
        generation[w.address], settled[w.address] = 1, true
        known[w.address] = classify(w)
      end
    end
  end
end
