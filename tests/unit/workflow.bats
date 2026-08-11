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

@test "dialog Select all button redraws every checkbox as selected" {
  local calls="$BATS_TEST_TMPDIR/dialog-select-all.calls"
  run env UI_TEST_CALLS="$calls" bash -c '
    source "$1/lib/common.sh"
    source "$1/lib/state.sh"
    source "$1/lib/ui.sh"
    dialog() {
      printf "%s\n" "$*" >>"$UI_TEST_CALLS"
      if [[ "$(wc -l <"$UI_TEST_CALLS")" -eq 1 ]]; then
        return 3
      fi
      printf "\"extras\" \"wallpapers\" \"keybind-creator\" \"steam-shortcuts\" \"autologin\""
    }
    UI_BACKEND=dialog
    ui_choose_features ""
  ' _ "$PROJECT_ROOT"

  [ "$status" -eq 0 ]
  [ "$output" = "extras,wallpapers,keybind-creator,steam-shortcuts,autologin" ]
  [ "$(wc -l <"$calls")" -eq 2 ]
  run sed -n '2p' "$calls"
  [[ "$output" == *"extras Desktop integration utilities on"* ]]
  [[ "$output" == *"autologin Automatic Niri login (security confirmation follows) on"* ]]
}

@test "dialog Clear all button redraws every checkbox as unselected" {
  local calls="$BATS_TEST_TMPDIR/dialog-clear-all.calls"
  run env UI_TEST_CALLS="$calls" bash -c '
    source "$1/lib/common.sh"
    source "$1/lib/state.sh"
    source "$1/lib/ui.sh"
    dialog() {
      printf "%s\n" "$*" >>"$UI_TEST_CALLS"
      if [[ "$(wc -l <"$UI_TEST_CALLS")" -eq 1 ]]; then
        return 2
      fi
      return 0
    }
    UI_BACKEND=dialog
    ui_choose_features "extras,wallpapers,keybind-creator,steam-shortcuts,autologin"
  ' _ "$PROJECT_ROOT"

  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ "$(wc -l <"$calls")" -eq 2 ]
  run sed -n '2p' "$calls"
  [[ "$output" == *"extras Desktop integration utilities off"* ]]
  [[ "$output" == *"autologin Automatic Niri login (security confirmation follows) off"* ]]
}

@test "whiptail bulk selection action redraws the checklist" {
  local calls="$BATS_TEST_TMPDIR/whiptail.calls"
  local checklist_count="$BATS_TEST_TMPDIR/whiptail.checklists"
  local menu_count="$BATS_TEST_TMPDIR/whiptail.menus"
  run env UI_TEST_CALLS="$calls" UI_TEST_CHECKLISTS="$checklist_count" UI_TEST_MENUS="$menu_count" bash -c '
    source "$1/lib/common.sh"
    source "$1/lib/state.sh"
    source "$1/lib/ui.sh"
    whiptail() {
      local count=0
      printf "%s\n" "$*" >>"$UI_TEST_CALLS"
      if [[ " $* " == *" --checklist "* ]]; then
        [[ -f "$UI_TEST_CHECKLISTS" ]] && read -r count <"$UI_TEST_CHECKLISTS"
        ((count += 1))
        printf "%s\n" "$count" >"$UI_TEST_CHECKLISTS"
        if ((count == 1)); then
          printf "\"extras\"" >&2
        else
          printf "\"extras\" \"wallpapers\" \"keybind-creator\" \"steam-shortcuts\" \"autologin\"" >&2
        fi
        return 0
      fi
      [[ -f "$UI_TEST_MENUS" ]] && read -r count <"$UI_TEST_MENUS" || count=0
      ((count += 1))
      printf "%s\n" "$count" >"$UI_TEST_MENUS"
      ((count == 1)) && printf select-all >&2 || printf apply >&2
    }
    UI_BACKEND=whiptail
    ui_choose_features ""
  ' _ "$PROJECT_ROOT"

  [ "$status" -eq 0 ]
  [ "$output" = "extras,wallpapers,keybind-creator,steam-shortcuts,autologin" ]
  [ "$(<"$checklist_count")" -eq 2 ]
  run sed -n '3p' "$calls"
  [[ "$output" == *"extras Desktop integration utilities ON"* ]]
  [[ "$output" == *"autologin Automatic Niri login (security confirmation follows) ON"* ]]
}

@test "whiptail clear-all action redraws every checkbox as unselected" {
  local calls="$BATS_TEST_TMPDIR/whiptail-clear.calls"
  local checklist_count="$BATS_TEST_TMPDIR/whiptail-clear.checklists"
  local menu_count="$BATS_TEST_TMPDIR/whiptail-clear.menus"
  run env UI_TEST_CALLS="$calls" UI_TEST_CHECKLISTS="$checklist_count" UI_TEST_MENUS="$menu_count" bash -c '
    source "$1/lib/common.sh"
    source "$1/lib/state.sh"
    source "$1/lib/ui.sh"
    whiptail() {
      local count=0
      printf "%s\n" "$*" >>"$UI_TEST_CALLS"
      if [[ " $* " == *" --checklist "* ]]; then
        [[ -f "$UI_TEST_CHECKLISTS" ]] && read -r count <"$UI_TEST_CHECKLISTS"
        ((count += 1))
        printf "%s\n" "$count" >"$UI_TEST_CHECKLISTS"
        if ((count == 1)); then
          printf "\"extras\" \"wallpapers\" \"keybind-creator\" \"steam-shortcuts\" \"autologin\"" >&2
        fi
        return 0
      fi
      [[ -f "$UI_TEST_MENUS" ]] && read -r count <"$UI_TEST_MENUS" || count=0
      ((count += 1))
      printf "%s\n" "$count" >"$UI_TEST_MENUS"
      ((count == 1)) && printf clear-all >&2 || printf apply >&2
    }
    UI_BACKEND=whiptail
    ui_choose_features "extras,wallpapers,keybind-creator,steam-shortcuts,autologin"
  ' _ "$PROJECT_ROOT"

  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ "$(<"$checklist_count")" -eq 2 ]
  run sed -n '3p' "$calls"
  [[ "$output" == *"extras Desktop integration utilities OFF"* ]]
  [[ "$output" == *"autologin Automatic Niri login (security confirmation follows) OFF"* ]]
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
