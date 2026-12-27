-- Hyprland only keeps the size of a floating window, so its last frame is saved and turned into a window rule.
local M = {}

local options = {
  file = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/omarchy-frames.tsv",
  several = {},
  ignore = {},
  skip = function() return false end,
  dialog = function() return false end,
  splash_ms = 1500,
  app_after_ms = 10000,
  save_every_ms = 5000,
  forget_days = 60,
}

local TOLERANCE = 2

local function xy(v)
  if type(v) ~= "table" then return 0, 0 end
  return v.x or v[1] or 0, v.y or v[2] or 0
end

local function has_tag(w, tag)
  for _, t in ipairs(type(w.tags) == "table" and w.tags or {}) do
    if t == tag or t == tag .. "*" then return true end
  end
  return false
end

local function is_dialog(w)
  return has_tag(w, "pip") or has_tag(w, "floating-window") or (w.class or ""):match("^org%.omarchy%.") ~= nil or options.dialog(w)
end

-- After a window closes, Hyprland reports focus with a freed window whose fields are all nil.
local function live(w)
  return w ~= nil and w.address ~= nil
end

-- Tabs and newlines would split the key across fields or rows of the file.
local function title_key(class, title)
  if not class or class == "" or not title or title == "" or (class .. title):find("[\t\n]") then return nil end
  return class .. "|" .. title
end

local function app_key(class)
  if not class or class == "" or class:find("[\t\n]") then return nil end
  return class .. "|"
end

local function split(key)
  local bar = key:find("|", 1, true)
  local title = key:sub(bar + 1)
  return key:sub(1, bar - 1), title ~= "" and title or nil
end

local function escape(s)
  return (s:gsub("[%.%(%)%[%]%+%?%*%^%$%|%{%}\\]", "\\%0"))
end

local function parse(row)
  if not row then return nil end
  local x, y, w, h = tonumber(row[1]), tonumber(row[2]), tonumber(row[3]), tonumber(row[4])
  if x and y and w and h then return { x = x, y = y, w = w, h = h } end
end

local function load_file()
  local rows = {}
  local f = io.open(options.file, "r")
  if not f then return rows end
  for line in f:lines() do
    local fields = {}
    for field in (line .. "\t"):gmatch("(.-)\t") do fields[#fields + 1] = field end
    if #fields > 1 and fields[1]:find("|", 1, true) then rows[table.remove(fields, 1)] = fields end
  end
  f:close()
  return rows
end

local function save_file(rows)
  local f = io.open(options.file, "w")
  if not f then return end
  for key, fields in pairs(rows) do f:write(key, "\t", table.concat(fields, "\t"), "\n") end
  f:close()
end

-- An app's first window is its main one; "extra" windows opened beside it never set the app's frame.
local roles, opened, settled, generation = {}, {}, {}, {}

local function classify(w)
  if options.several[w.class] then return "main" end
  for _, other in ipairs(hl.get_windows()) do
    if other.mapped and other.address ~= w.address and other.class == w.class and not is_dialog(other)
      and other.stable_id < w.stable_id then
      return "extra"
    end
  end
  return "main"
end

-- A splash that outlives the settle time turns the real window into an extra; this undoes that once the splash is gone.
local function promote(class)
  local oldest
  for _, w in ipairs(hl.get_windows()) do
    if w.mapped and w.class == class then
      local extra = roles[w.address] == "extra"
      if not extra and not is_dialog(w) then return end
      if extra and (not oldest or w.stable_id < oldest.stable_id) then oldest = w end
    end
  end
  if oldest then roles[oldest.address] = "main" end
end

-- Addresses are reused after a window closes, so each timer only acts on the open it was started for.
local function track_open(w)
  local address = w.address
  local gen = (generation[address] or 0) + 1
  generation[address], opened[address], settled[address] = gen, os.time(), nil
  roles[address] = classify(w) == "main" and "main" or "pending"
  hl.timer(function()
    if generation[address] ~= gen then return end
    local now = hl.get_window("address:" .. address)
    if not now or not now.mapped then return end
    settled[address] = true
    if roles[address] == "pending" then roles[address] = classify(now) end
  end, { timeout = options.splash_ms, type = "oneshot" })
end

local function track_close(w)
  local address, gen, class = w.address, generation[w.address], w.class
  hl.timer(function()
    if generation[address] ~= gen then return end
    roles[address], opened[address], settled[address] = nil, nil, nil
    if class then promote(class) end
  end, { timeout = 1, type = "oneshot" })
end

-- A config reload starts with empty tables; windows already open count as long settled.
local function track_existing()
  for _, w in ipairs(hl.get_windows()) do
    if w.mapped and w.address then
      generation[w.address], settled[w.address] = 1, true
      opened[w.address] = os.time() - math.ceil(options.app_after_ms / 1000)
      roles[w.address] = classify(w)
    end
  end
end

local function in_scope(w, closing)
  return live(w) and (closing or w.mapped) and w.floating and (w.fullscreen or 0) == 0 and w.workspace ~= nil
    and not w.workspace.special and not is_dialog(w) and not options.skip(w)
    and not options.ignore[title_key(w.class, w.title) or ""]
end

local function may_set_app_frame(w)
  local since = opened[w.address]
  return roles[w.address] == "main" and not options.several[w.class]
    and since ~= nil and (os.time() - since) * 1000 >= options.app_after_ms
end

local function monitor_for(frame)
  local cx, cy = frame.x + frame.w / 2, frame.y + frame.h / 2
  for _, m in ipairs(hl.get_monitors()) do
    local w, h = m.width / m.scale, m.height / m.scale
    if m.transform % 2 == 1 then w, h = h, w end
    if cx >= m.x and cx < m.x + w and cy >= m.y and cy < m.y + h then return m end
  end
end

-- Rule names are unique per creation, since a redefined rule keeps its place and the newest rule wins a conflict.
local rules, made = {}, 0

local function drop(key)
  if not rules[key] then return end
  hl.window_rule({ name = rules[key], enabled = false, match = { class = "^$" } })
  rules[key] = nil
end

local function create(key, frame)
  local monitor = monitor_for(frame)
  if not monitor then return drop(key) end
  if not rules[key] then
    made = made + 1
    rules[key] = "frames-" .. made
  end
  local class, title = split(key)
  local match = { class = "^" .. escape(class) .. "$" }
  if title then match.title = "^" .. escape(title) .. "$" end
  hl.window_rule({
    name = rules[key], match = match,
    size = { frame.w, frame.h }, move = { frame.x - monitor.x, frame.y - monitor.y },
  })
end

-- A title frame must win over its app's frame, so a new app rule is followed by fresh copies of that app's title rules.
local function register(key, frames)
  local frame = parse(frames[key])
  if not frame or options.ignore[key] then return drop(key) end
  local class, title = split(key)
  local fresh_app = title == nil and rules[key] == nil
  create(key, frame)
  if not fresh_app then return end
  for other in pairs(frames) do
    local other_class, other_title = split(other)
    if other_class == class and other_title and not options.ignore[other] then
      drop(other)
      local other_frame = parse(frames[other])
      if other_frame then create(other, other_frame) end
    end
  end
end

-- App rules first, so every title rule is created after the app rule it must override.
local function load_rules()
  local frames = load_file()
  for _, titled in ipairs({ false, true }) do
    for key in pairs(frames) do
      if (select(2, split(key)) ~= nil) == titled then register(key, frames) end
    end
  end
end

local function write(frames)
  local now, kept = os.time(), {}
  for key, fields in pairs(frames) do
    local used = tonumber(fields[5])
    if not used then fields[5] = tostring(now) end
    if not used or now - used <= options.forget_days * 86400 then kept[key] = fields end
  end
  for key in pairs(rules) do
    if not kept[key] then drop(key) end
  end
  save_file(kept)
  return kept
end

local function drifted(old, new)
  for _, side in ipairs({ "x", "y", "w", "h" }) do
    if math.abs(old[side] - new[side]) > TOLERANCE then return true end
  end
  return false
end

local function remember(w, closing)
  if not in_scope(w, closing) or not settled[w.address] then return end
  local x, y = xy(w.at)
  local width, height = xy(w.size)
  if width <= 0 or height <= 0 then return end
  local frame = { x = x, y = y, w = width, h = height }
  local keys = {}
  keys[#keys + 1] = title_key(w.class, w.title)
  if may_set_app_frame(w) then keys[#keys + 1] = app_key(w.class) end
  local frames, changed = load_file(), {}
  for _, key in ipairs(keys) do
    local old = parse(frames[key])
    if not old or drifted(old, frame) then
      frames[key] = { tostring(x), tostring(y), tostring(width), tostring(height), tostring(os.time()) }
      changed[#changed + 1] = key
    end
  end
  if #changed == 0 then return end
  frames = write(frames)
  for _, key in ipairs(changed) do register(key, frames) end
end

-- A matching rule placed the window, so its row counts as used.
local function mark_used(w)
  local frames, used = load_file(), false
  local keys = {}
  keys[#keys + 1] = title_key(w.class, w.title)
  if not options.several[w.class] then keys[#keys + 1] = app_key(w.class) end
  for _, key in ipairs(keys) do
    if frames[key] then
      frames[key][5] = tostring(os.time())
      used = true
    end
  end
  if used then write(frames) end
end

function M.suspend(class, ms)
  local dropped = false
  for key in pairs(rules) do
    if split(key) == class then
      drop(key)
      dropped = true
    end
  end
  if dropped then hl.timer(load_rules, { timeout = ms, type = "oneshot" }) end
end

function M.setup(opts)
  for key, value in pairs(opts or {}) do
    if options[key] == nil then error("frames: unknown option " .. tostring(key)) end
    options[key] = value
  end
  track_existing()
  load_rules()

  hl.on("window.open", function(w)
    if not live(w) then return end
    track_open(w)
    mark_used(w)
  end)

  -- Hyprland has no move or resize event; a window is moved while focused, so leaving it saves the frame.
  local focused
  hl.on("window.active", function(w)
    if not live(w) then w = nil end
    if focused and (not w or focused ~= w.address) then
      local previous = hl.get_window("address:" .. focused)
      if previous and previous.mapped then remember(previous) end
    end
    focused = w and w.address or nil
  end)

  hl.on("window.close", function(w)
    if not live(w) then return end
    remember(w, true)
    track_close(w)
    if focused == w.address then focused = nil end
  end)

  -- Windows can vanish without a clean close (a killed Wine prefix), so the focused one is also saved periodically.
  hl.timer(function()
    local w = hl.get_active_window()
    if live(w) then remember(w) end
  end, { timeout = options.save_every_ms, type = "repeat" })
end

return M
