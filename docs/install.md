# Installation and operation

## Requirements

- Linux on x86_64 or aarch64
- A regular user with `sudo` access
- Network access for packages and plugin sources
- Bash 4.4 or newer to run the installer

Do not run `install.sh` as root. The installer requests elevated privileges only for package, service, display-manager, and `/usr/local` operations.

Install, update, customize, uninstall, verify, backup listing, restore, privacy audit, plugin, source-install, and deployed Niri helper commands always create a sanitized user-readable-only log in `${XDG_STATE_HOME:-~/.local/state}/niri-bootstrap/logs/` and print its location immediately. Add `-v` or `--verbose` to stream stages, commands, probes, and command output live; verbose mode does not authorize additional actions or change selections. The newest 20 logs are retained. A private temporary directory is used if the XDG state path is unavailable, and a command stops before doing work if no safe log can be created.

Before any package installation transaction, the bootstrap queries the native package database for every requested package and source-build dependency. Already-installed packages are skipped during a clean install. During `update`, installed packages are still detected first and are then included only in the distribution's normal upgrade transaction.

## Wizard flow

The wizard detects the distribution and presents described checkbox pages for components, optional features, Noctalia plugins, and optional update tasks. Every page provides bulk **Select all** and **Clear all** actions.

- With `dialog`, these are real footer buttons. Each bulk action immediately redraws the page with every checkbox checked or unchecked; press **Apply** only after reviewing the result.
- With `whiptail`, press **OK** to open a selection-actions screen. Choose apply, select all, clear all, or return to the checklist. A bulk change returns to the checklist with the new state visible.
- The plain/non-TTY fallback shows current selections with `[x]` and accepts comma-separated ids, `all`, or `none`.

For each selected component it:

1. Checks whether every package is already installed.
2. Refreshes package metadata and installs only missing packages, or upgrades them during `./update.sh`.
3. Offers official source builds when a compatible native Niri or Noctalia v5 package is unavailable.
4. Creates a dated, described backup before adding, replacing, or removing anything.
5. Deploys managed configuration and creates the user-owned layer.
6. Enables relevant services and prepares Noctalia’s declarative plugin list.

Package/configuration failures stop the operation. If an optional service, plugin IPC operation, session reload, or desktop integration fails, an interactive run explains the failure and asks whether to continue. Noninteractive runs stop because they cannot obtain that decision.

On Arch and CachyOS, package operations also detect an active pacman database lock, record configured repository names, distinguish installed and repository-available packages, and retain the sanitized package-manager output in every run. If a package is absent, the wizard checks for existing CachyOS entries and can run CachyOS's official CPU-aware repository installer once after explicit confirmation. The prompt explains that the general CachyOS repository may replace vanilla pacman with CachyOS's fork. Never delete `/var/lib/pacman/db.lck` while another package manager is active.

Use `--conflict ask`, `skip`, or `replace` to choose how existing component directories are handled. Noninteractive mode defaults to `skip`.

## User-owned configuration

Do not edit managed files if you want unattended updates. Put customizations in:

- Niri: `~/.config/niri/user/`
- Noctalia: `~/.config/noctalia/90-user.toml`
- Neovim: `~/.config/nvim/lua/user/`
- btop: `~/.config/btop/btop.conf`

Niri includes every user fragment after its managed configuration. Noctalia merges TOML files alphabetically, making `90-user.toml` the final declarative layer. LazyVim loads the user Lua modules after its managed defaults. btop has no include facility, so its primary configuration is user-owned and updates refresh only the theme and `btop.defaults.conf` reference.

Optional portable Niri fragments can be toggled with `./scripts/toggle-rule.sh transparency`, `tablet`, or `mass-screenshot`. Toggle state is recorded in the protected `user/hot-rules.kdl` file. Display names, modes, and GPU device paths belong in the other user fragments because they are machine-specific.

Noctalia GUI changes are stored separately in `~/.local/state/noctalia/settings.toml` and can override declarative files. Back up and remove that override if a TOML value appears ignored.

## Updating

From the repository checkout:

```bash
./update.sh
```

`install.sh` and `update.sh` automatically run `git pull --ff-only` when launched from a Git checkout with an upstream branch. If new commits arrive, the command restarts itself before loading installer modules. The pull fails safely instead of creating a merge or stashing local changes. Use `--no-self-update` for an intentional offline or pinned run; archives and checkouts without an upstream print a warning and continue.

Use `--no-packages` to suppress package upgrades, or use `--components`, `--features`, `--plugins`, and `--updates` to restrict an automated run. `--select-all` selects every checkbox, including autologin; autologin still requires confirmation. `--autologin keep|enable|disable` controls it explicitly on update/customize.
For automation, combine `--non-interactive --yes`; source or third-party repository fallbacks still fail closed unless explicitly accepted.

The updater reads the installed selection state rather than assuming every component. For selected components it installs newly added repository files, refreshes changed managed files, and removes obsolete files only when their recorded checksum proves they were not modified. Modified obsolete files are retained with a warning. Unchecked components are skipped, not removed.

The updater never writes existing protected user files. If one is missing, it recreates the empty starter template so managed includes remain valid. Before updating it backs up each selected configuration root—including its user layer—plus its manifest and selection state, and records the operation, ISO timestamp, and human-readable description in `metadata.toml` and `DESCRIPTION.txt`.

## Post-install customization

`./customize.sh` exposes all component, feature, plugin, update, and autologin options. It differs from update mode: its checkboxes describe desired state, so deselected bootstrap-managed files are backed up and removed. Packages, generated Steam launchers, and protected user files remain. The command supports the same list flags as the installer/updater for automation.

### Option catalog

| Id | Description |
|---|---|
| `niri` | Niri compositor, portals, terminal, searchable keybind menu, and portable configuration |
| `noctalia` | Noctalia v5 shell, desktop services, theme, bar, session menu, and selected plugins |
| `lazyvim` | Neovim, LazyVim configuration, search/build dependencies, and protected Lua extension files |
| `btop` | btop plus the matching managed theme and protected primary configuration |
| `extras` | Dialog, clipboard, notification, JSON, and XDG desktop helpers |
| `wallpapers` | Sanitized bundled collection, configured as Noctalia's wallpaper directory with `veiled-ring.jpg` as the initial default |
| `keybind-creator` | Searchable launcher utility that validates and writes protected custom Niri bindings |
| `steam-shortcuts` | Steam manifest scanner and missing XDG game-launcher generator |
| `packages` | Optional repository package upgrades for selected components |
| `noctalia-plugins` | Optional source update for selected Noctalia plugins |
| `lazyvim-plugins` | Optional headless LazyVim synchronization |

Each Noctalia plugin has its own checkbox with its display name. Selecting `keybind-creator` automatically selects Niri, Noctalia, and Keymap because they provide its compositor, launcher, and current action catalog.

After installation or update, the bootstrap asks a running Niri instance to reload its config and sends Noctalia's `config-reload` IPC command. If either shell is not running, it loads the new files on next login/start. The final message says when package, portal, service, autologin, or failed session reload changes mean a system reboot might be required.

## Autologin

Autologin is disabled by default. Install, update, and customize can keep, enable, or disable it. The bootstrap detects GDM, SDDM, or greetd, validates the regular user, explains the physical-access risk, and asks for a second confirmation. It records the pre-enable display-manager configuration so disabling can restore it after first backing up the current version. NixOS users control the module’s `autologin` option instead.

## Latest-version policy

The installer uses the newest package offered after refreshing configured repositories. Niri and Noctalia source fallbacks resolve the newest upstream release tag at run time. LazyVim intentionally ships without `lazy-lock.json`, so first launch resolves current plugin revisions. Newly selected Noctalia plugins refresh their sources before enablement; later source updates occur only when the user selects the Noctalia plugin update task.

## NixOS

Add the repository root as a flake input, import `nixosModules.default` and `homeManagerModules.default`, then enable:

```nix
programs.niri-bootstrap = {
  enable = true;
  user = "your-user";
  autologin = false;
  keybindCreator = true;
  steamShortcuts = false;
  wallpapers = true;
};
```

Run `nix flake update` deliberately to refresh the pinned Noctalia and nixpkgs inputs, then rebuild NixOS and Home Manager. The imperative `./update.sh` intentionally exits on NixOS so it cannot fight declarative ownership.
