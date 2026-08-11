# Troubleshooting

## Installer or updater stopped

Every command writes a diagnostic log even without `--verbose`. Start with the path printed by the failed command. Rerun with verbose output only when seeing stages and commands live would help:

```bash
./install.sh --verbose
# or, after a partial installation:
./verify.sh --verbose
```

The command prints the path to a sanitized `0600` log under `${XDG_STATE_HOME:-~/.local/state}/niri-bootstrap/logs/`; only the newest 20 are retained. It includes invocation and option metadata, selection sources and final choices, stages, commands and quiet probes, package/repository decisions, backup and managed-file records, durations, exit status, the failing source line, and the backup identifier. A private temporary fallback is used when necessary. Home paths, local user/host names, IPv4/IPv6 and MAC addresses, email-like values, credentialed URLs, authentication headers/cookies, common secret flags/assignments, and terminal escape/control sequences are redacted. Full environments, stdin, history, and configuration contents are not logged. Review arbitrary third-party output before sharing the file.

On CachyOS/Arch, common causes are another package manager holding `/var/lib/pacman/db.lck`, an out-of-date mirror, a keyring/signature error, insufficient disk space, a package conflict, sudo authentication, or a failed pre-run `git pull`. The always-on log preserves pacman's sanitized error instead of reducing it to a generic package failure. Use `--no-self-update` only when the reported failure is specifically the repository update.

If vanilla Arch does not provide a selected package, accept the described CachyOS repository offer to retry it through pacman. The bootstrap checks `pacman-conf --repo-list` first and never adds CachyOS repositories twice. Declining leaves repository configuration unchanged and moves to the official-source fallback; AUR remains the final separately confirmed option.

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
