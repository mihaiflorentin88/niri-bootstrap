#!/usr/bin/env bash
set -Eeuo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
runtime_diagnostics="$script_dir/bootstrap-diagnostics.sh"
[[ -r "$runtime_diagnostics" ]] || runtime_diagnostics="$script_dir/../../../lib/diagnostics.sh"
[[ -r "$runtime_diagnostics" ]] || { printf 'error: runtime diagnostics library is missing; run ./update.sh to repair it.\n' >&2; exit 1; }
# shellcheck source=/dev/null
source "$runtime_diagnostics"
diagnostics_parse_early "$@"
diagnostics_init niri-restart-noctalia "$@"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR

diagnostics_probe pkill -TERM -x noctalia || true
for _ in $(seq 1 20); do
  diagnostics_probe pgrep -x noctalia || diagnostics_exec bash "${XDG_CONFIG_HOME:-$HOME/.config}/niri/cfg/start-noctalia.sh"
  sleep 0.1
done
diagnostics_probe pkill -KILL -x noctalia || true
diagnostics_exec bash "${XDG_CONFIG_HOME:-$HOME/.config}/niri/cfg/start-noctalia.sh"
