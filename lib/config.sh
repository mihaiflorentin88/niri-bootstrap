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
    DEPLOYED_PATHS+=("$target/$relative")
  done < <(cd "$source" && find . -type f -print0)
}

deploy_selected_configs() {
  if [[ "$DISTRO_FAMILY" == nixos ]]; then
    deploy_nixos_example
    return
  fi
  component_selected niri && deploy_tree "$PROJECT_ROOT/config/niri" "$CONFIG_ROOT/niri" niri
  component_selected noctalia && deploy_tree "$PROJECT_ROOT/config/noctalia" "$CONFIG_ROOT/noctalia" noctalia
  component_selected lazyvim && deploy_tree "$PROJECT_ROOT/config/nvim" "$CONFIG_ROOT/nvim" nvim
  component_selected btop && deploy_tree "$PROJECT_ROOT/config/btop" "$CONFIG_ROOT/btop" btop
  if component_selected noctalia; then
    deploy_tree "$PROJECT_ROOT/assets/wallpapers" "$DATA_ROOT/wallpapers" assets
  fi
}

is_user_owned_config() {
  local component="$1" relative="$2"
  case "$component:$relative" in
    niri:user/*|noctalia:90-user.toml|nvim:lua/user/*|btop:btop.conf|btop:btop.user.conf) return 0 ;;
    *) return 1 ;;
  esac
}

update_component_config() {
  local component="$1" source target relative destination
  source="$PROJECT_ROOT/config/$component"
  case "$component" in
    niri) target="$CONFIG_ROOT/niri" ;;
    noctalia) target="$CONFIG_ROOT/noctalia" ;;
    nvim) target="$CONFIG_ROOT/nvim" ;;
    btop) target="$CONFIG_ROOT/btop" ;;
    *) die "Unknown config component: $component" ;;
  esac
  while IFS= read -r -d '' relative; do
    relative="${relative#./}"
    is_user_owned_config "$component" "$relative" && continue
    destination="$target/$relative"
    backup_path "$destination"
    if [[ "$DRY_RUN" == false ]]; then
      mkdir -p -- "$(dirname -- "$destination")"
      cp -a -- "$source/$relative" "$destination"
    fi
    DEPLOYED_PATHS+=("$destination")
  done < <(cd "$source" && find . -type f -print0)
}

update_selected_configs() {
  local component
  for component in "${SELECTED_COMPONENTS[@]}"; do
    [[ "$component" == extras ]] && continue
    update_component_config "$component"
    ensure_user_owned_config "$component"
  done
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
  deploy_tree "$PROJECT_ROOT/assets/wallpapers" "$DATA_ROOT/wallpapers" assets
}

ensure_user_owned_config() {
  local component="$1" source target relative
  source="$PROJECT_ROOT/config/$component"
  case "$component" in
    niri) target="$CONFIG_ROOT/niri" ;;
    noctalia) target="$CONFIG_ROOT/noctalia" ;;
    nvim) target="$CONFIG_ROOT/nvim" ;;
    btop) target="$CONFIG_ROOT/btop" ;;
    *) return 0 ;;
  esac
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
  DEPLOYED_PATHS+=("$target")
  info "Generated $target; import it from your NixOS/Home Manager configuration."
}

install_noctalia_plugins_if_selected() {
  component_selected noctalia || return 0
  if [[ "$DRY_RUN" == true ]]; then info "Would configure Noctalia v5 plugins"; return; fi
  "$PROJECT_ROOT/scripts/install-noctalia-plugins.sh" --defer
}

update_lazyvim_plugins_if_selected() {
  component_selected lazyvim || return 0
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
    if niri msg action load-config-file >/dev/null 2>&1; then
      info "Reloaded the active Niri configuration."
    else
      warn "Niri is not running in this user session or rejected the reload. It will use the new configuration at next login."
      reload_failed=true
    fi
  fi

  if component_selected noctalia && command_exists noctalia; then
    if noctalia msg config-reload >/dev/null 2>&1; then
      info "Reloaded the active Noctalia configuration."
    else
      # Noctalia also watches both config layers, but an inactive shell cannot
      # receive IPC. It will load the files when it starts.
      warn "Noctalia is not running in this user session or rejected the explicit reload. It will load the configuration when it starts."
      reload_failed=true
    fi
  fi

  if ((${#INSTALLED_PACKAGES[@]})) || [[ "${ENABLE_AUTOLOGIN:-false}" == true ]] || [[ "$reload_failed" == true ]]; then
    warn "A system reboot might be required for updated packages, portals, services, or login-session changes to take full effect."
  else
    info "The running configuration was refreshed; a system reboot is not normally required."
  fi
}
