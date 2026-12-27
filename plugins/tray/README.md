# Tray

Omarchy's own system tray, plus:

- **Your own menus:** give a tray icon the menu and click action you want, for apps whose own menu is
  missing or useless.
- **Menus of Windows apps open at the pointer.** Under Wine they are ordinary windows, so rules you
  have for the app would otherwise move them to another place or workspace.

Pinning, hiding and everything else work as in Omarchy. Made for the tray in Omarchy 4.6.3; with
another version, run `tests/tray.sh` first.

## Set up

```bash
omarchy plugin enable lkshrk.tray
```

It takes the place of Omarchy's tray in the bar and keeps your pinned and hidden icons.
`omarchy plugin disable lkshrk.tray` brings Omarchy's back.

## Your own menus

Add `menus` to the tray's entry in `~/.config/omarchy/shell.json`:

```json
{
  "id": "lkshrk.tray",
  "menus": [
    {
      "title": "My Game Launcher",
      "click": "gtk-launch my-launcher",
      "items": [
        { "text": "Start the game", "icon": "~/Pictures/game.png", "command": "gtk-launch my-game" },
        { "separator": true },
        { "text": "Quit", "icon": "application-exit", "command": "pkill -f launcher.exe" }
      ]
    }
  ]
}
```

| Field | Meaning |
|---|---|
| `title` | The title of the tray icon this is for, in any case |
| `click` | Shell command for a left click. Without it, the click works as usual |
| `items` | The right-click menu. Without it, the app's own menu opens |
| `icon` | An image file or the name of an icon from your theme; optional |

To see the titles of your tray icons:

```bash
busctl --user -j get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher \
  org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems | jq -r '.data[]' |
  while IFS=/ read -r service object; do
    busctl --user get-property "$service" "/$object" org.kde.StatusNotifierItem Title
  done
```

## Menus of Windows apps

If the menu of a Wine app opens in the wrong place, add this to `~/.config/hypr/hyprland.lua`:

```lua
local tray = require(os.getenv("HOME") .. "/.config/omarchy/plugins/lkshrk.tray/tray")
tray.setup()
```

For a moment after your click, the app's next new window floats at the pointer. That window gets the
tag `tray-menu`, so your own scripts can leave it alone.

With [Frames](../frames), which remembers where windows go, use this instead:

```lua
tray.setup({ before_menu = frames.suspend })
```

Tested with Hyprland 0.57.

## Updating to a new Omarchy

`local.patch` holds all changes to Omarchy's files, and `upstream.sha256` the versions they apply
to. `tests/tray.sh` checks that both still match.

## Licence

Omarchy's code, [MIT, copyright David Heinemeier Hansson](LICENSE), with changes by lkshrk under
the same licence.
