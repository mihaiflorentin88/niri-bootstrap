#!/usr/bin/env bash

command_exists() { command -v "$1" >/dev/null 2>&1; }

check_privilege_tool() {
  ((EUID == 0)) && return 0
  command_exists sudo || die "sudo is required for package and system integration changes. Install or configure sudo, then rerun."
  if [[ "${DRY_RUN:-false}" == true ]]; then
    info "Dry run: sudo authentication was not requested."
  else
    info "Validating sudo access before creating backups or changing the system."
    diagnostics_run sudo -v || die "sudo authentication failed; no installation changes were started."
  fi
}

package_installed() {
  local pkg="$1"
  local status=1
  case "$DISTRO_FAMILY" in
    arch) pacman -Q "$pkg" >/dev/null 2>&1 && status=0 ;;
    fedora) rpm -q "$pkg" >/dev/null 2>&1 && status=0 ;;
    debian) dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'ok installed' && status=0 ;;
    opensuse) rpm -q "$pkg" >/dev/null 2>&1 && status=0 ;;
    void) xbps-query -p pkgver "$pkg" >/dev/null 2>&1 && status=0 ;;
    nixos) command_exists "${pkg%%.*}" && status=0 ;;
  esac
  diagnostics_log PACKAGE "installed-check package=$pkg result=$([[ $status -eq 0 ]] && printf yes || printf no)"
  return "$status"
}

package_available() {
  local pkg="$1"
  local status=1
  case "$DISTRO_FAMILY" in
    arch) pacman -Si "$pkg" >/dev/null 2>&1 && status=0 ;;
    fedora) { dnf -q list --available "$pkg" >/dev/null 2>&1 || rpm -q "$pkg" >/dev/null 2>&1; } && status=0 ;;
    debian) apt-cache show "$pkg" >/dev/null 2>&1 && status=0 ;;
    opensuse) zypper --non-interactive search --match-exact "$pkg" 2>/dev/null | grep -q "| $pkg " && status=0 ;;
    void) xbps-query -Rs "^${pkg}-[0-9]" >/dev/null 2>&1 && status=0 ;;
    nixos) status=0 ;;
  esac
  diagnostics_log PACKAGE "repository-check package=$pkg result=$([[ $status -eq 0 ]] && printf available || printf unavailable)"
  return "$status"
}

check_network_tools() {
  command_exists curl || command_exists wget || warn "Neither curl nor wget is installed; upstream fallbacks will be unavailable."
  command_exists git || warn "git is not installed; LazyVim and plugin downloads require it."
}

check_supported_platform() {
  case "$DISTRO_FAMILY" in
    arch|fedora|debian|opensuse|void|nixos) ;;
    *) die "Unsupported distribution '$DISTRO_ID'. See docs/supported-distros.md." ;;
  esac
  case "$(uname -m)" in x86_64|aarch64) ;; *) die "Unsupported architecture: $(uname -m)" ;; esac
}

check_config_source() {
  local source="$1" pattern status=0
  [[ -e "$source" ]] || die "Missing repository configuration: $source"
  local -a patterns=(
    '/home/[A-Za-z0-9._-]+'
    'BEGIN (RSA |OPENSSH |EC )?PRIVATE KEY'
    '(api[_-]?key|access[_-]?token|client[_-]?secret|password)[[:space:]]*[:=][[:space:]]*[^"[:space:]]+'
    '([0-9]{1,3}\.){3}[0-9]{1,3}'
    '@[A-Za-z0-9._-]+\.[A-Za-z]{2,}'
  )
  for pattern in "${patterns[@]}"; do
    if command_exists rg; then
      rg -n -i --hidden "$pattern" "$source" >/dev/null 2>&1 && status=1
    else
      grep -REI "$pattern" "$source" >/dev/null 2>&1 && status=1
    fi
  done
  ((status == 0)) || die "Privacy check rejected configuration source: $source"
}
