#!/usr/bin/env bash
set -Eeuo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
runtime_diagnostics="$script_dir/bootstrap-diagnostics.sh"
[[ -r "$runtime_diagnostics" ]] || runtime_diagnostics="$script_dir/../../../lib/diagnostics.sh"
[[ -r "$runtime_diagnostics" ]] || { printf 'error: runtime diagnostics library is missing; run ./update.sh to repair it.\n' >&2; exit 1; }
# shellcheck source=/dev/null
source "$runtime_diagnostics"
diagnostics_parse_early "$@"
diagnostics_init niri-start-noctalia "$@"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR

# Let BlueZ settle when it is present so the shell sees Bluetooth on its first
# scan. Systems without BlueZ start Noctalia immediately.
if command -v bluetoothctl >/dev/null 2>&1 && command -v systemctl >/dev/null 2>&1; then
  for _ in $(seq 1 40); do
    if systemctl is-active --quiet bluetooth.service \
      && bluetoothctl show >/dev/null 2>&1; then
      bluetoothctl power on >/dev/null 2>&1 || true
      break
    fi
    sleep 0.25
  done
fi

diagnostics_exec noctalia
