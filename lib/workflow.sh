#!/usr/bin/env bash

declare -ag APPLY_FEATURES=()
AUTOLOGIN_ACTION=keep

print_selection_help() {
  cat <<'EOF'

Components:
  niri              Niri, portals, terminal, portable config, and searchable keybind menu
  noctalia          Noctalia v5 shell, services, theme, bar, and plugin integration
  lazyvim           Neovim, LazyVim config/dependencies, and protected user Lua modules
  btop              btop, matching theme, and protected primary configuration

Features:
  extras             Dialog, clipboard, notification, JSON, and XDG helper tools
  wallpapers         Sanitized bundled wallpaper collection
  keybind-creator    Mod+Space launcher utility for protected custom Niri shortcuts
  steam-shortcuts    Steam manifest scanner and XDG game-launcher generator
  autologin          Passwordless Niri login; always requires a security confirmation

Noctalia plugins:
  nomadcxx/gamer-mode        Gaming performance controls
  blackbartblues/keymap      Searchable shortcut viewer and action catalog
  nightwatch75/todo          To-do panel
  alexander/mimir            Mimir assistant panel/widget
  dotnetrob/cat              Cat widget
  noctalia/bongocat          Bongo Cat widget
  8bury/mini-docker          Compact Docker status panel
  noctalia/notes             Notes panel and launcher provider
  salemsayed/codexbar-meter  Codex usage meter

Optional update tasks:
  packages            Upgrade packages for selected components
  noctalia-plugins    Update Noctalia plugin sources and hot-reload plugins
  lazyvim-plugins     Synchronize LazyVim plugins to current revisions
EOF
}

selection_defaults_csv() {
  array_to_csv "$@"
}

prepare_selections() {
  local mode="$1" component_defaults feature_defaults plugin_defaults raw autologin_checked=false legacy_extras=false item
  local component_source=cli feature_source=cli plugin_source=cli update_source=cli
  local -a filtered_components=()
  load_install_state
  if [[ "$mode" != install && ! -f "$SELECTION_FILE" && ! -f "$MANIFEST_FILE" ]]; then
    INSTALLED_COMPONENTS=()
    detect_existing_component_roots
    ((${#INSTALLED_COMPONENTS[@]})) || die "No previous bootstrap state or recognizable configuration was found; run ./install.sh first."
    [[ "$NON_INTERACTIVE" == false ]] || die "Cannot adopt configuration roots noninteractively without an installation manifest. Run the interactive wizard first."
    ui_confirm "No bootstrap manifest exists. Adopt the detected configuration roots after creating a full backup?" \
      || die "Configuration adoption declined."
  fi
  component_defaults="$(selection_defaults_csv "${INSTALLED_COMPONENTS[@]}")"
  [[ -n "$component_defaults" ]] || component_defaults=niri,noctalia,lazyvim,btop
  feature_defaults="$(selection_defaults_csv "${ENABLED_FEATURES[@]}")"
  plugin_defaults="$(selection_defaults_csv "${ENABLED_PLUGINS[@]}")"
  if [[ "$mode" == install && ! -f "$SELECTION_FILE" ]]; then
    feature_defaults=wallpapers,keybind-creator
    plugin_defaults="$(tr ' ' ',' <<<"$ALL_PLUGINS")"
  fi
  [[ "$AUTOLOGIN_STATE" == enabled ]] && feature_defaults="${feature_defaults:+$feature_defaults,}autologin"
  diagnostics_log SELECTION "defaults mode=$mode components=${component_defaults:-none} features=${feature_defaults:-none} plugins=${plugin_defaults:-none} autologin_state=$AUTOLOGIN_STATE"

  if [[ -z "${COMPONENTS:-}" ]]; then
    if [[ "$NON_INTERACTIVE" == true ]]; then COMPONENTS="$component_defaults"; component_source=state-default
    else COMPONENTS="$(ui_choose_components "$component_defaults")"; component_source=wizard; fi
  fi
  normalize_components "$COMPONENTS"
  for item in "${SELECTED_COMPONENTS[@]}"; do
    if [[ "$item" == extras ]]; then legacy_extras=true; else filtered_components+=("$item"); fi
  done
  SELECTED_COMPONENTS=("${filtered_components[@]}")

  if [[ -z "${FEATURES:-}" ]]; then
    if [[ "$NON_INTERACTIVE" == true ]]; then FEATURES="$feature_defaults"; feature_source=state-default
    else FEATURES="$(ui_choose_features "$feature_defaults")"; feature_source=wizard; fi
  fi
  csv_to_array "$FEATURES" SELECTED_FEATURES
  [[ "$legacy_extras" == true ]] && merge_unique_into SELECTED_FEATURES extras
  if feature_selected autologin; then
    autologin_checked=true
    remove_feature_token autologin
  fi
  validate_selection feature "$ALL_FEATURES" "${SELECTED_FEATURES[@]}"

  if [[ -z "${PLUGINS:-}" ]]; then
    if [[ "$NON_INTERACTIVE" == true ]]; then PLUGINS="$plugin_defaults"; plugin_source=state-default
    else PLUGINS="$(ui_choose_plugins "$plugin_defaults")"; plugin_source=wizard; fi
  fi
  csv_to_array "$PLUGINS" SELECTED_PLUGINS
  validate_selection plugin "$ALL_PLUGINS" "${SELECTED_PLUGINS[@]}"

  if [[ -z "${UPDATES:-}" ]]; then
    if [[ "$mode" == install || "$NON_INTERACTIVE" == true ]]; then UPDATES=""; update_source=default-none
    else UPDATES="$(ui_choose_update_tasks "")"; update_source=wizard; fi
  fi
  csv_to_array "$UPDATES" UPDATE_TASKS
  validate_selection update "$ALL_UPDATE_TASKS" "${UPDATE_TASKS[@]}"

  if [[ "${AUTOLOGIN_REQUEST:-keep}" != keep ]]; then
    AUTOLOGIN_ACTION="$AUTOLOGIN_REQUEST"
  elif [[ "$mode" == customize ]]; then
    if [[ "$autologin_checked" == true && "$AUTOLOGIN_STATE" != enabled ]]; then AUTOLOGIN_ACTION=enable
    elif [[ "$autologin_checked" == false && "$AUTOLOGIN_STATE" == enabled ]]; then AUTOLOGIN_ACTION=disable
    else AUTOLOGIN_ACTION=keep
    fi
  elif [[ "$autologin_checked" == true && "$AUTOLOGIN_STATE" != enabled ]]; then
    AUTOLOGIN_ACTION=enable
  else
    AUTOLOGIN_ACTION=keep
  fi
  case "$AUTOLOGIN_ACTION" in keep|enable|disable) ;; *) die "Invalid autologin action: $AUTOLOGIN_ACTION" ;; esac

  resolve_selection_dependencies "$mode"
  APPLY_FEATURES=("${SELECTED_FEATURES[@]}")
  diagnostics_log SELECTION "final components_source=$component_source components=$(selection_defaults_csv "${SELECTED_COMPONENTS[@]}") features_source=$feature_source features=$(selection_defaults_csv "${SELECTED_FEATURES[@]}") plugins_source=$plugin_source plugins=$(selection_defaults_csv "${SELECTED_PLUGINS[@]}") updates_source=$update_source updates=$(selection_defaults_csv "${UPDATE_TASKS[@]}") autologin=$AUTOLOGIN_ACTION"
  info "Components: $(selection_defaults_csv "${SELECTED_COMPONENTS[@]}")"
  info "Features: $(selection_defaults_csv "${SELECTED_FEATURES[@]}")"
  info "Plugins: $(selection_defaults_csv "${SELECTED_PLUGINS[@]}")"
  info "Optional updates: $(selection_defaults_csv "${UPDATE_TASKS[@]}")"
  info "Autologin action: $AUTOLOGIN_ACTION"
}

backup_install_state() {
  backup_path "$MANIFEST_FILE"
  backup_path "$SELECTION_FILE"
}

apply_autologin_selection() {
  case "$AUTOLOGIN_ACTION" in
    keep) ;;
    enable)
      ui_confirm "Enable autologin? Anyone with physical access can enter this account without its password." \
        || { warn "Autologin was not enabled."; return; }
      configure_autologin
      ;;
    disable) disable_autologin ;;
    *) die "Invalid autologin action: $AUTOLOGIN_ACTION" ;;
  esac
}

commit_install_state() {
  local mode="$1"
  if [[ "$mode" == update ]]; then
    merge_unique_into INSTALLED_COMPONENTS "${SELECTED_COMPONENTS[@]}"
    merge_unique_into ENABLED_FEATURES "${SELECTED_FEATURES[@]}"
    merge_unique_into ENABLED_PLUGINS "${SELECTED_PLUGINS[@]}"
  else
    INSTALLED_COMPONENTS=("${SELECTED_COMPONENTS[@]}")
    ENABLED_FEATURES=("${SELECTED_FEATURES[@]}")
    ENABLED_PLUGINS=("${SELECTED_PLUGINS[@]}")
  fi
  save_install_state
}
