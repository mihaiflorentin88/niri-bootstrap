#!/usr/bin/env bash

install_managed_file() {
  local source="$1" target="$2" mode="$3" owner="$4"
  check_config_source "$source"
  backup_path "$target"
  if [[ "$target" == /usr/local/* ]]; then
    run_root install -Dm"$mode" "$source" "$target"
  else
    run_cmd install -Dm"$mode" "$source" "$target"
  fi
  record_deployed_path "$target" "$owner"
}

install_feature_dependencies() {
  local feature="$1"
  case "$feature:$DISTRO_FAMILY" in
    keybind-creator:arch) install_packages python desktop-file-utils glib2 ;;
    keybind-creator:debian) install_packages python3 desktop-file-utils libglib2.0-bin ;;
    keybind-creator:fedora) install_packages python3 desktop-file-utils glib2 ;;
    keybind-creator:opensuse) install_packages python3 desktop-file-utils glib2-tools ;;
    keybind-creator:void) install_packages python3 desktop-file-utils glib ;;
    steam-shortcuts:arch) install_packages python desktop-file-utils ;;
    steam-shortcuts:*) install_packages python3 desktop-file-utils ;;
    extras:*)
      local raw="${PACKAGE_MAP[extras]:-}"
      local -a packages=()
      [[ -n "$raw" ]] && read -r -a packages <<<"$raw"
      install_packages "${packages[@]}"
      ;;
  esac
}

install_keybind_creator() {
  install_feature_dependencies keybind-creator
  install_managed_file "$PROJECT_ROOT/assets/bin/niri-bootstrap-add-keybind" \
    /usr/local/bin/niri-bootstrap-add-keybind 755 feature:keybind-creator
  install_managed_file "$PROJECT_ROOT/assets/applications/niri-bootstrap-add-keybind.desktop" \
    "$HOME/.local/share/applications/niri-bootstrap-add-keybind.desktop" 644 feature:keybind-creator
  if command_exists update-desktop-database; then
    run_cmd update-desktop-database "$HOME/.local/share/applications" || true
  fi
}

install_steam_shortcuts() {
  install_feature_dependencies steam-shortcuts
  install_managed_file "$PROJECT_ROOT/assets/bin/create-steam-desktop-shortcuts" \
    /usr/local/bin/create-steam-desktop-shortcuts 755 feature:steam-shortcuts
  if array_contains steam-shortcuts "${ENABLED_FEATURES[@]}"; then
    info "Updated the Steam shortcut utility; existing generated launchers were left unchanged."
  elif [[ "$DRY_RUN" == true ]]; then
    info "Would create missing Steam desktop shortcuts once as $(id -un)"
  else
    /usr/local/bin/create-steam-desktop-shortcuts || warn "Steam shortcut generation reported an error; rerun create-steam-desktop-shortcuts for details."
  fi
}

install_wallpapers_feature() {
  deploy_tree "$PROJECT_ROOT/assets/wallpapers" "$DATA_ROOT/wallpapers" feature:wallpapers
  if component_selected noctalia; then
    local target="$CONFIG_ROOT/noctalia/42-wallpapers.toml" temporary directory
    directory="${DATA_ROOT//\\/\\\\}/wallpapers"
    directory="${directory//\"/\\\"}"
    temporary="$(mktemp)"
    printf '[wallpaper]\nenabled = true\ndirectory = "%s"\n\n[wallpaper.default]\npath = "%s/veiled-ring.jpg"\n' \
      "$directory" "$directory" >"$temporary"
    backup_path "$target"
    if [[ "$DRY_RUN" == false ]]; then install -Dm644 "$temporary" "$target"; fi
    rm -f -- "$temporary"
    record_deployed_path "$target" feature:wallpapers
    info "Set Noctalia's wallpaper directory and initial veiled-ring.jpg wallpaper."
  fi
}

write_selected_plugin_config() {
  component_selected noctalia || return 0
  local target="$CONFIG_ROOT/noctalia/40-plugins.toml" temporary plugin
  temporary="$(mktemp)"
  {
    printf '[plugins]\nauto_update = false\nenabled = [\n'
    for plugin in "${SELECTED_PLUGINS[@]}"; do printf '  "%s",\n' "$plugin"; done
    printf ']\n\n[[plugins.source]]\nname = "official"\nkind = "git"\nlocation = "https://github.com/noctalia-dev/official-plugins"\nenabled = true\n'
    printf '\n[[plugins.source]]\nname = "community"\nkind = "git"\nlocation = "https://github.com/noctalia-dev/community-plugins"\nenabled = true\n'
  } >"$temporary"
  backup_path "$target"
  if [[ "$DRY_RUN" == false ]]; then
    mkdir -p -- "$(dirname -- "$target")"
    install -m644 "$temporary" "$target"
  fi
  rm -f -- "$temporary"
  record_deployed_path "$target" noctalia
  write_selected_plugin_layout
}

toml_string_array() {
  local first=true value
  printf '['
  for value in "$@"; do
    [[ "$first" == true ]] || printf ', '
    printf '"%s"' "$value"
    first=false
  done
  printf ']'
}

write_capsule_group() {
  local id="$1" fill="$2"; shift 2
  printf '\n[[bar.default.capsule_group]]\nid = "%s"\nmembers = ' "$id"
  toml_string_array "$@"
  printf '\nenabled = true\nfill = "%s"\nopacity = 1.0\npadding = 6.0\n' "$fill"
}

write_selected_plugin_layout() {
  local target="$CONFIG_ROOT/noctalia/45-plugin-layout.toml" temporary
  local -a start=(cpu ram cpu_temp network_rx network_tx)
  local -a center=(workspaces notifications output_volume temp)
  local -a center_tail=(group:clock_weather group:connectivity media privacy)
  local -a end=() tools=() controls=(caffeine)
  plugin_selected salemsayed/codexbar-meter && start+=(codex)
  plugin_selected alexander/mimir && center+=(mimir)
  center+=("${center_tail[@]}")
  plugin_selected dotnetrob/cat && end+=(cat)
  plugin_selected noctalia/bongocat && end+=(bongocat)
  end+=(group:tray_window)
  plugin_selected blackbartblues/keymap && tools+=(keymap)
  plugin_selected nightwatch75/todo && tools+=(todo)
  plugin_selected noctalia/notes && tools+=(notes)
  ((${#tools[@]})) && end+=(group:tools)
  plugin_selected nomadcxx/gamer-mode && controls+=(gamer-mode)
  controls+=(control-center)
  end+=(group:controls session)
  temporary="$(mktemp)"
  {
    printf '# Generated from the selected Noctalia plugin set.\n[bar.default]\nstart = '; toml_string_array "${start[@]}"
    printf '\ncenter = '; toml_string_array "${center[@]}"
    printf '\nend = '; toml_string_array "${end[@]}"; printf '\n'
    ((${#tools[@]})) && write_capsule_group tools surface_variant "${tools[@]}"
    write_capsule_group tray_window surface_variant tray active_window
    write_capsule_group clock_weather on_primary clock weather
    write_capsule_group connectivity surface_variant bluetooth network
    write_capsule_group controls surface_variant "${controls[@]}"
    plugin_selected dotnetrob/cat && printf '\n[widget.cat]\ntype = "dotnetrob/cat:cat"\n'
    plugin_selected noctalia/bongocat && printf '\n[widget.bongocat]\ntype = "noctalia/bongocat:cat"\n'
    plugin_selected nightwatch75/todo && printf '\n[widget.todo]\ntype = "nightwatch75/todo:todo"\n'
    plugin_selected noctalia/notes && printf '\n[widget.notes]\ntype = "noctalia/notes:notes"\n'
    plugin_selected nomadcxx/gamer-mode && printf '\n[widget.gamer-mode]\ntype = "nomadcxx/gamer-mode:gamermode"\n'
    plugin_selected salemsayed/codexbar-meter && printf '\n[widget.codex]\ntype = "salemsayed/codexbar-meter:bar"\n'
    plugin_selected alexander/mimir && printf '\n[widget.mimir]\ntype = "alexander/mimir:status"\n'
    plugin_selected blackbartblues/keymap && printf '\n[widget.keymap]\ntype = "blackbartblues/keymap:widget"\n'
    :
  } >"$temporary"
  backup_path "$target"
  if [[ "$DRY_RUN" == false ]]; then install -Dm644 "$temporary" "$target"; fi
  rm -f -- "$temporary"
  record_deployed_path "$target" noctalia
}

reconcile_noctalia_plugins() {
  component_selected noctalia || return 0
  write_selected_plugin_config
  if [[ "$DRY_RUN" == true ]]; then
    info "Would reconcile selected Noctalia plugins"
    return
  fi
  command_exists noctalia || { warn "Noctalia is unavailable; plugin intent remains declared for first start."; return; }
  diagnostics_probe noctalia msg plugins list || { info "Noctalia will reconcile plugins when it next starts."; return; }
  local plugin
  local needs_source_update=false
  update_task_selected noctalia-plugins && needs_source_update=true
  for plugin in "${SELECTED_PLUGINS[@]}"; do
    array_contains "$plugin" "${ENABLED_PLUGINS[@]}" || needs_source_update=true
  done
  if [[ "$needs_source_update" == true ]]; then
    diagnostics_run noctalia msg plugins update official || true
    diagnostics_run noctalia msg plugins update community || true
  fi
  for plugin in $ALL_PLUGINS; do
    if plugin_selected "$plugin"; then
      diagnostics_run noctalia msg plugins enable "$plugin" || handle_optional_failure "Could not enable optional Noctalia plugin $plugin."
    elif [[ "${CUSTOMIZE_MODE:-false}" == true ]]; then
      diagnostics_run noctalia msg plugins disable "$plugin" || handle_optional_failure "Could not disable optional Noctalia plugin $plugin."
    fi
  done
}

install_selected_features() {
  load_package_map
  local feature
  local -a features=("${APPLY_FEATURES[@]}")
  ((${#features[@]})) || features=("${SELECTED_FEATURES[@]}")
  for feature in "${features[@]}"; do
    case "$feature" in
      extras) install_feature_dependencies extras ;;
      wallpapers) install_wallpapers_feature ;;
      keybind-creator) install_keybind_creator ;;
      steam-shortcuts) install_steam_shortcuts ;;
    esac
  done
  reconcile_noctalia_plugins
}

remove_managed_owner() {
  local owner="$1" kind path recorded_owner checksum rest
  [[ -f "$MANIFEST_FILE" ]] || return 0
  while IFS=$'\t' read -r kind path recorded_owner checksum rest; do
    [[ "$kind" == path && "$recorded_owner" == "$owner" ]] || continue
    case "$path" in "$HOME"/*|/usr/local/bin/*) ;; *) warn "Refusing unexpected feature path: $path"; continue ;; esac
    [[ -e "$path" || -L "$path" ]] || { REMOVED_MANAGED_PATHS["$path"]=1; continue; }
    if [[ -f "$path" && -n "$checksum" && "$checksum" != missing ]]; then
      local current
      current="$(sha256sum -- "$path" | awk '{print $1}')"
      [[ "$current" == "$checksum" ]] || { warn "Preserving modified feature file: $path"; continue; }
    fi
    backup_path "$path"
    if [[ "$path" == /usr/local/* ]]; then run_root rm -f -- "$path"; else run_cmd rm -f -- "$path"; fi
    REMOVED_MANAGED_PATHS["$path"]=1
    info "Removed managed feature file: $path"
  done <"$MANIFEST_FILE"
}

remove_deselected_features() {
  local feature
  for feature in "${ENABLED_FEATURES[@]}"; do
    feature_selected "$feature" && continue
    remove_managed_owner "feature:$feature"
  done
}

remove_deselected_components() {
  local component kind path owner checksum rest expected_prefix relative
  [[ -f "$MANIFEST_FILE" ]] || return 0
  for component in "${INSTALLED_COMPONENTS[@]}"; do
    component_selected "$component" && continue
    case "$component" in
      niri) expected_prefix="$CONFIG_ROOT/niri/" ;;
      noctalia) expected_prefix="$CONFIG_ROOT/noctalia/" ;;
      lazyvim) expected_prefix="$CONFIG_ROOT/nvim/" ;;
      btop) expected_prefix="$CONFIG_ROOT/btop/" ;;
      *) continue ;;
    esac
    while IFS=$'\t' read -r kind path owner checksum rest; do
      [[ "$kind" == path ]] || continue
      [[ "$owner" == "$component" || "$path" == "$expected_prefix"* ]] || continue
      relative="${path#"$expected_prefix"}"
      is_user_owned_config "$(config_directory_name "$component")" "$relative" && continue
      [[ -e "$path" || -L "$path" ]] || { REMOVED_MANAGED_PATHS["$path"]=1; continue; }
      backup_path "$path"
      run_cmd rm -f -- "$path"
      REMOVED_MANAGED_PATHS["$path"]=1
      info "Removed managed $component file: $path"
    done <"$MANIFEST_FILE"
  done
}
