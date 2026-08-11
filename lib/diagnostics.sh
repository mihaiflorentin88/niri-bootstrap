#!/usr/bin/env bash

# Shared, opt-in diagnostics. This file is intentionally safe to source before
# the rest of the installer so repository self-update failures are logged too.
VERBOSE="${NIRI_BOOTSTRAP_VERBOSE:-false}"
DIAGNOSTIC_LOG="${NIRI_BOOTSTRAP_DIAGNOSTIC_LOG:-}"
CURRENT_STAGE="${CURRENT_STAGE:-startup}"
ERROR_REPORTED=false

diagnostics_parse_early() {
  local argument
  for argument in "$@"; do
    case "$argument" in -v|--verbose) VERBOSE=true ;; esac
  done
  if [[ "$VERBOSE" == true ]]; then
    export NIRI_BOOTSTRAP_VERBOSE=true
  fi
  return 0
}

diagnostics_sanitize() {
  local home_pattern user_pattern host_pattern
  home_pattern="$(printf '%s' "${HOME:-}" | sed 's/[][\\.^$*+?{}|()/]/\\&/g')"
  user_pattern="$(printf '%s' "${USER:-}" | sed 's/[][\\.^$*+?{}|()/]/\\&/g')"
  host_pattern="$(printf '%s' "${HOSTNAME:-}" | sed 's/[][\\.^$*+?{}|()/]/\\&/g')"
  sed -E \
    -e "${home_pattern:+s|$home_pattern|<HOME>|g}" \
    -e "${user_pattern:+s#(^|[^[:alnum:]_.-])$user_pattern([^[:alnum:]_.-]|$)#\\1<USER>\\2#g}" \
    -e "${host_pattern:+s#(^|[^[:alnum:]_.-])$host_pattern([^[:alnum:]_.-]|$)#\\1<HOST>\\2#g}" \
    -e 's#/(home|Users)/[^/[:space:]]+#<HOME>#g' \
    -e 's#(https?://)[^/@[:space:]]+:[^/@[:space:]]+@#\1<REDACTED>@#g' \
    -e 's/([Aa]uthorization: *(Bearer|Basic) +)[^[:space:]]+/\1<REDACTED>/g' \
    -e 's/((api[_-]?key|access[_-]?token|client[_-]?secret|password)[[:space:]]*[:=][[:space:]]*)[^[:space:]]+/\1<REDACTED>/Ig' \
    -e 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<IP>/g' \
    -e 's/([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}/<MAC>/g' \
    -e 's/[[:alnum:]._%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}/<EMAIL>/g'
}

diagnostics_init() {
  local operation="${1:-run}" state_root created_at
  [[ "$VERBOSE" == true ]] || return 0
  [[ "${NIRI_BOOTSTRAP_DIAGNOSTICS_INITIALIZED:-false}" != true ]] || return 0
  if [[ -z "$DIAGNOSTIC_LOG" ]]; then
    state_root="${XDG_STATE_HOME:-${HOME:-/tmp}/.local/state}/niri-bootstrap/logs"
    mkdir -p -- "$state_root" || { printf 'warning: cannot create diagnostic log directory: %s\n' "$state_root" >&2; return 0; }
    chmod 700 -- "$state_root" 2>/dev/null || true
    created_at="$(date -u +%Y%m%dT%H%M%SZ)"
    DIAGNOSTIC_LOG="$state_root/${created_at}-${operation}-$$.log"
    : >"$DIAGNOSTIC_LOG"
    chmod 600 -- "$DIAGNOSTIC_LOG" 2>/dev/null || true
    export NIRI_BOOTSTRAP_DIAGNOSTIC_LOG="$DIAGNOSTIC_LOG"
  fi
  export NIRI_BOOTSTRAP_DIAGNOSTICS_INITIALIZED=true
  diagnostics_log INFO "verbose diagnostics started operation=$operation"
  printf 'Verbose diagnostics: %s\n' "$DIAGNOSTIC_LOG" >&2
}

diagnostics_log() {
  local level="$1" message="$2" timestamp
  [[ "$VERBOSE" == true && -n "$DIAGNOSTIC_LOG" ]] || return 0
  timestamp="$(date --iso-8601=seconds 2>/dev/null || date)"
  printf '%s [%s] %s\n' "$timestamp" "$level" "$message" | diagnostics_sanitize >>"$DIAGNOSTIC_LOG"
}

diagnostics_set_stage() {
  CURRENT_STAGE="$1"
  diagnostics_log STAGE "$CURRENT_STAGE"
  if [[ "$VERBOSE" == true ]]; then
    printf '[verbose] stage: %s\n' "$CURRENT_STAGE" >&2
  fi
  return 0
}

diagnostics_quote_command() {
  local argument first=true
  for argument in "$@"; do
    [[ "$first" == true ]] || printf ' '
    printf '%q' "$argument"
    first=false
  done
}

diagnostics_run() {
  local rendered status had_errexit=false
  rendered="$(diagnostics_quote_command "$@")"
  diagnostics_log COMMAND "$rendered"
  [[ "$VERBOSE" == true ]] && printf '[verbose] + %s\n' "$rendered" >&2
  if [[ "$VERBOSE" != true || -z "$DIAGNOSTIC_LOG" ]]; then
    "$@"
    return
  fi
  [[ $- == *e* ]] && had_errexit=true
  set +e
  "$@" 2>&1 | diagnostics_sanitize | tee -a "$DIAGNOSTIC_LOG"
  status=${PIPESTATUS[0]}
  [[ "$had_errexit" == true ]] && set -e
  diagnostics_log STATUS "exit=$status command=$rendered"
  return "$status"
}

diagnostics_probe() {
  if [[ "$VERBOSE" == true ]]; then diagnostics_run "$@"; else "$@" >/dev/null 2>&1; fi
}

diagnostics_on_error() {
  local line="$1" status="$2" command="${3:-unknown}" source_file="${4:-unknown}" stack=""
  [[ "$ERROR_REPORTED" == false ]] || return 0
  ERROR_REPORTED=true
  stack="$(printf '%s ' "${FUNCNAME[@]:1}")"
  diagnostics_log ERROR "stage=$CURRENT_STAGE status=$status source=$source_file line=$line command=$command stack=$stack backup=${BACKUP_ID:-not-created}"
  printf 'error: operation failed during "%s" (status %s).\n' "$CURRENT_STAGE" "$status" >&2
  printf 'error: source %s:%s; command: %s\n' "$source_file" "$line" "$command" >&2
  [[ -z "$DIAGNOSTIC_LOG" ]] || printf 'Sanitized diagnostic log: %s\n' "$DIAGNOSTIC_LOG" >&2
  return 0
}

diagnostics_failure_hint() {
  [[ -n "$DIAGNOSTIC_LOG" && -f "$DIAGNOSTIC_LOG" ]] || return 0
  if grep -Eqi 'keyring|signature.*(unknown|invalid|marginal|corrupt)|pgp' "$DIAGNOSTIC_LOG"; then
    printf ' Likely category: package signing or keyring.'
  elif grep -Eqi 'failed retrieving|could not resolve|timed out|network is unreachable|mirror' "$DIAGNOSTIC_LOG"; then
    printf ' Likely category: network or mirror failure.'
  elif grep -Eqi 'conflict(ing)? (files|dependencies|packages)|breaks dependency' "$DIAGNOSTIC_LOG"; then
    printf ' Likely category: package or file conflict.'
  elif grep -Eqi 'no space left|not enough free disk|insufficient.*space' "$DIAGNOSTIC_LOG"; then
    printf ' Likely category: insufficient disk space.'
  fi
}

diagnostics_record_platform() {
  diagnostics_log CONTEXT "distribution=${DISTRO_ID:-unknown} version=${DISTRO_VERSION:-unknown} family=${DISTRO_FAMILY:-unknown} architecture=$(uname -m) shell=$(basename -- "${SHELL:-unknown}")"
}
