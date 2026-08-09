#!/usr/bin/env bash
set -Eeuo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"

find "$root" -type f -name '*.sh' -print0 | xargs -0 -n1 bash -n

if command -v shellcheck >/dev/null 2>&1; then
  # Modules are sourced by entrypoints, so globals can look unused in isolation.
  find "$root" -type f -name '*.sh' -print0 | xargs -0 shellcheck -x -e SC2034
fi

if command -v bats >/dev/null 2>&1; then
  bats "$root/tests/unit"
else
  printf 'bats not installed; unit tests skipped.\n' >&2
fi

"$root/scripts/audit-privacy.sh"
