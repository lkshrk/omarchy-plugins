#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
scripts=$root/plugins/apps
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export HYPR_TEST_ACTIONS="$tmp/actions" XDG_RUNTIME_DIR="$tmp"

cat > "$tmp/hyprctl" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  "clients -j")
    # After a focus, the history is what Hyprland would report then.
    now="$(sed -n "s/.*mode = 'top', window = 'address:\([^']*\)'.*/\1/p" "$HYPR_TEST_ACTIONS" 2>/dev/null)"
    jq --arg now "$now" '(map(select(.address == $now)) | .[0].focusHistoryID) as $old
      | if $old == null then . else map(if .address == $now then .focusHistoryID = 0
        elif .focusHistoryID < $old then .focusHistoryID += 1 else . end) end' <<<"${HYPR_TEST_CLIENTS:-[]}" ;;
  "activewindow -j") printf '{"address":"%s"}\n' "${HYPR_TEST_ACTIVE:-}" ;;
  *) echo "$*" >> "$HYPR_TEST_ACTIONS" ;;
esac
EOF
cat > "$tmp/setsid" <<'EOF'
#!/usr/bin/env bash
echo "launch $*" >> "$HYPR_TEST_ACTIONS"
EOF
chmod +x "$tmp/hyprctl" "$tmp/setsid"
export PATH="$tmp:$PATH"

expect() {
  local actual
  actual="$(cat "$HYPR_TEST_ACTIONS" 2>/dev/null || true)"
  [ "$actual" = "$1" ] || { printf 'expected %q\n     got %q\n' "$1" "$actual" >&2; exit 1; }
  : > "$HYPR_TEST_ACTIONS"
}
focused() {
  printf "eval hl.dispatch(switch_window and switch_window('address:%s') or hl.dsp.focus({ window = 'address:%s' })) hl.dispatch(hl.dsp.window.alter_zorder({ mode = 'top', window = 'address:%s' }))" "$1" "$1" "$1"
}

# focus-app: nothing open launches, unless --no-launch.
"$scripts/focus-app" '^helium$' omarchy-launch-browser
expect "launch uwsm-app -- omarchy-launch-browser"
"$scripts/focus-app" --no-launch '^signal$'
expect ""

# From another app the most recent match wins; other classes and excluded titles are skipped.
HYPR_TEST_CLIENTS='[
  {"address":"0xa","class":"foot","title":"zsh","mapped":true,"focusHistoryID":3},
  {"address":"0xb","class":"foot","title":"zsh","mapped":true,"focusHistoryID":1},
  {"address":"0xc","class":"foot","title":".nvim. dotfiles","mapped":true,"focusHistoryID":2},
  {"address":"0xd","class":"helium","title":"Mail","mapped":true,"focusHistoryID":0}
]' "$scripts/focus-app" --exclude-title '\.nvim\.' '^foot$' xdg-terminal-exec
expect "$(focused 0xb)"

clients() {
  printf '[{"address":"0xa","class":"foot","title":"a","mapped":true,"stableId":"1","focusHistoryID":%s},
    {"address":"0xb","class":"foot","title":"b","mapped":true,"stableId":"2","focusHistoryID":%s},
    {"address":"0xe","class":"foot","title":"e","mapped":true,"stableId":"3","focusHistoryID":%s}]' "$@"
}
press() {
  local active=$1 history=$2 want=$3
  shift 3
  # shellcheck disable=SC2086
  HYPR_TEST_ACTIVE=$active HYPR_TEST_CLIENTS="$(clients $history)" "$scripts/focus-app" "$@" '^foot$'
  expect "$(focused "$want")"
}

# Repeat presses visit every window from most to least recently used and wrap, although each one reorders the history.
press 0xd "3 1 2" 0xb
press 0xb "3 0 2" 0xe
press 0xe "3 1 0" 0xa
press 0xa "0 2 1" 0xb
press 0xb "1 0 2" 0xa --reverse

# Once another window took focus, the current history counts again.
press 0xe "1 2 0" 0xa
press 0xd "2 3 1" 0xe
press 0xe "2 3 0" 0xa
press 0xa "0 3 1" 0xb

# So does leaving the app and coming back to the very window the presses stopped at.
press 0xb "2 0 3" 0xa

# A window closed on the way is skipped, and one opened on the way comes last.
press 0xd "1 2 3" 0xa
press 0xa "0 2 3" 0xb
HYPR_TEST_ACTIVE=0xb HYPR_TEST_CLIENTS='[
  {"address":"0xa","class":"foot","title":"a","mapped":true,"focusHistoryID":1},
  {"address":"0xb","class":"foot","title":"b","mapped":true,"focusHistoryID":0},
  {"address":"0xf","class":"foot","title":"f","mapped":true,"focusHistoryID":2}]' "$scripts/focus-app" '^foot$'
expect "$(focused 0xf)"

# Editors: no match launches Zed; otherwise nvim titles and Zed in stable order, both directions.
editor() { "$scripts/focus-app" --order stable --title '\.nvim\.' "$@" zed zeditor; }
HYPR_TEST_CLIENTS='[]' editor
expect "launch uwsm-app -- zeditor"
export HYPR_TEST_CLIENTS='[
  {"address":"0x1","class":"foot","title":".nvim. api","mapped":true,"stableId":"2","focusHistoryID":1},
  {"address":"0x2","class":"dev.zed.Zed","title":"web","mapped":true,"stableId":"1","focusHistoryID":2},
  {"address":"0x3","class":"foot","title":"zsh","mapped":true,"stableId":"3","focusHistoryID":0}
]'
editor
expect "$(focused 0x2)"
HYPR_TEST_ACTIVE=0x2 editor
expect "$(focused 0x1)"
HYPR_TEST_ACTIVE=0x2 editor --reverse
expect "$(focused 0x1)"
HYPR_TEST_ACTIVE=0x1 editor
expect "$(focused 0x2)"

# A window hidden on a special workspace is put back before it gets focus, in the same call.
HYPR_TEST_CLIENTS='[{"address":"0x9","class":"signal","title":"Signal","mapped":true,"stableId":"1","focusHistoryID":1,"workspace":{"name":"special:minimized"}}]' "$scripts/focus-app" '^signal$'
expect "eval if unhide_window then unhide_window('0x9') end $(focused 0x9 | sed 's/^eval //')"


# --- quitting and sessions, with real sleep processes and stand-ins for everything that reaches the desktop
pids=()
trap 'kill "${pids[@]}" 2>/dev/null || true; rm -rf "$tmp"' EXIT
fail() { printf 'apps: %s\n' "$1" >&2; exit 1; }
alive() { kill -0 "$1" 2>/dev/null; }
gone() { for _ in $(seq 1 20); do alive "$1" || return 0; sleep 0.05; done; return 1; }
start() { "$@" sleep 60 & pids+=($!); disown $!; last=$!; }
cat > "$tmp/hyprctl" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  "clients -j") cat "$HYPR_TEST_FILE" ;;
  "activewindow -j") jq '.[0] // {}' "$HYPR_TEST_FILE" ;;
  *) echo "$*" >> "$HYPR_TEST_ACTIONS" ;;
esac
EOF
for name in systemctl systemd-run omarchy-system gtk-launch busctl; do
  printf '#!/bin/sh\necho "%s $*" >> "$HYPR_TEST_ACTIONS"\n' "$name" > "$tmp/$name"; chmod +x "$tmp/$name"
done
printf '#!/bin/sh\n[ "$1" != -f ] || shift\nexec "$@"\n' > "$tmp/setsid"
[ ! -x /usr/bin/jq ] || ln -s /usr/bin/jq "$tmp/jq"
export HYPR_TEST_FILE="$tmp/clients" HOME="$tmp/home" XDG_STATE_HOME="$tmp/state" XDG_CONFIG_HOME="$tmp/config"
unset WINEPREFIX
window() { printf '{"address":"0x%s","class":"%s","pid":%s,"xwayland":%s,"mapped":true,"tags":[]}' "$1" "$2" "$3" "${4:-false}"; }
actions() { cat "$HYPR_TEST_ACTIONS" 2>/dev/null || true; : > "$HYPR_TEST_ACTIONS"; }
: > "$HYPR_TEST_ACTIONS"

# Two apps in one app unit: only the app itself may end.
export CGROUP_ROOT="$tmp/cgroup"
in_unit() { mkdir -p "$CGROUP_ROOT/$1"; echo "0::/user.slice/app.slice/$2" > "$CGROUP_ROOT/$1/cgroup"; }
start env; one=$last; start env; two=$last
echo "[$(window 1 one "$one"),$(window 2 two "$two")]" > "$HYPR_TEST_FILE"
in_unit "$one" app-shared.scope; in_unit "$two" app-shared.scope
"$scripts/quit-app"
gone "$one" || fail 'quit-app does not end the app'
alive "$two" || fail 'quit-app ends another app in the same unit'
[[ $(actions) != *systemctl* ]] || fail 'quit-app stops a unit another app shares'

start env; one=$last
in_unit "$one" app-one.scope
echo "[$(window 1 one "$one"),$(window 2 two "$two")]" > "$HYPR_TEST_FILE"
"$scripts/quit-app"
[[ $(actions) == *'systemctl --user kill --signal=SIGTERM app-one.scope'* ]] || fail 'an app with its own unit is not stopped as a whole'
in_unit "$one" compositor.service
echo "[$(window 1 one "$one" true),$(window 2 two "$two")]" > "$HYPR_TEST_FILE"
"$scripts/quit-app"
[[ $(actions) == *'window.close({ window = "address:0x1" })'* ]] || fail 'an X11 window is not asked to close'
alive "$one" || fail 'an X11 helper process is killed'

echo "[$(window 1 one 0),$(window 2 two "$two")]" > "$HYPR_TEST_FILE"
"$scripts/quit-app" || fail 'quit-app stops when it cannot read an app'
[[ $(actions) == *'window.close({ window = "address:0x1" })'* ]] || fail 'a window without a process is not asked to close'

start env WINEPREFIX="$tmp/prefix"; game=$last; start env WINEPREFIX="$tmp/prefix"; helper=$last
echo "[$(window 1 steam_app_battlenet "$game" true),$(window 2 two "$two")]" > "$HYPR_TEST_FILE"
"$scripts/quit-app"
gone "$game" && gone "$helper" || fail 'the last Wine window leaves its helpers behind'
alive "$two" && alive "$one" || fail 'quitting a Wine app ends other apps'

echo '[]' > "$HYPR_TEST_FILE"
"$scripts/quit-app" || fail 'quit-app fails without a window'

mkdir -p "$HOME/.local/share/applications" "$XDG_CONFIG_HOME/autostart"
printf '[Desktop Entry]\nStartupWMClass=one\n' > "$HOME/.local/share/applications/first.desktop"
printf '[Desktop Entry]\n' > "$HOME/.local/share/applications/two.desktop"
printf '[Desktop Entry]\nExec=/usr/bin/two --hidden\n' > "$XDG_CONFIG_HOME/autostart/two-tray.desktop"
echo "[$(window 1 one "$one"),$(window 2 two "$two")]" > "$HYPR_TEST_FILE"
"$scripts/quit-all"
gone "$one" && gone "$two" || fail 'quit-all leaves apps running'
echo "[$(window 3 three 1)]" > "$HYPR_TEST_FILE"
"$scripts/session" save
[[ $(cat "$XDG_STATE_HOME/hypr-session/apps") == first ]] || fail 'the saved list is not the apps from before quitting, without autostarted ones'
echo "[$(window 2 two 1)]" > "$HYPR_TEST_FILE"
rm -f "$XDG_STATE_HOME/hypr-session/frozen"
"$scripts/session" save || fail 'saving fails when only autostarted apps are open'
[[ $(ls "$XDG_STATE_HOME"/hypr-session/apps*) == "$XDG_STATE_HOME/hypr-session/apps" ]] || fail 'saving leaves a temporary file behind'
actions >/dev/null
"$scripts/session" restore
sleep 0.2
[[ $(actions) == *'gtk-launch first'* ]] || fail 'restore does not reopen the app'

"$scripts/power" reboot
[[ $(actions) == *"systemd-run --user"*"power reboot --detached"* ]] || fail 'power does not survive quitting its own terminal'
echo '[]' > "$HYPR_TEST_FILE"
"$scripts/power" reboot --detached
[[ $(actions) == *'omarchy-system reboot'* ]] || fail 'power does not hand over to Omarchy'
! "$scripts/power" sleep 2>/dev/null || fail 'power accepts an unknown action'
echo 'apps works'
