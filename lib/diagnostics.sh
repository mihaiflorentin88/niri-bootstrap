#!/usr/bin/env bash

# Always-on, privacy-preserving diagnostics. This file is safe to source before
# the rest of the installer so argument and repository-update failures are also
# recorded. --verbose controls console detail; it never controls log creation.
VERBOSE="${NIRI_BOOTSTRAP_VERBOSE:-false}"
DIAGNOSTIC_LOG="${NIRI_BOOTSTRAP_DIAGNOSTIC_LOG:-}"
CURRENT_STAGE="${CURRENT_STAGE:-startup}"
ERROR_REPORTED="${ERROR_REPORTED:-false}"
DIAGNOSTIC_OPERATION="${DIAGNOSTIC_OPERATION:-run}"
DIAGNOSTIC_STARTED_AT="${DIAGNOSTIC_STARTED_AT:-}"
DIAGNOSTIC_FINISHED=false
DIAGNOSTIC_LOG_RETENTION="${NIRI_BOOTSTRAP_LOG_RETENTION:-20}"

diagnostics_parse_early() {
  local argument
  for argument in "$@"; do
    case "$argument" in -v|--verbose) VERBOSE=true ;; esac
  done
  export NIRI_BOOTSTRAP_VERBOSE="$VERBOSE"
  return 0
}

diagnostics_sanitize() {
  local home_pattern user_pattern host_pattern escape
  home_pattern="$(printf '%s' "${HOME:-}" | sed 's/[][\\.^$*+?{}|()/]/\\&/g')"
  user_pattern="$(printf '%s' "${USER:-}" | sed 's/[][\\.^$*+?{}|()/]/\\&/g')"
  host_pattern="$(printf '%s' "${HOSTNAME:-}" | sed 's/[][\\.^$*+?{}|()/]/\\&/g')"
  escape="$(printf '\033')"
  sed -E \
    -e "s/${escape}\\[[0-?]*[ -\\/]*[@-~]//g" \
    -e "s/${escape}\\][^${escape}]*((${escape}\\\\)|$(printf '\007'))//g" \
    -e "${home_pattern:+s|$home_pattern|<HOME>|g}" \
    -e "${user_pattern:+s#(^|[^[:alnum:]_.-])$user_pattern([^[:alnum:]_.-]|$)#\\1<USER>\\2#g}" \
    -e "${host_pattern:+s#(^|[^[:alnum:]_.-])$host_pattern([^[:alnum:]_.-]|$)#\\1<HOST>\\2#g}" \
    -e 's#/(home|Users)/[^/[:space:]]+#<HOME>#g' \
    -e 's#(https?://)[^/@[:space:]]+:[^/@[:space:]]+@#\1<REDACTED>@#g' \
    -e 's/([Aa]uthorization: *(Bearer|Basic) +)[^[:space:]]+/\1<REDACTED>/g' \
    -e 's/((proxy-)?authorization|cookie|set-cookie)([[:space:]]*:[[:space:]]*)[^[:space:]]+/\1\3<REDACTED>/Ig' \
    -e 's/((api[_-]?key|access[_-]?token|refresh[_-]?token|client[_-]?secret|password|passwd|secret)[[:space:]]*[:=][[:space:]]*)[^&[:space:]]+/\1<REDACTED>/Ig' \
    -e 's/((--?(password|passwd|token|secret|api[_-]?key))([=[:space:]]+))[^[:space:]]+/\1<REDACTED>/Ig' \
    -e 's/([?&](token|access_token|refresh_token|api_key|password|secret)=)[^&[:space:]]+/\1<REDACTED>/Ig' \
    -e 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<IP>/g' \
    -e 's/([[:xdigit:]]{0,4}:){2,7}[[:xdigit:]]{0,4}/<IPV6>/g' \
    -e 's/([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}/<MAC>/g' \
    -e 's/[[:alnum:]._%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}/<EMAIL>/g' \
    | LC_ALL=C tr -d '\000-\010\013\014\016-\037\177'
}

diagnostics_secure_log_dir() {
  local directory="$1"
  [[ -n "$directory" && "$directory" != / && ! -L "$directory" ]] || return 1
  mkdir -p -- "$directory" 2>/dev/null || return 1
  [[ -d "$directory" && ! -L "$directory" && -O "$directory" ]] || return 1
  chmod 700 -- "$directory" 2>/dev/null || return 1
  printf '%s\n' "$directory"
}

diagnostics_prune_logs() {
  local directory="$1" count=0 entry path
  [[ "$DIAGNOSTIC_LOG_RETENTION" =~ ^[0-9]+$ ]] || DIAGNOSTIC_LOG_RETENTION=20
  ((DIAGNOSTIC_LOG_RETENTION >= 1)) || DIAGNOSTIC_LOG_RETENTION=20
  while IFS= read -r entry; do
    path="${entry#* }"
    ((count += 1))
    if ((count > DIAGNOSTIC_LOG_RETENTION)) && [[ "$path" == "$directory/"*.log && -f "$path" && ! -L "$path" ]]; then
      rm -f -- "$path"
    fi
  done < <(find "$directory" -maxdepth 1 -type f -name '*.log' -printf '%T@ %p\n' 2>/dev/null | sort -nr)
}

diagnostics_quote_command() {
  local argument first=true
  for argument in "$@"; do
    [[ "$first" == true ]] || printf ' '
    printf '%q' "$argument"
    first=false
  done
}

diagnostics_log() {
  local level="${1:-INFO}" message="${2:-}" timestamp
  [[ -n "$DIAGNOSTIC_LOG" && -f "$DIAGNOSTIC_LOG" ]] || return 0
  timestamp="$(date --iso-8601=seconds 2>/dev/null || date)"
  printf '%s [%s] %s\n' "$timestamp" "$level" "$message" | diagnostics_sanitize >>"$DIAGNOSTIC_LOG"
}

diagnostics_init() {
  local operation="${1:-run}" state_root fallback_root log_dir created_at rendered
  shift || true
  DIAGNOSTIC_OPERATION="$operation"
  DIAGNOSTIC_STARTED_AT="${DIAGNOSTIC_STARTED_AT:-$(date +%s)}"
  umask 077

  if [[ -n "$DIAGNOSTIC_LOG" && -f "$DIAGNOSTIC_LOG" && -O "$DIAGNOSTIC_LOG" && ! -L "$DIAGNOSTIC_LOG" \
    && -d "$(dirname -- "$DIAGNOSTIC_LOG")" && -O "$(dirname -- "$DIAGNOSTIC_LOG")" && ! -L "$(dirname -- "$DIAGNOSTIC_LOG")" ]]; then
    chmod 700 -- "$(dirname -- "$DIAGNOSTIC_LOG")" 2>/dev/null || true
    chmod 600 -- "$DIAGNOSTIC_LOG" 2>/dev/null || true
  else
    DIAGNOSTIC_LOG=""
    state_root="${XDG_STATE_HOME:-${HOME:-}/.local/state}/niri-bootstrap/logs"
    fallback_root="${TMPDIR:-/tmp}/niri-bootstrap-${UID:-$(id -u)}/logs"
    log_dir="$(diagnostics_secure_log_dir "$state_root" 2>/dev/null || true)"
    [[ -n "$log_dir" ]] || log_dir="$(diagnostics_secure_log_dir "$fallback_root" 2>/dev/null || true)"
    if [[ -z "$log_dir" ]]; then
      printf 'error: cannot create a private diagnostic log in the XDG state directory or temporary fallback. No changes were made.\n' >&2
      return 1
    fi
    created_at="$(date -u +%Y%m%dT%H%M%SZ)"
    DIAGNOSTIC_LOG="$log_dir/${created_at}-${operation}-$$-${RANDOM}.log"
    (set -o noclobber; : >"$DIAGNOSTIC_LOG") 2>/dev/null || {
      printf 'error: cannot create private diagnostic log: %s\n' "$DIAGNOSTIC_LOG" >&2
      return 1
    }
    chmod 600 -- "$DIAGNOSTIC_LOG" || return 1
    diagnostics_prune_logs "$log_dir"
    printf 'Diagnostic log: %s\n' "$DIAGNOSTIC_LOG" >&2
  fi

  export NIRI_BOOTSTRAP_DIAGNOSTIC_LOG="$DIAGNOSTIC_LOG"
  export NIRI_BOOTSTRAP_DIAGNOSTICS_INITIALIZED=true
  rendered="$(diagnostics_quote_command "$operation" "$@")"
  diagnostics_log SESSION "operation=$operation pid=$$ verbose=$VERBOSE cwd=$PWD invocation=$rendered bash=${BASH_VERSION:-unknown} tty_stdin=$([[ -t 0 ]] && printf true || printf false) tty_stdout=$([[ -t 1 ]] && printf true || printf false)"
  trap 'diagnostics_exit_handler "$?"' EXIT
}

diagnostics_finish() {
  local status="${1:-0}" result="${2:-complete}" finished_at duration backup
  [[ "$DIAGNOSTIC_FINISHED" == false ]] || return 0
  DIAGNOSTIC_FINISHED=true
  finished_at="$(date +%s)"
  duration=$((finished_at - ${DIAGNOSTIC_STARTED_AT:-finished_at}))
  backup="${BACKUP_ID:-not-created}"
  diagnostics_log RESULT "operation=$DIAGNOSTIC_OPERATION status=$status result=$result stage=$CURRENT_STAGE duration_seconds=$duration backup=$backup"
}

diagnostics_exit_handler() {
  local status="${1:-0}"
  diagnostics_finish "$status" "$([[ "$status" -eq 0 ]] && printf success || printf failure)"
  return "$status"
}

diagnostics_set_stage() {
  CURRENT_STAGE="$1"
  diagnostics_log STAGE "$CURRENT_STAGE"
  if [[ "$VERBOSE" == true ]]; then printf '[verbose] stage: %s\n' "$CURRENT_STAGE" >&2; fi
  return 0
}

diagnostics_run() {
  local rendered status started finished had_errexit=false
  rendered="$(diagnostics_quote_command "$@")"
  started="$(date +%s)"
  diagnostics_log COMMAND "start stage=$CURRENT_STAGE command=$rendered"
  [[ "$VERBOSE" == true ]] && printf '[verbose] + %s\n' "$rendered" >&2
  [[ $- == *e* ]] && had_errexit=true
  set +e
  "$@" 2>&1 | diagnostics_sanitize | tee -a "$DIAGNOSTIC_LOG"
  status=${PIPESTATUS[0]}
  [[ "$had_errexit" == true ]] && set -e
  finished="$(date +%s)"
  diagnostics_log STATUS "exit=$status duration_seconds=$((finished - started)) command=$rendered"
  return "$status"
}

diagnostics_probe() {
  local rendered status started finished had_errexit=false
  rendered="$(diagnostics_quote_command "$@")"
  started="$(date +%s)"
  diagnostics_log PROBE "start stage=$CURRENT_STAGE command=$rendered"
  [[ "$VERBOSE" == true ]] && printf '[verbose] probe: %s\n' "$rendered" >&2
  [[ $- == *e* ]] && had_errexit=true
  set +e
  if [[ "$VERBOSE" == true ]]; then
    "$@" 2>&1 | diagnostics_sanitize | tee -a "$DIAGNOSTIC_LOG"
  else
    "$@" 2>&1 | diagnostics_sanitize >>"$DIAGNOSTIC_LOG"
  fi
  status=${PIPESTATUS[0]}
  [[ "$had_errexit" == true ]] && set -e
  finished="$(date +%s)"
  diagnostics_log STATUS "probe_exit=$status duration_seconds=$((finished - started)) command=$rendered"
  return "$status"
}

diagnostics_exec() {
  local rendered
  rendered="$(diagnostics_quote_command "$@")"
  diagnostics_log HANDOFF "stage=$CURRENT_STAGE command=$rendered"
  diagnostics_finish 0 handoff
  [[ "$VERBOSE" == true ]] && printf '[verbose] exec: %s\n' "$rendered" >&2
  exec "$@" > >(tee >(diagnostics_sanitize >>"$DIAGNOSTIC_LOG")) 2> >(tee >(diagnostics_sanitize >>"$DIAGNOSTIC_LOG") >&2)
}

diagnostics_record_options() {
  diagnostics_log OPTIONS "$*"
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
  diagnostics_log CONTEXT "distribution=${DISTRO_ID:-unknown} version=${DISTRO_VERSION:-unknown} family=${DISTRO_FAMILY:-unknown} architecture=$(uname -m) kernel=$(uname -r) shell=$(basename -- "${SHELL:-unknown}")"
  if command -v git >/dev/null 2>&1 && [[ -n "${PROJECT_ROOT:-}" && -d "$PROJECT_ROOT/.git" ]]; then
    diagnostics_log CONTEXT "repository_commit=$(git -C "$PROJECT_ROOT" rev-parse --short HEAD 2>/dev/null || printf unknown) repository_dirty=$([[ -n "$(git -C "$PROJECT_ROOT" status --porcelain 2>/dev/null)" ]] && printf true || printf false)"
  fi
}
