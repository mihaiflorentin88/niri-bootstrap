#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly PROJECT_ROOT
source "$PROJECT_ROOT/lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init privacy-audit "$@"
while (($#)); do
  case "$1" in
    -v|--verbose) ;;
    -h|--help) printf 'Usage: scripts/audit-privacy.sh [--verbose]\n'; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
  esac
  shift
done
status=0
allowed_repository_url='git@github.com:mihaiflorentin88/niri-bootstrap.git'
patterns=(
  '/home/[A-Za-z0-9._-]+'
  'BEGIN (RSA |OPENSSH |EC )?PRIVATE KEY'
  '(api[_-]?key|access[_-]?token|client[_-]?secret|password)[[:space:]]*[:=][[:space:]]*[^"[:space:]]+'
  '([0-9]{1,3}\.){3}[0-9]{1,3}'
  '@[A-Za-z0-9._-]+\.[A-Za-z]{2,}'
)

for pattern in "${patterns[@]}"; do
  if [[ "$pattern" == '@[A-Za-z0-9._-]+\.[A-Za-z]{2,}' ]]; then
    # The owner explicitly approved this public clone URL. Filter only that
    # exact line; every other email-like match remains a failure.
    if rg -n -i --hidden --glob '!.git/**' --glob '!assets/wallpapers/**' "$pattern" "$PROJECT_ROOT" \
      | grep -Fv -- "$allowed_repository_url"; then
      status=1
    fi
  elif rg -n -i --hidden --glob '!.git/**' --glob '!assets/wallpapers/**' "$pattern" "$PROJECT_ROOT"; then
    status=1
  fi
done

# Deliberately assembled so the prohibited source label is not stored verbatim in this repository.
blocked_label="$(printf '%s-%s-%s' feathers and flame)"
if rg -n -i --hidden --glob '!.git/**' "$blocked_label" "$PROJECT_ROOT"; then status=1; fi

if ((status)); then
  printf 'Privacy audit failed. Review matches before publishing.\n' >&2
  exit 1
fi
printf 'Privacy audit passed.\n'
diagnostics_log RESULT_DETAIL "privacy_audit=passed"
