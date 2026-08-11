#!/usr/bin/env bash
set -Eeuo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/diagnostics.sh
source "$script_dir/../lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init niri-source "$@"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR

distro=""
dry_run=false
while (($#)); do
  case "$1" in
    --distro) shift; distro="$1" ;;
    --dry-run) dry_run=true ;;
    -v|--verbose) VERBOSE=true ;;
    -h|--help) printf 'Usage: scripts/install-niri-source.sh --distro FAMILY [--dry-run] [--verbose]\n'; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
  esac
  shift
done
[[ -n "$distro" ]] || { printf '%s\n' '--distro is required' >&2; exit 2; }
diagnostics_record_options "distro=$distro dry_run=$dry_run"

run() { if [[ "$dry_run" == true ]]; then printf '[dry-run]'; printf ' %q' "$@"; printf '\n'; else diagnostics_run "$@"; fi; }
root() { if ((EUID == 0)); then run "$@"; else run sudo "$@"; fi; }

# shellcheck disable=SC1091
source "$script_dir/lib/source-dependencies.sh"

case "$distro" in
  debian) install_source_dependencies "$distro" gcc clang cargo rustc git libudev-dev libgbm-dev libxkbcommon-dev libegl1-mesa-dev libwayland-dev libinput-dev libdbus-1-dev libsystemd-dev libseat-dev libpipewire-0.3-dev libpango1.0-dev libdisplay-info-dev ;;
  fedora) install_source_dependencies "$distro" gcc cargo rust git libudev-devel libgbm-devel libxkbcommon-devel wayland-devel libinput-devel dbus-devel systemd-devel libseat-devel pipewire-devel pango-devel cairo-gobject-devel clang libdisplay-info-devel ;;
  opensuse) install_source_dependencies "$distro" gcc cargo rust git systemd-devel Mesa-libgbm-devel libxkbcommon-devel wayland-devel libinput-devel dbus-1-devel libseat-devel pipewire-devel pango-devel libdisplay-info-devel ;;
  void) install_source_dependencies "$distro" base-devel cargo rust git eudev-libudev-devel MesaLib-devel libxkbcommon-devel wayland-devel libinput-devel dbus-devel elogind-devel libseat-devel pipewire-devel pango-devel libdisplay-info-devel ;;
  arch) install_source_dependencies "$distro" base-devel cargo rust git wayland libinput libxkbcommon libpipewire pango libdisplay-info ;;
esac

if [[ "$dry_run" == true ]]; then printf '[dry-run] build latest niri release and install resources\n'; exit 0; fi

build_dir="$(mktemp -d)"
trap 'status=$?; rm -rf -- "$build_dir"; diagnostics_exit_handler "$status"' EXIT
latest_tag="$(git ls-remote --tags --refs https://github.com/niri-wm/niri.git 'refs/tags/v*' | sed 's#.*refs/tags/##' | sort -V | tail -1)"
[[ -n "$latest_tag" ]] || { printf 'Could not determine latest Niri release.\n' >&2; exit 1; }
git clone --depth 1 --branch "$latest_tag" https://github.com/niri-wm/niri.git "$build_dir/niri"
cargo build --locked --release --manifest-path "$build_dir/niri/Cargo.toml"
root install -Dm755 "$build_dir/niri/target/release/niri" /usr/local/bin/niri
root install -Dm755 "$build_dir/niri/resources/niri-session" /usr/local/bin/niri-session
root install -Dm644 "$build_dir/niri/resources/niri.desktop" /usr/local/share/wayland-sessions/niri.desktop
root install -Dm644 "$build_dir/niri/resources/niri-portals.conf" /usr/local/share/xdg-desktop-portal/niri-portals.conf
if [[ -f "$build_dir/niri/resources/niri.service" ]]; then root install -Dm644 "$build_dir/niri/resources/niri.service" /etc/systemd/user/niri.service; fi
if [[ -f "$build_dir/niri/resources/niri-shutdown.target" ]]; then root install -Dm644 "$build_dir/niri/resources/niri-shutdown.target" /etc/systemd/user/niri-shutdown.target; fi
