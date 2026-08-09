#!/usr/bin/env bash
set -Eeuo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
test_home="$(mktemp -d)"
trap 'rm -rf -- "$test_home"' EXIT

mkdir -p "$test_home/.config"
cp -a "$root/config/niri" "$test_home/.config/niri"
cp -a "$root/config/noctalia" "$test_home/.config/noctalia"

HOME="$test_home" XDG_CONFIG_HOME="$test_home/.config" \
  niri validate -c "$test_home/.config/niri/config.kdl"

for rule in transparency tablet mass-screenshot; do
  printf 'include "../cfg/hot-rules/%s.kdl"\n' "$rule" \
    >"$test_home/.config/niri/user/hot-rules.kdl"
  HOME="$test_home" XDG_CONFIG_HOME="$test_home/.config" \
    niri validate -c "$test_home/.config/niri/config.kdl"
done

HOME="$test_home" XDG_CONFIG_HOME="$test_home/.config" \
  XDG_STATE_HOME="$test_home/.local/state" \
  noctalia config validate "$test_home/.config/noctalia"

while IFS= read -r -d '' palette; do
  python3 -m json.tool "$palette" >/dev/null
done < <(find "$test_home/.config/noctalia/palettes" -type f -name '*.json' -print0)
