# App Layout

Every app gets a fixed place, and stays there:

- **A workspace per app.** Tiled apps you didn't list can be collected on one workspace.
- **Halves:** a workspace with two fixed halves. More apps on a half become tabs, and each app
  returns to the half it last used.
- **Slots:** a screen divided into a grid, for example a portrait screen with a browser on top and
  chat below.
- **Settings and other extra windows** float in the middle instead of taking the app's place.
- **After sleep** windows go back to where they were, once all your screens are on again.

It is a Hyprland Lua module, so it needs a few lines in your Hyprland config. Tested with
Hyprland 0.57.

## Set up

Install the plugin, then add this to `~/.config/hypr/hyprland.lua`, before your own window rules so
that those win:

```lua
local layout = require(os.getenv("HOME") .. "/.config/omarchy/plugins/lkshrk.layout/layout")
layout.setup({
  workspaces = {
    ["1"] = { monitor = "DP-1", default = true },
    ["2"] = { monitor = "DP-1" },
    ["5"] = { monitor = "DP-2", default = true, persistent = true, halves = true },
    ["6"] = { monitor = "DP-3", default = true, persistent = true, slots = true },
  },
  apps = {
    { "foot", "com.mitchellh.ghostty", workspace = "2", several = true },
    { "discord", "obsidian", workspace = "5" },
    { "brave-browser", workspace = "6", slot = { row = 1 } },
    { "signal", workspace = "6", slot = { row = 3 } },
  },
  collect = "1",
})
```

`hyprctl clients` shows the class of each app, `hyprctl monitors` the names of your screens.
`desc:` followed by a screen's description works too, and survives plugging it in elsewhere.

## Workspaces

| Setting | Meaning |
|---|---|
| `monitor` | The screen it belongs to |
| `default`, `persistent` | As in Hyprland's workspace rules |
| `halves` | Two halves with tabs |
| `slots` | Apps float in the slots of a grid |

If a workspace ignores `halves`, Omarchy has its own layout saved for it, which wins. Delete that
workspace's file in `~/.local/state/omarchy/workspace-layouts/` and run `hyprctl reload`.

## Apps

Each entry starts with one or more window classes.

| Setting | Meaning |
|---|---|
| `workspace` | Where the app lives |
| `slot` | Place in the grid: `row`, `column`, and `rows` and `columns` for its size. Without `columns` it reaches the right edge. `above = true` keeps it over its neighbours |
| `several` | All windows are equal, none is an extra: terminals, editors, browsers |
| `named` | Windows with this title live elsewhere: `{ Main = "3" }` |
| `copy` | A new window opens exactly over the one it was opened from. Includes `several` |

## Other options

| Option | Default | Meaning |
|---|---|---|
| `collect` | off | Workspace for tiled apps that aren't listed. On a workspace with halves they float in the middle instead |
| `games` | `{}` | Workspaces whose windows are never extras and stay floating |
| `rows`, `columns` | `3`, `3` | Size of the grid |
| `alias` | nothing | Function that gets a window and returns the listed class it counts as |
| `dialog` | nothing | Function that returns `true` for windows to leave alone |
| `locked` | nothing | Function that returns `true` for windows the send keys must not move |
| `settle_ms` | `1500` | A window open for less time counts as a splash screen |
| `state` | `~/.local/state/omarchy-layout-` | Where halves and window places are saved |

## Keys

```lua
o.bind("SUPER + HOME", "Left half", layout.half("left"))
o.bind("SUPER + END", "Right half", layout.half("right"))
o.rebind("SUPER + SHIFT + UP", "Send window to the screen above", layout.send("up"))
o.rebind("SUPER + SHIFT + code:11", "Send window to workspace 2", layout.send_to("2"))
o.bind("SUPER + SHIFT + L", "Put every window back", layout.put_back)
```

`o.rebind` replaces Omarchy's own binding of a key; `code:11` is the key `2`.

With [Frames](../frames), pass `skip = layout.is_placed` and `dialog = layout.is_dialog` to its
`setup`, so that the two don't place the same window.
