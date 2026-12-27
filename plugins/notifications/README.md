# Notifications

Omarchy's own notifications, with a say in what may interrupt you:

- **Critical notifications show over fullscreen windows.** Omarchy holds them back.
- **Apps you choose show over fullscreen windows**, during Do Not Disturb, or both.

Everything else works as in Omarchy. Made for the notifications in Omarchy 4.6.3; with another
version, run `tests/notifications.sh` first.

## Set up

Choose your apps in `~/.config/omarchy/shell.json`, by the name a notification shows as its sender:

```json
"importantNotifications": {
  "overFullscreen": ["Signal"],
  "overDoNotDisturb": []
}
```

An app that should get through both belongs in both lists. Then switch over:

```bash
omarchy plugin disable omarchy.notifications
omarchy plugin enable lkshrk.notifications
```

## Updating to a new Omarchy

`local.patch` holds all changes to Omarchy's files, and `upstream.sha256` the versions they apply
to. `tests/notifications.sh` checks that both still match.

## Licence

Omarchy's code, [MIT, copyright David Heinemeier Hansson](LICENSE), with changes by lkshrk under
the same licence.
