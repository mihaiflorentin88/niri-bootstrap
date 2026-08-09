#!/usr/bin/env bash
set -Eeuo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/niri/cfg"
page="$config_dir/keybinds.html"

# Make the key act as a toggle when jq is available.
if command -v jq >/dev/null 2>&1; then
  window_id="$(niri msg --json windows 2>/dev/null \
    | jq -r '.[] | select(.title == "Niri Keybinds") | .id' \
    | head -n 1 || true)"
  if [[ -n "$window_id" ]]; then
    niri msg action close-window --id "$window_id" >/dev/null
    exit 0
  fi
fi

if command -v yad >/dev/null 2>&1 && [[ -f "$page" ]]; then
  exec yad --title="Niri Keybinds" --width=1180 --height=820 --center \
    --html --browser --uri="file://$page" --button=Close:0
fi
if command -v xdg-open >/dev/null 2>&1 && [[ -f "$page" ]]; then
  exec xdg-open "file://$page"
fi
exec niri msg action show-hotkey-overlay
