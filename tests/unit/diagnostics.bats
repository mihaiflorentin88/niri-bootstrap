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

@test "always-on diagnostics create a private sanitized log" {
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
  [ "$(stat -c '%a' "$(dirname "$DIAGNOSTIC_LOG")")" = 700 ]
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
  run bash -c 'for file in install.sh update.sh scripts/update.sh customize.sh uninstall.sh verify.sh scripts/restore-backup.sh scripts/list-backups.sh scripts/audit-privacy.sh scripts/install-noctalia-plugins.sh scripts/install-niri-source.sh scripts/install-noctalia-source.sh; do grep -Eq -- "diagnostics_parse_early|-v\\|--verbose|--verbose" "$file" || exit 1; done' bash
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
    [[ "$output" == *"Diagnostic log:"* ]]
    [[ "$output" == *"Usage:"* ]]
  done
}

@test "verbose root entrypoints stream diagnostics and reach help" {
  local invocation
  for invocation in \
    './install.sh --verbose --no-self-update --help' \
    './update.sh -v --no-self-update --help' \
    './customize.sh --verbose --no-self-update --help' \
    './uninstall.sh -v --help' \
    './verify.sh --verbose --help'; do
    run bash -c "cd '$PROJECT_ROOT' && $invocation"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Diagnostic log:"* ]]
    [[ "$output" == *"Usage:"* ]]
  done
}

@test "quiet probes are captured in the log but not printed" {
  export NIRI_BOOTSTRAP_VERBOSE=false
  VERBOSE=false
  diagnostics_init quiet-probe
  run diagnostics_probe printf 'probe-only-output\n'
  [ "$status" -eq 0 ]
  [[ "$output" != *"probe-only-output"* ]]
  run grep -F 'probe-only-output' "$DIAGNOSTIC_LOG"
  [ "$status" -eq 0 ]
}

@test "diagnostic retention keeps the newest twenty logs" {
  local log_dir="$XDG_STATE_HOME/niri-bootstrap/logs" item
  mkdir -p "$log_dir"
  for item in $(seq -w 1 25); do printf 'old\n' >"$log_dir/20200101T0000${item}Z-old-${item}.log"; done
  diagnostics_init retention
  run bash -c "find '$log_dir' -maxdepth 1 -type f -name '*.log' | wc -l"
  [ "$status" -eq 0 ]
  [ "$output" -eq 20 ]
}

@test "logging falls back to a private temporary directory" {
  local blocked="$BATS_TEST_TMPDIR/blocked" fallback="$BATS_TEST_TMPDIR/fallback"
  printf 'not-a-directory\n' >"$blocked"
  export XDG_STATE_HOME="$blocked/state" TMPDIR="$fallback"
  unset NIRI_BOOTSTRAP_DIAGNOSTIC_LOG
  DIAGNOSTIC_LOG=""
  diagnostics_init fallback
  [[ "$DIAGNOSTIC_LOG" == "$fallback/niri-bootstrap-"*"/logs/"* ]]
  [ "$(stat -c '%a' "$(dirname "$DIAGNOSTIC_LOG")")" = 700 ]
}

@test "child commands reuse one session log" {
  diagnostics_init parent
  local original="$DIAGNOSTIC_LOG"
  run bash -c 'source "$1/lib/diagnostics.sh"; diagnostics_init child; diagnostics_log CHILD reused; printf "%s" "$DIAGNOSTIC_LOG"' bash "$PROJECT_ROOT"
  [ "$status" -eq 0 ]
  [ "$output" = "$original" ]
  run grep -F '[CHILD] reused' "$original"
  [ "$status" -eq 0 ]
}

@test "exit traps record status stage duration and backup context" {
  diagnostics_init parent-result
  local original="$DIAGNOSTIC_LOG"
  run bash -c 'source "$1/lib/diagnostics.sh"; diagnostics_init child-result; diagnostics_set_stage child-stage; BACKUP_ID=backup-test; exit 7' bash "$PROJECT_ROOT"
  [ "$status" -eq 7 ]
  run grep -E '\[RESULT\].*operation=child-result status=7 result=failure stage=child-stage duration_seconds=[0-9]+ backup=backup-test' "$original"
  [ "$status" -eq 0 ]
}

@test "sanitizer strips terminal controls and secret flags" {
  local secret_flag secret_value password_label password_value
  secret_flag="--$(printf tok%s en)"
  secret_value="$(printf super-%s secret)"
  password_label="$(printf pass%s word)"
  password_value="$(printf hunt%s er2)"
  diagnostics_init sanitize-controls
  printf '\033]0;private title\007\033[31mred\033[0m %s %s %s=%s\n' "$secret_flag" "$secret_value" "$password_label" "$password_value" | diagnostics_sanitize >>"$DIAGNOSTIC_LOG"
  run grep -E "$secret_value|$password_value|private title" "$DIAGNOSTIC_LOG"
  [ "$status" -ne 0 ]
  run grep -F -- '--token <REDACTED>' "$DIAGNOSTIC_LOG"
  [ "$status" -eq 0 ]
}

@test "deployed niri helpers initialize the shared runtime logger" {
  run bash -c 'for file in config/niri/cfg/toggle-rule.sh config/niri/cfg/show-keybinds.sh config/niri/cfg/restart-noctalia.sh config/niri/cfg/start-noctalia.sh; do grep -Fq "diagnostics_init" "$file" || exit 1; done'
  [ "$status" -eq 0 ]
  run grep -F 'deploy_niri_runtime_diagnostics' "$PROJECT_ROOT/lib/config.sh"
  [ "$status" -eq 0 ]
}

@test "workflow records selection defaults sources and final values" {
  run grep -F 'diagnostics_log SELECTION "defaults' "$PROJECT_ROOT/lib/workflow.sh"
  [ "$status" -eq 0 ]
  run grep -F 'diagnostics_log SELECTION "final' "$PROJECT_ROOT/lib/workflow.sh"
  [ "$status" -eq 0 ]
}
