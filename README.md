# Omarchy plugins

A collection of [Omarchy](https://omarchy.org) shell plugins in one repo.

| Plugin | What it does |
|---|---|
| [Alt-Tab](plugins/alttab) | Window switcher with previews, last used window first |
| [App Layout](plugins/layout) | Gives every app a fixed workspace, screen and place, and puts windows back after sleep |
| [Apps](plugins/apps) | One key per app, quit whole apps like on macOS, reopen them after a restart |
| [Confirm Dialog](plugins/confirm) | Yes/no dialog for scripts, in Omarchy's look |
| [Doorbell](plugins/doorbell) | Rings when your Home Assistant doorbell does, and can open the door |
| [Emojis](plugins/emojis) | Emoji picker that opens over the window you are typing in |
| [Focus](plugins/focus) | Mouse follows your shortcuts between screens, focused windows come to the front |
| [Frames](plugins/frames) | Floating windows open where you last left them |
| [Lock Screen](plugins/lock) | Omarchy's lock screen with the password field on your main monitor only |
| [Notifications](plugins/notifications) | Chosen apps get through fullscreen and Do Not Disturb |
| [Password Prompt](plugins/polkit) | Password prompt for admin tasks on the monitor you are using |
| [Snap](plugins/snap) | Arrow keys move windows into halves and thirds, tiled ones too |
| [Tray](plugins/tray) | Omarchy's system tray with your own menus, and working menus for Windows apps |
| [VRAM Watch](plugins/vram-watch) | Warns before a full NVIDIA GPU freezes the desktop |

## Install

With an Omarchy that supports repos with several plugins
([proposal](https://github.com/omacom/omarchy/discussions/24555)):

```bash
omarchy plugin add https://github.com/lkshrk/omarchy-plugins --plugin lkshrk.confirm --enable
```

Until then, clone the repo and link the plugin you want:

```bash
git clone https://github.com/lkshrk/omarchy-plugins ~/.local/share/omarchy-plugins
ln -s ~/.local/share/omarchy-plugins/plugins/confirm ~/.config/omarchy/plugins/lkshrk.confirm
omarchy plugin enable lkshrk.confirm
```

## Layout

`plugins.json` lists the plugin folders. Each folder is a complete plugin with its own
`manifest.json` and README, and uses nothing outside itself.

```bash
tests/check.sh                    # validate with the installed Omarchy
tests/check.sh <omarchy checkout> # also install every plugin, if that checkout supports it
lua tests/focus.lua                # test Focus against a fake Hyprland; also alttab, frames, layout, snap, tray
tests/vram-watch.sh                # test VRAM Watch with fake GPU tools
python3 tests/doorbell.py          # test Doorbell against a stand-in Home Assistant
tests/apps.sh                      # test the app scripts with stand-in processes
tests/lock.sh                      # test the lock screen offscreen; also emojis.sh, notifications.sh, polkit.sh, tray.sh
```

## Licence

[MIT](LICENSE). The lock screen, notifications and tray are based on Omarchy and keep its copyright notice.
