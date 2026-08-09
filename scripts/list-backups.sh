#!/usr/bin/env bash
set -Eeuo pipefail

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
