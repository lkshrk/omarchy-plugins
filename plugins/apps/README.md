# Apps

Scripts for treating apps, not windows, as the thing you switch to and quit. Bind the ones you want
in `~/.config/hypr/bindings.lua`; the plugin does not need to be enabled.

```lua
local apps = os.getenv("HOME") .. "/.config/omarchy/plugins/lkshrk.apps/"
```

## One key per app: `focus-app`

Starts the app, or switches to it. Press again to go through its windows, most recently used first.

```lua
hl.bind("SUPER + CTRL + ALT + T", hl.dsp.exec_cmd(apps .. "focus-app '^foot$' foot"))
```

The first argument is a pattern for the window class, the rest is the command that starts the app.

| Option | Meaning |
|---|---|
| `--title <pattern>` | Also count windows of other apps with this title |
| `--exclude-title <pattern>` | Leave out windows with this title |
| `--order stable` | Go through windows in the order they were opened |
| `--reverse` | Go backwards |
| `--no-launch` | Never start the app |

With the [Focus](../focus) plugin, the mouse moves along.

## Quit the whole app: `quit-app`

Quits the focused app with all its windows, like `Cmd + Q` on macOS. Browsers keep their session and
tray apps really quit. For a Windows app under Wine, the last window also ends Wine's helpers.

```lua
hl.bind("SUPER + Q", hl.dsp.exec_cmd(apps .. "quit-app"))
```

## Restart without losing browser windows: `power`

`power reboot`, `shutdown`, `logout` or `firmware` quits all apps properly, then hands over to
Omarchy. Closing windows one by one makes browsers forget all but the last.

## Reopen apps at login: `session`

Remembers which apps are open and starts them again at the next login. Apps that start by
themselves are left out.

```lua
local session = apps .. "session"
hl.on("hyprland.start", function() hl.exec_cmd(session .. " restore") end)
hl.on("window.open", function() hl.exec_cmd(session .. " save-later") end)
hl.on("window.close", function() hl.exec_cmd(session .. " save-later") end)
```
