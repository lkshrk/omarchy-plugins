# Lock Screen

Omarchy's own lock screen with four changes:

- **Password field on one monitor:** the other screens show only the wallpaper. Typing works
  wherever the keyboard focus is.
- **The wake key stays out of the password:** when the screens are off, the key that lights them is
  ignored. Keys pressed in the first 0.4 seconds after it are ignored too.
- **Screens stay on longer:** they turn off after 15 seconds without input instead of 5.
- **`omarchy-shell lock blank`:** turns the screens off right away while locked, with the same
  protection for the wake key.

It replaces the part of your desktop that asks for your password. Made for the lock screen in
Omarchy 4.6.3; with another version, run `tests/lock.sh` first.

## Set up

Put your main monitor's model in `~/.config/omarchy/shell.json`. `hyprctl monitors` shows it as
`model`:

```json
"mainScreen": "Odyssey G80SH"
```

Without it, or while that monitor is unplugged, every screen shows the password field.

Keep a way back in while you try it, such as SSH from another device. To return to Omarchy's lock
screen:

```bash
omarchy plugin disable lkshrk.lock
omarchy plugin enable omarchy.lock
```

To lock and turn the screens off with one key:

```bash
omarchy-system-lock && sleep 1 && omarchy-shell lock blank
```

## Updating to a new Omarchy

`local.patch` holds all changes to Omarchy's files, and `upstream.sha256` the versions they apply
to. `tests/lock.sh` checks that both still match.

## Licence

Omarchy's code, [MIT, copyright David Heinemeier Hansson](LICENSE), with changes by lkshrk under
the same licence.
