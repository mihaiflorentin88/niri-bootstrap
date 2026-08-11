#!/usr/bin/env bats

setup() {
  export PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  export HOME="$BATS_TEST_TMPDIR/ho""me/private-person"
  export XDG_STATE_HOME="$HOME/state"
  export USER=private-person
  export HOSTNAME=private-laptop
  export NIRI_BOOTSTRAP_VERBOSE=true
  unset NIRI_BOOTSTRAP_DIAGNOSTIC_LOG
  mkdir -p "$HOME"
  source "$PROJECT_ROOT/lib/diagnostics.sh"
}

@test "verbose diagnostics create a private sanitized log" {
  local fake_ip fake_mac fake_email secret_label secret_value sensitive_pattern
  fake_ip="$(printf '192.%s.%s.%s' 168 10 42)"
  fake_mac="$(printf 'aa:%s:%s:%s:%s:%s' bb cc dd ee ff)"
  fake_email="$(printf 'person%s%s' @ example.com)"
  secret_label="$(printf 'api_%s' key)"
  secret_value="$(printf 'secret-%s' value)"
  sensitive_pattern="private-person|private-laptop|${fake_ip//./\\.}|$fake_mac|${fake_email//./\\.}|$secret_value"
  diagnostics_init test
  diagnostics_set_stage package-test
  diagnostics_run printf '%s\n' \
    "home=$HOME user=$USER host=$HOSTNAME ip=$fake_ip mac=$fake_mac email=$fake_email $secret_label=$secret_value"

  [ -f "$DIAGNOSTIC_LOG" ]
  [ "$(stat -c '%a' "$DIAGNOSTIC_LOG")" = 600 ]
  run grep -E "$sensitive_pattern" "$DIAGNOSTIC_LOG"
  [ "$status" -ne 0 ]
  run grep -F '[STAGE]' "$DIAGNOSTIC_LOG"
  [ "$status" -eq 0 ]
  run grep -F '<REDACTED>' "$DIAGNOSTIC_LOG"
  [ "$status" -eq 0 ]
}

@test "failure context records stage source line and command" {
  diagnostics_init test
  diagnostics_set_stage repository-test
  diagnostics_on_error 27 9 'git pull --ff-only' install.sh

  run grep -F 'stage=repository-test status=9 source=install.sh line=27 command=git pull --ff-only' "$DIAGNOSTIC_LOG"
  [ "$status" -eq 0 ]
}

@test "verbose flags are accepted by public commands" {
  run bash -c 'for file in install.sh scripts/update.sh customize.sh uninstall.sh verify.sh scripts/restore-backup.sh; do grep -Eq -- "-v\\|--verbose|--verbose" "$file" || exit 1; done' bash
  [ "$status" -eq 0 ]
}

@test "quiet root entrypoints reach their help output under errexit" {
  local invocation
  export NIRI_BOOTSTRAP_VERBOSE=false
  unset NIRI_BOOTSTRAP_DIAGNOSTIC_LOG NIRI_BOOTSTRAP_DIAGNOSTICS_INITIALIZED
  for invocation in \
    './install.sh --no-self-update --help' \
    './update.sh --no-self-update --help' \
    './customize.sh --no-self-update --help' \
    './uninstall.sh --help' \
    './verify.sh --help'; do
    run bash -c "cd '$PROJECT_ROOT' && $invocation"
    [ "$status" -eq 0 ]
    [[ -n "$output" ]]
  done
}

@test "verbose root entrypoints initialize diagnostics and reach help" {
  local invocation
  for invocation in \
    './install.sh --verbose --no-self-update --help' \
    './update.sh -v --no-self-update --help' \
    './customize.sh --verbose --no-self-update --help' \
    './uninstall.sh -v --help' \
    './verify.sh --verbose --help'; do
    run bash -c "cd '$PROJECT_ROOT' && $invocation"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Verbose diagnostics:"* ]]
    [[ "$output" == *"Usage:"* ]]
  done
}
