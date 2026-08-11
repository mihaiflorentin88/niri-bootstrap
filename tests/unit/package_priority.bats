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
  offer_cachyos_repositories() { echo cachyos-checked; return 1; }
  ui_confirm() { return 0; }
  install_noctalia_source() { echo official-source; }
  install_noctalia_arch_aur() { echo unexpected-aur; }

  run install_noctalia_arch

  [ "$status" -eq 0 ]
  [[ "$output" == *"official-source"* ]]
  [[ "$output" == *"cachyos-checked"* ]]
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

@test "missing Arch package is retried after approved CachyOS repository setup" {
  local repo_added=false
  package_installed() { return 1; }
  refresh_package_metadata() { echo metadata-refresh; }
  package_available() { [[ "$repo_added" == true ]]; }
  offer_cachyos_repositories() { repo_added=true; echo cachyos-added; }
  run_root() { echo "pacman-transaction:$*"; }

  run install_packages noctalia

  [ "$status" -eq 0 ]
  [[ "$output" == *"cachyos-added"* ]]
  [[ "$output" == *"pacman-transaction:pacman -Syu --needed --noconfirm noctalia"* ]]
}

@test "existing CachyOS repositories are never added twice" {
  pacman-conf() { [[ "$1" == --repo-list ]] && printf 'core\nextra\ncachyos-v3\ncachyos\n'; }
  command_exists() { command -v "$1" >/dev/null 2>&1; }
  run_cmd() { echo unexpected-download; }

  run install_cachyos_repositories

  [ "$status" -eq 0 ]
  [[ "$output" == *"already configured"* ]]
  [[ "$output" != *"unexpected-download"* ]]
}
