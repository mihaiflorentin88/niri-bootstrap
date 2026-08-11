#!/usr/bin/env bash

# Pull a fast-forward update and restart the requested entrypoint before any
# installer modules are loaded. Local work is never stashed, reset, or merged.
self_update_checkout() {
  local checkout="$1" entrypoint="$2"
  shift 2
  local argument before after
  local dry_run=false skip=false

  [[ "${NIRI_BOOTSTRAP_SELF_UPDATED:-false}" == true ]] && return 0
  diagnostics_set_stage repository-update 2>/dev/null || true
  [[ "${NIRI_BOOTSTRAP_SKIP_SELF_UPDATE:-false}" == true ]] && skip=true
  for argument in "$@"; do
    case "$argument" in
      --dry-run) dry_run=true ;;
      --no-self-update) skip=true ;;
    esac
  done

  if [[ "$skip" == true ]]; then
    printf 'Repository self-update skipped by request.\n'
    export NIRI_BOOTSTRAP_SELF_UPDATED=true
    return 0
  fi
  if ! command -v git >/dev/null 2>&1; then
    printf 'warning: git is unavailable; repository self-update was skipped.\n' >&2
    export NIRI_BOOTSTRAP_SELF_UPDATED=true
    return 0
  fi
  if ! git -C "$checkout" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    printf 'warning: not a Git checkout; repository self-update was skipped.\n' >&2
    export NIRI_BOOTSTRAP_SELF_UPDATED=true
    return 0
  fi
  if ! git -C "$checkout" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' >/dev/null 2>&1; then
    printf 'warning: the current branch has no upstream; repository self-update was skipped.\n' >&2
    export NIRI_BOOTSTRAP_SELF_UPDATED=true
    return 0
  fi
  if [[ "$dry_run" == true ]]; then
    printf '[dry-run] git -C %q pull --ff-only\n' "$checkout"
    export NIRI_BOOTSTRAP_SELF_UPDATED=true
    return 0
  fi

  before="$(git -C "$checkout" rev-parse HEAD)"
  printf 'Checking the repository for updates...\n'
  diagnostics_log COMMAND "git -C $checkout pull --ff-only" 2>/dev/null || true
  if declare -F diagnostics_run >/dev/null; then
    diagnostics_run git -C "$checkout" pull --ff-only || {
      printf 'error: repository update failed; resolve the Git or network error, or rerun with --no-self-update.\n' >&2
      return 1
    }
  elif ! git -C "$checkout" pull --ff-only; then
    printf 'error: repository update failed; resolve the Git or network error, or rerun with --no-self-update.\n' >&2
    return 1
  fi
  after="$(git -C "$checkout" rev-parse HEAD)"
  export NIRI_BOOTSTRAP_SELF_UPDATED=true
  if [[ "$before" != "$after" ]]; then
    printf 'Repository updated; restarting with the new version.\n'
    diagnostics_log HANDOFF "repository updated from=$before to=$after entrypoint=$entrypoint"
    diagnostics_finish 0 repository-restart
    exec "$entrypoint" "$@"
  fi
}
