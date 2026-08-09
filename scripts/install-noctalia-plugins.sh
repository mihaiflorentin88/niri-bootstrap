#!/usr/bin/env bash
set -Eeuo pipefail

DEFER=false
[[ "${1:-}" == --defer ]] && DEFER=true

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
if (($#)) && [[ "${1:-}" != --defer ]]; then plugins=("$@"); else plugins=("${default_plugins[@]}"); fi

if ! command -v noctalia >/dev/null 2>&1; then
  printf 'Noctalia v5 is not installed. Install it before enabling plugins.\n' >&2
  exit 1
fi

if ! noctalia msg plugins list >/dev/null 2>&1; then
  if [[ "$DEFER" == true ]]; then
    printf 'Plugin intent is already declared in ~/.config/noctalia/40-plugins.toml. Noctalia will fetch it at first start.\n'
    exit 0
  fi
  printf 'Noctalia is not running. Start it, then rerun this command.\n' >&2
  exit 1
fi

noctalia msg plugins update official || true
noctalia msg plugins update community || true
for plugin in "${plugins[@]}"; do
  if noctalia msg plugins enable "$plugin"; then
    printf 'Enabled %s\n' "$plugin"
  else
    printf 'Could not enable %s (missing dependency or incompatible API).\n' "$plugin" >&2
  fi
done
