# Doorbell

When your Home Assistant doorbell rings, your computer plays a chime and shows a notification.
If you like, clicking it opens the door, after asking you first.

It works with any doorbell in Home Assistant that has a `binary_sensor` or an `event` entity. It
needs `uv`, which downloads the Python library it uses on first start.

## Set up

1. In Home Assistant, open your profile, then Security, and create a long-lived access token.
2. Store it in your keyring:

   ```bash
   secret-tool store --label="Home Assistant" service home-assistant
   ```

3. Create `~/.config/omarchy/doorbell.json`:

   ```json
   {
     "server": "http://homeassistant.local:8123",
     "token_command": ["secret-tool", "lookup", "service", "home-assistant"],
     "doorbell": "binary_sensor.front_door_ring"
   }
   ```

4. Try the chime and notification with `./doorbell --test`, then turn it on:

   ```bash
   omarchy plugin enable lkshrk.doorbell
   ```

## Options

All optional, in the same file:

| Setting | What it does |
|---|---|
| `name` | Name of the door, shown in the notification |
| `open` | What a click does, for example `{"action": "lock.open", "entity": "lock.front_door"}` |
| `sound` | Your own sound file |
| `output` | Audio output to play on, by its PipeWire name |
| `texts` | Your own wording or language, for example `{"open": "Öffnen", "cancel": "Abbrechen"}` |

The names of all texts are at the top of the `doorbell` script. The question before opening uses
[Confirm Dialog](../confirm) if it is enabled, otherwise a second notification.

`HASS_SERVER` and `HASS_TOKEN` in the environment take priority over the file. Changes apply after
`omarchy plugin disable lkshrk.doorbell` and `omarchy plugin enable lkshrk.doorbell`.
