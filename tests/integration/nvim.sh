#!/usr/bin/env bash
set -Eeuo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
test_home="$(mktemp -d)"
trap 'rm -rf -- "$test_home"' EXIT

mkdir -p "$test_home/.config"
cp -a "$root/config/nvim" "$test_home/.config/nvim"
sync_log="$test_home/lazy-sync.log"

if ! HOME="$test_home" XDG_CONFIG_HOME="$test_home/.config" \
  timeout 300 nvim --headless "+Lazy! sync" +qa >"$sync_log" 2>&1; then
  tail -n 200 "$sync_log" >&2
  exit 1
fi

# Start once more from the fully resolved plugin tree. This catches errors that
# can be hidden by lazy.nvim's first-install synchronization screen.
HOME="$test_home" XDG_CONFIG_HOME="$test_home/.config" \
  timeout 60 nvim --headless "+lua vim.defer_fn(function() vim.cmd('qa') end, 5000)"
