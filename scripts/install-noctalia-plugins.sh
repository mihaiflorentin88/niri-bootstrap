#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
source "$PROJECT_ROOT/lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init noctalia-plugins "$@"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR

DEFER=false
plugins=()

default_plugins=(
  nomadcxx/gamer-mode
  blackbartblues/keymap
  nightwatch75/todo
  alexander/mimir
  dotnetrob/cat
  noctalia/bongocat
  8bury/mini-docker
  noctalia/notes
  salemsayed/codexbar-meter
)
while (($#)); do
  case "$1" in
    --defer) DEFER=true ;;
    -v|--verbose) VERBOSE=true ;;
    -h|--help) printf 'Usage: scripts/install-noctalia-plugins.sh [--defer] [--verbose] [PLUGIN ...]\n'; exit 0 ;;
    -*) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    *) plugins+=("$1") ;;
  esac
  shift
done
((${#plugins[@]})) || plugins=("${default_plugins[@]}")
diagnostics_record_options "defer=$DEFER plugins=$(IFS=,; printf '%s' "${plugins[*]}")"

if ! command -v noctalia >/dev/null 2>&1; then
  printf 'Noctalia v5 is not installed. Install it before enabling plugins.\n' >&2
  exit 1
fi

if ! diagnostics_probe noctalia msg plugins list; then
  if [[ "$DEFER" == true ]]; then
    printf 'Plugin intent is already declared in ~/.config/noctalia/40-plugins.toml. Noctalia will fetch it at first start.\n'
    exit 0
  fi
  printf 'Noctalia is not running. Start it, then rerun this command.\n' >&2
  exit 1
fi

diagnostics_run noctalia msg plugins update official || true
diagnostics_run noctalia msg plugins update community || true
for plugin in "${plugins[@]}"; do
  if diagnostics_run noctalia msg plugins enable "$plugin"; then
    printf 'Enabled %s\n' "$plugin"
  else
    printf 'Could not enable %s (missing dependency or incompatible API).\n' "$plugin" >&2
  fi
done
