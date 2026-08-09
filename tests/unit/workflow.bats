#!/usr/bin/env bats

setup() {
  export PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  export HOME="$BATS_TEST_TMPDIR/home"
  export XDG_CONFIG_HOME="$HOME/.config"
  export XDG_STATE_HOME="$HOME/.local/state"
  mkdir -p "$XDG_CONFIG_HOME" "$XDG_STATE_HOME/niri-bootstrap"
  source "$PROJECT_ROOT/lib/common.sh"
  source "$PROJECT_ROOT/lib/state.sh"
  source "$PROJECT_ROOT/lib/checks.sh"
  source "$PROJECT_ROOT/lib/ui.sh"
  source "$PROJECT_ROOT/lib/backup.sh"
  source "$PROJECT_ROOT/lib/features.sh"
  UI_BACKEND=plain
  DRY_RUN=false
  DISTRO_ID=test
}

@test "legacy manifest infers installed components" {
  printf 'version\t1\npath\t%s\npath\t%s\n' \
    "$XDG_CONFIG_HOME/niri/config.kdl" "$XDG_CONFIG_HOME/nvim/init.lua" >"$MANIFEST_FILE"
  load_install_state
  array_contains niri "${INSTALLED_COMPONENTS[@]}"
  array_contains lazyvim "${INSTALLED_COMPONENTS[@]}"
  ! array_contains noctalia "${INSTALLED_COMPONENTS[@]}"
}

@test "feature checklist supports select all" {
  run bash -c 'source "$1/lib/common.sh"; source "$1/lib/state.sh"; source "$1/lib/ui.sh"; UI_BACKEND=plain; ui_choose_features "" 2>/dev/null' _ "$PROJECT_ROOT" <<<"all"
  [ "$status" -eq 0 ]
  [ "$output" = "extras,wallpapers,keybind-creator,steam-shortcuts,autologin" ]
}

@test "feature checklist supports clear all" {
  run bash -c 'source "$1/lib/common.sh"; source "$1/lib/state.sh"; source "$1/lib/ui.sh"; UI_BACKEND=plain; ui_choose_features "extras" 2>/dev/null' _ "$PROJECT_ROOT" <<<"none"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "keybind creator selects its required components and plugin" {
  SELECTED_COMPONENTS=(btop)
  SELECTED_FEATURES=(keybind-creator)
  SELECTED_PLUGINS=()
  resolve_selection_dependencies
  array_contains niri "${SELECTED_COMPONENTS[@]}"
  array_contains noctalia "${SELECTED_COMPONENTS[@]}"
  array_contains blackbartblues/keymap "${SELECTED_PLUGINS[@]}"
}

@test "existing optional features do not reselect a skipped update component" {
  INSTALLED_COMPONENTS=(niri noctalia btop)
  ENABLED_FEATURES=(keybind-creator)
  ENABLED_PLUGINS=(blackbartblues/keymap)
  SELECTED_COMPONENTS=(btop)
  SELECTED_FEATURES=(keybind-creator)
  SELECTED_PLUGINS=(blackbartblues/keymap)

  resolve_selection_dependencies update

  [ "${SELECTED_COMPONENTS[*]}" = "btop" ]
}

@test "update always reconciles missing selected-component packages" {
  run bash -c 'rg -q "^install_selected_packages$" scripts/update.sh'
  [ "$status" -eq 0 ]
}

@test "plugin layout contains only selected optional widgets" {
  SELECTED_COMPONENTS=(noctalia)
  SELECTED_PLUGINS=(blackbartblues/keymap)
  create_backup_set customize "plugin selection test"

  write_selected_plugin_config

  run grep -F 'type = "blackbartblues/keymap:widget"' "$XDG_CONFIG_HOME/noctalia/45-plugin-layout.toml"
  [ "$status" -eq 0 ]
  run grep -F 'gamer-mode' "$XDG_CONFIG_HOME/noctalia/45-plugin-layout.toml"
  [ "$status" -ne 0 ]
}
