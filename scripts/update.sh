#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly PROJECT_ROOT
source "$PROJECT_ROOT/lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init update "$@"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR
# Support direct invocation as well as the root wrapper.
# shellcheck disable=SC1091
source "$PROJECT_ROOT/scripts/lib/self-update.sh"
self_update_checkout "$PROJECT_ROOT" "$PROJECT_ROOT/scripts/update.sh" "$@"
source "$PROJECT_ROOT/lib/common.sh"
source "$PROJECT_ROOT/lib/state.sh"
source "$PROJECT_ROOT/lib/checks.sh"
source "$PROJECT_ROOT/lib/distro.sh"
source "$PROJECT_ROOT/lib/ui.sh"
source "$PROJECT_ROOT/lib/backup.sh"
source "$PROJECT_ROOT/lib/packages.sh"
source "$PROJECT_ROOT/lib/config.sh"
source "$PROJECT_ROOT/lib/features.sh"
source "$PROJECT_ROOT/lib/autologin.sh"
source "$PROJECT_ROOT/lib/workflow.sh"

DRY_RUN=false
NON_INTERACTIVE=false
ASSUME_YES=false
CONFLICT_POLICY=replace
NIRI_BOOTSTRAP_UPGRADE=false
COMPONENTS=""
FEATURES=""
PLUGINS=""
UPDATES=""
AUTOLOGIN_REQUEST=keep
DISABLE_PACKAGE_UPDATES=false

while (($#)); do
  case "$1" in
    --dry-run) DRY_RUN=true ;;
    -v|--verbose) VERBOSE=true ;;
    --no-self-update) ;;
    --non-interactive) NON_INTERACTIVE=true ;;
    --yes) ASSUME_YES=true ;;
    --components) shift; COMPONENTS="${1:?--components needs a value}" ;;
    --features) shift; FEATURES="${1:?--features needs a value}" ;;
    --plugins) shift; PLUGINS="${1:?--plugins needs a value}" ;;
    --updates) shift; UPDATES="${1:?--updates needs a value}" ;;
    --autologin) shift; AUTOLOGIN_REQUEST="${1:?--autologin needs keep, enable, or disable}" ;;
    --select-all)
      COMPONENTS="${ALL_COMPONENTS// /,}"; FEATURES="${ALL_FEATURES// /,},autologin"
      PLUGINS="${ALL_PLUGINS// /,}"; UPDATES="${ALL_UPDATE_TASKS// /,}"
      ;;
    --no-packages) DISABLE_PACKAGE_UPDATES=true ;;
    -h|--help)
      printf 'Usage: update.sh [--dry-run] [--verbose] [--no-self-update] [--non-interactive] [--yes] [--components LIST] [--features LIST] [--plugins LIST] [--updates LIST] [--autologin keep|enable|disable] [--select-all] [--no-packages]\n'
      print_selection_help
      exit 0
      ;;
    *) die "Unknown option: $1" ;;
  esac
  shift
done

diagnostics_record_options "dry_run=$DRY_RUN non_interactive=$NON_INTERACTIVE assume_yes=$ASSUME_YES components=${COMPONENTS:-wizard} features=${FEATURES:-wizard} plugins=${PLUGINS:-wizard} updates=${UPDATES:-wizard} autologin=$AUTOLOGIN_REQUEST no_packages=$DISABLE_PACKAGE_UPDATES"
trap 'on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR
diagnostics_set_stage preflight
require_non_root
detect_platform
diagnostics_record_platform
init_ui
check_supported_platform
[[ "$DISTRO_FAMILY" != nixos ]] || die "NixOS is declarative: update the repository flake input, then rebuild NixOS and Home Manager."
diagnostics_set_stage selections
prepare_selections update
check_privilege_tool
if update_task_selected packages && [[ "$DISABLE_PACKAGE_UPDATES" == false ]]; then NIRI_BOOTSTRAP_UPGRADE=true; fi
diagnostics_set_stage backup
create_backup_set "update" "Backup made immediately before refreshing managed packages and configuration"
backup_install_state
backup_selected_config_roots

# Always reconcile package presence for the selected components. With upgrades
# disabled, install_packages performs an installed-state preflight and skips
# every package already present; this still lets update add a newly selected
# component and only its missing dependencies.
diagnostics_set_stage packages
install_selected_packages
diagnostics_set_stage configuration
update_selected_configs
diagnostics_set_stage features
install_selected_features
update_lazyvim_plugins_if_selected
diagnostics_set_stage autologin
apply_autologin_selection
diagnostics_set_stage state
write_install_manifest
commit_install_state update
diagnostics_set_stage reload
reload_selected_configuration
info "Update complete. User-owned configuration files were not modified."
