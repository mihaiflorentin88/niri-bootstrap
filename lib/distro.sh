#!/usr/bin/env bash

DISTRO_ID=""
DISTRO_VERSION=""
DISTRO_FAMILY=""

detect_platform() {
  [[ -r /etc/os-release ]] || die "Cannot read /etc/os-release."
  # shellcheck disable=SC1091
  source /etc/os-release
  DISTRO_ID="${ID,,}"
  DISTRO_VERSION="${VERSION_ID:-rolling}"
  local like=" ${ID_LIKE:-} "
  case "$DISTRO_ID" in
    arch|manjaro|endeavouros|cachyos) DISTRO_FAMILY=arch ;;
    fedora|nobara) DISTRO_FAMILY=fedora ;;
    debian|ubuntu|linuxmint|pop) DISTRO_FAMILY=debian ;;
    opensuse-tumbleweed|opensuse-slowroll) DISTRO_FAMILY=opensuse ;;
    void) DISTRO_FAMILY=void ;;
    nixos) DISTRO_FAMILY=nixos ;;
    *)
      case "$like" in
        *" arch "*) DISTRO_FAMILY=arch ;;
        *" fedora "*) DISTRO_FAMILY=fedora ;;
        *" debian "*|*" ubuntu "*) DISTRO_FAMILY=debian ;;
        *" suse "*) DISTRO_FAMILY=opensuse ;;
        *) DISTRO_FAMILY=unknown ;;
      esac
      ;;
  esac
}
