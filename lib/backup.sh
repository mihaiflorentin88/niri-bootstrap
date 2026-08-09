#!/usr/bin/env bash

BACKUP_ID=""
BACKUP_DIR=""
BACKUP_MANIFEST=""
declare -Ag BACKED_UP_PATHS=()

create_backup_set() {
  local operation="${1:-clean-install}"
  local description="${2:-Configuration backup}"
  local created_at
  BACKED_UP_PATHS=()
  created_at="$(date --iso-8601=seconds)"
  BACKUP_ID="$(date -u +%Y%m%dT%H%M%SZ)-$$"
  BACKUP_DIR="$STATE_ROOT/backups/$BACKUP_ID"
  BACKUP_MANIFEST="$BACKUP_DIR/manifest.tsv"
  safe_mkdir "$BACKUP_DIR/files"
  if [[ "$DRY_RUN" == false ]]; then
    printf 'kind\toriginal\tbackup\tmode\tchecksum\n' >"$BACKUP_MANIFEST"
    {
      printf 'backup_id = "%s"\n' "$BACKUP_ID"
      printf 'operation = "%s"\n' "$operation"
      printf 'created_at = "%s"\n' "$created_at"
      printf 'description = "%s"\n' "$description"
      printf 'distribution = "%s"\n' "${DISTRO_ID:-unknown}"
    } >"$BACKUP_DIR/metadata.toml"
    {
      printf 'Niri Bootstrap backup\n'
      printf 'Operation: %s\n' "$operation"
      printf 'Created: %s\n' "$created_at"
      printf 'Description: %s\n' "$description"
      printf 'Distribution: %s\n' "${DISTRO_ID:-unknown}"
    } >"$BACKUP_DIR/DESCRIPTION.txt"
  fi
}

backup_path() {
  local original="$1" relative backup mode checksum
  [[ -e "$original" || -L "$original" ]] || return 0
  [[ -z "${BACKED_UP_PATHS[$original]+present}" ]] || return 0
  BACKED_UP_PATHS["$original"]=1
  relative="${original#/}"
  backup="$BACKUP_DIR/files/$relative"
  safe_mkdir "$(dirname -- "$backup")"
  mode="$(stat -c '%a' -- "$original" 2>/dev/null || printf unknown)"
  if [[ -d "$original" && ! -L "$original" ]]; then
    run_cmd cp -a -- "$original" "$backup"
    checksum="directory"
    record_backup directory "$original" "$backup" "$mode" "$checksum"
  else
    run_cmd cp -a -- "$original" "$backup"
    checksum="$(sha256sum -- "$original" 2>/dev/null | awk '{print $1}' || printf unavailable)"
    record_backup file "$original" "$backup" "$mode" "$checksum"
  fi
}

record_backup() {
  [[ "$DRY_RUN" == true ]] && return 0
  printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" >>"$BACKUP_MANIFEST"
}

resolve_conflict() {
  local target="$1" policy="${CONFLICT_POLICY:-ask}" answer
  [[ -e "$target" || -L "$target" ]] || { printf replace; return; }
  case "$policy" in
    replace) printf replace; return ;;
    skip) printf skip; return ;;
  esac
  if [[ "$NON_INTERACTIVE" == true ]]; then printf skip; return; fi
  printf 'Existing path: %s\n[r]eplace, [s]kip, [d]iff? [s] ' "$target" >&2
  read -r answer
  case "$answer" in
    r|R) printf replace ;;
    d|D)
      if [[ -f "$target" ]]; then diff -u -- "$target" /dev/null || true; fi
      resolve_conflict "$target"
      ;;
    *) printf skip ;;
  esac
}

write_install_manifest() {
  [[ "$DRY_RUN" == true ]] && return
  safe_mkdir "$STATE_ROOT"
  local previous temp item
  previous="$(mktemp)"
  temp="$(mktemp)"
  [[ -f "$MANIFEST_FILE" ]] && cp -- "$MANIFEST_FILE" "$previous"
  {
    printf 'version\t1\n'
    printf 'backup\t%s\n' "$BACKUP_ID"
    awk -F '\t' '$1 == "path" || $1 == "package" { print }' "$previous" 2>/dev/null || true
    for item in "${DEPLOYED_PATHS[@]}"; do printf 'path\t%s\n' "$item"; done
    for item in "${INSTALLED_PACKAGES[@]}"; do printf 'package\t%s\t%s\n' "$DISTRO_FAMILY" "$item"; done
  } | awk '!seen[$0]++' >"$temp"
  mv -- "$temp" "$MANIFEST_FILE"
  rm -f -- "$previous"
}
