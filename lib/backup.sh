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
  diagnostics_log BACKUP "create id=$BACKUP_ID operation=$operation description=$description dry_run=$DRY_RUN"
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
  if [[ ! -e "$original" && ! -L "$original" ]]; then diagnostics_log BACKUP "skip_missing original=$original"; return 0; fi
  if [[ -n "${BACKED_UP_PATHS[$original]+present}" ]]; then diagnostics_log BACKUP "skip_duplicate original=$original"; return 0; fi
  BACKED_UP_PATHS["$original"]=1
  relative="${original#/}"
  backup="$BACKUP_DIR/files/$relative"
  safe_mkdir "$(dirname -- "$backup")"
  mode="$(stat -c '%a' -- "$original" 2>/dev/null || printf unknown)"
  if [[ -d "$original" && ! -L "$original" ]]; then
    if [[ "$original" == /etc/* || "$original" == /usr/local/* ]]; then
      run_root cp -a -- "$original" "$backup"
    else
      run_cmd cp -a -- "$original" "$backup"
    fi
    checksum="directory"
    record_backup directory "$original" "$backup" "$mode" "$checksum"
  else
    if [[ "$original" == /etc/* || "$original" == /usr/local/* ]]; then
      run_root cp -a -- "$original" "$backup"
      checksum="$(sha256sum -- "$original" 2>/dev/null | awk '{print $1}' || printf unavailable)"
    else
      run_cmd cp -a -- "$original" "$backup"
      checksum="$(sha256sum -- "$original" 2>/dev/null | awk '{print $1}' || printf unavailable)"
    fi
    record_backup file "$original" "$backup" "$mode" "$checksum"
  fi
  diagnostics_log BACKUP "saved original=$original destination=$backup mode=$mode checksum=$checksum"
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
  local previous temp item path owner checksum kind value extra
  previous="$(mktemp)"
  temp="$(mktemp)"
  [[ -f "$MANIFEST_FILE" ]] && cp -- "$MANIFEST_FILE" "$previous"
  {
    printf 'version\t2\n'
    printf 'backup\t%s\n' "$BACKUP_ID"
    for path in "${DEPLOYED_PATHS[@]}"; do
      owner="${DEPLOYED_OWNERS[$path]:-assets}"
      if [[ -f "$path" && ! -L "$path" ]]; then checksum="$(sha256sum -- "$path" | awk '{print $1}')"
      elif [[ -d "$path" ]]; then checksum=directory
      else checksum=missing
      fi
      printf 'path\t%s\t%s\t%s\n' "$path" "$owner" "$checksum"
    done
    while IFS=$'\t' read -r kind value extra _rest; do
      [[ "$kind" == path || "$kind" == package ]] || continue
      [[ "$kind" != path || -z "${REMOVED_MANAGED_PATHS[$value]+present}" ]] || continue
      [[ "$kind" != path || -z "${DEPLOYED_OWNERS[$value]+present}" ]] || continue
      printf '%s\t%s\t%s' "$kind" "$value" "$extra"
      [[ -n "${_rest:-}" ]] && printf '\t%s' "$_rest"
      printf '\n'
    done <"$previous"
    for item in "${INSTALLED_PACKAGES[@]}"; do printf 'package\t%s\t%s\n' "$DISTRO_FAMILY" "$item"; done
  } | awk '!seen[$0]++' >"$temp"
  mv -- "$temp" "$MANIFEST_FILE"
  rm -f -- "$previous"
}
