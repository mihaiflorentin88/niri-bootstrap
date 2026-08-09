#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
installed="${XDG_CONFIG_HOME:-$HOME/.config}/niri/cfg/toggle-rule.sh"
if [[ -f "$installed" ]]; then exec bash "$installed" "$@"; fi
exec bash "$PROJECT_ROOT/config/niri/cfg/toggle-rule.sh" "$@"
