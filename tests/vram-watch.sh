#!/usr/bin/env bash
set -euo pipefail

script=$(cd "$(dirname "$0")/.." && pwd)/plugins/vram-watch/vram-watch
tmp=$(mktemp -d)
pid=
trap '[[ -z $pid ]] || kill "$pid" 2>/dev/null || true; rm -rf "$tmp"' EXIT
fail() { printf 'vram-watch: %s\n' "$1" >&2; cat "$tmp/sent" "$tmp/log" >&2 2>/dev/null || true; exit 1; }

mkdir "$tmp/bin"
cat > "$tmp/bin/nvidia-smi" <<'S'
#!/bin/bash
if [[ $* == *pmon* ]]; then echo "    0  $PPID  G  700  -"; exit; fi
read -r used bar < "$FAKE/usage"
printf 'FB Memory Usage\n Total : 1000 MiB\n Used : %s MiB\nBAR1 Memory Usage\n Total : 1000 MiB\n Used : %s MiB\n' "$used" "$bar"
S
cat > "$tmp/bin/notify-send" <<'S'
#!/bin/bash
while [[ $1 != -- ]]; do shift; done
printf '%s|%s\n' "$2" "${3//$'\n'/ }" >> "$FAKE/sent"
echo 7
S
cat > "$tmp/bin/journalctl" <<'S'
#!/bin/bash
echo $$ > "$FAKE/journal.pid"
exec tail -f -n 0 "$FAKE/kernel"
S
chmod +x "$tmp"/bin/*
export FAKE=$tmp PATH="$tmp/bin:$PATH" VRAM_WATCH_CONFIG=$tmp/conf
touch "$tmp/sent" "$tmp/kernel"
# shellcheck disable=SC2016
printf 'interval=1\nvram_warn = 80\nbogus=1\nvram_critical=$(touch %s/pwned)\n' "$tmp" > "$tmp/conf"

wait_for() { for _ in {1..50}; do grep -q "$1" "$tmp/$2" && return; sleep 0.1; done; fail "missing '$1' in $2"; }

echo '500 100' > "$tmp/usage"
[[ $("$script" --once 2>/dev/null) == 'VRAM 500 / 1000 MB (50%), BAR1 10%'* ]] || fail '--once output'

"$script" 2> "$tmp/log" &
pid=$!
sleep 1.5
[[ ! -s $tmp/sent ]] || fail 'warned at normal usage'
[[ ! -e $tmp/pwned ]] || fail 'the settings file was executed'
wait_for 'ignored in .*bogus' log

echo '850 100' > "$tmp/usage"; wait_for 'almost full' sent
echo '850 960' > "$tmp/usage"; wait_for 'critical|' sent
echo '100 100' > "$tmp/usage"; wait_for 'back to normal' log
echo '850 100' > "$tmp/usage"; sleep 2.5
[[ $(grep -c 'almost full' "$tmp/sent") == 2 ]] || fail 'expected exactly one new warning after the reset'

echo 'NVRM: Xid <b>79</b>' >> "$tmp/kernel"; wait_for 'driver error|NVRM: Xid &lt;b&gt;79' sent
echo 'NVRM: again' >> "$tmp/kernel"; wait_for 'kernel: NVRM: again' log
[[ $(grep -c 'driver error' "$tmp/sent") == 1 ]] || fail 'driver errors are not rate limited'

kill "$pid"
for _ in {1..30}; do kill -0 "$pid" 2>/dev/null || break; sleep 0.1; done
! kill -0 "$pid" 2>/dev/null || fail 'did not stop on SIGTERM'
pid=
! kill -0 "$(cat "$tmp/journal.pid")" 2>/dev/null || fail 'left journalctl running'
echo 'vram-watch works'
