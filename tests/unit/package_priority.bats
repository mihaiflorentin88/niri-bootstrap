#!/usr/bin/env bats

setup() {
  export PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  source "$PROJECT_ROOT/lib/common.sh"
  source "$PROJECT_ROOT/lib/packages.sh"
  DISTRO_FAMILY=arch
  DRY_RUN=false
  NIRI_BOOTSTRAP_UPGRADE=false
  PACKAGE_METADATA_REFRESHED=false
  INSTALLED_PACKAGES=()
}

@test "installed packages cause no package manager transaction" {
  package_installed() { return 0; }
  refresh_package_metadata() { echo unexpected-refresh; }
  run_root() { echo unexpected-transaction; }

  run install_packages niri noctalia

  [ "$status" -eq 0 ]
  [[ "$output" == *"Already installed; skipping: niri"* ]]
  [[ "$output" != *"unexpected-"* ]]
}

@test "configured pacman repository wins over source and AUR" {
  package_available() { [[ "$1" == noctalia ]]; }
  install_packages() { echo "native:$*"; }
  install_noctalia_source() { echo unexpected-source; }
  install_noctalia_arch_aur() { echo unexpected-aur; }

  run install_noctalia_arch

  [ "$status" -eq 0 ]
  [[ "$output" == *"native:noctalia"* ]]
  [[ "$output" != *"unexpected-"* ]]
}

@test "official source is attempted before AUR" {
  package_available() { return 1; }
  ui_confirm() { return 0; }
  install_noctalia_source() { echo official-source; }
  install_noctalia_arch_aur() { echo unexpected-aur; }

  run install_noctalia_arch

  [ "$status" -eq 0 ]
  [[ "$output" == *"official-source"* ]]
  [[ "$output" != *"unexpected-aur"* ]]
}

@test "an installed AUR fallback package is never reinstalled" {
  package_installed() { [[ "$1" == noctalia-git ]]; }
  command_exists() { return 0; }
  run_cmd() { echo unexpected-transaction; }

  run install_noctalia_arch_aur

  [ "$status" -eq 0 ]
  [[ "$output" == *"Already installed; skipping AUR package transaction"* ]]
  [[ "$output" != *"unexpected-transaction"* ]]
}
