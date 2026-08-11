#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$PROJECT_ROOT/lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init uninstall "$@"
source "$PROJECT_ROOT/lib/common.sh"
source "$PROJECT_ROOT/lib/backup.sh"

DRY_RUN=false
DISTRO_ID=unknown
while (($#)); do
  case "$1" in
    -v|--verbose) VERBOSE=true ;;
    --dry-run) DRY_RUN=true ;;
    -h|--help) printf 'Usage: ./uninstall.sh [--dry-run] [--verbose]\n'; exit 0 ;;
    *) die "Unknown option: $1" ;;
  esac
  shift
done
diagnostics_record_options "dry_run=$DRY_RUN"
trap 'on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR
diagnostics_set_stage preflight
require_non_root
[[ -f "$MANIFEST_FILE" ]] || { printf 'No installation manifest found. Nothing was removed.\n'; exit 0; }

printf 'This backs up and removes only manifest-owned files. Packages and user files remain. Continue? [y/N] '
read -r answer
[[ "$answer" =~ ^[Yy]$ ]] || exit 0

diagnostics_set_stage backup
create_backup_set uninstall "Safety backup created immediately before removing all bootstrap-managed files"
backup_install_manifest="$MANIFEST_FILE"
backup_path "$backup_install_manifest"

diagnostics_set_stage removal
while IFS=$'\t' read -r kind value _extra; do
  [[ "$kind" == path ]] || continue
  case "$value" in
    "$HOME"/.config/niri/user/*|"$HOME"/.config/noctalia/90-user.toml|"$HOME"/.config/nvim/lua/user/*|"$HOME"/.config/btop/btop.conf|"$HOME"/.config/btop/btop.user.conf) continue ;;
    "$HOME"/*)
      if [[ -f "$value" || -L "$value" ]]; then backup_path "$value"; run_cmd rm -f -- "$value"; fi
      ;;
    /usr/local/bin/niri-bootstrap-add-keybind|/usr/local/bin/create-steam-desktop-shortcuts)
      if [[ -f "$value" || -L "$value" ]]; then backup_path "$value"; run_root rm -f -- "$value"; fi
      ;;
    *) printf 'Skipped unexpected manifest path: %s\n' "$value" >&2 ;;
  esac
done <"$MANIFEST_FILE"

printf 'Managed files removed. Packages, generated Steam launchers, and user configuration remain.\n'
printf 'Recovery backup: %s\n' "$BACKUP_ID"
