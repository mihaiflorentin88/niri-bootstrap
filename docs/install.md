# Installation and operation

## Requirements

- Linux on x86_64 or aarch64
- A regular user with `sudo` access
- Network access for packages and plugin sources
- Bash 4.4 or newer to run the installer

Do not run `install.sh` as root. The installer requests elevated privileges only for package, service, display-manager, and `/usr/local` operations.

Before any package installation transaction, the bootstrap queries the native package database for every requested package and source-build dependency. Already-installed packages are skipped during a clean install. During `update`, installed packages are still detected first and are then included only in the distribution's normal upgrade transaction.

## Wizard flow

The wizard detects the distribution and presents component checkboxes. `dialog` or `whiptail` provides the full-screen interface when available; a plain terminal fallback is always available.

For each selected component it:

1. Checks whether every package is already installed.
2. Refreshes package metadata and installs only missing packages, or upgrades them during `./update.sh`.
3. Offers official source builds when a compatible native Niri or Noctalia v5 package is unavailable.
4. Creates a described backup before replacing configuration.
5. Deploys managed configuration and creates the user-owned layer.
6. Enables relevant services and prepares Noctalia’s declarative plugin list.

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

Use `--no-packages` to update only managed files and plugins, or `--components` to restrict the update.
For automation, combine `--non-interactive --yes`; source or third-party repository fallbacks still fail closed unless explicitly accepted.

The updater never writes existing protected user files. If one is missing, it recreates the empty starter template so managed includes remain valid. Before updating it backs up each selected configuration root—including its user layer—and records the update operation, ISO timestamp, and human-readable description in `metadata.toml` and `DESCRIPTION.txt`.

After installation or update, the bootstrap asks a running Niri instance to reload its config and sends Noctalia's `config-reload` IPC command. If either shell is not running, it loads the new files on next login/start. The final message says when package, portal, service, autologin, or failed session reload changes mean a system reboot might be required.

## Autologin

Autologin is disabled by default. The installer detects GDM, SDDM, or greetd, validates the current regular user, explains the physical-access risk, and asks for a second confirmation. System files are backed up first. NixOS users enable the module’s `autologin` option instead.

## Latest-version policy

The installer uses the newest package offered after refreshing configured repositories. Niri and Noctalia source fallbacks resolve the newest upstream release tag at run time. LazyVim intentionally ships without `lazy-lock.json`, so first launch resolves current plugin revisions. Noctalia plugin sources have automatic updates enabled.

## NixOS

Add the repository root as a flake input, import `nixosModules.default` and `homeManagerModules.default`, then enable:

```nix
programs.niri-bootstrap = {
  enable = true;
  user = "your-user";
  autologin = false;
};
```

Run `nix flake update` deliberately to refresh the pinned Noctalia and nixpkgs inputs, then rebuild NixOS and Home Manager. The imperative `./update.sh` intentionally exits on NixOS so it cannot fight declarative ownership.
