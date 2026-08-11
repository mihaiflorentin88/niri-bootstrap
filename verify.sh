#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$PROJECT_ROOT/lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init verify "$@"

while (($#)); do
  case "$1" in
    -v|--verbose) VERBOSE=true ;;
    -h|--help) printf 'Usage: ./verify.sh [--verbose]\n'; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
  esac
  shift
done
diagnostics_record_options "verification=true"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR
diagnostics_set_stage verification

config_root="${XDG_CONFIG_HOME:-$HOME/.config}"
state_root="${XDG_STATE_HOME:-$HOME/.local/state}/niri-bootstrap"
selection="$state_root/selection-state.tsv"
failed=0

selected() {
  local kind="$1" value="$2"
  [[ ! -f "$selection" ]] || grep -Fqx "$kind"$'\t'"$value" "$selection"
}

check_command() {
  if command -v "$1" >/dev/null 2>&1; then printf '[ok] command: %s\n' "$1"; diagnostics_log CHECK "command $1 present"; else printf '[missing] command: %s\n' "$1"; diagnostics_log CHECK "command $1 missing"; failed=1; fi
}

check_path() {
  if [[ -e "$1" || -L "$1" ]]; then printf '[ok] path: %s\n' "$1"; diagnostics_log CHECK "path $1 present"; else printf '[missing] path: %s\n' "$1"; diagnostics_log CHECK "path $1 missing"; failed=1; fi
}

if selected component niri; then check_command niri; check_path "$config_root/niri/config.kdl"; check_path "$config_root/niri/user/keybinds.kdl"; fi
if selected component noctalia; then check_command noctalia; check_path "$config_root/noctalia/90-user.toml"; fi
if selected component lazyvim; then check_command nvim; check_path "$config_root/nvim/lua/user/plugins.lua"; fi
if selected component btop; then check_command btop; check_path "$config_root/btop/btop.conf"; fi
if selected feature keybind-creator; then check_path /usr/local/bin/niri-bootstrap-add-keybind; check_path "$HOME/.local/share/applications/niri-bootstrap-add-keybind.desktop"; fi
if selected feature steam-shortcuts; then check_path /usr/local/bin/create-steam-desktop-shortcuts; fi
check_path "$state_root/install-manifest.tsv"

if selected component niri && command -v niri >/dev/null 2>&1; then
  diagnostics_run niri validate -c "$config_root/niri/config.kdl" || failed=1
fi
if selected component noctalia && command -v noctalia >/dev/null 2>&1; then
  diagnostics_run noctalia config validate || failed=1
fi

exit "$failed"
