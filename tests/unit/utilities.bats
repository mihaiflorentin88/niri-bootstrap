#!/usr/bin/env bats

setup() {
  export PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  export HOME="$BATS_TEST_TMPDIR/home"
  export XDG_CONFIG_HOME="$HOME/.config"
  export XDG_STATE_HOME="$HOME/.local/state"
  mkdir -p "$XDG_CONFIG_HOME/niri/user"
  printf 'include "./user/keybinds.kdl"\n' >"$XDG_CONFIG_HOME/niri/config.kdl"
  printf '// protected user file\n' >"$XDG_CONFIG_HOME/niri/user/keybinds.kdl"
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  printf '#!/usr/bin/env bash\nexit 0\n' >"$BATS_TEST_TMPDIR/bin/niri"
  chmod +x "$BATS_TEST_TMPDIR/bin/niri"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

@test "keybind utility emits escaped custom command without changing files in dry run" {
  before="$(sha256sum "$XDG_CONFIG_HOME/niri/user/keybinds.kdl")"
  run "$PROJECT_ROOT/assets/bin/niri-bootstrap-add-keybind" \
    --dry-run --chord Mod+Shift+K --description "Open custom app" --command 'my-app --name "demo"'
  [ "$status" -eq 0 ]
  [[ "$output" == *'Mod+Shift+K'* ]]
  [[ "$output" == *'spawn-sh "my-app --name \"demo\"";'* ]]
  [ "$(sha256sum "$XDG_CONFIG_HOME/niri/user/keybinds.kdl")" = "$before" ]
}

@test "keybind utility refuses an existing managed chord" {
  mkdir -p "$XDG_CONFIG_HOME/niri/cfg"
  printf 'binds {\n  Mod+K { close-window; }\n}\n' >"$XDG_CONFIG_HOME/niri/cfg/keybinds.kdl"
  run "$PROJECT_ROOT/assets/bin/niri-bootstrap-add-keybind" \
    --dry-run --chord Mod+K --description conflict --command true
  [ "$status" -ne 0 ]
  [[ "$output" == *'already defined'* ]]
}

@test "keybind utility creates a described restorable backup before writing" {
  run "$PROJECT_ROOT/assets/bin/niri-bootstrap-add-keybind" \
    --chord Mod+Shift+U --description "User utility" --command user-tool
  [ "$status" -eq 0 ]
  run grep -F 'Mod+Shift+U' "$XDG_CONFIG_HOME/niri/user/keybinds.kdl"
  [ "$status" -eq 0 ]
  metadata="$(find "$XDG_STATE_HOME/niri-bootstrap/backups" -name metadata.toml -print -quit)"
  [ -n "$metadata" ]
  run grep -F 'operation = "custom-keybind"' "$metadata"
  [ "$status" -eq 0 ]
  [ -f "$(dirname "$metadata")/manifest.tsv" ]
}

@test "Steam utility discovers manifests and does not write in dry run" {
  steam="$BATS_TEST_TMPDIR/Steam"
  output="$BATS_TEST_TMPDIR/applications"
  mkdir -p "$steam/steamapps" "$output"
  cat >"$steam/steamapps/appmanifest_42.acf" <<'EOF'
"AppState"
{
  "appid" "42"
  "name" "Example Game"
}
EOF
  run "$PROJECT_ROOT/assets/bin/create-steam-desktop-shortcuts" \
    --steam-root "$steam" --output-dir "$output" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *$'42\tExample Game'* ]]
  [ -z "$(find "$output" -type f -print -quit)" ]
}
