#!/usr/bin/env bash
set -Eeuo pipefail

config_root="${XDG_CONFIG_HOME:-$HOME/.config}"
state_root="${XDG_STATE_HOME:-$HOME/.local/state}/niri-bootstrap"
failed=0

check_command() {
  if command -v "$1" >/dev/null 2>&1; then printf '[ok] command: %s\n' "$1"; else printf '[missing] command: %s\n' "$1"; failed=1; fi
}

check_path() {
  if [[ -e "$1" || -L "$1" ]]; then printf '[ok] path: %s\n' "$1"; else printf '[missing] path: %s\n' "$1"; failed=1; fi
}

for command_name in niri noctalia nvim btop; do check_command "$command_name"; done
check_path "$config_root/niri/config.kdl"
check_path "$config_root/niri/user/keybinds.kdl"
check_path "$config_root/noctalia/90-user.toml"
check_path "$config_root/nvim/lua/user/plugins.lua"
check_path "$config_root/btop/btop.conf"
check_path "$state_root/install-manifest.tsv"

if command -v niri >/dev/null 2>&1; then
  niri validate -c "$config_root/niri/config.kdl" || failed=1
fi
if command -v noctalia >/dev/null 2>&1; then
  noctalia config validate || failed=1
fi

exit "$failed"
