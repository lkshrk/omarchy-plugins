#!/usr/bin/env bash
# Usage: tests/emojis.sh; checks what the wrapper relies on in Omarchy's picker, runs it offscreen around a stand-in, then tests the paste helper.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
omarchy=${OMARCHY_PATH:-/usr/share/omarchy}
stock=$omarchy/shell/plugins/emojis/Emojis.qml
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { printf 'emojis: %s\n' "$1" >&2; exit 1; }

for part in 'property bool opened' 'function open(payloadJson)' 'function close()' 'function dismiss()' \
  'function applySelected(emoji)' 'WlrLayershell.namespace: "omarchy-emojis"'; do
  grep -qF "$part" "$stock" || fail "Omarchy's picker has no '$part'"
done
[[ $(grep -c '^  OverlayWindow {' "$stock") == 1 ]] || fail "Omarchy's picker no longer has exactly one window"
[[ $(grep -c '^    BorderSurface {' "$stock") == 1 ]] || fail "Omarchy's picker no longer has exactly one card"
grep -q 'property bool focusConfirmed' "$omarchy/shell/Ui/OverlayWindow.qml" || fail "Omarchy's overlay has no focusConfirmed"

mkdir -p "$tmp/shell/Stock" "$tmp/home" "$tmp/run"
chmod 700 "$tmp/run"
cp -r "$root/plugins/emojis" "$tmp/shell/Plugin"
printf '#!/bin/sh\nprintf "%%s|" "$@" > "%s/inserted"\n' "$tmp" > "$tmp/shell/Plugin/insert-emoji"
cp "$root/tests/emojis.qml" "$tmp/shell/shell.qml"
sed -i -e 's|"file:///usr/share/omarchy/shell/plugins/emojis"|"../Stock"|' \
  -e 's|^  id: root$|&\n  property alias stub: picker|' "$tmp/shell/Plugin/Emojis.qml"
cat > "$tmp/shell/Stock/Emojis.qml" <<'QML'
import QtQuick
Item {
  id: root
  property var shell: null
  property var manifest: null
  property bool opened: false
  property int dismissed: 0
  property alias panel: window
  property alias card: surface
  function open(payloadJson) { opened = true }
  function close() { opened = false }
  function dismiss() { opened = false; dismissed++ }
  Item { id: other }
  Item {
    id: window
    property int exclusionMode: 0
    property var screen: null
    property bool focusConfirmed: false
    property alias contentItem: content
    Item {
      id: content
      anchors.fill: parent
      Item {}
      Item { id: surface; property var borderSpec: null; width: 100; height: 60; anchors.centerIn: parent }
    }
  }
}
QML
env -i HOME="$tmp/home" USER=test LANG=C.UTF-8 XDG_RUNTIME_DIR="$tmp/run" PATH=/usr/bin \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent \
  QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 15 quickshell -p "$tmp/shell" > "$tmp/log" 2>&1 || true
! grep -q TypeError "$tmp/log" || { grep TypeError "$tmp/log" >&2; fail 'the wrapper has script errors'; }
grep -q EMOJIS-OK "$tmp/log" || { tail -20 "$tmp/log" >&2; fail 'the offscreen run failed'; }
[[ $(cat "$tmp/inserted" 2>/dev/null) == 'X|0xa1|' ]] || fail 'picking does not paste into the window'

export EMOJI_TEST="$tmp"
mkdir "$tmp/bin"
cat > "$tmp/bin/hyprctl" <<'STUB'
#!/usr/bin/env bash
countdown() {
  local n
  n=$(cat "$EMOJI_TEST/$1")
  [ "$n" -gt 0 ] && echo $((n - 1)) > "$EMOJI_TEST/$1"
}
case "$1" in
  layers) if countdown closing; then echo "namespace: omarchy-emojis,"; fi ;;
  activewindow) if countdown refocus; then echo '{}'; else echo '{"address":"0xa1"}'; fi ;;
  dispatch) echo "$2" >> "$EMOJI_TEST/log" ;;
esac
STUB
cat > "$tmp/bin/wl-copy" <<'STUB'
#!/usr/bin/env bash
echo "copy $(cat)" >> "$EMOJI_TEST/log"
exec tail -f /dev/null
STUB
printf '#!/bin/sh\n[ "$1" = 2 ] && echo hold >> "$EMOJI_TEST/log"\nexec /usr/bin/sleep 0.01\n' > "$tmp/bin/sleep"
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH"

check() {
  local want=$1 closing=$2 refocus=$3 what=$4
  shift 4
  echo "$closing" > "$tmp/closing"
  echo "$refocus" > "$tmp/refocus"
  : > "$tmp/log"
  "$root/plugins/emojis/insert-emoji" "$@" || true
  [[ $(sort "$tmp/log") == "$(sort <<<"$want")" ]] || { cat "$tmp/log" >&2; fail "$what"; }
}

focus="hl.dsp.focus({ window = 'address:0xa1' })"
paste=$'o.universal_paste\nhold'
check $'copy X\n'"$focus"$'\n'"$paste" 0 0 'pastes into the window' X 0xa1
check $'copy X\n'"$focus"$'\n'"$paste" 5 8 'waits for the picker to close and the window to get focus' X 0xa1
check $'copy X\n'"$focus" 0 99 'pastes although the window never got focus' X 0xa1
check $'copy X\n'"$paste" 0 0 'pastes without a known window' X ''
echo 'emojis works'
