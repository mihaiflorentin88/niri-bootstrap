#!/usr/bin/env bash

UI_BACKEND=plain

init_ui() {
  [[ "${NON_INTERACTIVE:-false}" == true ]] && return
  if command_exists dialog && [[ -t 0 && -t 1 ]]; then UI_BACKEND=dialog
  elif command_exists whiptail && [[ -t 0 && -t 1 ]]; then UI_BACKEND=whiptail
  fi
}

ui_welcome() {
  local msg="Niri Bootstrap\n\nDistribution: $DISTRO_ID $DISTRO_VERSION\n\nExisting packages and files are checked before changes. Every replaced file is backed up."
  if [[ "$UI_BACKEND" == dialog ]]; then dialog --title "Niri Bootstrap" --msgbox "$msg" 13 72
  elif [[ "$UI_BACKEND" == whiptail ]]; then whiptail --title "Niri Bootstrap" --msgbox "$msg" 13 72
  else info "Niri Bootstrap for $DISTRO_ID $DISTRO_VERSION"; fi
}

ui_checklist() {
  local title="$1" prompt="$2" defaults="$3"; shift 3
  local -a entries=("$@") args=()
  local id description state answer item
  if [[ "$UI_BACKEND" == dialog || "$UI_BACKEND" == whiptail ]]; then
    args+=(__all__ "Select all" off __none__ "Clear all" off)
    while ((${#entries[@]})); do
      id="${entries[0]}"; description="${entries[1]}"; entries=("${entries[@]:2}")
      state=off
      [[ ",$defaults," == *",$id,"* ]] && state=on
      [[ "$UI_BACKEND" == whiptail ]] && state="${state^^}"
      args+=("$id" "$description" "$state")
    done
    if [[ "$UI_BACKEND" == dialog ]]; then
      answer="$(dialog --stdout --title "$title" --checklist "$prompt" 22 88 14 "${args[@]}")" || return 1
    else
      answer="$(whiptail --title "$title" --checklist "$prompt" 22 88 14 "${args[@]}" 3>&1 1>&2 2>&3)" || return 1
    fi
    answer="$(tr -d '"' <<<"$answer")"
    if [[ " $answer " == *" __none__ "* ]]; then printf '\n'; return; fi
    if [[ " $answer " == *" __all__ "* ]]; then
      entries=("$@")
      local -a ids=()
      while ((${#entries[@]})); do ids+=("${entries[0]}"); entries=("${entries[@]:2}"); done
      array_to_csv "${ids[@]}"; printf '\n'; return
    fi
    answer="${answer// /,}"
    answer="${answer//__all__,/}"; answer="${answer//,__all__/}"; answer="${answer//__all__/}"
    printf '%s\n' "$answer"
    return
  fi

  printf '%s\n' "$title — $prompt" >&2
  entries=("$@")
  while ((${#entries[@]})); do
    printf '  %-22s %s\n' "${entries[0]}" "${entries[1]}" >&2
    entries=("${entries[@]:2}")
  done
  printf 'Enter comma-separated ids, "all", or "none" [%s]: ' "$defaults" >&2
  read -r answer
  answer="${answer:-$defaults}"
  if [[ "$answer" == all ]]; then
    entries=("$@")
    local -a ids=()
    while ((${#entries[@]})); do ids+=("${entries[0]}"); entries=("${entries[@]:2}"); done
    array_to_csv "${ids[@]}"; printf '\n'
  elif [[ "$answer" == none ]]; then printf '\n'
  else printf '%s\n' "$answer"
  fi
}

ui_choose_components() {
  local defaults="${1:-niri,noctalia,lazyvim,btop}"
  ui_checklist "Components" "Choose components" "$defaults" \
    niri "Scrolling Wayland compositor" noctalia "Noctalia v5 desktop shell" \
    lazyvim "Neovim with the bundled LazyVim config" btop "btop and its theme"
}

ui_choose_features() {
  local defaults="${1:-}"
  ui_checklist "Optional features" "Select each feature independently" "$defaults" \
    extras "Desktop integration utilities" wallpapers "Bundled wallpaper collection" \
    keybind-creator "Launcher-accessible custom keybind creator" \
    steam-shortcuts "Steam desktop-shortcut generator" autologin "Automatic Niri login (security confirmation follows)"
}

ui_choose_plugins() {
  local defaults="${1:-}"
  ui_checklist "Noctalia plugins" "Select plugins individually" "$defaults" \
    nomadcxx/gamer-mode "Gamer Mode" blackbartblues/keymap "Keymap" nightwatch75/todo "To Do" \
    alexander/mimir "Mimir" dotnetrob/cat "Cat" noctalia/bongocat "Bongo Cat" \
    8bury/mini-docker "Mini Docker" noctalia/notes "Notes" salemsayed/codexbar-meter "CodexBar Meter"
}

ui_choose_update_tasks() {
  local defaults="${1:-}"
  ui_checklist "Optional updates" "Managed configuration is always refreshed; select additional updates" "$defaults" \
    packages "Upgrade selected component packages" noctalia-plugins "Update selected Noctalia plugins" \
    lazyvim-plugins "Synchronize LazyVim plugins"
}

ui_choose_autologin() {
  local initial="$1"
  [[ "$NON_INTERACTIVE" == true ]] && { printf '%s\n' "$initial"; return; }
  if [[ "$UI_BACKEND" == dialog ]]; then dialog --stdout --title "Autologin" --yesno "Offer autologin setup? It weakens physical-login security and is disabled by default." 10 70 && printf true || printf false
  elif [[ "$UI_BACKEND" == whiptail ]]; then whiptail --title "Autologin" --yesno "Offer autologin setup? It weakens physical-login security and is disabled by default." 10 70 && printf true || printf false
  else
    printf '%s' "Configure autologin? [y/N] " >&2; read -r answer; [[ "$answer" =~ ^[Yy]$ ]] && printf true || printf false
  fi
}

ui_choose_autologin_action() {
  local current="${1:-disabled}" answer
  if [[ "$UI_BACKEND" == dialog ]]; then
    dialog --stdout --title "Autologin" --menu "Current state: $current" 14 72 4 \
      keep "Leave autologin unchanged" enable "Enable Niri autologin" disable "Disable bootstrap autologin"
  elif [[ "$UI_BACKEND" == whiptail ]]; then
    whiptail --title "Autologin" --menu "Current state: $current" 14 72 4 \
      keep "Leave autologin unchanged" enable "Enable Niri autologin" disable "Disable bootstrap autologin" 3>&1 1>&2 2>&3
  else
    printf 'Autologin [keep/enable/disable] (current: %s) [keep]: ' "$current" >&2
    read -r answer
    printf '%s\n' "${answer:-keep}"
  fi
}

ui_confirm() {
  local prompt="$1"
  [[ "$ASSUME_YES" == true ]] && return 0
  [[ "$NON_INTERACTIVE" == true ]] && return 1
  if [[ "$UI_BACKEND" == dialog ]]; then dialog --title "Confirm" --yesno "$prompt" 10 72
  elif [[ "$UI_BACKEND" == whiptail ]]; then whiptail --title "Confirm" --yesno "$prompt" 10 72
  else printf '%s [y/N] ' "$prompt"; read -r answer; [[ "$answer" =~ ^[Yy]$ ]]; fi
}

ui_summary() {
  info "Installation complete."
  info "Run ./verify.sh to inspect the installation."
  info "Backups: $STATE_ROOT/backups"
}
