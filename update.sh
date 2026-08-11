#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$PROJECT_ROOT/lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init update "$@"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR
# shellcheck disable=SC1091
source "$PROJECT_ROOT/scripts/lib/self-update.sh"
self_update_checkout "$PROJECT_ROOT" "$PROJECT_ROOT/update.sh" "$@"
diagnostics_exec "$PROJECT_ROOT/scripts/update.sh" "$@"
