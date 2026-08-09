#!/usr/bin/env bash
set -Eeuo pipefail

rule="${1:-}"
case "$rule" in
  ''|*[!A-Za-z0-9._-]*)
    printf 'Usage: scripts/toggle-rule.sh RULE\n' >&2
    exit 2
    ;;
esac

config_root="${XDG_CONFIG_HOME:-$HOME/.config}/niri"
fragment="$config_root/cfg/hot-rules/$rule.kdl"
registry="$config_root/user/hot-rules.kdl"
[[ -f "$fragment" ]] || { printf 'Unknown rule: %s\n' "$rule" >&2; exit 1; }
mkdir -p -- "$(dirname -- "$registry")"
touch "$registry"

active="include \"../cfg/hot-rules/$rule.kdl\""
if grep -Fqx "$active" "$registry"; then
  sed -i "s|^${active}$|// ${active}|" "$registry"
  printf 'Disabled %s\n' "$rule"
elif grep -Fqx "// $active" "$registry"; then
  sed -i "s|^// ${active}$|${active}|" "$registry"
  printf 'Enabled %s\n' "$rule"
else
  printf '%s\n' "$active" >>"$registry"
  printf 'Enabled %s\n' "$rule"
fi
