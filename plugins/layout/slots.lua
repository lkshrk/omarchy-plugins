-- A screen divided into a grid, with a fixed place per app.
return function(L)
  local options = L.options

  function L.slot(w)
    local app = L.app(w)
    return app and app.slot or { row = math.ceil(options.rows / 2) }
  end

  local function cell(a, slot)
    local row, col = slot.row or 1, slot.column or 1
    local height, width = slot.rows or 1, slot.columns or (options.columns - col + 1)
    local x0, x1 = math.floor(a.w * (col - 1) / options.columns), math.floor(a.w * (col - 1 + width) / options.columns)
    local y0, y1 = math.floor(a.h * (row - 1) / options.rows), math.floor(a.h * (row - 1 + height) / options.rows)
    return { x = math.floor(a.x) + x0, y = math.floor(a.y) + y0, w = x1 - x0, h = y1 - y0 }
  end

  function L.fill_slot(w)
    local ws = w.workspace and options.workspaces[w.workspace.name]
    local monitor = ws and ws.monitor and hl.get_monitor(ws.monitor) or w.monitor
    if not monitor then return end
    local slot = L.slot(w)
    local box = cell(L.area(monitor), slot)
    -- Floating borders are drawn outside the window, so inset by the border to keep it on screen.
    local b = tonumber(hl.get_config("general.border_size")) or 0
    hl.dispatch(hl.dsp.window.float({ action = "enable", window = w }))
    hl.dispatch(hl.dsp.window.resize({ x = box.w - 2 * b, y = box.h - 2 * b, window = w }))
    hl.dispatch(hl.dsp.window.move({ x = box.x + b, y = box.y + b, window = w }))
    if slot.above then hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w })) end
  end
end
