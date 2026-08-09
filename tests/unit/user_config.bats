#!/usr/bin/env bats

setup() {
  export PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  export HOME="$BATS_TEST_TMPDIR/home"
  export XDG_CONFIG_HOME="$HOME/.config"
  export XDG_STATE_HOME="$HOME/.local/state"
  mkdir -p "$XDG_CONFIG_HOME/niri/user"
  printf 'custom-user-value\n' >"$XDG_CONFIG_HOME/niri/user/keybinds.kdl"
  source "$PROJECT_ROOT/lib/common.sh"
  source "$PROJECT_ROOT/lib/checks.sh"
  source "$PROJECT_ROOT/lib/backup.sh"
  source "$PROJECT_ROOT/lib/config.sh"
  DRY_RUN=false
  DISTRO_ID=test
  create_backup_set update "unit-test update"
}

@test "managed update never replaces a Niri user file" {
  update_component_config niri
  run cat "$XDG_CONFIG_HOME/niri/user/keybinds.kdl"
  [ "$status" -eq 0 ]
  [ "$output" = "custom-user-value" ]
}

@test "LazyVim component updates the nvim config directory" {
  mkdir -p "$XDG_CONFIG_HOME/nvim/lua/user"
  printf 'custom-lazyvim-value\n' >"$XDG_CONFIG_HOME/nvim/lua/user/keymaps.lua"
  SELECTED_COMPONENTS=(lazyvim)

  update_selected_configs

  [ -f "$XDG_CONFIG_HOME/nvim/init.lua" ]
  run cat "$XDG_CONFIG_HOME/nvim/lua/user/keymaps.lua"
  [ "$status" -eq 0 ]
  [ "$output" = "custom-lazyvim-value" ]
  [ ! -e "$XDG_CONFIG_HOME/lazyvim" ]
}

@test "clean install deploys LazyVim to the nvim config directory" {
  SELECTED_COMPONENTS=(lazyvim)

  deploy_selected_configs

  [ -f "$XDG_CONFIG_HOME/nvim/init.lua" ]
  [ -f "$XDG_CONFIG_HOME/nvim/lua/user/keymaps.lua" ]
  [ ! -e "$XDG_CONFIG_HOME/lazyvim" ]
}

@test "backup metadata includes operation date and description" {
  run grep -E '^(operation|created_at|description) = ' "$BACKUP_DIR/metadata.toml"
  [ "$status" -eq 0 ]
  [[ "$output" == *'operation = "update"'* ]]
  [[ "$output" == *'description = "unit-test update"'* ]]
  run grep -E '^(Operation|Created|Description): ' "$BACKUP_DIR/DESCRIPTION.txt"
  [ "$status" -eq 0 ]
}

@test "update backup includes the protected user layer once" {
  SELECTED_COMPONENTS=(niri)
  backup_selected_config_roots
  backup_selected_config_roots
  saved="$BACKUP_DIR/files/${XDG_CONFIG_HOME#/}/niri/user/keybinds.kdl"
  [ "$(cat "$saved")" = "custom-user-value" ]
  [ "$(awk -F '\t' -v path="$XDG_CONFIG_HOME/niri" '$2 == path { count++ } END { print count + 0 }' "$BACKUP_MANIFEST")" -eq 1 ]
}

@test "update recreates only a missing user template" {
  rm "$XDG_CONFIG_HOME/niri/user/keybinds.kdl"
  SELECTED_COMPONENTS=(niri)
  update_selected_configs
  [ -f "$XDG_CONFIG_HOME/niri/user/keybinds.kdl" ]
}

@test "optional rule toggles are stored in the protected user layer" {
  update_component_config niri
  ensure_user_owned_config niri
  run "$PROJECT_ROOT/scripts/toggle-rule.sh" transparency
  [ "$status" -eq 0 ]
  run grep -Fx 'include "../cfg/hot-rules/transparency.kdl"' "$XDG_CONFIG_HOME/niri/user/hot-rules.kdl"
  [ "$status" -eq 0 ]
  run "$PROJECT_ROOT/scripts/toggle-rule.sh" transparency
  [ "$status" -eq 0 ]
  run grep -Fx '// include "../cfg/hot-rules/transparency.kdl"' "$XDG_CONFIG_HOME/niri/user/hot-rules.kdl"
  [ "$status" -eq 0 ]
}

@test "update removes an unchanged obsolete managed file after backing it up" {
  obsolete="$XDG_CONFIG_HOME/niri/cfg/obsolete.kdl"
  mkdir -p "$(dirname "$obsolete")"
  printf 'obsolete-managed-value\n' >"$obsolete"
  checksum="$(sha256sum "$obsolete" | awk '{print $1}')"
  mkdir -p "$(dirname "$MANIFEST_FILE")"
  printf 'version\t2\npath\t%s\tniri\t%s\n' "$obsolete" "$checksum" >"$MANIFEST_FILE"

  update_component_config niri

  [ ! -e "$obsolete" ]
  [ -f "$BACKUP_DIR/files/${obsolete#/}" ]
}
