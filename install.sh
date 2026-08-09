#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
readonly PROJECT_ROOT
# shellcheck disable=SC1091
source "$PROJECT_ROOT/scripts/lib/self-update.sh"
self_update_checkout "$PROJECT_ROOT" "$PROJECT_ROOT/install.sh" "$@"
# shellcheck source=lib/common.sh
source "$PROJECT_ROOT/lib/common.sh"
source "$PROJECT_ROOT/lib/checks.sh"
source "$PROJECT_ROOT/lib/distro.sh"
source "$PROJECT_ROOT/lib/ui.sh"
source "$PROJECT_ROOT/lib/backup.sh"
source "$PROJECT_ROOT/lib/packages.sh"
source "$PROJECT_ROOT/lib/config.sh"
source "$PROJECT_ROOT/lib/autologin.sh"

DRY_RUN=false
NON_INTERACTIVE=false
ASSUME_YES=false
ENABLE_AUTOLOGIN=false
CONFLICT_POLICY="ask"
COMPONENTS=""

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Options:
  --dry-run                 Print actions without changing the system
  --no-self-update          Do not run git pull before starting
  --non-interactive         Do not prompt (existing configs are skipped)
  --yes                     Accept normal confirmations
  --components LIST         Comma-separated: niri,noctalia,lazyvim,btop,extras
  --autologin               Offer display-manager autologin configuration
  --conflict POLICY         ask,skip,replace (default: ask)
  --no-color                Disable colored output
  -h, --help                Show this help
EOF
}

parse_args() {
  while (($#)); do
    case "$1" in
      --dry-run) DRY_RUN=true ;;
      --no-self-update) ;;
      --non-interactive) NON_INTERACTIVE=true; CONFLICT_POLICY="skip" ;;
      --yes) ASSUME_YES=true ;;
      --autologin) ENABLE_AUTOLOGIN=true ;;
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
  require_non_root
  detect_platform
  init_ui
  check_supported_platform
  check_network_tools

  ui_welcome
  if [[ -z "$COMPONENTS" ]]; then
    COMPONENTS="$(ui_choose_components)"
  fi
  normalize_components "$COMPONENTS"

  if [[ "$NON_INTERACTIVE" == false ]]; then
    ENABLE_AUTOLOGIN="$(ui_choose_autologin "$ENABLE_AUTOLOGIN")"
  fi

  create_backup_set "clean-install" "Initial installation or explicit reinstall of selected components"
  install_selected_packages
  deploy_selected_configs
  configure_selected_services
  install_noctalia_plugins_if_selected

  if [[ "$ENABLE_AUTOLOGIN" == true ]]; then
    configure_autologin
  fi

  write_install_manifest
  reload_selected_configuration
  ui_summary
}

trap 'on_error "$LINENO" "$?"' ERR
main "$@"
