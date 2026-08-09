#!/usr/bin/env bash

# Shared by the standalone official-source installers. The caller provides the
# root() wrapper and sets dry_run. Every dependency is queried before any
# package-manager install command is assembled.

source_dependency_installed() {
  local family="$1" package="$2"
  case "$family" in
    arch) pacman -Q "$package" >/dev/null 2>&1 ;;
    fedora|opensuse) rpm -q "$package" >/dev/null 2>&1 ;;
    debian) dpkg-query -W -f='${Status}' "$package" 2>/dev/null | grep -q 'ok installed' ;;
    void) xbps-query -p pkgver "$package" >/dev/null 2>&1 ;;
    *) return 1 ;;
  esac
}

install_source_dependencies() {
  local family="$1"
  shift
  local package
  local -a missing=()

  for package in "$@"; do
    if source_dependency_installed "$family" "$package"; then
      printf 'Already installed; skipping source dependency: %s\n' "$package"
    else
      printf 'Not installed; source build requires: %s\n' "$package"
      missing+=("$package")
    fi
  done

  ((${#missing[@]})) || return 0
  case "$family" in
    arch) root pacman -Syu --needed --noconfirm "${missing[@]}" ;;
    fedora) root dnf install -y "${missing[@]}" ;;
    debian) root apt-get install -y "${missing[@]}" ;;
    opensuse) root zypper --non-interactive install "${missing[@]}" ;;
    void) root xbps-install -y "${missing[@]}" ;;
    *) printf 'Unsupported source dependency family: %s\n' "$family" >&2; return 1 ;;
  esac
}
