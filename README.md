# Niri Bootstrap

An interactive, modular installer for a complete Niri desktop built around [Noctalia v5](https://docs.noctalia.dev/v5/), LazyVim, and btop.

On Arch-family systems, configured pacman repositories always take priority. This includes CachyOS's official packages for Niri and Noctalia. Official source is the next fallback, and AUR is used only as a final, explicitly confirmed option.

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

The install and update entrypoints first run `git pull --ff-only` and restart themselves when the checkout changes. Use `--no-self-update` for an intentional offline or pinned run.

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

The root contains only the public entrypoints (`install.sh`, `update.sh`, `verify.sh`, and `uninstall.sh`), project metadata, and the Nix flake.

## Update without losing customizations

Run:

```bash
./update.sh
```

Updates refresh package metadata, upgrade selected components, update managed configuration, synchronize LazyVim plugins, and refresh Noctalia plugin sources. They never replace these user-owned files:

- `~/.config/niri/user/*.kdl`
- `~/.config/noctalia/90-user.toml`
- `~/.config/nvim/lua/user/*.lua`
- `~/.config/btop/btop.conf` and `btop.user.conf`

Every clean install, update, and restore operation creates a timestamped backup with machine-readable `metadata.toml` and a plain-language `DESCRIPTION.txt` containing the operation, date, and description.

```bash
./scripts/list-backups.sh
./scripts/restore-backup.sh BACKUP_ID
```

## Verify and uninstall

```bash
./verify.sh
./uninstall.sh
```

Uninstall removes only manifest-owned managed files. It leaves packages and user configuration in place. Use the restore command when you want to return to a pre-install state.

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

Plugins are fetched from their source repositories at first Noctalia start and auto-update thereafter. Run `./scripts/install-noctalia-plugins.sh` while Noctalia is running to force an update and report compatibility or dependency errors.

## Keybinds

The primary modifier is `Super` (shown as `Mod` in Niri):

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
| `Mod+Shift+/` | Searchable keybind menu |
| `Mod+Ctrl+Shift+/` | Built-in Niri keybind overlay |

See [the complete keybind guide](docs/keybinds.md).

## Security and privacy

- Third-party repositories require an explicit confirmation.
- Autologin defaults off and warns before changing GDM, SDDM, or greetd.
- Existing files are backed up before replacement.
- Downloads use HTTPS and official or upstream-documented locations.
- `scripts/audit-privacy.sh` scans tracked text for likely credentials and personal data.
- Runtime caches and Noctalia state are never vendored.

See [troubleshooting](docs/troubleshooting.md) when a package or plugin is unavailable.

## Tests

`tests/run.sh` runs syntax, ShellCheck, Bats, and privacy checks. `tests/docker/run-matrix.sh` exercises the supported distribution adapters and the native Niri/Noctalia validators. The optional latest-plugin smoke test is:

```bash
docker build -f tests/docker/Dockerfile.nvim -t niri-bootstrap-nvim-test .
docker run --rm niri-bootstrap-nvim-test
```
