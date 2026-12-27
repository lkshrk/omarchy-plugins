# Frames

Opens floating windows at the size and place where you last left them. Hyprland itself only
remembers the size.

- **Per window title and per app:** a settings window keeps its own place, and a new title opens
  where the app's main window was.
- **Splash screens and login boxes don't count:** only a window that was open for 10 seconds sets
  the place for its whole app.
- **Left alone:** tiled and fullscreen windows, special workspaces, picture-in-picture and Omarchy's
  own windows.

It is a Hyprland Lua module, so it needs a line in your Hyprland config. Tested with Hyprland 0.57.

## Set up

Install the plugin, then add this to `~/.config/hypr/bindings.lua`:

```lua
local frames = require(os.getenv("HOME") .. "/.config/omarchy/plugins/lkshrk.frames/frames")
frames.setup()
```

## Options

Pass them to `setup`. These are the defaults:

| Option | Default | Meaning |
|---|---|---|
| `several` | `{}` | Apps with several equal windows, remembered per title only: `{ foot = true }` |
| `ignore` | `{}` | Windows to leave alone, as class and title: `{ ["steam\|Friends List"] = true }` |
| `skip` | nothing | Function that gets a window and returns `true` to leave it alone |
| `dialog` | nothing | Function that returns `true` for dialogs, which also never count as an app's main window |
| `splash_ms` | `1500` | A window closed sooner is not remembered |
| `app_after_ms` | `10000` | How long a window must be open to set its app's place |
| `save_every_ms` | `5000` | How often the focused window is saved |
| `forget_days` | `60` | Forget windows not used for this long |
| `file` | `~/.local/state/omarchy-frames.tsv` | Where places are saved, including window titles |

`frames.suspend(class, ms)` lifts an app's remembered places for a moment, for a script that opens
one of its windows somewhere else.
