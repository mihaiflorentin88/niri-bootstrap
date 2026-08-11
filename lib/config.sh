#!/usr/bin/env bash

deploy_tree() {
  local source="$1" target="$2" component="${3:-assets}" decision relative
  check_config_source "$source"
  decision="$(resolve_conflict "$target")"
  [[ "$decision" == replace ]] || { info "Skipped existing $target"; return; }
  backup_path "$target"
  if [[ "$DRY_RUN" == false ]]; then
    mkdir -p -- "$target"
    while IFS= read -r -d '' relative; do
      relative="${relative#./}"
      if is_user_owned_config "$component" "$relative" && [[ -e "$target/$relative" ]]; then
        continue
      fi
      mkdir -p -- "$(dirname -- "$target/$relative")"
      cp -a -- "$source/$relative" "$target/$relative"
    done < <(cd "$source" && find . -type f -print0)
  else
    info "Would deploy $source to $target"
  fi
  while IFS= read -r -d '' relative; do
    relative="${relative#./}"
    is_user_owned_config "$component" "$relative" && continue
    record_deployed_path "$target/$relative" "$component"
  done < <(cd "$source" && find . -type f -print0)
}

deploy_selected_configs() {
  if [[ "$DISTRO_FAMILY" == nixos ]]; then
    deploy_nixos_example
    return
  fi
  if component_selected niri; then
    deploy_tree "$PROJECT_ROOT/config/niri" "$CONFIG_ROOT/niri" niri
    deploy_niri_runtime_diagnostics
  fi
  component_selected noctalia && deploy_tree "$PROJECT_ROOT/config/noctalia" "$CONFIG_ROOT/noctalia" noctalia
  component_selected lazyvim && deploy_tree "$PROJECT_ROOT/config/nvim" "$CONFIG_ROOT/nvim" nvim
  component_selected btop && deploy_tree "$PROJECT_ROOT/config/btop" "$CONFIG_ROOT/btop" btop
  return 0
}

is_user_owned_config() {
  local component="$1" relative="$2"
  case "$component:$relative" in
    niri:user/*|noctalia:90-user.toml|nvim:lua/user/*|btop:btop.conf|btop:btop.user.conf) return 0 ;;
    *) return 1 ;;
  esac
}

config_directory_name() {
  case "$1" in
    niri|noctalia|nvim|btop) printf '%s\n' "$1" ;;
    lazyvim) printf '%s\n' nvim ;;
    *) return 1 ;;
  esac
}

update_component_config() {
  local requested_component="$1" component source target relative destination
  component="$(config_directory_name "$requested_component")" \
    || die "Unknown config component: $requested_component"
  source="$PROJECT_ROOT/config/$component"
  target="$CONFIG_ROOT/$component"
  while IFS= read -r -d '' relative; do
    relative="${relative#./}"
    is_user_owned_config "$component" "$relative" && continue
    destination="$target/$relative"
    backup_path "$destination"
    if [[ "$DRY_RUN" == false ]]; then
      mkdir -p -- "$(dirname -- "$destination")"
      cp -a -- "$source/$relative" "$destination"
    fi
    record_deployed_path "$destination" "$component"
  done < <(cd "$source" && find . -type f -print0)
  [[ "$component" != niri ]] || deploy_niri_runtime_diagnostics
  remove_stale_component_files "$component" "$target" "$source"
}

remove_stale_component_files() {
  local component="$1" target="$2" source="$3"
  [[ -f "$MANIFEST_FILE" ]] || return 0
  local kind path owner checksum relative current_checksum
  while IFS=$'\t' read -r kind path owner checksum _rest; do
    [[ "$kind" == path && "$path" == "$target/"* ]] || continue
    relative="${path#"$target/"}"
    [[ -n "$relative" && ! -e "$source/$relative" ]] || continue
    is_user_owned_config "$component" "$relative" && continue
    [[ -e "$path" || -L "$path" ]] || { REMOVED_MANAGED_PATHS["$path"]=1; continue; }
    if [[ -n "$checksum" && "$checksum" != directory && -f "$path" ]]; then
      current_checksum="$(sha256sum -- "$path" | awk '{print $1}')"
      if [[ "$current_checksum" != "$checksum" ]]; then
        warn "Preserving modified obsolete managed file: $path"
        continue
      fi
    elif [[ -z "$checksum" ]]; then
      warn "Preserving obsolete file from a legacy manifest because its ownership checksum is unavailable: $path"
      continue
    fi
    backup_path "$path"
    run_cmd rm -f -- "$path"
    REMOVED_MANAGED_PATHS["$path"]=1
    info "Removed obsolete managed file: $path"
  done <"$MANIFEST_FILE"
}

update_selected_configs() {
  local component
  for component in "${SELECTED_COMPONENTS[@]}"; do
    [[ "$component" == extras ]] && continue
    update_component_config "$component"
    ensure_user_owned_config "$component"
  done
}

deploy_niri_runtime_diagnostics() {
  local target="$CONFIG_ROOT/niri/cfg/bootstrap-diagnostics.sh"
  backup_path "$target"
  if [[ "$DRY_RUN" == true ]]; then
    info "Would deploy the private runtime-helper diagnostics library to $target"
  else
    mkdir -p -- "$(dirname -- "$target")"
    install -m600 "$PROJECT_ROOT/lib/diagnostics.sh" "$target"
  fi
  record_deployed_path "$target" niri
}

backup_selected_config_roots() {
  local component target
  for component in "${SELECTED_COMPONENTS[@]}"; do
    case "$component" in
      niri) target="$CONFIG_ROOT/niri" ;;
      noctalia) target="$CONFIG_ROOT/noctalia" ;;
      lazyvim) target="$CONFIG_ROOT/nvim" ;;
      btop) target="$CONFIG_ROOT/btop" ;;
      *) continue ;;
    esac
    backup_path "$target"
  done
  if component_selected noctalia; then
    backup_path "$DATA_ROOT/wallpapers"
  fi
}

update_supporting_assets() {
  component_selected noctalia || return 0
  if feature_selected wallpapers; then
    install_wallpapers_feature
  fi
  return 0
}

ensure_user_owned_config() {
  local requested_component="$1" component source target relative
  component="$(config_directory_name "$requested_component")" || return 0
  source="$PROJECT_ROOT/config/$component"
  target="$CONFIG_ROOT/$component"
  while IFS= read -r -d '' relative; do
    relative="${relative#./}"
    is_user_owned_config "$component" "$relative" || continue
    [[ -e "$target/$relative" || -L "$target/$relative" ]] && continue
    if [[ "$DRY_RUN" == true ]]; then
      info "Would create missing user-owned file $target/$relative"
    else
      mkdir -p -- "$(dirname -- "$target/$relative")"
      cp -a -- "$source/$relative" "$target/$relative"
    fi
  done < <(cd "$source" && find . -type f -print0)
}

deploy_nixos_example() {
  local target="$PWD/niri-bootstrap-nixos.nix"
  [[ -e "$target" ]] && { warn "$target already exists; leaving it untouched."; return; }
  if [[ "$DRY_RUN" == false ]]; then cp -- "$PROJECT_ROOT/nix/module.nix" "$target"; fi
  record_deployed_path "$target" nixos
  info "Generated $target; import it from your NixOS/Home Manager configuration."
}

install_noctalia_plugins_if_selected() {
  component_selected noctalia || return 0
  if [[ "$DRY_RUN" == true ]]; then info "Would configure Noctalia v5 plugins"; return; fi
  "$PROJECT_ROOT/scripts/install-noctalia-plugins.sh" --defer
}

update_lazyvim_plugins_if_selected() {
  component_selected lazyvim || return 0
  update_task_selected lazyvim-plugins || return 0
  if [[ "$DRY_RUN" == true ]]; then
    info "Would synchronize LazyVim plugins to their current revisions"
    return
  fi
  command_exists nvim || { warn "Neovim is unavailable; LazyVim plugin synchronization skipped."; return; }
  backup_path "$CONFIG_ROOT/nvim/lazy-lock.json"
  nvim --headless "+Lazy! sync" +qa || warn "LazyVim plugin synchronization reported an error; run :Lazy sync for details."
}

reload_selected_configuration() {
  local reload_failed=false

  if component_selected niri && command_exists niri; then
    if diagnostics_probe niri msg action load-config-file; then
      info "Reloaded the active Niri configuration."
    else
      handle_optional_failure "Niri is not running in this user session or rejected the reload; it will use the new configuration at next login."
      reload_failed=true
    fi
  fi

  if component_selected noctalia && command_exists noctalia; then
    if diagnostics_probe noctalia msg config-reload; then
      info "Reloaded the active Noctalia configuration."
    else
      # Noctalia also watches both config layers, but an inactive shell cannot
      # receive IPC. It will load the files when it starts.
      handle_optional_failure "Noctalia is not running in this user session or rejected the reload; it will load the configuration when it starts."
      reload_failed=true
    fi
  fi

  if ((${#INSTALLED_PACKAGES[@]})) || [[ "${AUTOLOGIN_ACTION:-keep}" != keep ]] || [[ "$reload_failed" == true ]]; then
    warn "A system reboot might be required for updated packages, portals, services, or login-session changes to take full effect."
  else
    info "The running configuration was refreshed; a system reboot is not normally required."
  fi
}
