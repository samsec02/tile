<p align="center">
  <img src="screenshots/tile-logo.svg" width="120" alt="Tile logo">
</p>

# Tile

An installer for Arch Linux with a ready-to-use Hyprland desktop. Boot the Arch ISO, run one script, answer a few questions, and you get an encrypted system with a themed tiling desktop.

It's mostly tailored to my own machines, but it's easy to adapt. Everything lives in one bash file: the installer, the updater, every config file, all ten themes, the app catalog and the wallpaper generator.

Is it a distro? Borderline. It's one bash script with ambitions.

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

![The Tile desktop: Hyprland with Waybar and the Tokyo Night theme](screenshots/homescreen.png)

## Theme screenshots

Five colour families, each in a dark and a light variant. `SUPER + T` opens the theme menu, `SUPER + SHIFT + T` switches between dark and light. The bar, borders, terminal and wallpaper all change together, and so does the Tile logo in the top-left corner of the bar.

| Theme | Dark | Light |
|---|---|---|
| Tokyo Night | ![Tokyo Night, dark](screenshots/2026-12-06_17-42-17.png) | ![Tokyo Night, light](screenshots/2026-12-06_17-42-23.png) |
| Matcha Pastel | ![Matcha Pastel, dark](screenshots/2026-12-06_17-42-32.png) | ![Matcha Pastel, light](screenshots/2026-12-06_17-42-42.png) |
| Sunset Ember | ![Sunset Ember, dark](screenshots/2026-12-06_17-42-51.png) | ![Sunset Ember, light](screenshots/2026-12-06_17-42-58.png) |
| Nordic Frost | ![Nordic Frost, dark](screenshots/2026-12-06_17-43-10.png) | ![Nordic Frost, light](screenshots/2026-12-06_17-43-17.png) |
| Rose Quartz | ![Rose Quartz, dark](screenshots/2026-12-06_17-43-26.png) | ![Rose Quartz, light](screenshots/2026-12-06_17-43-34.png) |

## What you get

- **Disk**: LUKS2 encryption, Btrfs with zstd compression, zram swap
- **Snapshots** (optional): snapper + snap-pac, one before and after every pacman transaction
- **Boot**: systemd-boot with a systemd-based initramfs that asks for the disk passphrase
- **Kernel**: Arch's own, or CachyOS's low-latency kernel with Arch's kept as a backup boot entry
- **Desktop**: Hyprland (Lua config), Waybar with pixel-cornered modules to match the logo, fuzzel, mako, hyprlock, hypridle
- **Tile menu and control plane**: click the logo for the Tile menu; `Super + I` opens a control plane with Wi-Fi, Bluetooth, volume, brightness, night light, do not disturb, low latency for games, power mode, the battery charge limit and the theme
- **Login**: greetd + tuigreet, which also unlocks GNOME Keyring at login
- **10 themes**: five colour families in dark and light, switched live with one key
- **Apps**: Firefox, Nautilus (GNOME Files) and kitty, plus your pick from a catalog of 36 Flathub apps and the Google apps
- **Welcome window**: opens on the first login and shows the app installs until they're done
- **Secure DNS** (optional): encrypted DNS over TLS via Cloudflare, AdGuard DNS or Quad9
- **Security basics**: ufw (incoming blocked), root account locked, sudo for your user
- **Signed updates**: `tile-update` updates the system, the apps and Tile itself, and only runs releases signed with the post-quantum release key

## Commands

These are installed in `/usr/local/bin`. Run them as your normal user; they ask for your password when they need it.

### `tile-update`: update everything

```bash
tile-update
```

Shows new [Arch news](https://archlinux.org/news/), updates packages and Flatpak apps, then updates Tile itself if a new version has been published. You see a plan before anything changes.

| Option | What it does |
|---|---|
| `--check` | Show what would change, without changing anything |
| `--system` | Arch news, packages and Flatpak only |
| `--tile` | Tile only |
| `--replace` | Use Tile's version of configs you edited (yours are backed up) |
| `--force` | Re-apply Tile even if the version hasn't changed |
| `--reconfigure` | Answer the hardware questions again |
| `-y`, `--yes` | Don't ask for confirmation |

If you edited one of Tile's configs and the new version changes it too, your file is kept and Tile's goes next to it as `.tile-new`. Compare them with `diff -u ~/.config/<file>{,.tile-new}`.

When something is waiting, a badge shows up in the bar with the number of package and Flatpak updates, plus the version number when a new Tile release is out. It checks once an hour and after every `tile-update`. Left-click opens `tile-update` in a terminal; right-click checks again. `tile-update-check` prints the same counts in a terminal.

Failed downloads are retried automatically, both here and in the installer, with a short pause between attempts.

### `tile-apps`: add or remove apps

```bash
tile-apps          # checklist: ticked = installed
tile-apps --list   # show the catalog and what's installed
```

Tick or untick apps by number and press Enter. Tile shows what it will install and remove, and asks before doing it. Removed apps keep their settings in `~/.var/app/<app id>`. The installer shows the same checklist.

![The app checklist](screenshots/app-selector.png)

| Category | Apps |
|---|---|
| Browsers | Google Chrome, Brave, Tor Browser |
| Chat | Discord, Signal, Telegram |
| Media | Spotify, VLC |
| Creative | GIMP, Inkscape, OBS Studio, Kdenlive |
| Office | LibreOffice, Calendar, Thunderbird, Obsidian, Zotero |
| Suites | Google apps (see below) |
| Utilities | Calculator, Image Viewer, PDF Viewer, LocalSend |
| Development | VSCodium, VS Code |
| AI | Alpaca |
| Security | Bitwarden, KeePassXC, Flatseal |
| System | Mission Center, Remmina, Gear Lever |
| Gaming | Steam, Lutris, Heroic, ProtonUp-Qt, Bottles, Prism Launcher |

**Google apps** isn't a Flatpak: ticking it adds 13 launcher entries that open in their own window, without tabs or an address bar. They are Gmail, Google Calendar, Drive, Docs, Sheets, Slides, Photos, Keep, Meet, Maps, Messages, Gemini and YouTube. They open in Google Chrome, which is ticked as well if it isn't already, and use your normal Chrome profile, so you sign in once. Unticking it removes the entries again.

### `tile-webapp`: any website as an app

```bash
tile-webapp                                    # list your web apps
tile-webapp add ChatGPT https://chatgpt.com    # add one
tile-webapp add Notion https://notion.so notion
tile-webapp remove ChatGPT
```

A web app gets its own entry in the app launcher, with an icon, and opens in its own window without tabs or an address bar. Web apps open in Google Chrome, or Brave or Chromium if Chrome isn't installed.

Icons come from the [Dashboard Icons](https://github.com/homarr-labs/dashboard-icons) collection. Tile looks one up by the app's name, or by the name you give as the third argument (`notion` above); you can also give a link to a PNG. If none is found, a generic icon is used. The Google apps in `tile-apps` are made the same way. Web apps live in your own folder (`~/.local/share/applications`), so no sudo is needed.

### `tile-dns`: encrypted DNS

```bash
tile-dns              # pick a service
tile-dns quad9        # or: cloudflare, adguard, off
tile-dns --status     # show what's in use
```

| Service | What it does |
|---|---|
| Cloudflare | Fast, no filtering |
| AdGuard DNS | Blocks ads and trackers |
| Quad9 | Blocks known malware domains; Swiss non-profit |
| Off | Uses the network's own DNS, unencrypted |

![Choosing a DNS service in the installer](screenshots/DNS.png)

Wi-Fi with a login page (hotels, trains, cafés) often blocks encrypted DNS. Run `tile-dns off`, log in, then switch back.

### `tile-doctor`: health check

```bash
tile-doctor
```

Checks the system and changes nothing. Each warning comes with the command that usually fixes it. It looks at:

- failed services, and Tile's services that aren't enabled
- disk space on `/` and `/boot`, clock sync, and a pending reboot after a kernel update
- a left-over pacman lock, `.pacnew` files, orphaned packages and waiting updates
- the network, DNS lookups, secure DNS and the firewall
- chosen apps that aren't installed, and snapshots
- configs with a `.tile-new` version waiting
- the kernel: whether the CachyOS kernel (if chosen) is installed and safe to boot
- battery wear, on laptops

It exits with 1 when it finds a problem, so it also works in scripts.

### `tile-hardware`: system overview

```bash
tile-hardware        # or: tilefetch
tilefetch --no-logo
```

A neofetch-style overview in the colours of the active theme: the Tile logo next to the OS, kernel (Arch or CachyOS), uptime, packages, desktop and theme, CPU, GPUs, memory and disk usage with meters, each display's resolution and refresh rate, the battery, DNS and the security setup. It only reads, and needs no root.

### `tile-scaling`: make things bigger

```bash
tile-scaling              # pick a screen and a scale from a menu
tile-scaling 1.25         # set the scale of the only (or first) screen
tile-scaling eDP-1 1.6    # set the scale of one screen
tile-scaling --status     # screens, pixel density and a suggested scale
tile-scaling reset        # every screen back to 1
```

Every screen starts at scale 1. Dense laptop panels, like 2560×1600 on 16 inches, usually look better at 1.25 to 1.6. The menu only offers scales that come out in whole pixels for that screen, shows what each one looks like (for example "looks like 1920x1200"), and marks a suggestion based on the screen's pixel density. The choice is saved in `~/.config/tile/scaling` and applied by Hyprland at every start, so `hyprland.lua` stays untouched.

### `tile-kernel`: choose the kernel

```bash
tile-kernel             # installed kernels and the boot default
tile-kernel cachyos     # add the CachyOS kernel and boot it by default
tile-kernel arch        # remove it again
```

Arch's own kernel (`linux`) is always installed. `tile-kernel cachyos` adds `linux-cachyos` next to it, plus `linux-cachyos-nvidia-open` on NVIDIA machines. The CachyOS kernel becomes the boot default, and Arch's kernel stays in the boot menu as a backup. `tile-kernel arch` removes the CachyOS kernel, its repository and its key. How this works is described under [Kernel choice](#kernel-choice).

### `tile-theme`: change the theme

All ten themes are shown under [Theme screenshots](#theme-screenshots).

```bash
tile-theme                # menu (same as Super + T)
tile-theme toggle         # dark <-> light (same as Super + Shift + T)
tile-theme nordic-light   # switch directly
```

New installs start with `nordic-dark`. Themes: `tokyo-dark`, `tokyo-light`, `matcha-dark`, `matcha-light`, `sunset-dark`, `sunset-light`, `nordic-dark`, `nordic-light`, `rose-dark`, `rose-light`.

### `tile-panel`: Tile menu and control plane

```bash
tile-panel menu       # the Tile menu (click the logo in the bar)
tile-panel control    # the control plane (Super + I, or the button at the right end of the bar)
```

The **Tile menu** opens under the logo: About this computer, Control plane, Apps, Check for updates, Health check, Change theme, Keyboard shortcuts, then Lock, Sleep, Log out, Restart and Shut down. Log out, Restart and Shut down ask for a second click, so a slip doesn't end your session.

The **control plane** opens at the right side of the bar:

- **Quick toggles:** Wi-Fi, Bluetooth, night light, do not disturb, keep awake (no dimming, locking or sleep until you switch it off or log out) and low latency (see `tile-latency` below). The `›` next to Wi-Fi and Bluetooth opens their settings (`nmtui`, Blueman).
- **Sound:** volume (click the icon to mute; `›` opens pavucontrol), and a list of outputs to switch between, for example speakers, headphones or HDMI, when there's more than one.
- **Brightness:** a slider, on laptops.
- **Power mode:** power saver, balanced or performance, on every machine. It starts on balanced; performance lets the CPU boost harder and stay at high clocks. Desktops whose CPU driver has no performance mode only show saver and balanced.
- **Battery:** charge level, and **Limit charge to 80%** on laptops that support it.
- **Theme:** the five colour families, and dark or light.
- **Power:** lock, sleep, log out, restart and shut down.

It only shows what the machine has: no Wi-Fi toggle on a desktop without Wi-Fi, no brightness without a built-in screen, no battery section without a battery. It follows the current theme's colours, and Escape or a click outside closes it.

### `tile-latency`: low latency for games

```bash
tile-latency           # on or off?
tile-latency on        # fullscreen Steam games may tear
tile-latency off       # back to normal
```

Normally, a finished frame waits for the screen's next refresh before it's shown. With low latency on, a fullscreen Steam game shows each frame the moment it's ready. That cuts input lag, which matters most in fast competitive games. The cost is tearing: a visible line where two frames meet, mostly at high frame rates.

It only applies while a Steam game (one running through Proton) is fullscreen and the only thing on its screen. The desktop, other apps and windowed games are unchanged. It's off by default, because Hyprland calls tearing experimental and some drivers show glitches with it. The "Low latency" toggle in the control plane does the same thing, and the setting is remembered.

### `tile-battery-limit`: keep the battery healthy

```bash
tile-battery-limit           # is the limit on?
tile-battery-limit on        # stop charging at 80%
tile-battery-limit off       # charge to 100% again
```

A battery that sits at 100% while plugged in wears out faster. With the limit on, charging stops early. The control plane switch does the same thing.

| Laptop | How | Stops at |
|---|---|---|
| ThinkPad, ASUS, Dell and others with a charge threshold | `charge_control_end_threshold` | 80% |
| Lenovo IdeaPad, Yoga, Legion | conservation mode (`charge_types` = Long Life, or `conservation_mode` on older kernels) | about 80%, or 60% on some models; the firmware decides |

Changing the limit needs root. A polkit rule from Tile lets members of the `wheel` group run this one command without a password; it accepts only `on`, `off` and `restore`. The setting is saved and applied again at every login.

### Desktop helpers

These are mostly started by keyboard shortcuts, but you can run them from a terminal too.

| Command | What it does | Shortcut |
|---|---|---|
| `tile-screenshot area` | Screenshot of an area, saved to `~/Pictures/Screenshots` and copied | `Print`, `Super + Shift + S` |
| `tile-screenshot screen` | Screenshot of the whole screen | `Shift + Print` |
| `tile-clipboard` | Clipboard history | `Super + C` |
| `tile-powermenu` | Lock, log out, suspend, reboot or shut down | `Super + Esc` |
| `tile-keybinds` | List of all shortcuts | `Super + F1` |
| `tile-sysmon` | Opens Mission Center, if it's installed | `Ctrl + Shift + Esc` |
| `tile-update-check` | Counts waiting updates (what the bar badge shows) | |
| `tile-welcome --page` | The welcome window's page: app install progress and a link to this README | |

## Requirements

- A UEFI machine (no Legacy/CSM boot)
- The official [Arch Linux ISO](https://archlinux.org/download/)
- An internet connection. For Wi-Fi on the ISO, run `iwctl` → `station wlan0 connect "Network name"`

## Install

Boot the Arch ISO, then:

```bash
loadkeys sv-latin1                     # optional: your keyboard layout for the commands below
curl -LO https://arch.stromen.se/tile.sh
bash tile.sh                           # FAST=1 bash tile.sh skips the animations
```

![The installer starting: hardware scan and boot checks](screenshots/first-run.png)

The installer detects your hardware, then asks for:

- the keyboard layout (used right away, so names and passwords are typed with it) and the time zone. The time zone accepts a city name such as `tokyo` or `new york`
- a drive
- a username and a hostname
- whether to set up snapshots
- which apps to install
- which kernel to use (CachyOS's is pre-selected on gaming machines without NVIDIA)
- which DNS service to use
- two passwords: disk encryption and login

It shows the full plan and only starts after you type `ERASE`. Passwords go to `cryptsetup` and `chpasswd` through stdin, so they never appear in the process list or the log.

![A finished install, ready to reboot](screenshots/post-reboot.png)

Don't pipe it into bash (`curl … | bash`). The installer asks questions, and those need your keyboard.

### First boot

After the reboot, unlock the disk and log in. A small **Welcome to Tile** window opens on the first login, once per user.

The Flathub apps are normally installed during the install. If that step fails, or on NVIDIA machines, they're installed on first boot by `flatpak-firstboot.service` instead. The welcome window lists every chosen app with its status, shows overall progress, and refreshes every few seconds. When every app is in place it reports the installation as complete and sends a desktop notification. If the apps were already installed, it says so right away. The window also lists the essential shortcuts and commands, and links to this README.

![The welcome window after the apps are installed](screenshots/welcome.png)

Closing the window doesn't stop anything; the installs keep running in the background. To follow them in a terminal, run `journalctl -fu flatpak-firstboot`. To open the page again, run `tile-welcome --page`.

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
| `Super + S` | Scratchpad (a hidden workspace) |
| Click the Tile logo | Tile menu (right-click: app launcher) |
| `Super + I` | Control plane |
| `Super + T` | Theme menu |
| `Super + Shift + T` | Switch between dark and light |
| `Super + C` | Clipboard history |
| `Super + L` / `Super + Esc` | Lock / power menu |
| `Print` | Screenshot of an area |
| `Ctrl + Shift + Esc` | System monitor (Mission Center) |
| `Super + F1` | All shortcuts |

## Design choices

Why Tile is built the way it is.

### Why Tile?

I got tired of setting up my machines by hand, the same way, every time. The plan was a simple install script. It turned out to be a lot more fun than I thought, one feature led to the next, and here we are.

### Why one file?

Everything is in `tile.sh`: the installer, the updater, every config, every theme and the wallpaper generator. On the Arch ISO there's nothing else to download, so one `curl` is enough. One file is also easy to audit: what you read is exactly what runs. And one signature covers the whole thing, so a signed release can't be half-updated or mixed with files from another version. The trade-off is a long script, which is why it's split into clearly marked sections, and why the tables at the top (apps, themes, DNS, keyboards) are where most changes happen.

### Why Arch?

Arch is bleeding edge: new kernels, drivers and desktop releases arrive within days, which matters for new hardware and for Hyprland, which moves fast. It's also built from the ground up by you, not by someone else. Nothing is installed that you didn't ask for, so every package on a Tile system is there for a reason, and all of it can be changed.

### Why Hyprland?

To me, tiling is the future of the desktop. Windows never overlap, and you never spend time dragging them around or hunting for one behind another: the computer arranges them for you, and keyboard shortcuts move between them. Hyprland does this with smooth animations and a modern Wayland base, so it doesn't feel like a trade-off against a traditional desktop.

### Why Btrfs?

- **Snapshots.** Btrfs is copy-on-write, so a snapshot of the whole system is instant and initially takes no space. That's what makes snapshots before and after every update practical.
- **Subvolumes instead of partitions.** `/`, `/home`, the logs and the package cache are separate subvolumes, so they can be snapshotted and managed separately, but they share the free space. No partition is ever too small.
- **Transparent compression.** zstd compresses data as it's written. It saves space and often speeds up reads, because less data has to come off the disk.
- **Checksums.** Every block is checksummed, so silent corruption is detected instead of quietly spreading.

### Why encryption by default?

Full-disk encryption (LUKS2) is a small thing that protects a lot. If a laptop is stolen, or a drive is sold, sent for repair or thrown away, the data on it is unreadable without the passphrase. On any modern CPU the cost is one passphrase at boot and no noticeable slowdown. It doesn't protect a running, unlocked system; that's what the firewall, the locked root account and updates are for.

### Why Flatpak for apps?

The system itself comes from Arch's repositories, but desktop apps come from Flathub. Flatpaks run sandboxed, with only the permissions they ask for (Flatseal shows and changes them). They bring their own libraries, so a big Arch update can't break Discord or Steam, and an app update can't break the system. On a rolling distro, that separation keeps things calm. The cost is disk space: shared runtimes take a few GB.

### Why systemd-boot?

It's the simplest boot loader for UEFI machines. Each boot entry is a small text file in `/boot/loader/entries`, which makes it easy for Tile to manage two kernels and switch the default automatically. It finds Windows on its own for dual boot, and there's no GRUB config to regenerate. The trade-off is that it can't boot into Btrfs snapshots; rolling back is done from the running system or the ISO.

### Why zram instead of a swap partition?

zram is swap in compressed RAM. Rarely used memory gets compressed instead of written to disk, which is far faster than disk swap and saves SSD writes, and no partition has to be sized up front. The trade-off is that there's no hibernation (suspend-to-disk). Suspend to RAM works as usual.

### Why encrypted DNS?

Plain DNS shows every site you visit to the network you're on and to your ISP, and it can be tampered with along the way. DNS over TLS encrypts those lookups. Quad9 is the default because it also blocks known malware domains and is run by a Swiss non-profit. It's one command to change or turn off, because some networks (hotel Wi-Fi, mostly) block it.

### Why two kernels?

Well, why not. Arch's kernel is always installed, so the CachyOS kernel is a choice, never a risk. The CachyOS kernel has some real advantages:

- **Lower latency.** Full preemption and a 1000 Hz timer let the kernel switch to waiting work sooner. Apps open and react more instantly, and the desktop stays responsive under load.
- **Smoother gaming under load.** The scheduler tuning keeps frame times steadier when other things run in the background, like a browser, a download or a voice chat.
- **Compiler optimisations.** It's built with Clang, LTO and profile-guided optimisation (AutoFDO and Propeller), so the kernel's own code runs a little faster.
- **New kernels quickly.** CachyOS tracks the newest kernel releases closely, which helps with new hardware.
- **Prebuilt NVIDIA modules.** The NVIDIA driver comes ready for the CachyOS kernel, with nothing to compile.

Keeping Arch's kernel next to it means there's always a known-good kernel in the boot menu. Tile also switches the boot default back to Arch's kernel by itself when the CachyOS one can't boot safely.

### Why signed updates?

`tile-update` can replace files as root, so whoever controls `tile.sh` controls every installed machine. Signing every release with a key that only lives on my own machines means a compromised GitHub account or a tampered download still can't push an update: installed machines simply refuse it. minisign is used because it's small and does one thing, with one key and one signature file, instead of a full GPG setup.

### Why do updates never remove anything?

`tile-update` adds what a new version needs, but never uninstalls packages, apps or services, and never overwrites configs you edited. A system you've used for months has your own changes in it, and an update shouldn't decide those are wrong. Removing things stays a choice you make yourself.

### Why all the commands?

Each `tile-` command exists because doing the same thing by hand was annoying, error-prone, or easy to forget.

- **`tile-update`**: one command for everything: Arch news, packages, Flatpaks and Tile itself. Updating Tile shouldn't mean reinstalling, and it should never throw away the changes you made, which is why edited configs are kept.
- **`tile-apps`**: the apps you want change over time. Ticking them in a list beats remembering Flatpak IDs.
- **`tile-dns`**: encrypted DNS is great until a hotel Wi-Fi login page blocks it. Turning it off and on again should be one command, not a config file.
- **`tile-kernel`**: switching kernels involves a repository, a key, packages and boot entries. One command does all of it, and undoes all of it.
- **`tile-doctor`**: when something feels off, there should be one place to look first, and it should tell you the fix, not just the problem.
- **`tile-theme`**: ten themes are only fun if switching is instant, so the bar, borders, terminal and wallpaper change together.
- **`tile-scaling`**: the right scale depends on the screen, and editing monitor rules by hand means looking up names and valid values. A menu with only the values that work is quicker.
- **`tile-hardware`** (`tilefetch`): every Linux setup needs a fetch. This one shows what Tile actually set up: kernel, displays at their real refresh rate, encryption and DNS.
- **`tile-update-check`**: powers the update badge, so you see waiting updates without having to remember to check.

## How it works

### One file

`tile.sh` is the whole project. The config files (Hyprland, Waybar, kitty, mako, hypridle and the rest) are written out from heredocs inside the script, so there's nothing else to download. The same file runs in several modes:

| Command | What it does |
|---|---|
| `bash tile.sh` | Installs Arch from the live ISO (as root) |
| `bash tile.sh --update` | Updates an installed machine (what `tile-update` runs) |
| `bash tile.sh --apps` | Adds or removes apps (what `tile-apps` runs) |
| `bash tile.sh --dns` | Chooses encrypted DNS (what `tile-dns` runs) |
| `bash tile.sh --render DIR` | Writes all of Tile's files for this machine into `DIR`, without touching the system |

The installer and the updater generate configs with the same code, so they can never drift apart.

### Hardware detection

The script reads the CPU maker from `/proc/cpuinfo`, the graphics from `lspci` (VGA, 3D and display controllers), and checks `/sys/class/power_supply/BAT*` to tell a laptop from a desktop. From that it picks one of the profiles below, which decides the microcode, GPU drivers, kernel parameters and initramfs hooks. For example, the NVIDIA profile adds `nvidia_drm.modeset=1` and drops the `kms` hook.

| Profile | Hardware | Extras |
|---|---|---|
| Laptop | Intel CPU and graphics | Battery in Waybar, battery charge limit |
| Desktop | AMD CPU and graphics | Gaming apps pre-ticked, Windows added to the boot menu if found |
| Gaming laptop | Intel + NVIDIA | `nvidia-open`, `prime-run`, suspend/resume services, gaming apps pre-ticked |
| Other | Anything else | Asks about CPU, graphics and form factor, with the detected answers pre-selected |

On hardware that doesn't match a profile, the installer asks instead, with the detected answers pre-selected:

![The hardware questions of the Other profile](screenshots/more-info.png)

The answers, the chosen apps and the DNS service are saved in `/etc/tile/machine.env`, so `tile-update` can later regenerate exactly the same setup.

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

### Apps

The catalog is `APP_TABLE` at the top of the script: one row per app, with its Flathub ID, name, category and default. The installer shows it as a checklist. Gaming apps are pre-ticked on machines with a dedicated GPU, and the rest follow each row's default.

`tile-update` never installs an app you didn't choose. When a new Tile version adds an app to the catalog, the update only mentions it, and you can add it with `tile-apps`.

### Kernel choice

The [CachyOS](https://cachyos.org/) kernel is built for low latency: full preemption, a 1000 Hz timer, and compiler optimisations (LTO, profile-guided). On a desktop this mostly shows as smoother frame times when other things run in the background.

![The kernel question in the installer](screenshots/kernel-selector.png)

It comes from CachyOS's own package repository. Tile adds only what's needed for the kernel:

- **Pinned key.** CachyOS's signing key is fetched from a keyserver and only trusted if its full fingerprint matches the one in `tile.sh` (`882DCFE48E2051D48E2562ABF3B607488DB35A47`).
- **Repository below Arch's.** `[cachyos]` is added at the end of `/etc/pacman.conf`, between `# >>> tile: cachyos` markers. Every package Arch also ships keeps coming from Arch; only the kernel, its NVIDIA module and CachyOS's keyring and mirror list come from CachyOS. CachyOS's fully optimised repositories (x86-64-v3/v4) are not used.
- **Two boot entries.** `arch.conf` and `cachyos.conf`, with the same kernel options. The default is the CachyOS entry.

A pacman hook (`/etc/pacman.d/hooks/95-tile-kernel.hook`) runs `tile-kernel --sync` after every transaction that touches a kernel or the NVIDIA driver. It keeps the boot entries in step with the installed kernels and checks that the CachyOS kernel can boot. On NVIDIA machines that includes the driver: a kernel module only works with the `nvidia-utils` version it was built for, and Arch and CachyOS release driver updates on separate schedules. When CachyOS's module lags behind, the hook makes Arch's kernel the boot default and says so. Once the versions match again, the CachyOS kernel is the default again.

If the CachyOS repository or key can't be reached during the install, the step is skipped, everything it added is removed, and the system boots Arch's kernel.

### Secure DNS

DNS goes through systemd-resolved, with `/etc/resolv.conf` linked to its local stub. Secure DNS adds `/etc/systemd/resolved.conf.d/tile-dns.conf`:

- `DNSOverTLS=yes` makes encryption mandatory.
- `Domains=~.` sends every lookup to the chosen servers instead of the network's.
- An empty `FallbackDNS=` means nothing ever falls back to plain-text DNS.
- Each server is given as `IP#hostname`, so its TLS certificate is checked.

### Themes and wallpapers

Every theme is a single row in `THEME_TABLE` at the top of the script: 14 colours per theme. From that one row the installer generates the Waybar stylesheet, kitty colours, fuzzel and mako configs, a lock-screen config, and a small `.theme` file. When you switch themes, `tile-theme` re-points a few symlinks, sets the GTK theme and icon set, and applies the window border colours live with `hyprctl eval`.

The wallpapers aren't image files in the repo. They're drawn during the install by a small Python script embedded in `tile.sh`. It needs no image libraries: it computes a 1920×1080 gradient with soft colour glows and a faint dot grid pixel by pixel, then encodes the PNG itself with `zlib`. Adding a theme is one new row in `THEME_TABLE`, and optionally a matching wallpaper entry.

### tile-update and signed releases

`/usr/local/bin/tile-update` is a small launcher. It downloads the published `tile.sh` and its signature, `tile.sh.minisig`, over HTTPS, and checks them before running anything:

1. The file needs the right first line, the `TILE_SCRIPT="tile"` marker, a valid `VERSION` and no bash syntax errors.
2. The signature must verify with [minisign](https://jedisct1.github.io/minisign/) against the release key, installed in `/usr/local/share/tile/minisign.pub`.

If either check fails, or the site can't be reached, it runs the copy already installed instead: packages and apps still update, Tile itself doesn't. Because the update logic ships inside `tile.sh`, the newest version of the updater always does the work.

A run goes like this:

1. Shows new Arch news since the last update; if there is any, it asks before continuing.
2. Runs `pacman -Syu`, then updates Flatpak apps.
3. If the published `VERSION` is higher than the installed one, it generates the new Tile files into a temporary folder and compares them with what's installed.
4. Shows a plan, and only continues once you confirm it.
5. Replaces system files one at a time (each fully written before being swapped in), backing up the old ones to `/var/lib/tile/backups`.
6. Updates your configs in `~/.config`. Tile stores a SHA-256 hash of every config it installed. If a file's hash no longer matches, you've edited it, so your version is kept.
7. Installs packages and services the new version needs. It never removes anything.
8. Reloads Hyprland, Waybar, mako and open kitty windows.

## Customising

The settings at the top of `tile.sh` cover the default time zone and keyboard layout (`KEYBOARD_TABLE` lists the layouts the installer offers), the locale, package lists, `APP_TABLE`, `DNS_TABLE` and `THEME_TABLE`. Hardware-specific packages are in `compose_profile`.

### How releases work

Every release is signed. A release is a `tile.sh` with a higher `VERSION`, plus a matching signature file, `tile.sh.minisig`, made with `minisign -Sm tile.sh -x tile.sh.minisig`. Since 3.8 the release key is a post-quantum **SLH-DSA** key (minisign 2.x), a hash-based signature scheme that stays secure even against future quantum computers. Verifying needs minisign 2.0 or newer, which every Tile machine gets through `pacman -Syu`. The secret key that creates the signature never goes into the repository. Both files are published together.

Installed machines pick up a release on their next `tile-update`. A change without a version bump only reaches fresh installs, and a `tile.sh` without a matching signature is refused.

A GitHub Actions check runs `bash -n` and ShellCheck on every push. It fails when the signature doesn't match `tile.sh`, and warns when `tile.sh` has changed but `VERSION` has not.

The public half of the release key is `TILE_PUBKEY` in `tile.sh`. A fork needs its own key pair (`minisign -G`), with its own public key in `TILE_PUBKEY`.

## Notes

- **Secure Boot** isn't supported. Turn it off in your firmware settings.
- **Fresh installs aren't verified automatically.** The Arch ISO has no copy of the release key. To check by hand, run `pacman -Sy minisign` on the ISO, then `minisign -Vm tile.sh -x tile.sh.minisig -P <public key>`, with the key taken from `TILE_PUBKEY` in this repository.
- **Zotero and VS Code** on Flathub are community repackages, not official builds. **Tor Browser** installs the Tor Project's launcher, which downloads and verifies Tor Browser on first start.
- **Testing in VMware**: set the firmware to UEFI, turn off Secure Boot and turn on "Accelerate 3D graphics". kitty needs OpenGL 3.3, which some VMs don't provide; a CPU-drawn terminal like `foot` works there.
- **Displays** run at the highest refresh rate they offer (`mode = "highrr"` in `~/.config/hypr/hyprland.lua`), at scale 1. Change the scale with `tile-scaling`. For an exact mode or position per screen, add an `hl.monitor({ output = "DP-1", mode = "2560x1440@165", ... })` rule there; `hyprctl monitors` lists the names and modes.
- **Slow first-boot downloads**: Flathub is served through a CDN, and sometimes a slow route gets picked. `sudo systemctl restart flatpak-firstboot` reconnects and carries on where it stopped.
- **Logs**: the install log is in `/var/log/arch-install.log`, and the `tile-update` log is in `~/.local/state/tile/tile.log`.

## License

Tile is released under the [MIT License](LICENSE). The Arch Linux packages it installs keep their own licenses.

Tile is an independent project based on Arch Linux. It is not affiliated with or endorsed by the Arch Linux project. Arch Linux is a trademark of its respective owners.
