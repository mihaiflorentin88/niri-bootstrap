#!/usr/bin/env bash

detect_display_manager() {
  local service="/etc/systemd/system/display-manager.service" target=""
  [[ -L "$service" ]] && target="$(readlink -- "$service")"
  case "$target" in *gdm*) printf gdm ;; *sddm*) printf sddm ;; *greetd*) printf greetd ;; *) printf unknown ;; esac
}

configure_autologin() {
  local dm user_name
  dm="$(detect_display_manager)"
  user_name="$(id -un)"
  [[ "$user_name" != root ]] || die "Autologin cannot target root."
  ui_confirm "Enable Niri autologin for '$user_name' through $dm? Anyone with physical access can enter the session." || { info "Autologin skipped."; return; }
  case "$dm" in
    sddm) configure_sddm_autologin "$user_name" ;;
    greetd) configure_greetd_autologin "$user_name" ;;
    gdm) configure_gdm_autologin "$user_name" ;;
    *) die "Could not safely detect GDM, SDDM, or greetd." ;;
  esac
  AUTOLOGIN_STATE=enabled
}

remember_autologin_baseline() {
  local target="$1" baseline
  baseline="$STATE_ROOT/autologin-baseline/${target#/}"
  [[ -e "$STATE_ROOT/autologin-target" ]] || {
    safe_mkdir "$(dirname -- "$baseline")"
    [[ -e "$target" ]] && run_root cp -a -- "$target" "$baseline"
    if [[ "$DRY_RUN" == false ]]; then printf '%s\n' "$target" >"$STATE_ROOT/autologin-target"; fi
  }
}

disable_autologin() {
  local target="" baseline
  [[ -r "$STATE_ROOT/autologin-target" ]] && read -r target <"$STATE_ROOT/autologin-target"
  if [[ -z "$target" ]]; then
    target=/etc/sddm.conf.d/90-niri-bootstrap-autologin.conf
    [[ -e "$target" ]] || { info "No bootstrap-managed autologin configuration was found."; AUTOLOGIN_STATE=disabled; return; }
  fi
  case "$target" in /etc/gdm/*|/etc/gdm3/*|/etc/greetd/*|/etc/sddm.conf.d/90-niri-bootstrap-autologin.conf) ;; *) die "Unsafe recorded autologin target: $target" ;; esac
  backup_path "$target"
  baseline="$STATE_ROOT/autologin-baseline/${target#/}"
  if [[ -e "$baseline" ]]; then
    run_root install -Dm600 "$baseline" "$target"
  else
    run_root rm -f -- "$target"
  fi
  [[ "$DRY_RUN" == true ]] || rm -f -- "$STATE_ROOT/autologin-target"
  AUTOLOGIN_STATE=disabled
  info "Disabled bootstrap-managed autologin."
}

configure_sddm_autologin() {
  local user_name="$1" target=/etc/sddm.conf.d/90-niri-bootstrap-autologin.conf tmp
  backup_path "$target"
  remember_autologin_baseline "$target"
  tmp="$(mktemp)"
  printf '[Autologin]\nUser=%s\nSession=niri.desktop\nRelogin=false\n' "$user_name" >"$tmp"
  run_root install -Dm600 "$tmp" "$target"
  rm -f -- "$tmp"
}

configure_greetd_autologin() {
  local user_name="$1" target=/etc/greetd/config.toml tmp
  backup_path "$target"
  remember_autologin_baseline "$target"
  tmp="$(mktemp)"
  if [[ -f "$target" ]]; then
    awk '
      /^\[initial_session\][[:space:]]*$/ { skipping=1; next }
      /^\[/ { skipping=0 }
      !skipping { print }
    ' "$target" >"$tmp"
  fi
  printf '\n[initial_session]\ncommand = "niri-session"\nuser = "%s"\n' "$user_name" >>"$tmp"
  run_root install -Dm600 "$tmp" "$target"
  rm -f -- "$tmp"
}

configure_gdm_autologin() {
  local user_name="$1" target tmp
  if [[ -f /etc/gdm3/custom.conf ]]; then target=/etc/gdm3/custom.conf; else target=/etc/gdm/custom.conf; fi
  backup_path "$target"
  remember_autologin_baseline "$target"
  tmp="$(mktemp)"
  if [[ -f "$target" ]]; then
    sed -E '/^[[:space:]]*AutomaticLogin(Enable)?[[:space:]]*=/d' "$target" >"$tmp"
  else
    printf '[daemon]\n' >"$tmp"
  fi
  sed -i -E "/^\[daemon\]/a AutomaticLoginEnable=True\nAutomaticLogin=$user_name" "$tmp"
  run_root install -Dm600 "$tmp" "$target"
  rm -f -- "$tmp"
  warn "GDM autologin uses its default Wayland session. Select Niri once if GDM has not stored it for this user."
}
