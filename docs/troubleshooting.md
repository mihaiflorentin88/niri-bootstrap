# Troubleshooting

## A setting is ignored

Noctalia’s GUI override at `~/.local/state/noctalia/settings.toml` has higher priority than files under `~/.config/noctalia`. Move that state file aside and restart Noctalia to test the declarative configuration.

## Niri does not start

Run `niri validate -c ~/.config/niri/config.kdl`. Fixed monitor names are deliberately absent; add your output layout to `~/.config/niri/user/display.kdl` after inspecting `niri msg outputs`.

## A Noctalia plugin is missing

Start Noctalia, then run:

```bash
./scripts/install-noctalia-plugins.sh
noctalia msg plugins list
```

Mini Docker requires Docker access. CodexBar Meter requires `codexbar`. Mimir requires Python and curl and may need a provider credential configured by the user. Gamer Mode uses power-profile and system service commands. Credentials are never bundled.

## LazyVim first launch is slow

The lockfile is intentionally omitted to install current plugins. Open Neovim with network access and let `lazy.nvim` finish synchronization. Run `:Lazy health` for errors.

## Package unavailable

Confirm the release is listed in `docs/supported-distros.md`. The wizard offers upstream source builds for missing Niri/Noctalia packages. Source builds require current compilers and may take several minutes.

## Restore a configuration

```bash
./scripts/list-backups.sh
./scripts/restore-backup.sh BACKUP_ID --dry-run
./scripts/restore-backup.sh BACKUP_ID
```

Each restore creates its own `pre-restore` safety backup. Restore targets are restricted to the current home directory and the supported display-manager configuration paths.

## Autologin starts the wrong session

Disable autologin using the display manager’s configuration, restore the backup created during installation, log in once to Niri manually, and re-enable it. GDM may need one manual Niri login to remember the user’s session.
