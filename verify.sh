#!/usr/bin/env bash
set -Eeuo pipefail

config_root="${XDG_CONFIG_HOME:-$HOME/.config}"
state_root="${XDG_STATE_HOME:-$HOME/.local/state}/niri-bootstrap"
selection="$state_root/selection-state.tsv"
failed=0

selected() {
  local kind="$1" value="$2"
  [[ ! -f "$selection" ]] || grep -Fqx "$kind"$'\t'"$value" "$selection"
}

check_command() {
  if command -v "$1" >/dev/null 2>&1; then printf '[ok] command: %s\n' "$1"; else printf '[missing] command: %s\n' "$1"; failed=1; fi
}

check_path() {
  if [[ -e "$1" || -L "$1" ]]; then printf '[ok] path: %s\n' "$1"; else printf '[missing] path: %s\n' "$1"; failed=1; fi
}

if selected component niri; then check_command niri; check_path "$config_root/niri/config.kdl"; check_path "$config_root/niri/user/keybinds.kdl"; fi
if selected component noctalia; then check_command noctalia; check_path "$config_root/noctalia/90-user.toml"; fi
if selected component lazyvim; then check_command nvim; check_path "$config_root/nvim/lua/user/plugins.lua"; fi
if selected component btop; then check_command btop; check_path "$config_root/btop/btop.conf"; fi
if selected feature keybind-creator; then check_path /usr/local/bin/niri-bootstrap-add-keybind; check_path "$HOME/.local/share/applications/niri-bootstrap-add-keybind.desktop"; fi
if selected feature steam-shortcuts; then check_path /usr/local/bin/create-steam-desktop-shortcuts; fi
check_path "$state_root/install-manifest.tsv"

if selected component niri && command -v niri >/dev/null 2>&1; then
  niri validate -c "$config_root/niri/config.kdl" || failed=1
fi
if selected component noctalia && command -v noctalia >/dev/null 2>&1; then
  noctalia config validate || failed=1
fi

exit "$failed"
