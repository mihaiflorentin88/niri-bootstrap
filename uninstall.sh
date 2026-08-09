#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$PROJECT_ROOT/lib/common.sh"
source "$PROJECT_ROOT/lib/backup.sh"

DRY_RUN=false
DISTRO_ID=unknown
require_non_root
[[ -f "$MANIFEST_FILE" ]] || { printf 'No installation manifest found. Nothing was removed.\n'; exit 0; }

printf 'This backs up and removes only manifest-owned files. Packages and user files remain. Continue? [y/N] '
read -r answer
[[ "$answer" =~ ^[Yy]$ ]] || exit 0

create_backup_set uninstall "Safety backup created immediately before removing all bootstrap-managed files"
backup_install_manifest="$MANIFEST_FILE"
backup_path "$backup_install_manifest"

while IFS=$'\t' read -r kind value _extra; do
  [[ "$kind" == path ]] || continue
  case "$value" in
    "$HOME"/.config/niri/user/*|"$HOME"/.config/noctalia/90-user.toml|"$HOME"/.config/nvim/lua/user/*|"$HOME"/.config/btop/btop.conf|"$HOME"/.config/btop/btop.user.conf) continue ;;
    "$HOME"/*)
      if [[ -f "$value" || -L "$value" ]]; then backup_path "$value"; rm -f -- "$value"; fi
      ;;
    /usr/local/bin/niri-bootstrap-add-keybind|/usr/local/bin/create-steam-desktop-shortcuts)
      if [[ -f "$value" || -L "$value" ]]; then backup_path "$value"; run_root rm -f -- "$value"; fi
      ;;
    *) printf 'Skipped unexpected manifest path: %s\n' "$value" >&2 ;;
  esac
done <"$MANIFEST_FILE"

printf 'Managed files removed. Packages, generated Steam launchers, and user configuration remain.\n'
printf 'Recovery backup: %s\n' "$BACKUP_ID"
