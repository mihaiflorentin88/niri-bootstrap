#!/usr/bin/env bats

setup() {
  export PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  source "$PROJECT_ROOT/lib/common.sh"
  source "$PROJECT_ROOT/lib/config.sh"
  SELECTED_COMPONENTS=(niri noctalia)
  INSTALLED_PACKAGES=()
  ENABLE_AUTOLOGIN=false
}

@test "running Niri and Noctalia receive explicit reload commands" {
  command_exists() { return 0; }
  niri() { echo "niri:$*"; }
  noctalia() { echo "noctalia:$*"; }

  run reload_selected_configuration

  [ "$status" -eq 0 ]
  [[ "$output" == *"Reloaded the active Niri configuration"* ]]
  [[ "$output" == *"Reloaded the active Noctalia configuration"* ]]
  [[ "$output" == *"reboot is not normally required"* ]]
}

@test "package or session reload failures print reboot guidance" {
  command_exists() { return 0; }
  niri() { return 1; }
  noctalia() { return 1; }
  INSTALLED_PACKAGES=(niri)

  run reload_selected_configuration

  [ "$status" -eq 0 ]
  [[ "$output" == *"system reboot might be required"* ]]
}
