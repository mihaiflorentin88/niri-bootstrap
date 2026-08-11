#!/usr/bin/env bats

setup() {
  export PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  source "$PROJECT_ROOT/lib/common.sh"
  source "$PROJECT_ROOT/lib/packages.sh"
  DRY_RUN=false
  NON_INTERACTIVE=false
  ASSUME_YES=false
}

@test "interactive optional service failure can continue" {
  systemctl() {
    case "$1" in
      list-unit-files) printf 'bluetooth.service disabled\n' ;;
      is-enabled|is-active) return 1 ;;
    esac
  }
  run_root() { return 1; }
  ui_confirm() { return 0; }

  run enable_optional_service bluetooth.service

  [ "$status" -eq 0 ]
  [[ "$output" == *"Could not enable or start optional service"* ]]
}

@test "noninteractive optional service failure stops" {
  NON_INTERACTIVE=true
  systemctl() {
    case "$1" in
      list-unit-files) printf 'bluetooth.service disabled\n' ;;
      is-enabled|is-active) return 1 ;;
    esac
  }
  run_root() { return 1; }

  run enable_optional_service bluetooth.service

  [ "$status" -ne 0 ]
  [[ "$output" == *"Noninteractive mode stops"* ]]
}

@test "already active service is never changed" {
  systemctl() {
    case "$1" in
      list-unit-files) printf 'bluetooth.service enabled\n' ;;
      is-enabled|is-active) return 0 ;;
    esac
  }
  run_root() { echo unexpected-change; }

  run enable_optional_service bluetooth.service

  [ "$status" -eq 0 ]
  [[ "$output" == *"already enabled and active"* ]]
  [[ "$output" != *"unexpected-change"* ]]
}
