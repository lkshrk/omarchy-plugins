#!/usr/bin/env bash
# Usage: tests/notifications.sh; checks the patch against Omarchy and runs the plugin offscreen, cut off from the real session.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
omarchy=${OMARCHY_PATH:-/usr/share/omarchy}
plugin=$root/plugins/notifications
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { printf 'notifications: %s\n' "$1" >&2; exit 1; }

if (cd "$omarchy/shell/plugins/notifications" && sha256sum --quiet --check "$plugin/upstream.sha256" >/dev/null 2>&1); then
  mkdir "$tmp/patched"
  cp "$omarchy"/shell/plugins/notifications/* "$tmp/patched"
  (cd "$tmp/patched" && patch -p1 --fuzz=0 --quiet < "$plugin/local.patch") || fail 'local.patch does not apply'
  while read -r _ file; do
    cmp -s "$tmp/patched/$file" "$plugin/$file" || fail "$file is not Omarchy's file plus local.patch"
  done < "$plugin/upstream.sha256"
  echo 'notifications: matches this Omarchy plus local.patch'
else
  echo 'notifications: this Omarchy has different notifications, patch check skipped'
fi

mkdir -p "$tmp/shell" "$tmp/home/.config/omarchy" "$tmp/run"
chmod 700 "$tmp/run"
cp -r "$omarchy/shell/Commons" "$omarchy/shell/Ui" "$tmp/shell"
cp -r "$plugin" "$tmp/shell/Plugin"
# Offscreen Qt has no layer-shell windows, so the cards are left out.
sed -i '/^  Variants {/,/^  }/d' "$tmp/shell/Plugin/Service.qml"
cp "$root/tests/notifications.qml" "$tmp/shell/shell.qml"
echo '{ "importantNotifications": { "overFullscreen": ["Agent", "Signal"], "overDoNotDisturb": ["Agent", "Quiet"] } }' > "$tmp/home/.config/omarchy/shell.json"
env -i HOME="$tmp/home" USER=test LANG=C.UTF-8 XDG_RUNTIME_DIR="$tmp/run" OMARCHY_PATH="$omarchy" PATH=/usr/bin \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent \
  QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 15 quickshell -p "$tmp/shell" > "$tmp/log" 2>&1 || true
grep -q NOTIFICATIONS-OK "$tmp/log" || { grep -vE 'IpcHandler' "$tmp/log" | tail -20 >&2; fail 'the offscreen run failed'; }
echo 'notifications works'
