# VRAM Watch

Warns you before a full NVIDIA GPU freezes the desktop.

With NVIDIA's open driver, running out of video memory or BAR1 space can lock up the whole
session ([#1453](https://github.com/NVIDIA/open-gpu-kernel-modules/issues/1453),
[#1396](https://github.com/NVIDIA/open-gpu-kernel-modules/issues/1396)). This plugin shows a
notification when

- video memory or BAR1 is almost full, with the three biggest users, and again when it is critical
- the kernel log reports an NVIDIA driver error (`Xid`, `NVRM`)

It needs `nvidia-smi` (package `nvidia-utils`). Driver errors need read access to the system
journal, which members of the `wheel` group have.

## Settings

Optional, in `~/.config/vram-watch.conf`. These are the defaults; memory limits are percentages.

```ini
gpu=0
interval=10
vram_warn=88
vram_critical=94
vram_reset=83
bar1_warn=85
bar1_critical=95
bar1_reset=80
kernel_alerts=1
```

After a warning, usage has to fall below the reset value before the plugin warns again. Changes
apply after `omarchy plugin disable lkshrk.vram-watch` and `omarchy plugin enable lkshrk.vram-watch`.

`./vram-watch --once` prints the current usage; `journalctl --user -t vram-watch` shows past warnings.
