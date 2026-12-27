# Alt-Tab

A window switcher with previews: hold Super, press Tab to step through your windows, release Super
to switch. The most recently used window comes first.

- **Quick tap:** goes straight to the previous window.
- **Password managers stay hidden:** Bitwarden and 1Password show a placeholder, not a preview.
- **Games get their own icon:** also when they share a window class with their launcher.

Needs Omarchy with Hyprland 0.57.

## Set up

Install the plugin, then add this to `~/.config/hypr/bindings.lua`:

```lua
require(os.getenv("HOME") .. "/.config/omarchy/plugins/lkshrk.alttab/alttab").setup()
```

| Key | Action |
|---|---|
| `Super + Tab` | Next window |
| `Super + Shift + Tab` | Previous window |
| `Super + Escape`, any other key, or a click beside the previews | Cancel |

For Alt instead of Super, use `setup({ modifier = "ALT" })`.

The switcher opens on the focused screen. To always open it on one monitor, put that monitor's
model in `~/.config/omarchy/shell.json`; `hyprctl monitors` shows it as `model`:

```json
"mainScreen": "Odyssey G80SH"
```

With the [Focus](../focus) plugin, the mouse moves along to the window you pick.
