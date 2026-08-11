#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
readonly PROJECT_ROOT
source "$PROJECT_ROOT/lib/diagnostics.sh"
diagnostics_parse_early "$@"
diagnostics_init install "$@"
trap 'diagnostics_on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR
# shellcheck disable=SC1091
source "$PROJECT_ROOT/scripts/lib/self-update.sh"
self_update_checkout "$PROJECT_ROOT" "$PROJECT_ROOT/install.sh" "$@"
# shellcheck source=lib/common.sh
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
ENABLE_AUTOLOGIN=false
CONFLICT_POLICY="ask"
COMPONENTS=""
FEATURES=""
PLUGINS=""
UPDATES=""
AUTOLOGIN_REQUEST=keep

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Options:
  --dry-run                 Print actions without changing the system
  -v, --verbose             Print commands and save a sanitized diagnostic log
  --no-self-update          Do not run git pull before starting
  --non-interactive         Do not prompt (existing configs are skipped)
  --yes                     Accept normal confirmations
  --components LIST         Comma-separated: niri,noctalia,lazyvim,btop
  --features LIST           Comma-separated optional feature ids
  --plugins LIST            Comma-separated Noctalia plugin ids
  --updates LIST            Optional update tasks
  --select-all              Select every component, feature, and plugin
  --autologin               Offer display-manager autologin configuration
  --conflict POLICY         ask,skip,replace (default: ask)
  --no-color                Disable colored output
  -h, --help                Show this help
EOF
  print_selection_help
}

parse_args() {
  while (($#)); do
    case "$1" in
      --dry-run) DRY_RUN=true ;;
      -v|--verbose) VERBOSE=true ;;
      --no-self-update) ;;
      --non-interactive) NON_INTERACTIVE=true; CONFLICT_POLICY="skip" ;;
      --yes) ASSUME_YES=true ;;
      --autologin) ENABLE_AUTOLOGIN=true; AUTOLOGIN_REQUEST=enable ;;
      --features) shift; [[ $# -gt 0 ]] || die "--features needs a value"; FEATURES="$1" ;;
      --plugins) shift; [[ $# -gt 0 ]] || die "--plugins needs a value"; PLUGINS="$1" ;;
      --updates) shift; [[ $# -gt 0 ]] || die "--updates needs a value"; UPDATES="$1" ;;
      --select-all)
        COMPONENTS="${ALL_COMPONENTS// /,}"; FEATURES="${ALL_FEATURES// /,},autologin"
        PLUGINS="${ALL_PLUGINS// /,}"; UPDATES="${ALL_UPDATE_TASKS// /,}"
        ;;
      --no-color) NO_COLOR=1 ;;
      --components) shift; [[ $# -gt 0 ]] || die "--components needs a value"; COMPONENTS="$1" ;;
      --conflict) shift; [[ $# -gt 0 ]] || die "--conflict needs a value"; CONFLICT_POLICY="$1" ;;
      -h|--help) usage; exit 0 ;;
      *) die "Unknown option: $1" ;;
    esac
    shift
  done
  case "$CONFLICT_POLICY" in ask|skip|replace) ;; *) die "Invalid conflict policy: $CONFLICT_POLICY" ;; esac
}

main() {
  parse_args "$@"
  diagnostics_record_options "dry_run=$DRY_RUN non_interactive=$NON_INTERACTIVE assume_yes=$ASSUME_YES conflict=$CONFLICT_POLICY components=${COMPONENTS:-wizard} features=${FEATURES:-wizard} plugins=${PLUGINS:-wizard} updates=${UPDATES:-wizard} autologin=$AUTOLOGIN_REQUEST"
  diagnostics_set_stage preflight
  require_non_root
  detect_platform
  diagnostics_record_platform
  init_ui
  check_supported_platform
  check_network_tools

  ui_welcome
  diagnostics_set_stage selections
  prepare_selections install
  check_privilege_tool

  diagnostics_set_stage backup
  create_backup_set "clean-install" "Initial installation or explicit reinstall of selected components"
  backup_install_state
  diagnostics_set_stage packages
  install_selected_packages
  diagnostics_set_stage configuration
  deploy_selected_configs
  diagnostics_set_stage services
  configure_selected_services
  diagnostics_set_stage features
  install_selected_features
  diagnostics_set_stage autologin
  apply_autologin_selection

  diagnostics_set_stage state
  write_install_manifest
  commit_install_state install
  diagnostics_set_stage reload
  reload_selected_configuration
  ui_summary
}

trap 'on_error "$LINENO" "$?" "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR
main "$@"
