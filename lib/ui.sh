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

ui_choose_components() {
  if [[ "$UI_BACKEND" == dialog ]]; then
    dialog --stdout --title "Components" --checklist "Choose what to install" 18 74 8 \
      niri "Scrolling Wayland compositor" on noctalia "Noctalia v5 desktop shell" on \
      lazyvim "Neovim with the bundled LazyVim config" on btop "btop and Noctalia theme" on \
      extras "Optional desktop integration tools" off | tr -d '"' | tr ' ' ','
  elif [[ "$UI_BACKEND" == whiptail ]]; then
    whiptail --title "Components" --checklist "Choose what to install" 18 74 8 \
      niri "Scrolling Wayland compositor" ON noctalia "Noctalia v5 desktop shell" ON \
      lazyvim "Neovim with the bundled LazyVim config" ON btop "btop and Noctalia theme" ON \
      extras "Optional desktop integration tools" OFF 3>&1 1>&2 2>&3 | tr -d '"' | tr ' ' ','
  else
    printf '%s' "Components [niri,noctalia,lazyvim,btop]: " >&2
    read -r answer
    printf '%s\n' "${answer:-niri,noctalia,lazyvim,btop}"
  fi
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
