#!/usr/bin/env bash

SELECTION_FILE="$STATE_ROOT/selection-state.tsv"
declare -ag INSTALLED_COMPONENTS=()
declare -ag ENABLED_FEATURES=()
declare -ag ENABLED_PLUGINS=()
declare -ag SELECTED_FEATURES=()
declare -ag SELECTED_PLUGINS=()
declare -ag UPDATE_TASKS=()
AUTOLOGIN_STATE=disabled

readonly ALL_COMPONENTS="niri noctalia lazyvim btop"
readonly ALL_FEATURES="extras wallpapers keybind-creator steam-shortcuts"
readonly ALL_PLUGINS="nomadcxx/gamer-mode blackbartblues/keymap nightwatch75/todo alexander/mimir dotnetrob/cat noctalia/bongocat 8bury/mini-docker noctalia/notes salemsayed/codexbar-meter"
readonly ALL_UPDATE_TASKS="packages noctalia-plugins lazyvim-plugins"

array_contains() {
  local wanted="$1"; shift
  local item
  for item in "$@"; do [[ "$item" == "$wanted" ]] && return 0; done
  return 1
}

csv_to_array() {
  local raw="$1"
  local -n destination="$2"
  destination=()
  if [[ -n "$raw" ]]; then
    IFS=',' read -r -a destination <<<"$raw"
  fi
  # An empty optional selection is valid and means "clear this list". Do not
  # leak the status of the conditional to callers running with errexit.
  return 0
}

array_to_csv() {
  local IFS=,
  printf '%s' "$*"
}

validate_selection() {
  local kind="$1" allowed="$2"; shift 2
  local value
  for value in "$@"; do
    [[ " $allowed " == *" $value "* ]] || die "Unknown $kind: $value"
  done
}

infer_installed_components() {
  local path
  [[ -f "$MANIFEST_FILE" ]] || return 0
  while IFS=$'\t' read -r kind path _rest; do
    [[ "$kind" == path ]] || continue
    case "$path" in
      "$CONFIG_ROOT/niri"/*) array_contains niri "${INSTALLED_COMPONENTS[@]}" || INSTALLED_COMPONENTS+=(niri) ;;
      "$CONFIG_ROOT/noctalia"/*) array_contains noctalia "${INSTALLED_COMPONENTS[@]}" || INSTALLED_COMPONENTS+=(noctalia) ;;
      "$CONFIG_ROOT/nvim"/*) array_contains lazyvim "${INSTALLED_COMPONENTS[@]}" || INSTALLED_COMPONENTS+=(lazyvim) ;;
      "$CONFIG_ROOT/btop"/*) array_contains btop "${INSTALLED_COMPONENTS[@]}" || INSTALLED_COMPONENTS+=(btop) ;;
    esac
  done <"$MANIFEST_FILE"
}

detect_existing_component_roots() {
  if [[ -d "$CONFIG_ROOT/niri" ]]; then INSTALLED_COMPONENTS+=(niri); fi
  if [[ -d "$CONFIG_ROOT/noctalia" ]]; then INSTALLED_COMPONENTS+=(noctalia); fi
  if [[ -d "$CONFIG_ROOT/nvim" ]]; then INSTALLED_COMPONENTS+=(lazyvim); fi
  if [[ -d "$CONFIG_ROOT/btop" ]]; then INSTALLED_COMPONENTS+=(btop); fi
  # Finding no roots is data, not an execution failure. The workflow decides
  # whether an empty result is acceptable for the requested operation.
  return 0
}

load_install_state() {
  INSTALLED_COMPONENTS=()
  ENABLED_FEATURES=()
  ENABLED_PLUGINS=()
  AUTOLOGIN_STATE=disabled
  if [[ -f "$SELECTION_FILE" ]]; then
    local kind value
    while IFS=$'\t' read -r kind value _rest; do
      case "$kind" in
        component) INSTALLED_COMPONENTS+=("$value") ;;
        feature) ENABLED_FEATURES+=("$value") ;;
        plugin) ENABLED_PLUGINS+=("$value") ;;
        autologin) AUTOLOGIN_STATE="$value" ;;
      esac
    done <"$SELECTION_FILE"
  else
    infer_installed_components
    if array_contains noctalia "${INSTALLED_COMPONENTS[@]}"; then read -r -a ENABLED_PLUGINS <<<"$ALL_PLUGINS"; fi
    [[ -d "$DATA_ROOT/wallpapers" ]] && ENABLED_FEATURES+=(wallpapers)
  fi
  return 0
}

save_install_state() {
  [[ "$DRY_RUN" == true ]] && return 0
  safe_mkdir "$STATE_ROOT"
  local temp item
  temp="$(mktemp)"
  printf 'version\t2\n' >"$temp"
  for item in "${INSTALLED_COMPONENTS[@]}"; do printf 'component\t%s\n' "$item" >>"$temp"; done
  for item in "${ENABLED_FEATURES[@]}"; do printf 'feature\t%s\n' "$item" >>"$temp"; done
  for item in "${ENABLED_PLUGINS[@]}"; do printf 'plugin\t%s\n' "$item" >>"$temp"; done
  printf 'autologin\t%s\n' "$AUTOLOGIN_STATE" >>"$temp"
  mv -- "$temp" "$SELECTION_FILE"
}

feature_selected() { array_contains "$1" "${SELECTED_FEATURES[@]}"; }
plugin_selected() { array_contains "$1" "${SELECTED_PLUGINS[@]}"; }
update_task_selected() { array_contains "$1" "${UPDATE_TASKS[@]}"; }

merge_unique_into() {
  # shellcheck disable=SC2178
  local -n destination="$1"; shift
  local value
  for value in "$@"; do
    array_contains "$value" "${destination[@]}" || destination+=("$value")
  done
}

resolve_selection_dependencies() {
  local mode="${1:-install}" plugin has_new_plugin=false
  if feature_selected keybind-creator \
    && { [[ "$mode" != update ]] || ! array_contains keybind-creator "${ENABLED_FEATURES[@]}"; }; then
    merge_unique_into SELECTED_COMPONENTS niri noctalia
    merge_unique_into SELECTED_PLUGINS blackbartblues/keymap
  fi
  for plugin in "${SELECTED_PLUGINS[@]}"; do
    array_contains "$plugin" "${ENABLED_PLUGINS[@]}" || has_new_plugin=true
  done
  if ((${#SELECTED_PLUGINS[@]})) && { [[ "$mode" != update ]] || [[ "$has_new_plugin" == true ]]; }; then
    merge_unique_into SELECTED_COMPONENTS noctalia
  fi
}

remove_feature_token() {
  local unwanted="$1" item
  local -a kept=()
  for item in "${SELECTED_FEATURES[@]}"; do [[ "$item" == "$unwanted" ]] || kept+=("$item"); done
  SELECTED_FEATURES=("${kept[@]}")
}
