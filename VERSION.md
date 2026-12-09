# Versions

What changed in each release of Tile, newest first. Installed machines get every release through `tile-update`.

## 4.0.1

**Fixed**
- **The control plane was slow, and could open nearly empty:** right after an install it sometimes showed only the logo and the theme, and buttons took about a second to react. It now reads everything at the same time, talks to Bluetooth and power profiles directly instead of through slow helper programs, and already knows the state when it first opens. Buttons change the moment you click them.

## 4.0

**Added**
- **Google apps:** a new Suites section in the app checklist. Ticking Google apps adds Gmail, Google Calendar, Drive, Docs, Sheets, Slides, Photos, Keep, Meet, Maps, Messages, Gemini and YouTube to the launcher, each with its logo, opening in its own window. They open in Google Chrome, which is added too.
- **`tile-webapp`:** turn any website into an app with its own launcher entry and icon: `tile-webapp add <name> <url>`.
- **Browsers** in the app checklist: Google Chrome and Brave, next to Tor Browser, which moved here from Security.
- **Control plane:** a keep awake toggle (no dimming, locking or sleep until it's switched off or you log out), and a sound output list to switch between speakers, headphones and HDMI.

**Changed**
- **Nautilus (GNOME Files)** is the file manager (`Super + E`, and for opening folders). New installs get Nautilus instead of Thunar; on installed machines, `tile-update` adds Nautilus and leaves Thunar installed.
- **The app launcher is bigger:** larger text and icons, and more space between rows.
- **Nordic Frost Dark** is the default theme for new installs. Installed machines keep their theme.

## 3.9.4

**Added**
- **Low latency for games:** a "Low latency" toggle in the control plane, or `tile-latency on`. Fullscreen Steam games then show each frame as soon as it's ready instead of waiting for the screen's refresh, which cuts input lag but can tear. It's off by default and only affects fullscreen Steam games.
- **Power mode on desktops:** saver, balanced and performance are now on every machine, not only laptops, and switchable in the control plane. Machines start on balanced. On some desktops the CPU driver only offers saver and balanced.

## 3.9.3

**Changed**
- The Tile menu and the control plane use the same background colour as the modules in the bar, so the whole top of the screen matches.

## 3.9.2

**Changed**
- The Tile menu and the control plane have a border in the theme's accent colour again, now as one solid border all the way around.

## 3.9.1

**Changed**
- The control panel is renamed the **control plane**. It and the Tile menu are now plain boxes in the theme's colours, without the coloured lines above and below.

**Fixed**
- The control plane kept its old colours when the theme changed while it was open. It now recolours right away.

## 3.9

**Added**
- **Tile menu:** click the Tile logo in the bar for a menu with About this computer, the control plane, apps, updates, the health check, themes and shortcuts, plus lock, sleep, log out, restart and shut down. Right-click the logo for the app launcher.
- **Control plane** (`Super + I`, or the new button at the right end of the bar): Wi-Fi, Bluetooth, night light and do not disturb toggles, volume and brightness sliders, power mode, the battery level, the theme, and the power buttons. It only shows what the machine has, and it follows the current theme.
- **Battery charge limit:** "Limit charge to 80%" in the control plane, or `tile-battery-limit on`. It works on laptops with a charge threshold (ThinkPad, ASUS, Dell and others) and on Lenovo IdeaPad, Yoga and Legion through conservation mode (about 80%, or 60% on some models). The setting is kept across reboots.
- **Night light** through hyprsunset, and a **do not disturb** mode for notifications.

**Changed**
- The theme and power buttons at the right end of the bar are replaced by one control plane button. Theme and power are both in the control plane; right-click the button for the old power menu, and `Super + T` and `Super + Escape` still work.
- New packages: `python-gobject`, `gtk4`, `gtk4-layer-shell` and `hyprsunset`. `tile-update` installs them.

## 3.8.1

**Fixed**
- The update badge in the bar could show a Flatpak update that didn't exist. Apps from OCI remotes (Flatpaks served from a container registry) always looked out of date to `flatpak remote-ls`, even when `flatpak update` found nothing. The badge now skips those remotes; `tile-update` still updates the apps.

## 3.8

> **New release key.** Releases are now signed with a post-quantum SLH-DSA key (minisign 2.x). Machines on 3.7 or earlier only trust the old key and refuse this update, which is the signature check doing its job. Move each machine over once:
>
> ```bash
> sudo pacman -Syu
> cd /tmp
> curl -fsSLO https://arch.stromen.se/tile.sh
> curl -fsSLO https://arch.stromen.se/tile.sh.minisig
> printf 'untrusted comment: Tile release key\nU0wCeYkXeDpKI3rNOtWq2tIabzWa1DS7uv9kISL2BXacWjFQ0Wt+VlbL\n' > /tmp/tilekey.pub
> minisign -V -p /tmp/tilekey.pub -m tile.sh -x tile.sh.minisig && bash tile.sh --update
> ```
>
> After that, `tile-update` works as usual.

**Added**
- `tile-scaling`: a menu for display scaling per screen. It only offers scales that work cleanly for each resolution, shows what each one looks like, and suggests one based on the screen's pixel density. Screens still start at scale 1.
- The bar has pixel corners, matching the Tile logo.
- The Arch logo in the top-left corner of the bar is replaced by the Tile logo, in the colours of the active theme.
- Keyboard layout variants, like `us(intl)` or `de` with `nodeadkeys`, through the "Other" keyboard option.

**Changed**
- `tile-update --reconfigure` now also updates the kernel parameters and initramfs hooks when the hardware profile changes, for example when switching to NVIDIA.

**Fixed**
- Notifications kept the previous theme's colours after switching themes.
- `tile-hardware` showed a wrong refresh rate, plus an error, with Swedish number formats.
- Choosing no apps during the install made `tile-doctor` report "All 0 chosen apps are installed".

## 3.7

**Added**
- The installer asks for the keyboard layout and time zone. The layout is used right away, so names and passwords are typed with it. The time zone accepts a city name, like `tokyo` or `new york`.
- `tile-hardware` (also `tilefetch`): an overview of the machine in the colours of the active theme: OS, kernel, CPU, GPUs, memory and disk usage, each display's refresh rate, battery, DNS and security setup.

**Changed**
- Displays run at the highest refresh rate they support, instead of the screen's "preferred" mode, which is often 60 Hz.

## 3.6.1

**Fixed**
- `tile-doctor` warned that the CachyOS kernel couldn't boot when `/boot` was only readable by root. The kernel was fine; the check couldn't see it.

## 3.6

**Added**
- The CachyOS kernel as an option during the install, and later with `tile-kernel`. Arch's kernel stays installed as a backup boot entry. CachyOS's signing key is pinned by fingerprint, and its repository sits below Arch's, so only the kernel comes from CachyOS.
- On NVIDIA machines, Arch's kernel becomes the boot default automatically whenever CachyOS's driver module lags behind a driver update, and switches back once they match.
- `tile-doctor` checks the kernel setup.

**Changed**
- The welcome window is larger, lists every chosen app with its status, and shows the essential shortcuts and commands.

## 3.5

**Added**
- `tile-doctor`: a health check of services, disk space, updates, DNS, firewall, apps, snapshots and configs. Every warning comes with the command that usually fixes it.
- An update badge in the bar when package, Flatpak or Tile updates are waiting. Click it to run `tile-update`.
- 17 more apps in the catalog (34 in total), including GIMP, OBS Studio, Thunderbird, Obsidian, KeePassXC, Flatseal, Tor Browser, ProtonUp-Qt, Bottles and Prism Launcher.

**Changed**
- Failed package and app downloads are retried automatically, in the installer and in `tile-update`.
- Open terminals pick up new theme colours after `tile-update`.

## 3.4

**Added**
- A welcome window on the first login that shows the app installs and links to the documentation.

## 3.3.1

**Fixed**
- `tile-update` could claim "another tile-update is still running" after an earlier run had finished.

## 3.3

**Added**
- An app checklist during the install, and `tile-apps` to change the selection later.
- Encrypted DNS (DNS over TLS) with Quad9, Cloudflare or AdGuard DNS, chosen during the install and changeable with `tile-dns`.

## 3.2

**Added**
- Signed releases. `tile-update` only runs a new `tile.sh` whose signature matches the release key installed on the machine.

## Earlier

- `tile-update`: updates the system, the apps and Tile itself from one command, and keeps configs you edited.
- An "Other" profile that asks about the hardware when a machine doesn't match a built-in one.
- Snapshots are optional.
- The Hyprland config moved to Lua (Hyprland 0.57).
