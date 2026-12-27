-- Which window of an app is its main one; no hl, so plain Lua can test it.
local M = {}

function M.of(win, others, several)
  if several then return "main" end
  for _, other in ipairs(others) do
    if other.address ~= win.address and other.class == win.class and not other.dialog and other.stable_id < win.stable_id then
      return "extra"
    end
  end
  return "main"
end

-- After a window of `class` closes, the address of the extra that is now the app's main window, if any.
-- A splash that outlives the settle time turns the real window into an extra; this undoes that once the splash is gone.
function M.promote(class, windows)
  local oldest
  for _, w in ipairs(windows) do
    if w.class == class then
      if not w.extra and not w.dialog then return nil end
      if w.extra and (not oldest or w.stable_id < oldest.stable_id) then oldest = w end
    end
  end
  return oldest and oldest.address
end

return M
