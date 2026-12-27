#!/usr/bin/env bash
# Usage: tests/polkit.sh; checks what the wrapper relies on in Omarchy's agent, then runs it offscreen around a stand-in.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
omarchy=${OMARCHY_PATH:-/usr/share/omarchy}
stock=$omarchy/shell/plugins/polkit/PolkitAgent.qml
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { printf 'polkit: %s\n' "$1" >&2; exit 1; }

grep -q 'property bool dialogVisible' "$stock" || fail "Omarchy's agent has no dialogVisible"
[[ $(grep -c '^  PanelWindow {' "$stock") == 1 ]] || fail "Omarchy's agent no longer has exactly one window"

mkdir -p "$tmp/shell/Stock" "$tmp/home" "$tmp/run"
chmod 700 "$tmp/run"
cp -r "$root/plugins/polkit" "$tmp/shell/Plugin"
cp "$root/tests/polkit.qml" "$tmp/shell/shell.qml"
sed -i 's|"file:///usr/share/omarchy/shell/plugins/polkit"|"../Stock"|' "$tmp/shell/Plugin/PolkitAgent.qml"
cat > "$tmp/shell/Stock/PolkitAgent.qml" <<'QML'
import QtQuick
Item {
  property bool dialogVisible: false
  property alias stubPanel: panel
  Item { id: other }
  Item { id: panel; property int exclusionMode: 0; property var screen: null }
}
QML
env -i HOME="$tmp/home" USER=test LANG=C.UTF-8 XDG_RUNTIME_DIR="$tmp/run" PATH=/usr/bin \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent \
  QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 15 quickshell -p "$tmp/shell" > "$tmp/log" 2>&1 || true
grep -q POLKIT-OK "$tmp/log" || { tail -20 "$tmp/log" >&2; fail 'the prompt does not get a screen'; }
echo 'polkit works'
