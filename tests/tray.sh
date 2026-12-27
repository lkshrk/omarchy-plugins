#!/usr/bin/env bash
# Usage: tests/tray.sh; checks the patch against Omarchy, runs the widget offscreen and tests its menu helper with stand-ins.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
omarchy=${OMARCHY_PATH:-/usr/share/omarchy}
plugin=$root/plugins/tray
widgets=$omarchy/shell/plugins/bar/widgets
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { printf 'tray: %s\n' "$1" >&2; exit 1; }

if (cd "$widgets" && sha256sum --quiet --check "$plugin/upstream.sha256" >/dev/null 2>&1); then
  mkdir "$tmp/patched"
  cp "$widgets"/Tray* "$tmp/patched"
  (cd "$tmp/patched" && patch -p1 --fuzz=0 --quiet < "$plugin/local.patch") || fail 'local.patch does not apply'
  while read -r _ file; do
    cmp -s "$tmp/patched/$file" "$plugin/$file" || fail "$file is not Omarchy's file plus local.patch"
  done < "$plugin/upstream.sha256"
  echo 'tray: matches this Omarchy plus local.patch'
else
  echo 'tray: this Omarchy has a different tray, patch check skipped'
fi

mkdir -p "$tmp/shell" "$tmp/home" "$tmp/run" "$tmp/bin"
chmod 700 "$tmp/run"
cp -R "$omarchy/shell/Commons" "$omarchy/shell/Ui" "$tmp/shell"
cp -R "$plugin" "$tmp/shell/Plugin"
printf '#!/bin/sh\necho "menu $1" >> "$HOME/ran"\n' > "$tmp/shell/Plugin/tray-context-menu"
# Offscreen Qt has no popup windows, so the card is a plain item.
cat > "$tmp/shell/Ui/PopupCard.qml" <<'QML'
import QtQuick
Item {
  property var anchorItem
  property var bar
  property var owner
  property int padding
  property int contentWidth
  property int contentHeight
  property color borderColor
  property bool open
  width: contentWidth
  height: contentHeight
  function fittedContentWidth(width, cap) { return width }
  function fittedContentHeight(height, cap) { return height }
}
QML
cp "$root/tests/tray.qml" "$tmp/shell/shell.qml"
env -i HOME="$tmp/home" USER=test LANG=C.UTF-8 XDG_RUNTIME_DIR="$tmp/run" OMARCHY_PATH="$omarchy" PATH=/usr/bin \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent \
  QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 15 quickshell -p "$tmp/shell" > "$tmp/log" 2>&1 || true
grep -q TRAY-OK "$tmp/log" || { tail -20 "$tmp/log" >&2; fail 'the offscreen run failed'; }
[[ $(sort "$tmp/home/ran") == $'click\nmenu wine-0x2-0\nplay' ]] || { cat "$tmp/home/ran" >&2; fail 'the wrong commands ran'; }

export TRAY_TEST=$tmp
cat > "$tmp/bin/busctl" <<'STUB'
#!/usr/bin/env bash
case "$*" in
  *RegisteredStatusNotifierItems) echo '{"data":[":1.5",":1.6/org/Item",":1.7/StatusNotifierItem"]}' ;;
  *':1.5 /StatusNotifierItem '*' Id') echo '{"data":"one"}' ;;
  *':1.6 /org/Item '*' Id') echo '{"data":"two"}' ;;
  *':1.7 '*) exit 1 ;;
  *'GetConnectionUnixProcessID s :1.5') echo 'u 105' ;;
  *'GetConnectionUnixProcessID s :1.6') echo 'u 106' ;;
esac
STUB
printf '#!/bin/sh\necho "$2" >> "$TRAY_TEST/calls"\nexit 1\n' > "$tmp/bin/hyprctl"
printf '#!/bin/sh\necho "open $1" >> "$TRAY_TEST/calls"\n' > "$tmp/bin/omarchy-tray-context-menu"
chmod +x "$tmp/bin/"*
helper() {
  : > "$tmp/calls"
  PATH="$tmp/bin:/usr/bin" "$plugin/tray-context-menu" "$1" || true
  [[ $(cat "$tmp/calls") == "$2" ]] || { cat "$tmp/calls" >&2; fail "$3"; }
}
announce() { echo "if tray_menu_expected then tray_menu_expected($1) end"; }
helper one "$(announce 105)"$'\nopen one' 'an item without a path is not announced'
helper two "$(announce 106)"$'\nopen two' 'an item with a path is not announced'
helper three 'open three' 'an unknown item does not reach Omarchy'
echo 'tray works'
