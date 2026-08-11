#!/usr/bin/env bash
set -Eeuo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/diagnostics.sh
source "$script_dir/../lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init noctalia-source "$@"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR

distro=""
dry_run=false
while (($#)); do
  case "$1" in
    --distro) shift; distro="$1" ;;
    --dry-run) dry_run=true ;;
    -v|--verbose) VERBOSE=true ;;
    -h|--help) printf 'Usage: scripts/install-noctalia-source.sh --distro FAMILY [--dry-run] [--verbose]\n'; exit 0 ;;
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
  debian)
    install_source_dependencies "$distro" just meson g++ git libwayland-dev wayland-protocols libegl-dev libgles-dev libfreetype-dev libfontconfig-dev libcairo2-dev libpango1.0-dev libharfbuzz-dev libxkbcommon-dev libglib2.0-dev libsecret-1-dev libsodium-dev libsdbus-c++-dev libpipewire-0.3-dev libwireplumber-0.5-dev libpam0g-dev libpolkit-agent-1-dev libpolkit-gobject-1-dev libcurl4-openssl-dev libwebp-dev libjxl-dev libsndfile1-dev librsvg2-dev libqalculate-dev libxml2-dev libmd4c-dev libtomlplusplus-dev libical-dev nlohmann-json3-dev libstb-dev libjemalloc-dev
    ;;
  fedora)
    install_source_dependencies "$distro" meson gcc-c++ just git wayland-devel wayland-protocols-devel libEGL-devel mesa-libGLES-devel freetype-devel fontconfig-devel cairo-devel pango-devel harfbuzz-devel libxkbcommon-devel glib2-devel libsecret-devel libsodium-devel sdbus-cpp-devel pipewire-devel wireplumber-devel pam-devel polkit-devel libcurl-devel libwebp-devel libjxl-devel libsndfile-devel librsvg2-devel libqalculate-devel libxml2-devel md4c-devel tomlplusplus-devel libical-devel json-devel stb_image_resize2-devel stb_image_write-devel jemalloc-devel
    ;;
  opensuse)
    install_source_dependencies "$distro" meson gcc-c++ just git wayland-devel wayland-protocols-devel Mesa-libEGL-devel Mesa-libGLESv2-devel freetype2-devel fontconfig-devel cairo-devel pango-devel harfbuzz-devel libxkbcommon-devel glib2-devel libsecret-devel libsodium-devel sdbus-cpp-devel pipewire-devel wireplumber-devel pam-devel polkit-devel libcurl-devel libwebp-devel libjxl-devel libsndfile-devel librsvg-devel libqalculate-devel libxml2-devel md4c-devel tomlplusplus-devel libical-devel nlohmann_json-devel stb-devel jemalloc-devel
    ;;
  void)
    install_source_dependencies "$distro" meson ninja pkg-config git just wayland-devel wayland-protocols libepoxy-devel MesaLib-devel libglvnd-devel cairo-devel pango-devel fontconfig-devel freetype-devel harfbuzz-devel libxkbcommon-devel pipewire-devel wireplumber-devel libsecret-devel libsodium-devel libcurl-devel pam-devel libwebp-devel libjxl-devel libsndfile-devel basu-devel sdbus-c++-devel libmd4c-devel tomlplusplus-devel libical-devel json-c++ stb polkit-devel librsvg-devel libqalculate-devel libxml2-devel jemalloc-devel
    ;;
  arch)
    install_source_dependencies "$distro" meson gcc just git wayland wayland-protocols libglvnd freetype2 fontconfig cairo pango harfbuzz libxkbcommon glib2 libsecret libsodium sdbus-cpp libpipewire wireplumber polkit pam curl libwebp libjxl libsndfile librsvg libqalculate libxml2 md4c tomlplusplus libical nlohmann-json stb jemalloc
    ;;
esac

if [[ "$dry_run" == true ]]; then printf '[dry-run] build newest Noctalia v5 source and install to /usr/local\n'; exit 0; fi

build_dir="$(mktemp -d)"
trap 'status=$?; rm -rf -- "$build_dir"; diagnostics_exit_handler "$status"' EXIT
latest_tag="$(git ls-remote --tags --refs https://github.com/noctalia-dev/noctalia.git 'refs/tags/v*' | sed 's#.*refs/tags/##' | sort -V | tail -1)"
[[ -n "$latest_tag" ]] || { printf 'Could not determine the latest Noctalia v5 release.\n' >&2; exit 1; }
git clone --depth 1 --branch "$latest_tag" https://github.com/noctalia-dev/noctalia.git "$build_dir/noctalia"
(
  cd "$build_dir/noctalia" || exit 1
  just configure release
  just build release
  root just install release
)
