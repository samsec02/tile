# Tile

An installer for Arch Linux with a ready-to-use Hyprland desktop. Boot the Arch ISO, run one script, answer a few questions, and you get an encrypted system with a themed tiling desktop.

It's mostly tailored to my own machines, but it's easy to adapt: everything lives in one file, with the settings, packages and themes at the top.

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

- **Encrypted disk**: LUKS2 with Btrfs subvolumes and compressed RAM swap (zram)
- **Snapshots** (optional): snapper takes one before and after every package update
- **Desktop**: Hyprland, Waybar, fuzzel, mako, hyprlock and hypridle
- **Login screen**: greetd with tuigreet
- **10 themes**: five colour families, each in a dark and a light version
- **Apps**: Firefox, Thunar and kitty, plus Discord, Signal, Spotify, VSCodium, VLC, Steam, Bitwarden and Mission Center from Flathub
- **Security basics**: firewall on (incoming blocked), root account locked, sudo for your user
- **Updates**: one command, `tile-update`, for the system, apps and Tile itself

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

The script detects your hardware, asks for a drive, a username, a hostname and two passwords (disk encryption and login), shows the full plan, and only starts after you type `ERASE`.

Don't pipe it into bash (`curl … | bash`). The installer asks questions, and those need your keyboard.

### Hardware profiles

| Profile | Hardware | Extras |
|---|---|---|
| Laptop | Intel CPU and graphics | Power profiles, battery in the top bar |
| Desktop | AMD CPU and graphics | Lutris, Heroic, Windows in the boot menu if found |
| Gaming laptop | Intel + NVIDIA | NVIDIA driver, `prime-run`, Lutris, Heroic |
| Other | Anything else | Asks about your CPU, graphics and form factor, and picks the drivers |

## Updating

```bash
tile-update
```

This shows any new Arch news, updates packages and Flatpak apps, and then updates Tile if a newer version has been published. You see a plan before anything changes.

If you edited one of Tile's configs, your version is kept. Tile's new version is saved next to it as `.tile-new`, so you can compare the two.

| Option | What it does |
|---|---|
| `--check` | Show what would change, without changing anything |
| `--system` | Packages and Flatpak only |
| `--tile` | Tile only |
| `--replace` | Use Tile's version of configs you edited (yours are backed up) |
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

## Themes

Tokyo Night, Matcha Pastel, Sunset Ember, Nordic Frost and Rose Quartz, each in dark and light. A theme changes the top bar, terminal, launcher, notifications, lock screen, window borders, wallpaper and GTK apps all at once.

From a terminal: `tile-theme nordic-light`, or `tile-theme` on its own for the menu.

## Customising

Everything lives in one file, `tile.sh`. The settings at the top cover the timezone, keyboard layout, locale, package lists, Flatpak apps and the theme colours.

To publish a change, bump `VERSION` at the top of `tile.sh` and push it. Installed machines pick it up on their next `tile-update`. If you push without bumping the version, only fresh installs get the change.

## Notes

- **Secure Boot** isn't supported. Turn it off in your firmware settings.
- **Testing in VMware**: set the firmware to UEFI, turn off Secure Boot and turn on "Accelerate 3D graphics". kitty needs OpenGL 3.3, which some VMs don't provide; a CPU-drawn terminal like `foot` works there.
- **Logs**: the install log is in `/var/log/arch-install.log`, and the `tile-update` log is in `~/.local/state/tile/tile.log`.
