#!/usr/bin/env bash
set -Eeuo pipefail

state_root="${XDG_STATE_HOME:-$HOME/.local/state}/niri-bootstrap"
manifest="$state_root/install-manifest.tsv"
[[ -f "$manifest" ]] || { printf 'No installation manifest found. Nothing was removed.\n'; exit 0; }

printf 'This removes only managed files recorded by Niri Bootstrap. User-owned files remain. Continue? [y/N] '
read -r answer
[[ "$answer" =~ ^[Yy]$ ]] || exit 0

while IFS=$'\t' read -r kind value _extra; do
  [[ "$kind" == path ]] || continue
  case "$value" in
    "$HOME"/.config/niri/user/*|"$HOME"/.config/noctalia/90-user.toml|"$HOME"/.config/nvim/lua/user/*|"$HOME"/.config/btop/btop.conf|"$HOME"/.config/btop/btop.user.conf) continue ;;
    "$HOME"/*) [[ -f "$value" || -L "$value" ]] && rm -f -- "$value" ;;
    *) printf 'Skipped unexpected manifest path: %s\n' "$value" >&2 ;;
  esac
done <"$manifest"

printf 'Managed configuration files removed. Packages and user configuration were left installed.\n'
printf 'Use scripts/list-backups.sh and scripts/restore-backup.sh to restore a backup.\n'
