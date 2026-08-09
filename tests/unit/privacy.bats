#!/usr/bin/env bats

@test "repository privacy audit passes" {
  run "$BATS_TEST_DIRNAME/../../scripts/audit-privacy.sh"
  [ "$status" -eq 0 ]
}

@test "deployment privacy check rejects an embedded secret" {
  source "$BATS_TEST_DIRNAME/../../lib/common.sh"
  source "$BATS_TEST_DIRNAME/../../lib/checks.sh"
  mkdir -p "$BATS_TEST_TMPDIR/config"
  printf '%s_%s = %s\n' api key leaked-value >"$BATS_TEST_TMPDIR/config/settings.toml"
  run check_config_source "$BATS_TEST_TMPDIR/config"
  [ "$status" -ne 0 ]
}
