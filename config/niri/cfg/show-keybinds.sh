#!/usr/bin/env bash
set -Eeuo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
runtime_diagnostics="$script_dir/bootstrap-diagnostics.sh"
[[ -r "$runtime_diagnostics" ]] || runtime_diagnostics="$script_dir/../../../lib/diagnostics.sh"
[[ -r "$runtime_diagnostics" ]] || { printf 'error: runtime diagnostics library is missing; run ./update.sh to repair it.\n' >&2; exit 1; }
# shellcheck source=/dev/null
source "$runtime_diagnostics"
diagnostics_parse_early "$@"
diagnostics_init niri-show-keybinds "$@"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/niri/cfg"
page="$config_dir/keybinds.html"

# Make the key act as a toggle when jq is available.
if command -v jq >/dev/null 2>&1; then
  window_id="$(niri msg --json windows 2>/dev/null \
    | jq -r '.[] | select(.title == "Niri Keybinds") | .id' \
    | head -n 1 || true)"
  if [[ -n "$window_id" ]]; then
    niri msg action close-window --id "$window_id" >/dev/null
    diagnostics_log DECISION "keybind_viewer action=close existing_window=true"
    exit 0
  fi
fi

if command -v yad >/dev/null 2>&1 && [[ -f "$page" ]]; then
  diagnostics_exec yad --title="Niri Keybinds" --width=1180 --height=820 --center \
    --html --browser --uri="file://$page" --button=Close:0
fi
if command -v xdg-open >/dev/null 2>&1 && [[ -f "$page" ]]; then
  diagnostics_exec xdg-open "file://$page"
fi
diagnostics_exec niri msg action show-hotkey-overlay
