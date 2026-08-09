#!/usr/bin/env bats

setup() {
  export PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  keybinds="$PROJECT_ROOT/config/niri/cfg/keybinds.kdl"
}

@test "portable current-setup keybind groups are present" {
  for binding in \
    Mod+Shift+Slash Mod+Ctrl+Shift+Slash Mod+Alt+T Mod+Alt+C \
    Mod+Home Mod+Ctrl+Home Mod+Shift+H Mod+Shift+Ctrl+H \
    Mod+Shift+Ctrl+Alt+Left Mod+WheelScrollLeft Ctrl+Alt+Delete; do
    run grep -F "$binding " "$keybinds"
    [ "$status" -eq 0 ]
  done
}

@test "searchable menu and managed helper scripts are shipped" {
  [ -f "$PROJECT_ROOT/config/niri/cfg/keybinds.html" ]
  [ -x "$PROJECT_ROOT/config/niri/cfg/show-keybinds.sh" ]
  [ -x "$PROJECT_ROOT/config/niri/cfg/toggle-rule.sh" ]
  run grep -F 'type="search"' "$PROJECT_ROOT/config/niri/cfg/keybinds.html"
  [ "$status" -eq 0 ]
}
