#!/usr/bin/env bash
set -Eeuo pipefail

pkill -TERM -x noctalia 2>/dev/null || true
for _ in $(seq 1 20); do
  pgrep -x noctalia >/dev/null 2>&1 || exec bash "${XDG_CONFIG_HOME:-$HOME/.config}/niri/cfg/start-noctalia.sh"
  sleep 0.1
done
pkill -KILL -x noctalia 2>/dev/null || true
exec bash "${XDG_CONFIG_HOME:-$HOME/.config}/niri/cfg/start-noctalia.sh"
