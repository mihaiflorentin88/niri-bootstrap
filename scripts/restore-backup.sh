#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly PROJECT_ROOT
source "$PROJECT_ROOT/lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init restore "$@"
source "$PROJECT_ROOT/lib/common.sh"
source "$PROJECT_ROOT/lib/checks.sh"
source "$PROJECT_ROOT/lib/distro.sh"
source "$PROJECT_ROOT/lib/backup.sh"

DRY_RUN=false
backup_id=""
component=""

while (($#)); do
  case "$1" in
    --dry-run) DRY_RUN=true ;;
    -v|--verbose) VERBOSE=true ;;
    --component) shift; component="${1:?--component needs a path fragment}" ;;
    -h|--help) printf 'Usage: scripts/restore-backup.sh BACKUP_ID [--component FRAGMENT] [--dry-run] [--verbose]\n'; exit 0 ;;
    -*) die "Unknown option: $1" ;;
    *) [[ -z "$backup_id" ]] || die "Only one backup ID may be restored"; backup_id="$1" ;;
  esac
  shift
done

diagnostics_record_options "dry_run=$DRY_RUN backup=${backup_id:-not-selected} component=${component:-all}"
trap 'on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR
diagnostics_set_stage preflight
[[ -n "$backup_id" ]] || { "$PROJECT_ROOT/scripts/list-backups.sh"; die "Choose a backup ID."; }
[[ "$backup_id" =~ ^[0-9]{8}T[0-9]{6}Z-[0-9]+$ ]] || die "Invalid backup ID."
restore_dir="$STATE_ROOT/backups/$backup_id"
restore_manifest="$restore_dir/manifest.tsv"
[[ -f "$restore_manifest" ]] || die "Backup not found: $backup_id"

detect_platform
diagnostics_set_stage backup
create_backup_set "pre-restore" "Safety backup created before restoring backup $backup_id"

diagnostics_set_stage restore
while IFS=$'\t' read -r kind original saved _mode _checksum; do
  [[ "$kind" == file || "$kind" == directory ]] || continue
  [[ -z "$component" || "$original" == *"$component"* ]] || continue
  case "$original" in
    "$HOME"/*|/etc/gdm/*|/etc/gdm3/*|/etc/sddm.conf.d/*|/etc/greetd/*|/etc/pacman.conf|/usr/local/bin/niri-bootstrap-add-keybind|/usr/local/bin/create-steam-desktop-shortcuts) ;;
    *) warn "Refusing unexpected restore target: $original"; continue ;;
  esac
  [[ -e "$saved" || -L "$saved" ]] || { warn "Missing saved path: $saved"; continue; }
  backup_path "$original"
  if [[ "$DRY_RUN" == true ]]; then info "Would restore $original"; continue; fi
  if [[ "$original" == /etc/* || "$original" == /usr/local/bin/* ]]; then
    run_root rm -rf -- "$original"
    run_root mkdir -p -- "$(dirname -- "$original")"
    run_root cp -a -- "$saved" "$original"
  else
    run_cmd rm -rf -- "$original"
    run_cmd mkdir -p -- "$(dirname -- "$original")"
    run_cmd cp -a -- "$saved" "$original"
  fi
done <"$restore_manifest"

info "Restore complete. A pre-restore backup was saved as $BACKUP_ID."
