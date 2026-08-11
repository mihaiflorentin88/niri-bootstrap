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

ui_checklist_ids() {
  local -a entries=("$@") ids=()
  while ((${#entries[@]})); do
    ids+=("${entries[0]}")
    entries=("${entries[@]:2}")
  done
  array_to_csv "${ids[@]}"
}

ui_normalize_checklist_answer() {
  local answer="$1"
  answer="${answer//\"/}"
  answer="${answer//$'\n'/ }"
  answer="${answer# }"
  answer="${answer% }"
  answer="${answer// /,}"
  printf '%s\n' "$answer"
}

ui_checklist() {
  local title="$1" prompt="$2" defaults="$3"; shift 3
  local -a entries=("$@") remaining=() args=()
  local id description state answer action status all_ids selection_prompt
  all_ids="$(ui_checklist_ids "${entries[@]}")"

  if [[ "$UI_BACKEND" == dialog ]]; then
    while true; do
      args=()
      remaining=("${entries[@]}")
      while ((${#remaining[@]})); do
        id="${remaining[0]}"; description="${remaining[1]}"; remaining=("${remaining[@]:2}")
        state=off
        [[ ",$defaults," == *",$id,"* ]] && state=on
        args+=("$id" "$description" "$state")
      done

      selection_prompt="$prompt\n\nSpace toggles an option. Select all and Clear all update every checkbox immediately."
      if answer="$(dialog --stdout --title "$title" \
        --ok-label "Apply" --cancel-label "Cancel" \
        --extra-button --extra-label "Select all" \
        --help-button --help-label "Clear all" \
        --checklist "$selection_prompt" 23 88 14 "${args[@]}")"; then
        status=0
      else
        status=$?
      fi

      case "$status" in
        0) ui_normalize_checklist_answer "$answer"; return 0 ;;
        2) defaults="" ;;
        3) defaults="$all_ids" ;;
        1|255) return 1 ;;
        *) return "$status" ;;
      esac
    done
  fi

  if [[ "$UI_BACKEND" == whiptail ]]; then
    while true; do
      args=()
      remaining=("${entries[@]}")
      while ((${#remaining[@]})); do
        id="${remaining[0]}"; description="${remaining[1]}"; remaining=("${remaining[@]:2}")
        state=OFF
        [[ ",$defaults," == *",$id,"* ]] && state=ON
        args+=("$id" "$description" "$state")
      done

      selection_prompt="$prompt\n\nSpace toggles an option. Press OK to apply, select all, clear all, or review the selection."
      if answer="$(whiptail --title "$title" --checklist "$selection_prompt" 23 88 14 \
        "${args[@]}" 3>&1 1>&2 2>&3)"; then
        defaults="$(ui_normalize_checklist_answer "$answer")"
      else
        return 1
      fi

      if action="$(whiptail --title "$title — Selection actions" \
        --menu "Choose what to do with the current selection." 16 74 4 \
        apply "Apply this selection and continue" \
        select-all "Check every option, then review the checklist" \
        clear-all "Uncheck every option, then review the checklist" \
        review "Return to the checklist without a bulk change" \
        3>&1 1>&2 2>&3)"; then
        case "$action" in
          apply) printf '%s\n' "$defaults"; return 0 ;;
          select-all) defaults="$all_ids" ;;
          clear-all) defaults="" ;;
          review) ;;
          *) return 1 ;;
        esac
      else
        return 1
      fi
    done
  fi

  printf '\n%s\n%s\n' "$title" "$prompt" >&2
  entries=("$@")
  while ((${#entries[@]})); do
    state=' '
    [[ ",$defaults," == *",${entries[0]},"* ]] && state=x
    printf '  [%s] %-22s %s\n' "$state" "${entries[0]}" "${entries[1]}" >&2
    entries=("${entries[@]:2}")
  done
  printf '\nEnter comma-separated ids, "all", or "none" [%s]: ' "$defaults" >&2
  read -r answer
  answer="${answer:-$defaults}"
  if [[ "$answer" == all ]]; then
    printf '%s\n' "$all_ids"
  elif [[ "$answer" == none ]]; then printf '\n'
  else printf '%s\n' "$answer"
  fi
}

ui_choose_components() {
  local defaults="${1:-niri,noctalia,lazyvim,btop}"
  ui_checklist "Components" "Choose the core applications and managed configurations to install." "$defaults" \
    niri "Scrolling Wayland compositor" noctalia "Noctalia v5 desktop shell" \
    lazyvim "Neovim with the bundled LazyVim config" btop "btop and its theme"
}

ui_choose_features() {
  local defaults="${1:-}"
  ui_checklist "Optional features" "Choose independent desktop integrations and convenience tools." "$defaults" \
    extras "Desktop integration utilities" wallpapers "Bundled wallpaper collection" \
    keybind-creator "Launcher-accessible custom keybind creator" \
    steam-shortcuts "Steam desktop-shortcut generator" autologin "Automatic Niri login (security confirmation follows)"
}

ui_choose_plugins() {
  local defaults="${1:-}"
  ui_checklist "Noctalia plugins" "Choose the Noctalia widgets and integrations to install or retain." "$defaults" \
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
  local prompt="$1" answer status=1 source="$UI_BACKEND"
  if [[ "$ASSUME_YES" == true ]]; then
    diagnostics_log DECISION "answer=yes source=assume-yes prompt=$prompt"
    return 0
  fi
  if [[ "$NON_INTERACTIVE" == true ]]; then
    diagnostics_log DECISION "answer=no source=non-interactive-default prompt=$prompt"
    return 1
  fi
  if [[ "$UI_BACKEND" == dialog ]]; then
    dialog --title "Confirm" --yesno "$prompt" 10 72 && status=0 || status=$?
  elif [[ "$UI_BACKEND" == whiptail ]]; then
    whiptail --title "Confirm" --yesno "$prompt" 10 72 && status=0 || status=$?
  else
    printf '%s [y/N] ' "$prompt"; read -r answer
    [[ "$answer" =~ ^[Yy]$ ]] && status=0 || status=1
    source=plain
  fi
  if ((status == 0)); then diagnostics_log DECISION "answer=yes source=$source prompt=$prompt"
  else diagnostics_log DECISION "answer=no source=$source status=$status prompt=$prompt"; fi
  return "$status"
}

ui_summary() {
  info "Installation complete."
  info "Run ./verify.sh to inspect the installation."
  info "Backups: $STATE_ROOT/backups"
}
