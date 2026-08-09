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
}

configure_sddm_autologin() {
  local user_name="$1" target=/etc/sddm.conf.d/90-niri-bootstrap-autologin.conf tmp
  backup_path "$target"
  tmp="$(mktemp)"
  printf '[Autologin]\nUser=%s\nSession=niri.desktop\nRelogin=false\n' "$user_name" >"$tmp"
  run_root install -Dm600 "$tmp" "$target"
  rm -f -- "$tmp"
}

configure_greetd_autologin() {
  local user_name="$1" target=/etc/greetd/config.toml tmp
  backup_path "$target"
  tmp="$(mktemp)"
  printf '[terminal]\nvt = 1\n\n[initial_session]\ncommand = "niri-session"\nuser = "%s"\n\n[default_session]\ncommand = "tuigreet --cmd niri-session"\nuser = "greeter"\n' "$user_name" >"$tmp"
  run_root install -Dm600 "$tmp" "$target"
  rm -f -- "$tmp"
}

configure_gdm_autologin() {
  local user_name="$1" target
  if [[ -f /etc/gdm3/custom.conf ]]; then target=/etc/gdm3/custom.conf; else target=/etc/gdm/custom.conf; fi
  backup_path "$target"
  run_root sed -i -E "/^\[daemon\]/a AutomaticLoginEnable=True\nAutomaticLogin=$user_name" "$target"
  warn "GDM autologin uses its default Wayland session. Select Niri once if GDM has not stored it for this user."
}
