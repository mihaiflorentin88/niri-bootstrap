#!/usr/bin/env bash

command_exists() { command -v "$1" >/dev/null 2>&1; }

package_installed() {
  local pkg="$1"
  case "$DISTRO_FAMILY" in
    arch) pacman -Q "$pkg" >/dev/null 2>&1 ;;
    fedora) rpm -q "$pkg" >/dev/null 2>&1 ;;
    debian) dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'ok installed' ;;
    opensuse) rpm -q "$pkg" >/dev/null 2>&1 ;;
    void) xbps-query -p pkgver "$pkg" >/dev/null 2>&1 ;;
    nixos) command_exists "${pkg%%.*}" ;;
    *) return 1 ;;
  esac
}

package_available() {
  local pkg="$1"
  case "$DISTRO_FAMILY" in
    arch) pacman -Si "$pkg" >/dev/null 2>&1 ;;
    fedora) dnf -q list --available "$pkg" >/dev/null 2>&1 || rpm -q "$pkg" >/dev/null 2>&1 ;;
    debian) apt-cache show "$pkg" >/dev/null 2>&1 ;;
    opensuse) zypper --non-interactive search --match-exact "$pkg" 2>/dev/null | grep -q "| $pkg " ;;
    void) xbps-query -Rs "^${pkg}-[0-9]" >/dev/null 2>&1 ;;
    nixos) return 0 ;;
    *) return 1 ;;
  esac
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
