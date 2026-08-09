#!/usr/bin/env bats

setup() {
  export PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  source "$PROJECT_ROOT/scripts/lib/self-update.sh"
  unset NIRI_BOOTSTRAP_SELF_UPDATED NIRI_BOOTSTRAP_SKIP_SELF_UPDATE
}

@test "self-update checks upstream and pulls with fast-forward only" {
  git() {
    case "$3" in
      rev-parse)
        if [[ "$4" == HEAD ]]; then echo same-head; else return 0; fi
        ;;
      pull) echo "pull:$4" ;;
    esac
  }

  run self_update_checkout /checkout /checkout/install.sh

  [ "$status" -eq 0 ]
  [[ "$output" == *"pull:--ff-only"* ]]
}

@test "dry-run reports pull without changing the checkout" {
  git() {
    case "$3" in
      rev-parse) return 0 ;;
      pull) echo unexpected-pull ;;
    esac
  }

  run self_update_checkout /checkout /checkout/install.sh --dry-run

  [ "$status" -eq 0 ]
  [[ "$output" == *"[dry-run] git -C /checkout pull --ff-only"* ]]
  [[ "$output" != *"unexpected-pull"* ]]
}

@test "explicit opt-out performs no git operation" {
  git() { echo unexpected-git-call; }

  run self_update_checkout /checkout /checkout/install.sh --no-self-update

  [ "$status" -eq 0 ]
  [[ "$output" == *"skipped by request"* ]]
  [[ "$output" != *"unexpected-git-call"* ]]
}
