#!/usr/bin/env bash
# Usage: tests/lock.sh; checks the patch against Omarchy and runs the plugin offscreen, cut off from the real session.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
omarchy=${OMARCHY_PATH:-/usr/share/omarchy}
plugin=$root/plugins/lock
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { printf 'lock: %s\n' "$1" >&2; exit 1; }

if (cd "$omarchy/shell/plugins/lock" && sha256sum --quiet --check "$plugin/upstream.sha256" >/dev/null 2>&1); then
  mkdir "$tmp/patched"
  cp "$omarchy"/shell/plugins/lock/* "$tmp/patched"
  (cd "$tmp/patched" && patch -p1 --fuzz=0 --quiet < "$plugin/local.patch") || fail 'local.patch does not apply'
  while read -r _ file; do
    cmp -s "$tmp/patched/$file" "$plugin/$file" || fail "$file is not Omarchy's file plus local.patch"
  done < "$plugin/upstream.sha256"
  echo 'lock: matches this Omarchy plus local.patch'
else
  echo 'lock: this Omarchy has a different lock screen, patch check skipped'
fi

mkdir -p "$tmp/shell" "$tmp/home" "$tmp/bin" "$tmp/run"
chmod 700 "$tmp/run"
cp -r "$omarchy/shell/Commons" "$omarchy/shell/Ui" "$tmp/shell"
cp -r "$plugin" "$tmp/shell/Plugin"
# Offscreen Qt has no layer-shell windows, so the preview window is left out.
sed -i '/^  PanelWindow {/,/^  }/d' "$tmp/shell/Plugin/Service.qml"
cp "$root/tests/lock.qml" "$tmp/shell/shell.qml"
for name in hyprctl loginctl systemctl fprintd-list notify-send omarchy-system-wake omarchy-brightness-keyboard \
  omarchy-brightness-display omarchy-hyprland-session-lock-stranded; do
  printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\nexit 1\n' "$name" "$tmp" > "$tmp/bin/$name"
  chmod +x "$tmp/bin/$name"
done

env -i HOME="$tmp/home" USER=test LANG=C.UTF-8 XDG_RUNTIME_DIR="$tmp/run" OMARCHY_PATH="$omarchy" PATH="$tmp/bin:/usr/bin" \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent \
  QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  timeout 20 quickshell -p "$tmp/shell" > "$tmp/log" 2>&1 || true
grep -q LOCK-OK "$tmp/log" || { tail -25 "$tmp/log" >&2; fail 'the offscreen run failed'; }
grep -q '^omarchy-brightness-display off' "$tmp/calls" || fail 'blanking does not turn the screens off'
grep -q '^omarchy-system-wake' "$tmp/calls" || fail 'a key does not wake the screens'
echo 'lock: the wake key stays out of the password, side screens still accept typing'
