# Supported distributions

| Family | Supported releases | Niri | Noctalia v5 |
|---|---|---|---|
| Arch | Arch, EndeavourOS, CachyOS, current Manjaro | Configured pacman repository; optional official CachyOS repository setup; official source fallback | Configured pacman repository; optional official CachyOS repository setup; official source fallback; AUR last |
| Fedora | Fedora and current compatible derivatives | Native package or official source | Fedora 44+ native; source fallback earlier |
| Debian | Debian 13/Trixie and Sid | Native when available; official source fallback | Project APT repository |
| Ubuntu | 24.04+ and compatible derivatives | Native when available; official source fallback | Project repository on 26.04; source fallback otherwise |
| openSUSE | Tumbleweed and Slowroll | Native package or official source | Upstream-documented OBS repository |
| Void | Current glibc Void | Native package or official source | Upstream-documented Voiders repository |
| NixOS | Current stable/unstable with flakes | NixOS module | Official Noctalia flake/module |

x86_64 is tested by the container matrix. aarch64 is supported when every selected repository or upstream build dependency exists for that architecture.

Debian 12, openSUSE Leap, RHEL-family enterprise releases, and older Ubuntu releases are not guaranteed because their compiler or Wayland libraries may be too old for current Niri or Noctalia v5.

Third-party package repositories are never added silently. The wizard names the repository and asks for confirmation. Choosing no leaves the system unchanged and prints the manual alternative.

## Arch-family package priority

The installer refreshes and queries every repository already configured in `pacman.conf` before using a fallback. On CachyOS this means its official repositories can provide both `niri` and `noctalia`; no AUR helper is involved. On vanilla Arch or another derivative, a missing package triggers an offer to use CachyOS's official CPU-detecting repository installer. Existing repository names are checked with `pacman-conf`, so setup is never duplicated. The fallback order is:

1. Existing package or configured pacman repository
2. Explicitly approved official CachyOS repository setup, followed by another pacman lookup
3. Latest stable release from the project's official source
4. AUR `noctalia-git`, only after explicit confirmation

The bootstrap never writes ad-hoc CachyOS repository entries or package URLs. It follows the [official CachyOS repository procedure](https://wiki.cachyos.org/features/optimized_repos/): download `cachyos-repo.tar.xz` over HTTPS, reject unsafe archive paths and links, back up `/etc/pacman.conf`, and run CachyOS's own installer so CPU compatibility, keyring, mirror lists, and ordering are handled together. The wizard discloses that enabling the general `cachyos` repository can install CachyOS's pacman fork. Restoring the recorded pacman configuration is supported, but repository removal and package downgrades remain an explicit administrator operation.
