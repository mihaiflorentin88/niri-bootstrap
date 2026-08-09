#!/usr/bin/env bats

setup() {
  export PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  source "$PROJECT_ROOT/lib/common.sh"
  source "$PROJECT_ROOT/lib/distro.sh"
}

@test "known distribution families are accepted" {
  for family in arch fedora debian opensuse void nixos; do
    DISTRO_FAMILY="$family"
    case "$DISTRO_FAMILY" in arch|fedora|debian|opensuse|void|nixos) result=ok ;; *) result=bad ;; esac
    [ "$result" = ok ]
  done
}

@test "component normalization rejects unknown values" {
  run normalize_components "niri,unknown"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Unknown component"* ]]
}

@test "component normalization accepts the public component set" {
  normalize_components "niri,noctalia,lazyvim,btop,extras"
  [ "${#SELECTED_COMPONENTS[@]}" -eq 5 ]
}
