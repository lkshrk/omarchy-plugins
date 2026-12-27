# Emojis

Omarchy's own emoji picker, but it opens over the window you are typing in instead of in the middle
of the screen.

- **Goes back to your window:** the emoji is pasted into the window you came from. If that window is
  gone, nothing is pasted anywhere else.
- **Stays on the screen:** near an edge, the picker keeps a small distance to it.
- **No window open:** the picker appears in the middle, as usual.

It wraps the picker that comes with Omarchy, so you keep getting Omarchy's updates to it. Made for
Omarchy 4.6.3; `tests/emojis.sh` checks whether it still fits another version.

## Set up

```bash
omarchy plugin disable omarchy.emojis
omarchy plugin enable lkshrk.emojis
```

Omarchy's shortcut `Super + Ctrl + E` then opens this one. To go back:

```bash
omarchy plugin disable lkshrk.emojis
omarchy plugin enable omarchy.emojis
```
