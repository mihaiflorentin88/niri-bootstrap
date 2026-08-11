#!/usr/bin/env bash

PROJECT_NAME="niri-bootstrap"
STATE_ROOT="${XDG_STATE_HOME:-$HOME/.local/state}/$PROJECT_NAME"
DATA_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/$PROJECT_NAME"
CONFIG_ROOT="${XDG_CONFIG_HOME:-$HOME/.config}"
MANIFEST_FILE="$STATE_ROOT/install-manifest.tsv"
NO_COLOR="${NO_COLOR:-}"
declare -ag SELECTED_COMPONENTS=()
declare -ag INSTALLED_PACKAGES=()
declare -ag DEPLOYED_PATHS=()
declare -Ag DEPLOYED_OWNERS=()
declare -Ag REMOVED_MANAGED_PATHS=()

color() {
  local code="$1"; shift
  if [[ -n "$NO_COLOR" || ! -t 1 ]]; then printf '%s\n' "$*"; else printf '\033[%sm%s\033[0m\n' "$code" "$*"; fi
}
if ! declare -F diagnostics_run >/dev/null; then
  diagnostics_run() { "$@"; }
  diagnostics_probe() { "$@" >/dev/null 2>&1; }
  diagnostics_log() { :; }
  diagnostics_set_stage() { CURRENT_STAGE="$1"; }
  diagnostics_on_error() { :; }
fi

info() { color '1;34' "==> $*"; diagnostics_log INFO "$*"; }
warn() { color '1;33' "warning: $*" >&2; diagnostics_log WARN "$*"; }
die() {
  color '1;31' "error: $*" >&2
  diagnostics_log ERROR "$*"
  diagnostics_on_error "${BASH_LINENO[0]:-unknown}" 1 "die: $*" "${BASH_SOURCE[1]:-unknown}"
  exit 1
}

run_cmd() {
  if [[ "${DRY_RUN:-false}" == true ]]; then
    printf '[dry-run]'; printf ' %q' "$@"; printf '\n'
    return 0
  fi
  diagnostics_run "$@"
}

run_root() {
  if ((EUID == 0)); then run_cmd "$@"; else run_cmd sudo "$@"; fi
}

require_non_root() {
  ((EUID != 0)) || die "Run as a regular user; the installer invokes sudo only for system changes."
  [[ -n "${HOME:-}" && "$HOME" != "/" ]] || die "A valid user HOME is required."
}

component_selected() {
  local wanted="$1" item
  for item in "${SELECTED_COMPONENTS[@]}"; do [[ "$item" == "$wanted" ]] && return 0; done
  return 1
}

normalize_components() {
  local raw="$1" item
  IFS=',' read -r -a SELECTED_COMPONENTS <<<"$raw"
  ((${#SELECTED_COMPONENTS[@]})) || die "No components selected."
  for item in "${SELECTED_COMPONENTS[@]}"; do
    case "$item" in niri|noctalia|lazyvim|btop|extras) ;; *) die "Unknown component: $item" ;; esac
  done
}

safe_mkdir() { run_cmd mkdir -p -- "$1"; }

handle_optional_failure() {
  local description="$1"
  warn "$description"
  if [[ "${NON_INTERACTIVE:-false}" == true ]]; then
    die "Noninteractive mode stops after a nonessential integration failure."
  fi
  if ! declare -F ui_confirm >/dev/null; then
    diagnostics_log DECISION "no interactive UI available; continued after optional failure"
    return 0
  fi
  if ui_confirm "${description} Continue with the remaining work?"; then
    diagnostics_log DECISION "continued after optional failure: $description"
    return 0
  fi
  die "Stopped after a nonessential integration failure at the user's request."
}

record_deployed_path() {
  local path="$1" owner="${2:-assets}"
  DEPLOYED_PATHS+=("$path")
  DEPLOYED_OWNERS["$path"]="$owner"
  diagnostics_log FILE "managed owner=$owner path=$path"
}

on_error() {
  local line="$1" status="$2" command="${3:-unknown}" source_file="${4:-unknown}"
  diagnostics_on_error "$line" "$status" "$command" "$source_file"
  warn "Operation stopped. Existing files remain in backup set ${BACKUP_ID:-not-created}."
}
