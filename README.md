# Tile

An installer for Arch Linux with a ready-to-use Hyprland desktop. Boot the Arch ISO, run one script, answer a few questions, and you get an encrypted system with a themed tiling desktop.

It's mostly tailored to my own machines, but it's easy to adapt. Everything lives in one bash file: the installer, the updater, every config file, all ten themes and the wallpaper generator.

```bash
curl -LO https://arch.stromen.se/tile.sh
bash tile.sh
```

`arch.stromen.se` is just this repository served through GitHub Pages on my own domain, so the link is shorter and easier to type on the Arch ISO. If you'd rather download straight from GitHub, this is the same file:

```bash
curl -LO https://raw.githubusercontent.com/samsec02/tile/main/tile.sh
bash tile.sh
```

> [!WARNING]
> Tile erases the **entire** drive you pick. Back up anything you want to keep first.
> This is a hobby project, so expect the occasional rough edge.

## What you get

- **Disk**: LUKS2 encryption, Btrfs with zstd compression, zram swap
- **Snapshots** (optional): snapper + snap-pac, one before and after every pacman transaction
- **Boot**: systemd-boot with a systemd-based initramfs that asks for the disk passphrase
- **Desktop**: Hyprland (Lua config), Waybar, fuzzel, mako, hyprlock, hypridle
- **Login**: greetd + tuigreet, which also unlocks GNOME Keyring at login
- **10 themes**: five colour families in dark and light, switched live with one key
- **Apps**: Firefox, Thunar and kitty, plus Discord, Signal, Spotify, VSCodium, VLC, Steam, Bitwarden and Mission Center from Flathub
- **Security basics**: ufw (incoming blocked), root account locked, sudo for your user
- **Updates**: `tile-update` updates the system, the apps and Tile itself

## How it works

### One file

`tile.sh` is the whole project. The config files (Hyprland, Waybar, kitty, mako, hypridle and the rest) are written out from heredocs inside the script, so there's nothing else to download. The same file can run in three modes:

| Command | What it does |
|---|---|
| `bash tile.sh` | Installs Arch from the live ISO (as root) |
| `bash tile.sh --update` | Updates an installed machine (what `tile-update` runs) |
| `bash tile.sh --render DIR` | Writes all of Tile's files for this machine into `DIR`, without touching the system |

The installer and the updater generate configs with the same code, so they can never drift apart.

### Hardware detection

The script reads the CPU maker from `/proc/cpuinfo`, the graphics from `lspci` (VGA, 3D and display controllers), and checks `/sys/class/power_supply/BAT*` to tell a laptop from a desktop. From that it picks one of the profiles below, which decides the microcode, GPU drivers, kernel parameters and initramfs hooks. For example, the NVIDIA profile adds `nvidia_drm.modeset=1` and drops the `kms` hook.

| Profile | Hardware | Extras |
|---|---|---|
| Laptop | Intel CPU and graphics | power-profiles-daemon, battery in Waybar |
| Desktop | AMD CPU and graphics | Lutris, Heroic, Windows added to the boot menu if found |
| Gaming laptop | Intel + NVIDIA | `nvidia-open`, `prime-run`, suspend/resume services, Lutris, Heroic |
| Other | Anything else | Asks about CPU, graphics, form factor and gaming, with the detected answers pre-selected |

The answers are saved in `/etc/tile/machine.env`, so `tile-update` can later regenerate exactly the same setup.

### Disk layout

| Partition | Size | Contents |
|---|---|---|
| 1 | 1 GiB | FAT32 EFI system partition, mounted at `/boot` |
| 2 | rest of the disk | LUKS2 → Btrfs |

| Btrfs subvolume | Mounted at |
|---|---|
| `@` | `/` |
| `@home` | `/home` |
| `@log` | `/var/log` |
| `@pkg` | `/var/cache/pacman/pkg` |
| `@snapshots` | `/.snapshots` (only if snapshots are enabled) |

All subvolumes are mounted with `noatime,compress=zstd`. Swap is zram, sized at half the RAM up to 8 GiB, so nothing is swapped to disk. TRIM is passed through the encryption (`fstrim.timer`), which keeps SSDs fast. The trade-off is that someone reading the raw disk can see which blocks are free.

### Themes and wallpapers

Every theme is a single row in `THEME_TABLE` at the top of the script: 14 colours per theme. From that one row the installer generates the Waybar stylesheet, kitty colours, fuzzel and mako configs, a lock-screen config, and a small `.theme` file. When you switch themes, `tile-theme` re-points a few symlinks, sets the GTK theme and icon set, and applies the window border colours live with `hyprctl eval`.

The wallpapers aren't image files in the repo. They're drawn during the install by a small Python script embedded in `tile.sh`. It needs no image libraries: it computes a 1920×1080 gradient with soft colour glows and a faint dot grid pixel by pixel, then encodes the PNG itself with `zlib`. Adding a theme is one new row in `THEME_TABLE`, and optionally a matching wallpaper entry.

### tile-update

`/usr/local/bin/tile-update` is a small launcher. It downloads the published `tile.sh` over HTTPS and checks it before running anything: the file needs the right first line, the `TILE_SCRIPT="tile"` marker, a valid `VERSION` and no bash syntax errors. If any check fails, or the site can't be reached, it falls back to the copy already installed and only updates packages. Because the update logic ships inside `tile.sh`, the newest version of the updater always does the work.

A run goes like this:

1. Shows new [Arch news](https://archlinux.org/news/) since the last update.
2. Runs `pacman -Syu`, then updates Flatpak apps.
3. If the published `VERSION` is higher than the installed one, it generates the new Tile files into a temporary folder and compares them with what's installed.
4. Shows a plan, and only continues once you confirm it.
5. Replaces system files one at a time (each fully written before being swapped in), backing up the old ones to `/var/lib/tile/backups`.
6. Updates your configs in `~/.config`. Tile stores a SHA-256 hash of every config it installed. If a file's hash no longer matches, you've edited it, so your version is kept and Tile's goes next to it as `.tile-new`.
7. Installs packages, apps and services that the new version adds. It never removes anything.
8. Reloads Hyprland, Waybar and mako.

## Requirements

- A UEFI machine (no Legacy/CSM boot)
- The official [Arch Linux ISO](https://archlinux.org/download/)
- An internet connection. For Wi-Fi on the ISO, run `iwctl` → `station wlan0 connect "Network name"`

## Install

Boot the Arch ISO, then:

```bash
loadkeys sv-latin1                     # optional: Swedish keyboard on the ISO
curl -LO https://arch.stromen.se/tile.sh
bash tile.sh                           # FAST=1 bash tile.sh skips the animations
```

The script detects your hardware, asks for a drive, a username, a hostname and two passwords (disk encryption and login), shows the full plan, and only starts after you type `ERASE`. Passwords go to `cryptsetup` and `chpasswd` through stdin, so they never appear in the process list or the log.

Don't pipe it into bash (`curl … | bash`). The installer asks questions, and those need your keyboard.

## Updating

```bash
tile-update
```

| Option | What it does |
|---|---|
| `--check` | Show what would change, without changing anything |
| `--system` | Packages and Flatpak only |
| `--tile` | Tile only |
| `--replace` | Use Tile's version of configs you edited (yours are backed up) |
| `--force` | Re-apply Tile even if the version hasn't changed |
| `--reconfigure` | Answer the hardware questions again |

Machines installed before v3.1 need this once to get `tile-update`:

```bash
curl -fsSL https://arch.stromen.se/tile.sh -o /tmp/tile.sh && bash /tmp/tile.sh --update
```

## Using the desktop

| Keys | Action |
|---|---|
| `Super` | App launcher |
| `Super + Enter` | Terminal |
| `Super + B` / `Super + E` | Firefox / files |
| `Super + Q` | Close window |
| `Super + F` / `Super + V` | Fullscreen / float |
| `Super + Arrows` | Move focus (`+ Shift` moves the window) |
| `Super + 1–0` | Switch workspace (`+ Shift` sends the window there) |
| `Super + T` | Theme menu |
| `Super + Shift + T` | Switch between dark and light |
| `Super + C` | Clipboard history |
| `Super + L` / `Super + Esc` | Lock / power menu |
| `Print` | Screenshot of an area |
| `Super + F1` | All shortcuts |

From a terminal you can also run `tile-theme nordic-light`, or `tile-theme` on its own for the menu.

## Customising

The settings at the top of `tile.sh` cover the timezone, keyboard layout, locale, package lists, Flatpak apps and `THEME_TABLE`. Hardware-specific packages are in `compose_profile`.

Updates are released by bumping `VERSION` at the top of `tile.sh` and pushing the file. Installed machines pick up the change on their next `tile-update`. A change pushed without a version bump only reaches fresh installs. A GitHub Actions check runs `bash -n` and ShellCheck on every push, and warns when `tile.sh` has changed but `VERSION` has not.

## Notes

- **Secure Boot** isn't supported. Turn it off in your firmware settings.
- **Trust**: `tile-update` runs whatever `tile.sh` is published, with your sudo rights, and the file isn't signed yet. Keep the GitHub account and the domain well protected.
- **Testing in VMware**: set the firmware to UEFI, turn off Secure Boot and turn on "Accelerate 3D graphics". kitty needs OpenGL 3.3, which some VMs don't provide; a CPU-drawn terminal like `foot` works there.
- **Logs**: the install log is in `/var/log/arch-install.log`, and the `tile-update` log is in `~/.local/state/tile/tile.log`.
