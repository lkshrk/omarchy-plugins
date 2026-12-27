#!/usr/bin/env bash
# Usage: tests/check.sh [omarchy checkout]; validates every plugin and, if that Omarchy supports it, installs each from this repo.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
omarchy=${1:-${OMARCHY_PATH:-$HOME/.local/share/omarchy}}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { printf 'check: %s\n' "$1" >&2; exit 1; }

mkdir -p "$tmp/stubs" "$tmp/home"
printf '#!/bin/sh\nexit 0\n' > "$tmp/stubs/omarchy-shell"
chmod +x "$tmp/stubs/omarchy-shell"
run() { HOME="$tmp/home" OMARCHY_PATH="$omarchy" PATH="$tmp/stubs:$omarchy/bin:$PATH" "$@"; }

[[ ! -e $root/manifest.json ]] || fail 'a manifest.json at the root turns this into a single-plugin repo'
listed=$(jq -r '.plugins[]' "$root/plugins.json" | sort)
found=$(cd "$root" && printf '%s\n' plugins/*/ | sed 's,/$,,' | sort)
[[ $listed == "$found" ]] || fail "plugins.json and plugins/ differ: $(diff <(echo "$listed") <(echo "$found") || true)"

while read -r folder; do
  run omarchy-plugin-validate "$root/$folder" >/dev/null || fail "$folder is not valid"
  [[ -f $root/$folder/README.md ]] || fail "$folder has no README.md"
done <<<"$listed"

if ! grep -q 'plugins\.json' "$omarchy/bin/omarchy-plugin-add"; then
  echo 'plugins are valid; install check skipped, this Omarchy has no multi-plugin support'
  exit 0
fi

git clone -q "$root" "$tmp/repo" 2>/dev/null || fail 'commit first: the install check clones the repo'
while read -r folder; do
  id=$(jq -r .id "$root/$folder/manifest.json")
  run omarchy-plugin-add "$tmp/repo" --plugin "$id" --yes >/dev/null || fail "$id does not install"
  [[ -f $tmp/home/.config/omarchy/plugins/$id/manifest.json ]] || fail "$id is not in place after installing"
done <<<"$listed"
echo 'plugins are valid and install from this repo'
