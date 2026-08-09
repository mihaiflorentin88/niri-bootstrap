#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck disable=SC1091
source "$PROJECT_ROOT/scripts/lib/self-update.sh"
self_update_checkout "$PROJECT_ROOT" "$PROJECT_ROOT/update.sh" "$@"
exec "$PROJECT_ROOT/scripts/update.sh" "$@"
