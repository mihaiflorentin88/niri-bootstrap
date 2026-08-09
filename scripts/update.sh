#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly PROJECT_ROOT
# Support direct invocation as well as the root wrapper.
# shellcheck disable=SC1091
source "$PROJECT_ROOT/scripts/lib/self-update.sh"
self_update_checkout "$PROJECT_ROOT" "$PROJECT_ROOT/scripts/update.sh" "$@"
source "$PROJECT_ROOT/lib/common.sh"
source "$PROJECT_ROOT/lib/checks.sh"
source "$PROJECT_ROOT/lib/distro.sh"
source "$PROJECT_ROOT/lib/ui.sh"
source "$PROJECT_ROOT/lib/backup.sh"
source "$PROJECT_ROOT/lib/packages.sh"
source "$PROJECT_ROOT/lib/config.sh"

DRY_RUN=false
NON_INTERACTIVE=false
ASSUME_YES=false
CONFLICT_POLICY=replace
NIRI_BOOTSTRAP_UPGRADE=true
COMPONENTS="niri,noctalia,lazyvim,btop"

while (($#)); do
  case "$1" in
    --dry-run) DRY_RUN=true ;;
    --no-self-update) ;;
    --non-interactive) NON_INTERACTIVE=true ;;
    --yes) ASSUME_YES=true ;;
    --components) shift; COMPONENTS="${1:?--components needs a value}" ;;
    --no-packages) NIRI_BOOTSTRAP_UPGRADE=false ;;
    -h|--help)
      printf 'Usage: update.sh [--dry-run] [--no-self-update] [--non-interactive] [--yes] [--components LIST] [--no-packages]\n'
      exit 0
      ;;
    *) die "Unknown option: $1" ;;
  esac
  shift
done

require_non_root
detect_platform
init_ui
check_supported_platform
[[ "$DISTRO_FAMILY" != nixos ]] || die "NixOS is declarative: update the repository flake input, then rebuild NixOS and Home Manager."
normalize_components "$COMPONENTS"
create_backup_set "update" "Backup made immediately before refreshing managed packages and configuration"
backup_selected_config_roots

if [[ "$NIRI_BOOTSTRAP_UPGRADE" == true ]]; then install_selected_packages; fi
update_selected_configs
update_supporting_assets
install_noctalia_plugins_if_selected
update_lazyvim_plugins_if_selected
write_install_manifest
reload_selected_configuration
info "Update complete. User-owned configuration files were not modified."
