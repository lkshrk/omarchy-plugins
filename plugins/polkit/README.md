# Password Prompt

Omarchy's own password prompt for admin tasks, but always on the monitor you are using. Once open, it
stays there until you answer.

It wraps the prompt that comes with Omarchy, so you keep getting Omarchy's updates to it. Made for
Omarchy 4.6.3; `tests/polkit.sh` checks whether it still fits another version.

## Set up

```bash
omarchy plugin disable omarchy.polkit
omarchy plugin enable lkshrk.polkit
```

Try it with `pkexec true`. If no prompt appears, go back:

```bash
omarchy plugin disable lkshrk.polkit
omarchy plugin enable omarchy.polkit
```
