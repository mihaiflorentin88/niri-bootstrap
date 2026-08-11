#!/usr/bin/env bash
set -Eeuo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
runtime_diagnostics="$script_dir/bootstrap-diagnostics.sh"
[[ -r "$runtime_diagnostics" ]] || runtime_diagnostics="$script_dir/../../../lib/diagnostics.sh"
[[ -r "$runtime_diagnostics" ]] || { printf 'error: runtime diagnostics library is missing; run ./update.sh to repair it.\n' >&2; exit 1; }
# shellcheck source=/dev/null
source "$runtime_diagnostics"
diagnostics_parse_early "$@"
diagnostics_init niri-toggle-rule "$@"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR

rule="${1:-}"
case "$rule" in
  ''|*[!A-Za-z0-9._-]*) printf 'Usage: toggle-rule.sh RULE\n' >&2; exit 2 ;;
esac

config_root="${XDG_CONFIG_HOME:-$HOME/.config}/niri"
fragment="$config_root/cfg/hot-rules/$rule.kdl"
registry="$config_root/user/hot-rules.kdl"
[[ -f "$fragment" ]] || { printf 'Unknown rule: %s\n' "$rule" >&2; exit 1; }
diagnostics_run mkdir -p -- "$(dirname -- "$registry")"
diagnostics_run touch "$registry"

active="include \"../cfg/hot-rules/$rule.kdl\""
if grep -Fqx "$active" "$registry"; then
  diagnostics_run sed -i "s|^${active}$|// ${active}|" "$registry"
  diagnostics_log DECISION "rule=$rule action=disable"
  printf 'Disabled %s\n' "$rule"
elif grep -Fqx "// $active" "$registry"; then
  diagnostics_run sed -i "s|^// ${active}$|${active}|" "$registry"
  diagnostics_log DECISION "rule=$rule action=enable"
  printf 'Enabled %s\n' "$rule"
else
  printf '%s\n' "$active" >>"$registry"
  diagnostics_log FILE "updated path=$registry rule=$rule action=enable"
  printf 'Enabled %s\n' "$rule"
fi
