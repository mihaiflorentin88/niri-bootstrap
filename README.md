# Niri Bootstrap

An interactive, modular installer for a complete Niri desktop built around [Noctalia v5](https://docs.noctalia.dev/v5/), LazyVim, and btop.

On Arch-family systems, pacman always takes priority. The bootstrap checks existing repositories first and, when a required package is missing, can add CachyOS's official CPU-aware repositories after confirmation. Existing CachyOS entries are detected so they are never duplicated. Official source is the next fallback, and AUR is used only as a final, explicitly confirmed option.

The repository contains:

- Niri with portable keybinds, animation, input, layout, window-rule, and Noctalia integration files.
- A sanitized declarative Noctalia v5 theme, full custom palette collection, bar layout, session menu, wallpapers, and plugin set.
- LazyVim with the configured language extras, clipboard mappings, minimap, visible dotfiles, and matching color palette.
- btop with a matching theme and portable defaults.
- Distribution adapters, package checks, backups, restore/uninstall tools, privacy auditing, and container tests.

No credentials, clipboard history, notes, hostnames, local usernames, private addresses, fixed monitor identifiers, or personal paths are included. The public repository owner appears only where needed in the clone URL.

## Install

Clone your fork or published copy and run the wizard as a regular user:

```bash
git clone git@github.com:mihaiflorentin88/niri-bootstrap.git
cd niri-bootstrap
./install.sh
```

The script must be launched with Bash, but the user may use Bash, Fish, or Zsh as their login shell. System packages and standard XDG paths avoid shell-specific setup in normal installations.

Preview without changes:

```bash
./install.sh --dry-run
```

Every public command creates a private sanitized diagnostic log, including quiet runs and early argument or repository-update failures. Add `-v` or `--verbose` to stream stage, command, and probe details to the terminal while the command runs. Verbose mode does not change selections, grant extra permissions, or enable additional installation work:

```bash
./install.sh --verbose
./update.sh --verbose
./customize.sh --verbose
./verify.sh --verbose
```

Commands, stages, option and selection sources, package/repository checks, file and backup decisions, exit statuses, durations, failures, source lines, call stacks, and backup identifiers are recorded in a sanitized `0600` log under `${XDG_STATE_HOME:-~/.local/state}/niri-bootstrap/logs/`. Its directory is `0700`, the path is printed at startup and after a failure, and only the newest 20 logs are retained. If the XDG state directory cannot be used, logging falls back to a private `${TMPDIR:-/tmp}/niri-bootstrap-$UID/logs/` directory; the command aborts before doing work if neither location is safe. Home paths, local user and host names, IPv4/IPv6 and MAC addresses, email-like values, credentialed URLs, authentication headers/cookies, common secret flags and assignments, and terminal control sequences are redacted. The installer never dumps the complete environment, stdin, shell history, or configuration contents. Review a log before sharing it because third-party tools may use application-specific secret formats.

Combine dry-run and verbose mode to inspect planned commands without applying them:

```bash
./install.sh --dry-run --verbose
```

The install, update, and customize entrypoints first run `git pull --ff-only` and restart themselves when the checkout changes. Use `--no-self-update` for an intentional offline or pinned run.

Automated installation:

```bash
./install.sh --non-interactive --yes \
  --components niri,noctalia,lazyvim,btop
```

Autologin is always opt-in:

```bash
./install.sh --autologin
```

See [installation details](docs/install.md) and the [supported distribution matrix](docs/supported-distros.md).

## Command reference

| Command | Purpose | Useful options |
|---|---|---|
| `./install.sh` | First install or explicit reinstall | `--dry-run`, `--verbose`, `--components`, `--features`, `--plugins`, `--select-all`, `--autologin` |
| `./update.sh` | Reconcile selected installed components without removing unchecked ones | `--verbose`, `--components`, `--features`, `--plugins`, `--updates`, `--no-packages`, `--autologin` |
| `./customize.sh` | Add, refresh, or remove bootstrap-managed features using desired-state selections | `--verbose`, `--select-all`, selection lists, `--autologin` |
| `./verify.sh` | Read-only command, file, Niri, and Noctalia validation | `--verbose` |
| `./uninstall.sh` | Back up and remove manifest-owned files while retaining packages and user configuration | `--dry-run`, `--verbose` |
| `./scripts/restore-backup.sh BACKUP_ID` | Create a pre-restore backup and restore an earlier backup | `--component`, `--dry-run`, `--verbose` |
| `./scripts/install-noctalia-plugins.sh` | Refresh and enable explicitly supplied plugins or the bundled default set | `--defer`, `--verbose` |

Every command supports `--help`. Install, update, and customize also support `--non-interactive --yes` for automation and `--no-self-update` for an intentional offline or pinned checkout. Optional integration failures prompt interactive users to continue or stop; noninteractive runs stop because they cannot obtain that decision.

## Repository layout

```text
config/             Deployable Niri, Noctalia, LazyVim, and btop configuration
assets/wallpapers/  Sanitized wallpaper collection
lib/                Modules used by the install and update commands
packages/           Native package maps by distribution family
scripts/            Maintenance commands and official-source installers
scripts/lib/        Helpers used only by the source installers
nix/                NixOS and Home Manager modules
docs/               Installation, distribution, troubleshooting, and keybind guides
tests/unit/          Fast behavior and privacy tests
tests/integration/   Native application configuration tests
tests/docker/        Reproducible distribution test environments
```

The root contains only the public entrypoints (`install.sh`, `update.sh`, `customize.sh`, `verify.sh`, and `uninstall.sh`), project metadata, and the Nix flake.

## Update without losing customizations

Run:

```bash
./update.sh
```

Updates always reconcile missing packages and managed configuration for selected components. Package upgrades, LazyVim synchronization, and Noctalia source refreshes remain individually selectable. Updates never replace these user-owned files:

- `~/.config/niri/user/*.kdl`
- `~/.config/noctalia/90-user.toml`
- `~/.config/nvim/lua/user/*.lua`
- `~/.config/btop/btop.conf` and `btop.user.conf`

Every install, update, customization, restore, uninstall, and custom-keybind write creates a timestamped backup before the first mutation. Each backup has machine-readable `metadata.toml`, a restore manifest, and a plain-language `DESCRIPTION.txt` containing the operation, date, and description.

The updater starts from the components recorded on the machine. It always installs new managed files, refreshes changed managed files, and retires unchanged obsolete managed files for the components selected in the update wizard. Unchecking an installed component skips it for that run; it does not remove it.

## Customize after installation

Run the complete post-install wizard:

```bash
./customize.sh
```

Unlike the updater, this is a desired-state screen: checking an item adds or refreshes it, while unchecking it removes bootstrap-managed configuration and integration files. Packages and protected user files remain. Every checklist provides bulk **Select all** and **Clear all** actions; selecting all features requests autologin but still shows the dedicated security confirmation.

Checklist controls depend on the available terminal UI:

- `dialog`: **Select all** and **Clear all** are footer buttons. They immediately redraw every checkbox, so the new state is visible before you press **Apply**.
- `whiptail`: press **OK** after choosing items, then use the explicit selection-actions screen to apply, select all, clear all, or return to the checklist. Bulk changes redraw the checklist for review.
- Plain/non-TTY fallback: enter comma-separated option ids, `all`, or `none`. Current defaults are shown with `[x]` markers.

Optional features are individually described in the wizard:

| Option | Description |
|---|---|
| Desktop extras | Clipboard, notification, dialog, and XDG integration utilities |
| Wallpapers | Install the bundled wallpaper collection |
| Custom keybind creator | Adds `Mod+Space` → **Add custom keybind** and writes only to the protected Niri user file |
| Steam shortcuts | Installs `/usr/local/bin/create-steam-desktop-shortcuts` and scans once for missing game launchers |
| Autologin | Enables passwordless Niri login after a separate physical-security confirmation |
| Individual Noctalia plugins | Enables only the plugins selected on the plugin page |
| Package upgrades | Updates selected component packages; on Arch this may require a full system upgrade |
| Noctalia plugin updates | Refreshes the selected plugin sources and hot-reloads compatible plugins |
| LazyVim plugin sync | Resolves and synchronizes current LazyVim plugin revisions |

```bash
./scripts/list-backups.sh
./scripts/restore-backup.sh BACKUP_ID --dry-run
./scripts/restore-backup.sh BACKUP_ID
./scripts/restore-backup.sh BACKUP_ID --component noctalia --verbose
```

## Verify and uninstall

```bash
./verify.sh
./verify.sh --verbose
./uninstall.sh --dry-run
./uninstall.sh
```

Uninstall removes only manifest-owned managed files. It leaves packages and user configuration in place. Use the restore command when you want to return to a pre-install state.

If a command fails, inspect the log path it printed. Rerun with `--verbose` only when live stage and command output would help, or use `./verify.sh --verbose` after a partial installation. A failed pre-run `git pull` can be isolated with `--no-self-update`; use that flag only when the diagnostic output identifies repository self-update as the failure. See [troubleshooting](docs/troubleshooting.md) for pacman locks, mirrors, keyrings, dependency conflicts, and plugin errors.

## Noctalia v5 plugins

The bootstrap enables the current plugin selection from Noctalia's official and community repositories:

- Gamer Mode
- Keymap
- To Do
- Mimir
- Cat and Bongo Cat
- Mini Docker
- Notes
- CodexBar Meter

Newly selected plugins are fetched from their latest source revision. Later updates are explicit: select **Noctalia plugin updates** in `update.sh` or `customize.sh`, or run `./scripts/install-noctalia-plugins.sh` while Noctalia is active. This avoids silently updating every optional plugin together.

## Keybinds

The primary modifier is `Super` (shown as `Mod` in Niri):

> **Start here:** Press **`Mod+Shift+?`** at any time to open the searchable keybind menu. Type an application, action, or key to filter the complete shortcut list instantly.

| Keys | Action |
|---|---|
| `Mod+Space` | Launcher |
| `Mod+S` | Noctalia settings |
| `Mod+,` | Notification center |
| `Mod+Esc` | Session menu |
| `Mod+Shift+O` | Lock screen |
| `Mod+Shift+W` | Wallpaper picker |
| `Mod+Return` | Terminal |
| `Mod+N` | LazyVim |
| `Mod+Shift+C` | btop |
| `Mod+W` | Close window |
| `Mod+O` | Overview |
| `Mod+H/J/K/L` or arrows | Move focus |
| `Mod+Ctrl+H/J/K/L` | Move windows/columns |
| `Mod+1` … `Mod+9` | Switch workspace |
| `Mod+Ctrl+1` … `Mod+Ctrl+9` | Move column to workspace |
| `Mod+F` | Maximize column |
| `Mod+Shift+F` | Fullscreen window |
| `Print` | Area screenshot |
| **`Mod+Shift+?`** | **Open the searchable keybind menu** |
| `Mod+Ctrl+Shift+?` | Built-in Niri keybind overlay |

See [the complete keybind guide](docs/keybinds.md).

When the optional creator is installed, open `Mod+Space` and search for **Add custom keybind**. It offers Niri actions, Noctalia commands, installed applications, and a custom-command option. Successful entries are backed up and saved in `~/.config/niri/user/keybinds.kdl`, which install and update never replace.

## Security and privacy

- Third-party repositories require an explicit confirmation.
- Autologin defaults off and warns before changing GDM, SDDM, or greetd.
- Existing files are backed up before replacement.
- Downloads use HTTPS and official or upstream-documented locations.
- `scripts/audit-privacy.sh` scans tracked text for likely credentials and personal data.
- Runtime caches and Noctalia state are never vendored.
- Always-on diagnostics are sanitized, stored outside the repository, retained for 20 runs, and readable only by the current user; `--verbose` additionally streams diagnostic detail live.

See [troubleshooting](docs/troubleshooting.md) when a package or plugin is unavailable.

## Tests

`tests/run.sh` runs syntax, ShellCheck, Bats, and privacy checks. `tests/docker/run-matrix.sh` exercises the supported distribution adapters and the native Niri/Noctalia validators. The optional latest-plugin smoke test is:

```bash
docker build -f tests/docker/Dockerfile.nvim -t niri-bootstrap-nvim-test .
docker run --rm niri-bootstrap-nvim-test
```
