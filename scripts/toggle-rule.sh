#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
source "$PROJECT_ROOT/lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init toggle-rule-wrapper "$@"
installed="${XDG_CONFIG_HOME:-$HOME/.config}/niri/cfg/toggle-rule.sh"
if [[ -f "$installed" ]]; then diagnostics_exec bash "$installed" "$@"; fi
diagnostics_exec bash "$PROJECT_ROOT/config/niri/cfg/toggle-rule.sh" "$@"
