#!/usr/bin/env bash

declare -Ag PACKAGE_MAP=()
CACHYOS_REPO_OFFERED=false

cachyos_repositories_configured() {
  if command_exists pacman-conf && pacman-conf --repo-list 2>/dev/null | grep -Eq '^cachyos($|-)'; then
    return 0
  fi
  grep -Eq '^[[:space:]]*\[cachyos(-[^]]*)?\][[:space:]]*$' /etc/pacman.conf 2>/dev/null
}

validate_repository_archive() {
  local archive="$1" entry listing
  tar -tJf "$archive" >/dev/null 2>&1 || return 1
  while IFS= read -r entry; do
    case "$entry" in
      /*|../*|*/../*|*/..) return 1 ;;
    esac
  done < <(tar -tJf "$archive")
  while IFS= read -r listing; do
    case "${listing:0:1}" in l|h) return 1 ;; esac
  done < <(tar -tvJf "$archive")
}

install_cachyos_repositories() {
  local archive_url=https://mirror.cachyos.org/cachyos-repo.tar.xz
  local work_dir archive installer installer_count
  if cachyos_repositories_configured; then
    diagnostics_log REPOSITORY "cachyos action=skip reason=already-configured"
    info "CachyOS repositories are already configured; skipping repository setup."
    return 0
  fi
  if [[ "$DRY_RUN" == true ]]; then
    diagnostics_log REPOSITORY "cachyos action=would-add source=$archive_url"
    info "Would download and run CachyOS's official CPU-aware repository installer from $archive_url"
    PACKAGE_METADATA_REFRESHED=false
    return 0
  fi

  backup_path /etc/pacman.conf
  diagnostics_log REPOSITORY "cachyos action=add source=$archive_url"
  work_dir="$(mktemp -d)"
  archive="$work_dir/cachyos-repo.tar.xz"
  if command_exists curl; then
    run_cmd curl --fail --location --proto '=https' --tlsv1.2 --output "$archive" "$archive_url"
  elif command_exists wget; then
    run_cmd wget --https-only --output-document="$archive" "$archive_url"
  else
    die "curl or wget is required to download CachyOS's official repository installer."
  fi
  validate_repository_archive "$archive" || die "The CachyOS repository archive contains an unsafe path and was rejected."
  run_cmd tar -xJf "$archive" -C "$work_dir"
  installer_count="$(find "$work_dir" -type f -name cachyos-repo.sh | wc -l)"
  [[ "$installer_count" -eq 1 ]] || die "Expected exactly one cachyos-repo.sh in the official archive; found $installer_count."
  installer="$(find "$work_dir" -type f -name cachyos-repo.sh -print -quit)"
  (
    cd -- "$(dirname -- "$installer")"
    run_root bash ./cachyos-repo.sh
  ) || die "CachyOS's official repository installer failed. The pre-change pacman.conf is in the bootstrap backup."
  rm -rf -- "$work_dir"
  cachyos_repositories_configured || die "The CachyOS installer completed but no CachyOS repository appears in pacman-conf."
  PACKAGE_METADATA_REFRESHED=false
  info "CachyOS repositories were added once using the official CPU-aware installer."
}

offer_cachyos_repositories() {
  local packages="$*"
  [[ "$DISTRO_FAMILY" == arch ]] || return 1
  if cachyos_repositories_configured; then
    info "CachyOS repositories are already configured; they will not be added again."
    return 1
  fi
  [[ "$CACHYOS_REPO_OFFERED" == false ]] || return 1
  CACHYOS_REPO_OFFERED=true
  ui_confirm "Packages are missing from current pacman repositories: $packages. Add CachyOS's official CPU-optimized repositories? Its official installer may replace vanilla pacman with the CachyOS fork." \
    || { warn "CachyOS repository setup was declined."; return 1; }
  install_cachyos_repositories
}

load_package_map() {
  local map_file="$PROJECT_ROOT/packages/$DISTRO_FAMILY.conf"
  [[ -r "$map_file" ]] || die "No package map for $DISTRO_FAMILY"
  # shellcheck disable=SC1090
  source "$map_file"
}

refresh_package_metadata() {
  [[ "${PACKAGE_METADATA_REFRESHED:-false}" == true ]] && return
  case "$DISTRO_FAMILY" in
    arch)
      [[ ! -e /var/lib/pacman/db.lck ]] || die "Pacman's database is locked at /var/lib/pacman/db.lck. Finish the other package-manager process before retrying; do not remove an active lock."
      if command_exists pacman-conf; then
        diagnostics_log PACKAGE "configured pacman repositories: $(pacman-conf --repo-list 2>/dev/null | tr '\n' ' ')"
      fi
      run_root pacman -Sy --noconfirm || die "Pacman metadata refresh failed. Check network access, mirrors, keyring/signature messages, and the verbose log."
      ;;
    fedora) run_root dnf -y makecache ;;
    debian) run_root apt-get update ;;
    opensuse) run_root zypper --non-interactive refresh ;;
    void) run_root xbps-install -S ;;
    nixos) return ;;
  esac
  PACKAGE_METADATA_REFRESHED=true
}

install_packages() {
  local -a candidates=() missing=() unavailable=() packages=("$@")
  local pkg

  # Always inspect installed state before refreshing metadata or creating an
  # installation transaction. A normal install with no missing packages exits
  # here without invoking the package manager at all.
  for pkg in "${packages[@]}"; do
    [[ -n "$pkg" ]] || continue
    if package_installed "$pkg"; then
      if [[ "${NIRI_BOOTSTRAP_UPGRADE:-false}" == true ]]; then
        info "Installed; checking configured repositories for an update: $pkg"
        candidates+=("$pkg")
      else
        info "Already installed; skipping: $pkg"
      fi
    else
      info "Not installed; resolving from configured repositories: $pkg"
      candidates+=("$pkg")
    fi
  done
  diagnostics_log PACKAGE "requested=$(IFS=,; printf '%s' "${packages[*]}") candidates=$(IFS=,; printf '%s' "${candidates[*]}") upgrade=${NIRI_BOOTSTRAP_UPGRADE:-false}"
  ((${#candidates[@]})) || return 0

  diagnostics_log CONTEXT "filesystem=$(df -Pk / 2>/dev/null | tail -n 1)"

  # Repository additions set PACKAGE_METADATA_REFRESHED=false; refresh only
  # after the installed-state preflight and before availability checks.
  refresh_package_metadata
  for pkg in "${candidates[@]}"; do
    if package_available "$pkg"; then
      missing+=("$pkg")
    else
      unavailable+=("$pkg")
    fi
  done
  diagnostics_log PACKAGE "available=$(IFS=,; printf '%s' "${missing[*]}") unavailable=$(IFS=,; printf '%s' "${unavailable[*]}")"
  if ((${#unavailable[@]})) && offer_cachyos_repositories "${unavailable[@]}"; then
    refresh_package_metadata
    local -a still_unavailable=()
    for pkg in "${unavailable[@]}"; do
      if package_available "$pkg"; then missing+=("$pkg"); else still_unavailable+=("$pkg"); fi
    done
    unavailable=("${still_unavailable[@]}")
  fi
  for pkg in "${unavailable[@]}"; do
    if [[ "$DISTRO_FAMILY" == arch ]]; then
      warn "Package is unavailable after checking configured pacman repositories and the CachyOS repository path: $pkg"
    else
      warn "Package is unavailable in the configured $DISTRO_FAMILY repositories after metadata refresh: $pkg"
    fi
  done
  ((${#missing[@]})) || return 0
  diagnostics_log PACKAGE "transaction family=$DISTRO_FAMILY packages=$(IFS=,; printf '%s' "${missing[*]}")"
  case "$DISTRO_FAMILY" in
    # -Syu avoids leaving an Arch-family system in a partial-upgrade state after
    # refreshing repository metadata. It also installs the newest repo build.
    arch)
      run_root pacman -Syu --needed --noconfirm "${missing[@]}" \
        || die "Pacman could not complete the package transaction.$(diagnostics_failure_hint) See the verbose log for its complete output."
      ;;
    fedora) run_root dnf install -y "${missing[@]}" ;;
    debian) run_root apt-get install -y "${missing[@]}" ;;
    opensuse) run_root zypper --non-interactive install "${missing[@]}" ;;
    void) run_root xbps-install -y "${missing[@]}" ;;
    nixos) die "Use the generated NixOS module instead of imperative package installation." ;;
  esac
  INSTALLED_PACKAGES+=("${missing[@]}")
}

install_selected_packages() {
  load_package_map
  if [[ "$DISTRO_FAMILY" == nixos ]]; then
    info "NixOS detected; configuration will be generated for declarative installation."
    return
  fi
  local component raw
  for component in "${SELECTED_COMPONENTS[@]}"; do
    raw="${PACKAGE_MAP[$component]:-}"
    [[ -n "$raw" ]] || { warn "No native package set for $component on $DISTRO_FAMILY"; continue; }
    # Package map values are repository-controlled simple names.
    read -r -a component_packages <<<"$raw"
    install_packages "${component_packages[@]}"
  done
  ensure_niri
  ensure_noctalia_v5
  verify_selected_component_commands
}

verify_selected_component_commands() {
  [[ "$DRY_RUN" == true ]] && return 0
  local component command
  for component in "${SELECTED_COMPONENTS[@]}"; do
    case "$component" in
      niri) command=niri ;;
      noctalia) command=noctalia ;;
      lazyvim) command=nvim ;;
      btop) command=btop ;;
      *) continue ;;
    esac
    command_exists "$command" || die "The selected $component component did not provide the required '$command' command. Review the package-manager output in the diagnostic log."
  done
}

ensure_niri() {
  component_selected niri || return 0
  if command_exists niri; then
    [[ "${NIRI_BOOTSTRAP_UPGRADE:-false}" == true ]] || return 0
    # Native packages were already upgraded by install_selected_packages.
    package_installed niri && return 0
  fi
  ui_confirm "Niri is unavailable from configured repositories. Build the latest stable release from official source?" || die "Niri source build declined."
  local -a args=(--distro "$DISTRO_FAMILY")
  [[ "$DRY_RUN" == true ]] && args+=(--dry-run)
  "$PROJECT_ROOT/scripts/install-niri-source.sh" "${args[@]}"
  [[ "$DRY_RUN" == true ]] || command_exists niri || die "Niri source installation failed."
}

ensure_noctalia_v5() {
  component_selected noctalia || return 0
  if command_exists noctalia; then
    [[ "${NIRI_BOOTSTRAP_UPGRADE:-false}" == true ]] || return 0
    # A repository package was already handled by install_selected_packages.
    package_installed noctalia && return 0
  fi
  case "$DISTRO_FAMILY" in
    arch)
      install_noctalia_arch
      ;;
    fedora)
      if package_available noctalia; then install_packages noctalia; else install_noctalia_source; fi
      ;;
    opensuse)
      install_noctalia_opensuse
      ;;
    void)
      install_noctalia_void
      ;;
    debian)
      install_noctalia_debian
      ;;
    *) install_noctalia_source ;;
  esac
  [[ "$DRY_RUN" == true ]] || command_exists noctalia || die "Noctalia v5 installation did not provide the noctalia command."
}

install_noctalia_arch() {
  # This includes CachyOS and any other Arch derivative whose official or
  # user-configured repositories expose Noctalia. Never assume that an AUR
  # helper is the primary package source.
  if package_available noctalia; then
    info "Installing Noctalia from a configured pacman repository."
    install_packages noctalia
    return
  fi

  warn "Noctalia is unavailable from the currently configured pacman repositories."
  if offer_cachyos_repositories noctalia; then
    refresh_package_metadata
    if package_available noctalia; then
      info "Installing Noctalia from the newly configured CachyOS repositories with pacman."
      install_packages noctalia
      return
    fi
  fi
  if ui_confirm "Build the newest stable Noctalia v5 release from official source before considering AUR?"; then
    if install_noctalia_source false; then return; fi
    warn "The official source build failed; AUR remains available as the final fallback."
  fi

  install_noctalia_arch_aur
}

install_noctalia_arch_aur() {
  warn "Falling back to AUR because neither pacman repositories nor the official source path provided Noctalia."
  if package_installed noctalia-git; then
    info "Already installed; skipping AUR package transaction: noctalia-git"
    return
  fi
  if command_exists paru; then
    ui_confirm "Install noctalia-git from AUR with paru as the final fallback?" || die "Noctalia AUR installation declined."
    run_cmd paru -S --needed --noconfirm noctalia-git
    INSTALLED_PACKAGES+=(noctalia-git)
  elif command_exists yay; then
    ui_confirm "Install noctalia-git from AUR with yay as the final fallback?" || die "Noctalia AUR installation declined."
    run_cmd yay -S --needed --noconfirm noctalia-git
    INSTALLED_PACKAGES+=(noctalia-git)
  else
    install_noctalia_arch_without_helper
  fi
}

install_noctalia_arch_without_helper() {
  ui_confirm "Build the current noctalia-git AUR package without an AUR helper?" || die "Noctalia AUR build declined."
  if [[ "$DRY_RUN" == true ]]; then
    info "Would clone the current noctalia-git AUR recipe and run makepkg -si"
    return
  fi
  local build_dir
  build_dir="$(mktemp -d)"
  git clone --depth 1 https://aur.archlinux.org/noctalia-git.git "$build_dir/noctalia-git"
  (
    cd "$build_dir/noctalia-git" || exit 1
    makepkg -si --needed --noconfirm
  )
  rm -rf -- "$build_dir"
  INSTALLED_PACKAGES+=(noctalia-git)
}

install_noctalia_opensuse() {
  local release=openSUSE_Tumbleweed
  [[ "$DISTRO_ID" == opensuse-slowroll ]] && release=openSUSE_Slowroll
  if ! zypper lr 2>/dev/null | grep -q noctalia-v5; then
    ui_confirm "Add the community OBS repository documented by Noctalia for $release?" || die "Noctalia repository approval declined."
    run_root zypper --non-interactive addrepo --refresh --name noctalia-v5 \
      "https://download.opensuse.org/repositories/home:neifua:Noctalia/$release/home:neifua:Noctalia.repo"
    PACKAGE_METADATA_REFRESHED=false
  fi
  install_packages noctalia
}

install_noctalia_source() {
  local ask_for_confirmation="${1:-true}"
  if [[ "$ask_for_confirmation" == true ]]; then
    ui_confirm "Build the newest Noctalia v5 release from its official source into /usr/local?" || die "Noctalia source build declined."
  fi
  local -a args=(--distro "$DISTRO_FAMILY")
  [[ "$DRY_RUN" == true ]] && args+=(--dry-run)
  "$PROJECT_ROOT/scripts/install-noctalia-source.sh" "${args[@]}"
}

install_noctalia_void() {
  local target=/etc/xbps.d/10-voiders-community.conf tmp
  if [[ ! -f "$target" ]]; then
    ui_confirm "Add the community Void repository documented by Noctalia?" || die "Noctalia repository approval declined."
    tmp="$(mktemp)"
    printf 'repository=https://repo.voiders.dev\n' >"$tmp"
    backup_path "$target"
    run_root install -Dm644 "$tmp" "$target"
    rm -f -- "$tmp"
    PACKAGE_METADATA_REFRESHED=false
  fi
  install_packages noctalia sdbus-c++
}

install_noctalia_debian() {
  local source_url="" source_target="" key_tmp source_tmp
  local key_package=nickh-archive-keyring
  case "$DISTRO_ID:$DISTRO_VERSION" in
    debian:13*|debian:trixie*) source_url="https://pkg.noctalia.dev/deb/noctalia-trixie.sources"; source_target=/etc/apt/sources.list.d/noctalia-trixie.sources ;;
    debian:unstable|debian:sid) source_url="https://pkg.noctalia.dev/deb/noctalia-unstable.sources"; source_target=/etc/apt/sources.list.d/noctalia-unstable.sources ;;
    ubuntu:26.04*) source_url="https://pkg.noctalia.dev/deb/noctalia-resolute.sources"; source_target=/etc/apt/sources.list.d/noctalia-resolute.sources ;;
    *) install_noctalia_source; return ;;
  esac
  if [[ ! -f "$source_target" ]]; then
    ui_confirm "Add Noctalia's documented APT repository and signing-key package?" || die "Noctalia repository approval declined."
    key_tmp="$(mktemp --suffix=.deb)"
    source_tmp="$(mktemp)"
    run_cmd curl -fsSL -o "$key_tmp" https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb
    run_cmd curl -fsSL -o "$source_tmp" "$source_url"
    if package_installed "$key_package"; then
      info "Already installed; skipping repository keyring package: $key_package"
    else
      run_root dpkg -i "$key_tmp"
      INSTALLED_PACKAGES+=("$key_package")
    fi
    backup_path "$source_target"
    run_root install -Dm644 "$source_tmp" "$source_target"
    rm -f -- "$key_tmp" "$source_tmp"
    PACKAGE_METADATA_REFRESHED=false
  fi
  install_packages noctalia
}

configure_selected_services() {
  [[ "$DISTRO_FAMILY" == nixos ]] && return 0
  if component_selected noctalia && command_exists systemctl; then
    enable_optional_service NetworkManager.service
    enable_optional_service bluetooth.service
  fi
}

enable_optional_service() {
  local unit="$1"
  if ! systemctl list-unit-files "$unit" --no-legend 2>/dev/null | grep -q "^$unit"; then
    handle_optional_failure "Optional service $unit is not available."
    return
  fi
  if systemctl is-enabled --quiet "$unit" && systemctl is-active --quiet "$unit"; then
    info "Service is already enabled and active; skipping: $unit"
    return
  fi
  run_root systemctl enable --now "$unit" || handle_optional_failure "Could not enable or start optional service $unit."
}
