# Focus

Makes focus behave when you use shortcuts, several screens and floating windows.

- **Mouse follows shortcuts:** switching to a workspace, window or screen moves the
  mouse there, back to the spot where you last left it. A fullscreen game gets its own spot.
- **Focused windows come to the front:** Hyprland only raises a floating window when you click it.
  This also raises it after a shortcut, a notification or a closing window.
- **Fullscreen covers again:** focusing a fullscreen window puts the floating ones back under it.

It is a Hyprland Lua module, so it needs a few lines in your Hyprland config. Tested with
Hyprland 0.57.

## Set up

Install the plugin, then add this to `~/.config/hypr/bindings.lua`:

```lua
local focus = require(os.getenv("HOME") .. "/.config/omarchy/plugins/lkshrk.focus/focus")
focus.setup()

for i = 1, 9 do
  hl.unbind("SUPER + " .. i)
  hl.bind("SUPER + " .. i, focus.workspace(tostring(i)))
end

hl.unbind("CTRL + ALT + TAB")
hl.bind("CTRL + ALT + TAB", focus.monitor("+1"))
```

Turn off Hyprland's own mouse jumps, or the two will compete:

```lua
hl.config({ cursor = { no_warps = true, warp_on_change_workspace = 0 } })
```

Scripts and other plugins can switch to a window the same way:

```bash
hyprctl dispatch "switch_window('address:0x1234')"
```

## Options

Pass them to `setup`, for example `focus.setup({ raise = false })`. These are the defaults:

| Option | Default | Meaning |
|---|---|---|
| `mouse` | `true` | Move the mouse with shortcuts |
| `raise` | `true` | Bring focused floating windows to the front |
| `cover` | `true` | Let a focused fullscreen window cover floating ones |
| `game_tag` | `"game"` | Window tag that marks games |
| `hold_ms` | `50` | When to check once more that focus and mouse arrived |
