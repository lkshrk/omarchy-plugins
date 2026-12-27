# Confirm Dialog

Omarchy's own confirm dialog for your scripts: a themed yes/no question that returns an exit code.

```bash
omarchy-confirm "Delete the old backups?" --title "Clean up" --confirm Delete && rm -r ~/backups/old
```

It exits 0 when confirmed, 1 when cancelled or timed out, and 3 when the dialog could not be shown, for
example because the plugin is disabled.

| Option | Meaning |
|---|---|
| `--title`, `--icon` | Heading and Nerd Font icon |
| `--confirm`, `--confirm-icon`, `--cancel` | Button labels and icon |
| `--default-confirm` | Preselect the confirm button |
| `--wiggle` | Shake the icon for attention |
| `--timeout <seconds>` | Count as cancelled after this time |

The command ships in this folder. Put it on your `PATH` once:

```bash
ln -s ~/.config/omarchy/plugins/lkshrk.confirm/omarchy-confirm ~/.local/bin/
```
