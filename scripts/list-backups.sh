#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
source "$PROJECT_ROOT/lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init list-backups "$@"
while (($#)); do
  case "$1" in
    -v|--verbose) ;;
    -h|--help) printf 'Usage: scripts/list-backups.sh [--verbose]\n'; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
  esac
  shift
done

state_root="${XDG_STATE_HOME:-$HOME/.local/state}/niri-bootstrap"
backup_root="$state_root/backups"
[[ -d "$backup_root" ]] || { printf 'No backups found.\n'; exit 0; }

printf '%-28s %-16s %-26s %s\n' "BACKUP" "OPERATION" "DATE" "DESCRIPTION"
while IFS= read -r metadata; do
  backup_id="$(basename -- "$(dirname -- "$metadata")")"
  operation="$(sed -n 's/^operation = "\(.*\)"/\1/p' "$metadata")"
  created_at="$(sed -n 's/^created_at = "\(.*\)"/\1/p' "$metadata")"
  description="$(sed -n 's/^description = "\(.*\)"/\1/p' "$metadata")"
  printf '%-28s %-16s %-26s %s\n' "$backup_id" "$operation" "$created_at" "$description"
done < <(find "$backup_root" -mindepth 2 -maxdepth 2 -name metadata.toml -type f | sort -r)
