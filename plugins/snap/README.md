# Snap

Moves the focused window into halves and thirds of the screen with the arrow keys.

- **Press again at the edge:** the window grows, then fills the screen, then returns to where it
  was before.
- **One direction at a time:** left and right keep the height, up and down keep the width.
- **Tiled windows too:** they float once you snap them. From a group, only the selected tab leaves.
- **Fullscreen windows are left alone**, so a game stays put.

It is a Hyprland Lua module, so it needs a few lines in your Hyprland config. Tested with
Hyprland 0.57.

## Set up

Install the plugin, then add this to `~/.config/hypr/bindings.lua` with keys you like:

```lua
local snap = require(os.getenv("HOME") .. "/.config/omarchy/plugins/lkshrk.snap/snap")
snap.setup()

for _, dir in ipairs({ "left", "right", "up", "down" }) do
  hl.bind("SUPER + CTRL + ALT + " .. dir, snap.arrow(dir))
end
```

## Options

Pass them to `setup`, for example `snap.setup({ columns = 3 })`. These are the defaults:

| Option | Default | Meaning |
|---|---|---|
| `columns` | `2` | Steps from left to right |
| `rows` | `2` | Steps from top to bottom |
| `portrait_rows` | `3` | The same on a portrait screen |
