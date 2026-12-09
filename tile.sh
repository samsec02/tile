#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Samuel Ström
# =============================================================================
#
#   ████████╗██╗██╗     ███████╗
#   ╚══██╔══╝██║██║     ██╔════╝    TILE // ARCH + HYPRLAND
#      ██║   ██║██║     █████╗      Automated tiling desktop deployment
#      ██║   ██║██║     ██╔══╝
#      ██║   ██║███████╗███████╗
#      ╚═╝   ╚═╝╚══════╝╚══════╝
#
#  Install, from the official Arch ISO (UEFI mode, internet connected):
#      curl -LO https://arch.stromen.se/tile.sh
#      bash tile.sh                 (FAST=1 bash tile.sh skips the animations)
#
#  Update an installed machine (system + Flatpak + Tile):
#      tile-update                  (tile-update --help for options)
#
#  Publishing a Tile update: bump VERSION below, sign tile.sh with minisign
#  (minisign -Sm tile.sh -x tile.sh.minisig) and publish tile.sh together with
#  tile.sh.minisig. Machines apply Tile changes only when the published VERSION
#  is higher and the signature is valid.
# =============================================================================
set -Eeuo pipefail

VERSION="4.0.1"
# tile-update only runs a downloaded file that has this exact marker line
TILE_SCRIPT="tile"
UPDATE_URL="https://arch.stromen.se/tile.sh"
README_URL="https://github.com/samsec02/tile#readme"   # linked from the welcome window
# Release signing (minisign). Each published tile.sh comes with a signature file,
# tile.sh.minisig, made with a secret key that never leaves the maintainer's machine.
# tile-update only runs a downloaded tile.sh whose signature matches this public key
# (the second line of minisign.pub). Since 3.8 the key is a post-quantum SLH-DSA
# key (minisign 2.x); verifying needs minisign 2.0 or newer. Empty = not verified.
TILE_PUBKEY="U0wCeYkXeDpKI3rNOtWq2tIabzWa1DS7uv9kISL2BXacWjFQ0Wt+VlbL"

# ----------------------------- Common settings -------------------------------
# Defaults for the keyboard and time zone questions
TIMEZONE="Europe/Stockholm"
KEYMAP="sv-latin1"         # console (LUKS prompt, TTY)
XKB_LAYOUT="se"            # Hyprland
XKB_VARIANT=""             # Hyprland, e.g. "nodeadkeys" or "intl" (empty = default)
KB_NAME="Swedish"

# Keyboard layouts offered by the installer: id|name|console keymap|XKB layout
KEYBOARD_TABLE=(
  "se|Swedish|sv-latin1|se"
  "us|English (US)|us|us"
  "gb|English (UK)|uk|gb"
  "de|German|de-latin1|de"
  "no|Norwegian|no-latin1|no"
  "dk|Danish|dk-latin1|dk"
  "fi|Finnish|fi|fi"
  "fr|French|fr-latin1|fr"
  "es|Spanish|es|es"
  "it|Italian|it|it"
  "pl|Polish|pl|pl"
)
LANG_LOCALE="en_US.UTF-8"
FORMAT_LOCALE="sv_SE.UTF-8"

COMMON_PKGS=(
  # Base system
  base linux linux-firmware
  btrfs-progs cryptsetup dosfstools
  networkmanager sudo nano vim git base-devel man-db man-pages
  pacman-contrib zram-generator xdg-user-dirs python minisign pciutils
  # Hyprland desktop
  hyprland xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
  hyprlock hypridle waybar fuzzel mako swaybg librsvg
  greetd greetd-tuigreet
  kitty nautilus gvfs firefox
  # Desktop helpers
  network-manager-applet blueman pavucontrol brightnessctl playerctl
  python-gobject gtk4 gtk4-layer-shell hyprsunset
  grim slurp wl-clipboard libnotify polkit gnome-keyring
  # Firewall
  ufw
  # Look & fonts
  gnome-themes-extra dconf gsettings-desktop-schemas
  ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji
  qt5-wayland qt6-wayland
  # Audio
  pipewire pipewire-alsa pipewire-pulse pipewire-jack wireplumber
  # Bluetooth
  bluez bluez-utils
  # Apps
  flatpak
)
EXTRA_PKGS=(hyprpolkitagent hyprland-guiutils cliphist papirus-icon-theme adwaita-cursors)
SNAPSHOT_PKGS=(snapper snap-pac)

COMMON_SERVICES=(NetworkManager systemd-resolved greetd bluetooth ufw fstrim.timer paccache.timer systemd-timesyncd systemd-boot-update)
# ----------------------------- Apps (Flathub) --------------------------------
# The app catalog. The installer shows it as a checklist, and tile-apps manages
# it afterwards. Rows are grouped by category, in the order they are shown.
# Default: on = ticked, off = not ticked, gaming = ticked on machines with a
# dedicated GPU (NVIDIA or AMD Radeon).
#   Flathub ID | name | category | default
APP_TABLE=(
  "com.google.Chrome|Google Chrome|Browsers|off"
  "com.brave.Browser|Brave|Browsers|off"
  "org.torproject.torbrowser-launcher|Tor Browser|Browsers|off"
  "com.discordapp.Discord|Discord|Chat|on"
  "org.signal.Signal|Signal|Chat|on"
  "org.telegram.desktop|Telegram|Chat|off"
  "com.spotify.Client|Spotify|Media|on"
  "org.videolan.VLC|VLC|Media|on"
  "org.gimp.GIMP|GIMP|Creative|off"
  "org.inkscape.Inkscape|Inkscape|Creative|off"
  "com.obsproject.Studio|OBS Studio|Creative|off"
  "org.kde.kdenlive|Kdenlive|Creative|off"
  "org.libreoffice.LibreOffice|LibreOffice|Office|on"
  "org.gnome.Calendar|Calendar|Office|on"
  "org.mozilla.thunderbird|Thunderbird|Office|off"
  "md.obsidian.Obsidian|Obsidian|Office|off"
  "org.zotero.Zotero|Zotero|Office|off"
  "tile.suite.google|Google apps|Suites|off"
  "org.gnome.Calculator|Calculator|Utilities|on"
  "org.gnome.Loupe|Image Viewer|Utilities|on"
  "org.gnome.Papers|PDF Viewer|Utilities|off"
  "org.localsend.localsend_app|LocalSend|Utilities|off"
  "com.vscodium.codium|VSCodium|Development|on"
  "com.visualstudio.code|VS Code|Development|off"
  "com.jeffser.Alpaca|Alpaca|AI|off"
  "com.bitwarden.desktop|Bitwarden|Security|on"
  "org.keepassxc.KeePassXC|KeePassXC|Security|off"
  "com.github.tchx84.Flatseal|Flatseal|Security|on"
  "io.missioncenter.MissionCenter|Mission Center|System|on"
  "org.remmina.Remmina|Remmina|System|off"
  "it.mijorus.gearlever|Gear Lever|System|off"
  "com.valvesoftware.Steam|Steam|Gaming|gaming"
  "net.lutris.Lutris|Lutris|Gaming|gaming"
  "com.heroicgameslauncher.hgl|Heroic|Gaming|gaming"
  "net.davidotek.pupgui2|ProtonUp-Qt|Gaming|gaming"
  "com.usebottles.bottles|Bottles|Gaming|off"
  "org.prismlauncher.PrismLauncher|Prism Launcher|Gaming|off"
)
FLATHUB="https://dl.flathub.org/repo/flathub.flatpakrepo"

# ----------------------------- Secure DNS ------------------------------------
# DNS over TLS through systemd-resolved. Each server is IP#name, where the name
# is checked against the server's TLS certificate.
#   id | name | description | servers
DNS_TABLE=(
  "cloudflare|Cloudflare|fast, no filtering|1.1.1.1#cloudflare-dns.com 1.0.0.1#cloudflare-dns.com 2606:4700:4700::1111#cloudflare-dns.com 2606:4700:4700::1001#cloudflare-dns.com"
  "adguard|AdGuard DNS|blocks ads and trackers|94.140.14.14#dns.adguard-dns.com 94.140.15.15#dns.adguard-dns.com 2a10:50c0::ad1:ff#dns.adguard-dns.com 2a10:50c0::ad2:ff#dns.adguard-dns.com"
  "quad9|Quad9|blocks known malware, Swiss non-profit|9.9.9.9#dns.quad9.net 149.112.112.112#dns.quad9.net 2620:fe::fe#dns.quad9.net 2620:fe::9#dns.quad9.net"
)
DEFAULT_DNS="quad9"
WALLPAPER_DIR="/usr/share/backgrounds/tile"
ROOT="/mnt"        # where do_desktop writes: /mnt when installing, a staging dir when rendering
RENDER="no"        # yes = tile.sh --render (used by tile-update)
SNAPSHOTS="no"

# ----------------------------- Themes ----------------------------------------
# THE single source of truth for theme colours. Every theme file (Waybar,
# kitty, fuzzel, mako, hyprlock, Hyprland borders) is generated from this
# table. To add a theme: add a row here (and, optionally, a wallpaper entry in
# gen-wallpaper.py; without one it falls back to the Tokyo wallpaper colours).
# Ids must end in -dark or -light; the Dark/Light toggle pairs them by family.
#
#  id | label | bg | fg | muted | accent | accent2 | cyan | green | yellow | red | selection | inactive border | shadow (ARGB)
THEME_TABLE=(
  "tokyo-dark|Tokyo Night — Dark|1a1b26|c0caf5|565f89|7aa2f7|bb9af7|7dcfff|9ece6a|e0af68|f7768e|33467c|414868|ee0b0c12"
  "tokyo-light|Tokyo Night — Light|e1e2e7|3760bf|8990b3|2e7de9|9854f1|007197|587539|8c6c3e|f52a65|b7c1e3|a8aecb|44000000"
  "matcha-dark|Matcha Pastel — Dark|1b2620|e2f0e6|6c8a76|a3d9a5|d8f3dc|95d5b2|74c69d|e9edc9|f28482|2d4739|3d5245|ee0f1712"
  "matcha-light|Matcha Pastel — Light|f1f8f3|1b4332|74a88e|40916c|52b788|2d6a4f|2d6a4f|8c6c3e|d62828|cde5d5|b7e4c7|44000000"
  "sunset-dark|Sunset Ember — Dark|2b140d|ffedd8|9c6644|ff8a3d|ffb703|ffd166|a7c957|ffb703|e63946|5c2c16|5c2c16|ee1c0a04"
  "sunset-light|Sunset Ember — Light|fff6ee|5c2c16|b07d62|e65c00|fca311|b54708|587539|b54708|d62828|f9dcc4|f4a261|44000000"
  "nordic-dark|Nordic Frost — Dark|1e242e|eceff4|616e88|88c0d0|81a1c1|8fbcbb|a3be8c|ebcb8b|bf616a|3b4252|3b4252|ee12161f"
  "nordic-light|Nordic Frost — Light|eceff4|2e3440|7b88a1|5e81ac|81a1c1|4c566a|6b8e4e|b48ead|bf616a|d8dee9|d8dee9|44000000"
  "rose-dark|Rose Quartz — Dark|24141f|fce4ec|8e627a|f48fb1|ce93d8|f8bbd0|a5d6a7|ffe082|ef5350|4a2c40|4a2c40|ee170c14"
  "rose-light|Rose Quartz — Light|fdf2f6|5c1a36|a86480|d81b60|8e24aa|ad1457|2e7d32|9c6f00|c62828|f8bbd0|f8bbd0|44000000"
)
DEFAULT_THEME="nordic-dark"

# ----------------------------- Hardware profiles -----------------------------
# Each profile only describes the hardware; compose_profile() turns that into
# packages, services, kernel parameters and initramfs hooks. "Other" asks the
# same questions interactively.
HW_CPU="intel"            # intel | amd
HW_GPU_BASE="intel"       # intel | amd | generic | none (NVIDIA only)
HW_NVIDIA="no"            # yes | no
HW_NVIDIA_MODERN="yes"    # yes = GTX 16xx / RTX 20xx or newer (nvidia-open)
HW_LAPTOP="no"            # yes | no
HW_GAMING="no"            # yes = gaming apps ticked by default in the app checklist
HW_POWERD="no"            # yes = nvidia-powerd (Dynamic Boost, RTX 30+ laptops)
HW_EXTRA_PARAMS=""        # extra kernel parameters for this machine
KERNEL="arch"             # arch | cachyos (linux-cachyos, with Arch's kernel as a backup)
BOOT_TIMEOUT=3
MACHINE=""; MACHINE_LABEL=""; DEFAULT_HOSTNAME="arch-pc"
MACHINE_PKGS=(); MACHINE_SERVICES=()
APPS=""; DNS_PROVIDER="off"
IS_LAPTOP="no"; NVIDIA="no"; HYBRID="no"; NOUVEAU="no"
KERNEL_PARAMS="quiet"; MKINIT_HOOKS=""

add_pkg() {
  local p
  for p in "$@"; do
    [[ " ${MACHINE_PKGS[*]} " == *" $p "* ]] || MACHINE_PKGS+=("$p")
  done
}

compose_profile() {
  MACHINE_PKGS=(); MACHINE_SERVICES=()
  NVIDIA="no"; HYBRID="no"; NOUVEAU="no"; IS_LAPTOP="no"
  local params="quiet"
  if [[ -n "$HW_EXTRA_PARAMS" ]]; then params+=" $HW_EXTRA_PARAMS"; fi

  # CPU microcode (loaded by the "microcode" initramfs hook)
  if [[ "$HW_CPU" == amd ]]; then add_pkg amd-ucode; else add_pkg intel-ucode; fi

  # Integrated / main GPU
  case "$HW_GPU_BASE" in
    intel)   add_pkg mesa vulkan-intel intel-media-driver ;;
    amd)     add_pkg mesa vulkan-radeon ;;
    generic) add_pkg mesa ;;
  esac

  # NVIDIA
  if [[ "$HW_NVIDIA" == yes ]]; then
    if [[ "$HW_NVIDIA_MODERN" == yes ]]; then
      NVIDIA="yes"
      add_pkg nvidia-open nvidia-utils nvidia-settings
      MACHINE_SERVICES+=(nvidia-suspend nvidia-resume)
      params+=" nvidia_drm.modeset=1"
      if [[ "$HW_GPU_BASE" == intel || "$HW_GPU_BASE" == amd ]]; then
        HYBRID="yes"
        add_pkg nvidia-prime
      fi
      if [[ "$HW_POWERD" == yes ]]; then MACHINE_SERVICES+=(nvidia-powerd); fi
    else
      # Pre-Turing cards are not supported by nvidia-open: use nouveau + NVK
      NOUVEAU="yes"
      add_pkg mesa vulkan-nouveau
    fi
  fi

  # Power modes (saver / balanced / performance) on every machine; the
  # control plane switches them
  add_pkg power-profiles-daemon
  MACHINE_SERVICES+=(power-profiles-daemon)

  # Laptop extras
  if [[ "$HW_LAPTOP" == yes ]]; then
    IS_LAPTOP="yes"
    add_pkg sof-firmware
  fi

  KERNEL_PARAMS="$params"
  # The proprietary NVIDIA driver must not race nouveau in early KMS: drop "kms".
  if [[ "$NVIDIA" == yes ]]; then
    MKINIT_HOOKS="base systemd autodetect microcode modconf keyboard sd-vconsole block sd-encrypt filesystems fsck"
  else
    MKINIT_HOOKS="base systemd autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt filesystems fsck"
  fi
}

profile_laptop() {
  MACHINE="laptop"; MACHINE_LABEL="LAPTOP // INTEL"; DEFAULT_HOSTNAME="arch-laptop"
  HW_CPU="intel"; HW_GPU_BASE="intel"; HW_NVIDIA="no"; HW_NVIDIA_MODERN="yes"
  HW_LAPTOP="yes"; HW_GAMING="no"; HW_POWERD="no"
  HW_EXTRA_PARAMS="i915.enable_psr=0"; BOOT_TIMEOUT=3
  compose_profile
}

profile_desktop() {
  MACHINE="desktop"; MACHINE_LABEL="DESKTOP // AMD"; DEFAULT_HOSTNAME="arch-desktop"
  HW_CPU="amd"; HW_GPU_BASE="amd"; HW_NVIDIA="no"; HW_NVIDIA_MODERN="yes"
  HW_LAPTOP="no"; HW_GAMING="yes"; HW_POWERD="no"
  HW_EXTRA_PARAMS=""; BOOT_TIMEOUT=5
  compose_profile
}

profile_gaming_laptop() {
  MACHINE="gaming-laptop"; MACHINE_LABEL="GAMING LAPTOP // NVIDIA"; DEFAULT_HOSTNAME="arch-gaming"
  HW_CPU="intel"; HW_GPU_BASE="intel"; HW_NVIDIA="yes"; HW_NVIDIA_MODERN="yes"
  HW_LAPTOP="yes"; HW_GAMING="yes"; HW_POWERD="yes"
  HW_EXTRA_PARAMS=""; BOOT_TIMEOUT=3
  compose_profile
}

ESP_GUID="c12a7328-f81f-11d2-ba4b-00a0c93ec93b"
MSR_GUID="e3c9e316-0b5c-4db8-817d-f92df00215ae"

# =============================================================================
#  UI ENGINE
# =============================================================================
FAST="${FAST:-0}"
if [[ $# -eq 0 ]]; then
  LOG=/tmp/arch-install.log
else
  LOG="${XDG_STATE_HOME:-$HOME/.local/state}/tile/tile.log"
  mkdir -p "${LOG%/*}"
fi
: > "$LOG"

C0=$'\e[0m'; DIM=$'\e[2m'; WH=$'\e[1;37m'
CY=$'\e[1;36m'; MG=$'\e[1;35m'; BL=$'\e[1;34m'
GR=$'\e[1;32m'; YL=$'\e[1;33m'; RD=$'\e[1;31m'

BOX_W=62
RUN_PID=""

cols()       { tput cols 2>/dev/null || echo 80; }
rep()        { local s="" i; for ((i=0; i<$2; i++)); do s+="$1"; done; printf '%s' "$s"; }
pause()      { [[ "$FAST" == 1 ]] || sleep "$1"; }
fmt_time()   { printf '%02d:%02d' $(( $1 / 60 )) $(( $1 % 60 )); }
cursor_off() { [[ -t 1 ]] && tput civis 2>/dev/null; return 0; }
cursor_on()  { [[ -t 1 ]] && tput cnorm 2>/dev/null; return 0; }

typeout() {
  local s="$1" d="${2:-0.008}" i
  if [[ "$FAST" == 1 ]]; then printf '%s' "$s"; return; fi
  for ((i=0; i<${#s}; i++)); do printf '%s' "${s:i:1}"; sleep "$d"; done
}

section() {
  local title=" $1 // $2 "
  printf '\n  %s══[%s%s%s]%s%s\n\n' "$MG" "$WH" "$title" "$MG" "$(rep ═ $(( BOX_W - ${#title} - 4 )))" "$C0"
  pause 0.15
}

box() {
  local title="$1" l inner=$(( BOX_W - 2 )); shift
  printf '  %s╔══[ %s%s%s ]%s╗%s\n' "$CY" "$WH" "$title" "$CY" "$(rep ═ $(( BOX_W - 6 - ${#title} )))" "$C0"
  for l in "$@"; do
    printf '  %s║%s %-*s %s║%s\n' "$CY" "$C0" "$inner" "${l:0:$inner}" "$CY" "$C0"
    pause 0.02
  done
  printf '  %s╚%s╝%s\n' "$CY" "$(rep ═ "$BOX_W")" "$C0"
}

ok()   { printf '  %s[%s  OK  %s]%s %s\n' "$DIM" "$GR" "$DIM" "$C0" "$1"; pause 0.06; }
note() { printf '  %s[%s INFO %s]%s %s\n' "$DIM" "$CY" "$DIM" "$C0" "$1"; }
warn() { printf '  %s[%s WARN %s]%s %s\n' "$DIM" "$YL" "$DIM" "$C0" "$1"; }

dots() {
  printf '%s %s%s%s %s' "$1" "$DIM" "$(rep . $(( 22 - ${#1} )))" "$C0" "$2"
}

die() {
  cursor_on
  printf '\n  %s╔%s╗%s\n' "$RD" "$(rep ═ "$BOX_W")" "$C0"
  printf '  %s║%s %-*s %s║%s\n' "$RD" "$WH" $(( BOX_W - 2 )) "!! SYSTEM HALT" "$RD" "$C0"
  printf '  %s║%s %-*s %s║%s\n' "$RD" "$C0" $(( BOX_W - 2 )) "${1:0:$(( BOX_W - 2 ))}" "$RD" "$C0"
  printf '  %s╚%s╝%s\n\n' "$RD" "$(rep ═ "$BOX_W")" "$C0"
  exit 1
}

ask() {
  local -n __ans="$2"
  printf '  %s►%s %s' "$CY" "$C0" "$1"
  IFS= read -r __ans
}

read_secret() {
  local -n __sec="$2"
  local c
  __sec=""
  printf '  %s►%s %s: ' "$CY" "$C0" "$1"
  while IFS= read -rsn1 c; do
    if [[ -z "$c" ]]; then
      break
    elif [[ "$c" == $'\x7f' || "$c" == $'\b' ]]; then
      if [[ -n "$__sec" ]]; then __sec="${__sec%?}"; printf '\b \b'; fi
    else
      __sec+="$c"; printf '%s*%s' "$MG" "$C0"
    fi
  done
  echo
}

ask_password() {
  local p1 p2
  local -n __pw="$2"
  while true; do
    read_secret "$1" p1
    read_secret "Confirm" p2
    if [[ -n "$p1" && "$p1" == "$p2" ]]; then __pw="$p1"; return; fi
    warn "Empty or mismatched — try again."
  done
}

fail_screen() {
  cursor_on
  printf '\n  %s╔%s╗%s\n' "$RD" "$(rep ═ "$BOX_W")" "$C0"
  printf '  %s║%s %-*s %s║%s\n' "$RD" "$WH" $(( BOX_W - 2 )) "!! DEPLOYMENT FAILED" "$RD" "$C0"
  printf '  %s║%s %-*s %s║%s\n' "$RD" "$C0" $(( BOX_W - 2 )) "Step: ${1:0:50}" "$RD" "$C0"
  printf '  %s╚%s╝%s\n' "$RD" "$(rep ═ "$BOX_W")" "$C0"
  printf '\n  %sLast lines of %s:%s\n' "$DIM" "$LOG" "$C0"
  tail -n 20 "$LOG" | sed 's/^/    /'
  printf '\n  Nothing important is lost — fix the problem and run the script again.\n\n'
  exit 1
}

STEP=0; TOTAL=0; LAST_OK="yes"
SPIN=("▓░░░░░" "▒▓░░░░" "░▒▓░░░" "░░▒▓░░" "░░░▒▓░" "░░░░▒▓" "░░░░▓▒" "░░░▓▒░" "░░▓▒░░" "░▓▒░░░")
_run() {
  local mode="$1" label="$2"; shift 2
  local t0=$SECONDS i=0 rc=0 head width tailtxt
  STEP=$(( STEP + 1 ))
  if (( TOTAL > 0 )); then
    head=$(printf '  %s[%02d/%02d]%s %-26s' "$MG" "$STEP" "$TOTAL" "$C0" "${label:0:26}")
  else
    head=$(printf '  %s[ >> ]%s %-26s' "$MG" "$C0" "${label:0:26}")
  fi
  printf '\n>>> [%02d/%02d] %s\n' "$STEP" "$TOTAL" "$label" >> "$LOG"

  ( trap - ERR; "$@" ) >> "$LOG" 2>&1 &
  RUN_PID=$!
  cursor_off
  while kill -0 "$RUN_PID" 2>/dev/null; do
    width=$(( $(cols) - 52 ))
    tailtxt=""
    if (( width > 12 )); then
      tailtxt=$(tail -n 1 "$LOG" 2>/dev/null | tr '\r' '\n' | tail -n 1 | tr -cd '[:print:]')
      tailtxt="${tailtxt:0:$width}"
    fi
    printf '\r\e[K%s %s%s%s %s%s%s %s%s%s' "$head" "$CY" "${SPIN[i % 10]}" "$C0" \
      "$DIM" "$(fmt_time $(( SECONDS - t0 )))" "$C0" "$DIM" "$tailtxt" "$C0"
    i=$(( i + 1 ))
    sleep 0.12
  done
  wait "$RUN_PID" || rc=$?
  RUN_PID=""
  cursor_on

  local took; took=$(fmt_time $(( SECONDS - t0 )))
  if (( rc == 0 )); then
    printf '\r\e[K%s %s██████%s %s%s%s  %s[ DONE ]%s\n' "$head" "$GR" "$C0" "$DIM" "$took" "$C0" "$GR" "$C0"
    LAST_OK="yes"
  elif [[ "$mode" == soft ]]; then
    printf '\r\e[K%s %s░░░░░░%s %s%s%s  %s[DEFER ]%s\n' "$head" "$YL" "$C0" "$DIM" "$took" "$C0" "$YL" "$C0"
    LAST_OK="no"
  else
    printf '\r\e[K%s %s██████%s %s%s%s  %s[ FAIL ]%s\n' "$head" "$RD" "$C0" "$DIM" "$took" "$C0" "$RD" "$C0"
    fail_screen "$label"
  fi
}
run() { _run hard "$@"; }
try() { _run soft "$@"; }

# retry <attempts> <command...>
# Runs a command again after a failure, with a growing pause (5 s, 10 s, ...).
# Mirrors and Flathub sometimes drop a connection or time out mid-download, and
# a second attempt usually goes through. A real error fails every attempt.
retry() {
  local _tries="$1" _i _rc=0 _msg; shift
  for ((_i = 1; _i <= _tries; _i++)); do
    "$@" && return 0
    _rc=$?
    if (( _i < _tries )); then
      _msg="Attempt $_i of $_tries failed (exit $_rc), retrying in $(( _i * 5 )) s"
      if [[ -t 1 ]]; then warn "$_msg"; else echo "$_msg"; fi
      sleep $(( _i * 5 ))
    fi
  done
  return "$_rc"
}

on_err() {
  cursor_on
  printf '\n  %s[ FAIL ]%s Unexpected error on line %s. Log: %s\n\n' "$RD" "$C0" "$1" "$LOG"
}
on_int() {
  trap - INT TERM
  cursor_on; stty echo 2>/dev/null || true
  printf '\n\n  %s[ABORT ]%s Deployment cancelled by operator.\n\n' "$YL" "$C0"
  kill 0 2>/dev/null || true
  exit 130
}
trap 'on_err $LINENO' ERR
trap on_int INT
trap 'cursor_on; stty echo 2>/dev/null || true' EXIT

# ----------------------------- Visual effects --------------------------------
glitch() {
  [[ "$FAST" == 1 ]] && return 0
  local i j line n=$(( ($(cols) - 4) / 5 ))
  (( n > 14 )) && n=14
  cursor_off
  for ((i=0; i<14; i++)); do
    line=""
    for ((j=0; j<n; j++)); do line+=$(printf '%04X ' $(( RANDOM * 2 % 65536 ))); done
    printf '  %s%s%s\n' "$DIM" "$line" "$C0"
    sleep 0.03
  done
  sleep 0.15
  cursor_on
}

banner() {
  local art=(
    '████████╗██╗██╗     ███████╗'
    '╚══██╔══╝██║██║     ██╔════╝'
    '   ██║   ██║██║     █████╗  '
    '   ██║   ██║██║     ██╔══╝  '
    '   ██║   ██║███████╗███████╗'
    '   ╚═╝   ╚═╝╚══════╝╚══════╝'
  )
  local colors=("$BL" "$BL" "$CY" "$CY" "$MG" "$MG")
  local side=(
    ""
    "${WH}ARCH + HYPRLAND${C0}  ${DIM}tiling deployment v${VERSION}${C0}"
    "${DIM}dynamic tiling // wayland // 10 themes${C0}"
    "${DIM}status   ${C0}${GR}ready${C0}"
    "${DIM}target   ${C0}x86_64 / uefi / luks2"
    ""
  )
  local i
  printf '\n'
  for i in "${!art[@]}"; do
    printf '   %s%s%s    %s\n' "${colors[i]}" "${art[i]}" "$C0" "${side[i]}"
    pause 0.05
  done
  printf '   %s%s%s\n' "$DIM" "$(rep ─ 66)" "$C0"
}

done_banner() {
  local art=(
    '██████╗  ██████╗ ███╗   ██╗███████╗'
    '██╔══██╗██╔═══██╗████╗  ██║██╔════╝'
    '██║  ██║██║   ██║██╔██╗ ██║█████╗  '
    '██║  ██║██║   ██║██║╚██╗██║██╔══╝  '
    '██████╔╝╚██████╔╝██║ ╚████║███████╗'
    '╚═════╝  ╚═════╝ ╚═╝  ╚═══╝╚══════╝'
  )
  local colors=("$GR" "$GR" "$CY" "$CY" "$MG" "$MG") i
  printf '\n'
  for i in "${!art[@]}"; do
    printf '   %s%s%s\n' "${colors[i]}" "${art[i]}" "$C0"
    pause 0.06
  done
}


# ----------------------------- Prompt helpers --------------------------------
# pick <var> <question> <default-index> <option>...   -> var = chosen index (1-based)
pick() {
  local -n __pick="$1"
  local question="$2" def="$3" i=1 opt reply
  shift 3
  printf '  %s%s%s\n' "$WH" "$question" "$C0"
  for opt in "$@"; do
    if (( i == def )); then
      printf '    %s[%d]%s %s  %s<- %s%s\n' "$MG" "$i" "$C0" "$opt" "$GR" "${PICK_HINT:-detected}" "$C0"
    else
      printf '    %s[%d]%s %s\n' "$MG" "$i" "$C0" "$opt"
    fi
    i=$(( i + 1 ))
  done
  while true; do
    ask "Choice [${def}]: " reply
    reply="${reply:-$def}"
    if [[ "$reply" =~ ^[0-9]+$ ]] && (( reply >= 1 && reply <= $# )); then
      __pick="$reply"
      echo
      return 0
    fi
    warn "Type a number from 1 to $#."
  done
}

# confirm <var> <question> <default y|n>   -> var = yes | no
confirm() {
  local -n __yn="$1"
  local def="$3" hint="y/N" reply
  [[ "$def" == y ]] && hint="Y/n"
  ask "$2 [$hint]: " reply
  reply="${reply:-$def}"
  if [[ "${reply,,}" == y* ]]; then __yn="yes"; else __yn="no"; fi
}

# wrap_into <array> <label> <word>...   -> appends box lines, wrapped to the box
wrap_into() {
  local -n __lines="$1"
  local line="$2" pad word
  shift 2
  pad=$(printf '%*s' "${#line}" '')
  for word in "$@"; do
    if (( ${#line} + ${#word} + 1 > BOX_W - 4 )); then __lines+=("$line"); line="$pad"; fi
    line+=" $word"
  done
  __lines+=("$line")
}

# ----------------------------- App catalog helpers ---------------------------
app_field() {   # app_field <flathub id> <field: 2 name, 3 category, 4 default>
  local row
  for row in "${APP_TABLE[@]}"; do
    if [[ "${row%%|*}" == "$1" ]]; then cut -d'|' -f"$2" <<< "$row"; return 0; fi
  done
  echo "${1##*.}"
}
app_name() { app_field "$1" 2; }

# Suites (tile.suite.*) are sets of web apps made by tile-webapp, not Flatpaks.
is_suite()      { [[ "$1" == tile.suite.* ]]; }
only_flatpaks() { local id; for id in "$@"; do is_suite "$id" || echo "$id"; done; return 0; }
only_suites()   { local id; for id in "$@"; do is_suite "$id" && echo "$id"; done; return 0; }

# Web apps open in Chrome: tick it as well when a suite is chosen without it.
need_chrome() {
  local -a a=()
  read -ra a <<< "$APPS"
  if [[ -n "$(only_suites "${a[@]}")" ]] && ! in_list com.google.Chrome "${a[@]}"; then
    APPS+=" com.google.Chrome"
    note "Google apps open in Google Chrome, so Chrome was added too."
  fi
}

default_apps() {   # prints the ids ticked by default on this machine
  local row id def
  for row in "${APP_TABLE[@]}"; do
    id="${row%%|*}"; def="${row##*|}"
    if [[ "$def" == on || ( "$def" == gaming && "$HW_GAMING" == yes ) ]]; then echo "$id"; fi
  done
}

# pick_apps <preselected ids...>  -> APPS = chosen ids, space separated
pick_apps() {
  local -a ids=() names=() cats=() sel=() toks=()
  local row id name cat _def i n reply tok prev line plain mark item width=68
  for row in "${APP_TABLE[@]}"; do
    IFS='|' read -r id name cat _def <<< "$row"
    ids+=("$id"); names+=("$name"); cats+=("$cat")
    if in_list "$id" "$@"; then sel+=(1); else sel+=(0); fi
  done
  n=${#ids[@]}

  while true; do
    echo
    printf '  %s┌─ APPS %s%s\n' "$CY" "$(rep ─ 55)" "$C0"
    printf '  %s│%s  %sFrom Flathub, sandboxed. Add or remove later with tile-apps.%s\n' "$CY" "$C0" "$DIM" "$C0"
    prev=""; line=""; plain=""
    for ((i = 0; i < n; i++)); do
      if [[ "${cats[i]}" != "$prev" ]]; then
        if [[ -n "$line" ]]; then printf '  %s│%s%s\n' "$CY" "$C0" "$line"; fi
        line=$(printf '  %-12s' "${cats[i]}"); plain="$line"; prev="${cats[i]}"
      fi
      if (( sel[i] )); then mark="${GR}x${C0}"; else mark=" "; fi
      item=$(printf '%2d %s' $(( i + 1 )) "${names[i]}")
      if (( ${#plain} + ${#item} + 6 > width )); then
        printf '  %s│%s%s\n' "$CY" "$C0" "$line"
        line=$(printf '  %-12s' ""); plain="$line"
      fi
      line+="  [${mark}] ${item}"; plain+="  [x] ${item}"
    done
    printf '  %s│%s%s\n' "$CY" "$C0" "$line"
    printf '  %s└%s%s\n' "$CY" "$(rep ─ 62)" "$C0"

    ask "Numbers to toggle (e.g. 3 7), a = all, n = none, Enter = done: " reply
    case "${reply,,}" in
      "")       break ;;
      a|all)    for ((i = 0; i < n; i++)); do sel[i]=1; done ;;
      n|none)   for ((i = 0; i < n; i++)); do sel[i]=0; done ;;
      *)
        read -ra toks <<< "${reply//,/ }"
        for tok in "${toks[@]}"; do
          if [[ "$tok" =~ ^[0-9]+$ ]] && (( tok >= 1 && tok <= n )); then
            sel[tok - 1]=$(( 1 - sel[tok - 1] ))
          else
            warn "Skipped \"$tok\": type numbers from 1 to $n."
          fi
        done
        ;;
    esac
  done

  APPS=""
  for ((i = 0; i < n; i++)); do
    if (( sel[i] )); then APPS+="${APPS:+ }${ids[i]}"; fi
  done
  return 0
}

# ----------------------------- Secure DNS helpers ----------------------------
dns_row() {   # dns_row <id> -> the DNS_TABLE row
  local row
  for row in "${DNS_TABLE[@]}"; do
    if [[ "${row%%|*}" == "$1" ]]; then echo "$row"; return 0; fi
  done
  return 1
}

dns_label() {
  local row
  if [[ "$1" == off ]]; then echo "Off (network DNS, not encrypted)"; return 0; fi
  row=$(dns_row "$1") || { echo "$1"; return 0; }
  echo "$(cut -d'|' -f2 <<< "$row") (DNS over TLS)"
}

write_dns_conf() {   # write_dns_conf <file> <provider id>
  local row name servers
  row=$(dns_row "$2") || return 1
  name=$(cut -d'|' -f2 <<< "$row")
  servers=$(cut -d'|' -f4 <<< "$row")
  mkdir -p "$(dirname "$1")"
  cat > "$1" <<EOF
# Written by Tile. Change it with: tile-dns
# tile-dns: $2
# Encrypted DNS over TLS via $name. Domains=~. sends every lookup to these
# servers, and FallbackDNS is empty, so nothing falls back to plain-text DNS.
[Resolve]
DNS=$servers
DNSOverTLS=yes
Domains=~.
FallbackDNS=
EOF
}

# pick_dns <preselected id> <hint shown next to it>  -> DNS_PROVIDER
pick_dns() {
  local choice def=1 i=1 row id name desc _srv
  local -a opts=() idlist=()
  for row in "${DNS_TABLE[@]}"; do
    IFS='|' read -r id name desc _srv <<< "$row"
    opts+=("$name — $desc"); idlist+=("$id")
    if [[ "$id" == "$1" ]]; then def=$i; fi
    i=$(( i + 1 ))
  done
  opts+=("Off — use the network's own DNS (not encrypted)"); idlist+=("off")
  if [[ "$1" == off ]]; then def=$i; fi
  PICK_HINT="$2" pick choice "Which DNS service?" "$def" "${opts[@]}"
  DNS_PROVIDER="${idlist[choice - 1]}"
}

# ----------------------------- Keyboard and time zone -------------------------
# pick_keyboard -> KEYMAP (console), XKB_LAYOUT (Hyprland), KB_NAME. Loads the
# keymap right away, so everything typed after it (names, passwords) uses it.
pick_keyboard() {
  local opts=() row id name km xkb def=1 i=1 choice
  for row in "${KEYBOARD_TABLE[@]}"; do
    IFS='|' read -r id name km xkb <<< "$row"
    opts+=("$(printf '%-14s %s' "$name" "$xkb")")
    [[ "$km" == "$KEYMAP" ]] && def=$i
    i=$(( i + 1 ))
  done
  opts+=("Other          type a keymap name")
  PICK_HINT="default" pick choice "Keyboard layout?" "$def" "${opts[@]}"
  if (( choice <= ${#KEYBOARD_TABLE[@]} )); then
    IFS='|' read -r id KB_NAME KEYMAP XKB_LAYOUT <<< "${KEYBOARD_TABLE[choice-1]}"
  else
    note "All console keymaps: localectl list-keymaps (e.g. pt-latin1, cz, br-abnt2)"
    while true; do
      ask "Console keymap: " km
      if [[ -n "$km" ]] && localectl list-keymaps 2>/dev/null | grep -qxF -- "$km"; then break; fi
      warn "Unknown keymap \"$km\"."
    done
    xkb="${km%%-*}"
    while true; do
      ask "Desktop (XKB) layout [$xkb]: " XKB_LAYOUT
      XKB_LAYOUT="${XKB_LAYOUT:-$xkb}"
      if [[ "$XKB_LAYOUT" == *"("* ]]; then        # "us(intl)" -> layout us, variant intl
        XKB_VARIANT="${XKB_LAYOUT#*(}"; XKB_VARIANT="${XKB_VARIANT%)}"; XKB_LAYOUT="${XKB_LAYOUT%%(*}"
      fi
      [[ "$XKB_LAYOUT" =~ ^[a-z]{2,3}$ ]] && break
      warn "Layouts are two or three lowercase letters, like us, de or pt."
    done
    if [[ -z "$XKB_VARIANT" ]]; then
      ask "Layout variant, e.g. intl or nodeadkeys (Enter = none): " XKB_VARIANT
    fi
    if [[ -n "$XKB_VARIANT" && ! "$XKB_VARIANT" =~ ^[a-z0-9_-]+$ ]]; then
      warn "\"$XKB_VARIANT\" doesn't look like a variant; using the default."; XKB_VARIANT=""
    fi
    KEYMAP="$km"; KB_NAME="$km${XKB_VARIANT:+ ($XKB_VARIANT)}"
  fi
  loadkeys "$KEYMAP" 2>/dev/null || warn "Couldn't load $KEYMAP on this console."
}

# pick_timezone -> TIMEZONE. Takes Region/City, or just a city ("tokyo",
# "new york"); shows a short list when several zones match.
pick_timezone() {
  local input q choice all=() matches=() exact=()
  mapfile -t all < <(timedatectl list-timezones 2>/dev/null)
  if (( ${#all[@]} == 0 )); then
    mapfile -t all < <(cd /usr/share/zoneinfo && find . -type f -path './*/*' ! -path './posix/*' ! -path './right/*' | sed 's|^\./||' | sort)
  fi
  while true; do
    ask "Time zone, city or Region/City [$TIMEZONE]: " input
    input="${input:-$TIMEZONE}"
    if printf '%s\n' "${all[@]}" | grep -qxF -- "$input"; then TIMEZONE="$input"; return 0; fi
    q="${input// /_}"
    mapfile -t matches < <(printf '%s\n' "${all[@]}" | grep -iF -- "$q")
    mapfile -t exact < <(printf '%s\n' "${matches[@]}" | grep -i -- "/${q}\$")
    if (( ${#exact[@]} == 1 )); then TIMEZONE="${exact[0]}"; return 0; fi
    case ${#matches[@]} in
      0) warn "No time zone matches \"$input\". Try a larger city nearby, e.g. Berlin, New York, Tokyo." ;;
      1) TIMEZONE="${matches[0]}"; return 0 ;;
      *)
        if (( ${#matches[@]} > 9 )); then
          warn "${#matches[@]} time zones match \"$input\". Be more specific, e.g. ${matches[0]}."
        else
          echo
          PICK_HINT="first match" pick choice "Which one?" 1 "${matches[@]}"
          TIMEZONE="${matches[choice-1]}"; return 0
        fi ;;
    esac
  done
}

# ----------------------------- Kernel choice ---------------------------------
# CachyOS's kernel is pre-selected on gaming machines without NVIDIA. On NVIDIA
# it's offered too, but not pre-selected: tile-kernel keeps Arch's kernel as the
# boot default whenever CachyOS's NVIDIA module lags behind a driver update.
kernel_default() {
  if [[ "$HW_GAMING" == yes && "$HW_NVIDIA" != yes ]]; then echo cachyos; else echo arch; fi
}
kernel_label() {
  if [[ "$1" == cachyos ]]; then echo "CachyOS (linux-cachyos) + Arch as backup"; else echo "Arch (linux)"; fi
}

# pick_kernel <preselected arch|cachyos> <hint shown next to it>  -> KERNEL
pick_kernel() {
  local choice def=1
  [[ "$1" == cachyos ]] && def=2
  PICK_HINT="$2" pick choice "Which kernel?" "$def" \
    "Arch     linux          Arch's own kernel" \
    "CachyOS  linux-cachyos  Lower latency (Arch's kernel kept as backup)"
  if (( choice == 2 )); then KERNEL="cachyos"; else KERNEL="arch"; fi
}

# set_machine_env <KEY> <value>: update one line of /etc/tile/machine.env.
# Only on machines that already have a profile (tile-update creates it).
set_machine_env() {
  local file="$SYS/etc/tile/machine.env" tmp
  [[ -f "$file" ]] || return 0
  tmp=$(mktemp)
  grep -v "^$1=" "$file" > "$tmp" || true
  printf '%s=%q\n' "$1" "$2" >> "$tmp"
  sudo install -m 644 "$tmp" "$file"
  rm -f "$tmp"
}
# ----------------------------- Hardware detection ----------------------------
DET_CPU="intel"; DET_LAPTOP="no"; DET_NVIDIA="no"; DET_AMDGPU="no"; DET_INTELGPU="no"
detect_hw() {
  if grep -q 'AuthenticAMD' /proc/cpuinfo; then DET_CPU="amd"; fi
  if compgen -G '/sys/class/power_supply/BAT*' >/dev/null; then DET_LAPTOP="yes"; fi
  if grep -qi 'nvidia' <<< "$GPU_LIST"; then DET_NVIDIA="yes"; fi
  # Whole words only: "Intel Corporation" contains "ati"
  if grep -qiE '\b(amd|ati|radeon)\b' <<< "$GPU_LIST"; then DET_AMDGPU="yes"; fi
  if grep -qi 'intel' <<< "$GPU_LIST"; then DET_INTELGPU="yes"; fi
  return 0
}

# Picks one of the three known machines, or "other" when nothing matches exactly.
auto_profile() {
  if [[ "$DET_NVIDIA" == yes && "$DET_CPU" == intel && "$DET_LAPTOP" == yes ]]; then
    echo gaming-laptop
  elif [[ "$DET_NVIDIA" == no && "$DET_CPU" == amd && "$DET_AMDGPU" == yes && "$DET_LAPTOP" == no ]]; then
    echo desktop
  elif [[ "$DET_NVIDIA" == no && "$DET_CPU" == intel && "$DET_INTELGPU" == yes && "$DET_AMDGPU" == no && "$DET_LAPTOP" == yes ]]; then
    echo laptop
  else
    echo other
  fi
}

profile_other() {
  local cpu_choice gpu_choice def_cpu=1 def_gpu=6 laptop_def=n gpu_label
  echo
  printf '  %s┌─ CUSTOM HARDWARE %s%s\n' "$CY" "$(rep ─ 44)" "$C0"
  printf '  %s│%s  A few questions so the right drivers get installed.\n' "$CY" "$C0"
  printf '  %s│%s  %sPress ENTER to accept the detected answer.%s\n' "$CY" "$C0" "$DIM" "$C0"
  printf '  %s└%s%s\n\n' "$CY" "$(rep ─ 62)" "$C0"

  [[ "$DET_CPU" == amd ]] && def_cpu=2
  pick cpu_choice "Who made the CPU?" "$def_cpu" "Intel" "AMD"
  if (( cpu_choice == 2 )); then HW_CPU="amd"; else HW_CPU="intel"; fi

  if [[ "$DET_NVIDIA" == yes && "$DET_INTELGPU" == yes ]]; then def_gpu=4
  elif [[ "$DET_NVIDIA" == yes && "$DET_AMDGPU" == yes ]]; then def_gpu=5
  elif [[ "$DET_NVIDIA" == yes ]]; then def_gpu=3
  elif [[ "$DET_AMDGPU" == yes ]]; then def_gpu=2
  elif [[ "$DET_INTELGPU" == yes ]]; then def_gpu=1
  fi
  pick gpu_choice "Which graphics?" "$def_gpu" \
    "Intel (integrated)" \
    "AMD Radeon" \
    "NVIDIA only" \
    "Intel + NVIDIA (hybrid laptop)" \
    "AMD + NVIDIA (hybrid laptop)" \
    "Other / not sure (generic open-source driver)"
  HW_NVIDIA="no"; HW_NVIDIA_MODERN="yes"
  case "$gpu_choice" in
    1) HW_GPU_BASE="intel";   gpu_label="INTEL" ;;
    2) HW_GPU_BASE="amd";     gpu_label="AMD" ;;
    3) HW_GPU_BASE="none";    gpu_label="NVIDIA";       HW_NVIDIA="yes" ;;
    4) HW_GPU_BASE="intel";   gpu_label="INTEL+NVIDIA"; HW_NVIDIA="yes" ;;
    5) HW_GPU_BASE="amd";     gpu_label="AMD+NVIDIA";   HW_NVIDIA="yes" ;;
    *) HW_GPU_BASE="generic"; gpu_label="GENERIC" ;;
  esac

  if [[ "$HW_NVIDIA" == yes ]]; then
    confirm HW_NVIDIA_MODERN "Is the NVIDIA card a GTX 16xx / RTX 20xx or newer?" y
    if [[ "$HW_NVIDIA_MODERN" == no ]]; then
      warn "Older NVIDIA cards get the open-source nouveau driver."
      warn "The legacy proprietary driver is in the AUR if you need it later."
      [[ "$HW_GPU_BASE" == none ]] && HW_GPU_BASE="generic"
    fi
  fi

  [[ "$DET_LAPTOP" == yes ]] && laptop_def=y
  confirm HW_LAPTOP "Is this a laptop (battery, power profiles)?" "$laptop_def"

  # A dedicated GPU ticks the gaming apps by default in the app checklist
  HW_GAMING="no"
  if [[ "$HW_NVIDIA" == yes || "$HW_GPU_BASE" == amd ]]; then HW_GAMING="yes"; fi

  HW_POWERD="no"; HW_EXTRA_PARAMS=""
  MACHINE="other"
  MACHINE_LABEL="CUSTOM // ${HW_CPU^^} CPU / ${gpu_label}"
  if [[ "$HW_LAPTOP" == yes ]]; then DEFAULT_HOSTNAME="arch-laptop"; BOOT_TIMEOUT=3
  else DEFAULT_HOSTNAME="arch-pc"; BOOT_TIMEOUT=5; fi
  compose_profile
}

set_profile() {
  case "$1" in
    laptop)        profile_laptop ;;
    desktop)       profile_desktop ;;
    gaming-laptop) profile_gaming_laptop ;;
    *)             profile_other ;;
  esac
}

select_profile() {

  CPU_NAME=$(awk -F': ' '/model name/ {print $2; exit}' /proc/cpuinfo)
  CPU_NAME=$(echo "$CPU_NAME" | tr -s ' ')
  RAM_MIB=$(( $(awk '/MemTotal/ {print $2}' /proc/meminfo) / 1024 ))
  GPU_LIST=""
  if command -v lspci &>/dev/null; then
    GPU_LIST=$(lspci | grep -Ei 'vga|3d controller|display controller' \
               | sed -E 's/^[^:]+: [^:]+: //; s/ \(rev [^)]*\)//' || true)
  fi
  detect_hw

  SCAN_LINES=("CPU      : ${CPU_NAME:-unknown}")
  if [[ -n "$GPU_LIST" ]]; then
    while IFS= read -r g; do SCAN_LINES+=("GPU      : $g"); done <<< "$GPU_LIST"
  else
    SCAN_LINES+=("GPU      : unknown")
  fi
  SCAN_LINES+=("MEMORY   : $(( (RAM_MIB + 512) / 1024 )) GiB")
  SCAN_LINES+=("FORM     : $( [[ $DET_LAPTOP == yes ]] && echo "laptop (battery found)" || echo "desktop (no battery)")")
  SCAN_LINES+=("FIRMWARE : UEFI ${FW_BITS}-bit")
  box "HARDWARE" "${SCAN_LINES[@]}"

  DETECTED=$(auto_profile)
  echo
  if [[ "$DETECTED" == other ]]; then
    note "This hardware doesn't match a Tile machine — let's pick the drivers."
    profile_other
  else
    set_profile "$DETECTED"
    note "Auto-detected profile: ${MG}${MACHINE_LABEL}${C0}"
    ask "Confirm detected hardware profile? [Y/n]: " CONFIRM_HW
    if [[ "${CONFIRM_HW,,}" == "n" ]]; then
      printf '\n  %s┌─ MANUAL PROFILE OVERRIDE %s%s\n' "$CY" "$(rep ─ 36)" "$C0"
      printf '  %s│%s  %s[1]%s LAPTOP         %sIntel CPU/GPU / power profiles%s\n'      "$CY" "$C0" "$MG" "$C0" "$DIM" "$C0"
      printf '  %s│%s  %s[2]%s DESKTOP        %sAMD CPU/GPU / dual-boot support%s\n'    "$CY" "$C0" "$MG" "$C0" "$DIM" "$C0"
      printf '  %s│%s  %s[3]%s GAMING LAPTOP  %sIntel + NVIDIA hybrid graphics%s\n'     "$CY" "$C0" "$MG" "$C0" "$DIM" "$C0"
      printf '  %s│%s  %s[4]%s OTHER          %sAnswer a few questions about your hardware%s\n' "$CY" "$C0" "$MG" "$C0" "$DIM" "$C0"
      printf '  %s└%s%s\n' "$CY" "$(rep ─ 62)" "$C0"
      while true; do
        ask "Select profile [1-4]: " CHOICE
        case "$CHOICE" in
          1) profile_laptop;        break ;;
          2) profile_desktop;       break ;;
          3) profile_gaming_laptop; break ;;
          4) profile_other;         break ;;
          *) warn "Type 1, 2, 3 or 4." ;;
        esac
      done
    fi
  fi
  ok "Profile locked: ${MG}${MACHINE_LABEL}${C0}"
}

# =============================================================================
#  STEP FUNCTIONS
# =============================================================================
do_partition() {
  for p in $(lsblk -lnpo NAME "$DISK" | tail -n +2); do wipefs -af "$p" || true; done
  wipefs -af "$DISK"
  sgdisk --zap-all "$DISK"
  sgdisk -n1:0:+1G -t1:ef00 -c1:EFI \
         -n2:0:0   -t2:8309 -c2:cryptroot "$DISK"
  partprobe "$DISK"
  udevadm settle
}

do_esp() { mkfs.fat -F32 -n EFI "$ESP"; }

do_luks() {
  # --allow-discards lets TRIM reach the SSD (fstrim.timer). Trade-off: an
  # observer of the raw disk can see which blocks are free, i.e. roughly how
  # much data is stored and the filesystem type. Contents stay encrypted.
  printf '%s' "$LUKS_PASS" | cryptsetup luksFormat --type luks2 --batch-mode --key-file=- "$CRYPT"
  printf '%s' "$LUKS_PASS" | cryptsetup open --allow-discards --key-file=- "$CRYPT" cryptroot
}

do_btrfs() {
  local sv o="noatime,compress=zstd"
  mkfs.btrfs -f -L arch /dev/mapper/cryptroot
  mount /dev/mapper/cryptroot /mnt
  for sv in "${SUBVOLS[@]}"; do btrfs subvolume create "/mnt/$sv"; done
  umount /mnt

  mount -o "$o,subvol=@" /dev/mapper/cryptroot /mnt
  mkdir -p /mnt/{home,var/log,var/cache/pacman/pkg,boot}
  mount -o "$o,subvol=@home"      /dev/mapper/cryptroot /mnt/home
  mount -o "$o,subvol=@log"       /dev/mapper/cryptroot /mnt/var/log
  mount -o "$o,subvol=@pkg"       /dev/mapper/cryptroot /mnt/var/cache/pacman/pkg
  if [[ "$SNAPSHOTS" == yes ]]; then
    mkdir -p /mnt/.snapshots
    mount -o "$o,subvol=@snapshots" /dev/mapper/cryptroot /mnt/.snapshots
  fi
  mount -o fmask=0077,dmask=0077 "$ESP" /mnt/boot
}

do_keyring() {
  sed -Ei 's/^#?ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf
  retry 3 pacman -Sy --noconfirm archlinux-keyring
}

do_pacstrap() {
  mkdir -p /mnt/etc
  printf 'KEYMAP=%s\nXKBLAYOUT=%s\n' "$KEYMAP" "$XKB_LAYOUT" > /mnt/etc/vconsole.conf
  # A second run picks up where the first stopped: packages already in the
  # cache are not downloaded again.
  retry 3 pacstrap -K /mnt "${PKGS[@]}"
}

do_extras() {
  local p failed=0
  for p in "${EXTRA_PKGS[@]}"; do
    retry 2 arch-chroot /mnt pacman -S --needed --noconfirm "$p" || { echo "SKIPPED: $p"; failed=1; }
  done
  return "$failed"
}

do_fstab() {
  genfstab -U /mnt >> /mnt/etc/fstab
  sed -Ei 's/,?subvolid=[0-9]+//' /mnt/etc/fstab
}

do_snapper() {
  # snapper insists on creating its own nested /.snapshots subvolume. Swap it
  # for the top-level @snapshots subvolume so snapshots live outside @ and a
  # rollback of @ never takes the snapshots with it.
  local o="noatime,compress=zstd" cfg=/mnt/etc/snapper/configs/root
  umount /mnt/.snapshots
  rmdir /mnt/.snapshots
  arch-chroot /mnt snapper --no-dbus -c root create-config /
  btrfs subvolume delete /mnt/.snapshots
  mkdir /mnt/.snapshots
  mount -o "$o,subvol=@snapshots" /dev/mapper/cryptroot /mnt/.snapshots
  chmod 750 /mnt/.snapshots

  # snap-pac snapshots on every pacman run; no hourly timeline snapshots.
  sed -i -e 's/^TIMELINE_CREATE=.*/TIMELINE_CREATE="no"/' \
         -e 's/^NUMBER_LIMIT=.*/NUMBER_LIMIT="10"/' \
         -e 's/^NUMBER_LIMIT_IMPORTANT=.*/NUMBER_LIMIT_IMPORTANT="5"/' \
         -e 's/^ALLOW_GROUPS=.*/ALLOW_GROUPS="wheel"/' \
         -e 's/^SYNC_ACL=.*/SYNC_ACL="yes"/' "$cfg"
}

# -----------------------------------------------------------------------------
#  Desktop environment, 10 themes (5 Dark + 5 Light) & wallpapers
# -----------------------------------------------------------------------------
do_desktop() {
  local S=$ROOT/etc/skel/.config row
  mkdir -p "$S"/{hypr/hyprlock,waybar/themes,kitty/themes,fuzzel/themes,mako/themes,gtk-3.0,gtk-4.0,tile} \
           $ROOT/usr/local/bin $ROOT/usr/local/share/tile/themes "$ROOT$WALLPAPER_DIR"

  # ---- Wallpaper generator (one wallpaper per theme) -------------------------
  mkdir -p "$ROOT/root"
  cat > "$ROOT/root/gen-wallpaper.py" <<'PY'
#!/usr/bin/env python3
import math, struct, sys, zlib

W, H = 1920, 1080
mode = sys.argv[1] if len(sys.argv) > 1 else "tokyo-dark"
out  = sys.argv[2] if len(sys.argv) > 2 else "wallpaper.png"

THEMES = {
    "tokyo-dark": {
        "top": (11, 12, 22), "bottom": (26, 27, 38),
        "glows": [
            (0.18 * W, 0.92 * H, 0.75 * W, (122, 162, 247), 0.42),
            (0.88 * W, 0.08 * H, 0.60 * W, (187, 154, 247), 0.34),
            (0.55 * W, 0.55 * H, 0.35 * W, (125, 207, 255), 0.06),
        ],
        "dot": (122, 162, 247), "dotk": 0.18
    },
    "tokyo-light": {
        "top": (238, 240, 248), "bottom": (214, 219, 236),
        "glows": [
            (0.18 * W, 0.92 * H, 0.75 * W, (46, 125, 233), 0.20),
            (0.88 * W, 0.08 * H, 0.60 * W, (152, 84, 241), 0.16),
            (0.55 * W, 0.55 * H, 0.35 * W, (0, 113, 151), 0.03),
        ],
        "dot": (46, 125, 233), "dotk": 0.14
    },
    "matcha-dark": {
        "top": (20, 30, 24), "bottom": (32, 46, 37),
        "glows": [
            (0.20 * W, 0.85 * H, 0.75 * W, (163, 217, 165), 0.36),
            (0.85 * W, 0.15 * H, 0.65 * W, (216, 243, 220), 0.24),
            (0.50 * W, 0.50 * H, 0.40 * W, (233, 237, 201), 0.08),
        ],
        "dot": (163, 217, 165), "dotk": 0.18
    },
    "matcha-light": {
        "top": (241, 248, 243), "bottom": (222, 238, 227),
        "glows": [
            (0.20 * W, 0.85 * H, 0.75 * W, (82, 183, 136), 0.20),
            (0.85 * W, 0.15 * H, 0.65 * W, (116, 198, 157), 0.16),
            (0.50 * W, 0.50 * H, 0.40 * W, (64, 145, 108), 0.04),
        ],
        "dot": (64, 145, 108), "dotk": 0.14
    },
    "sunset-dark": {
        "top": (40, 16, 10), "bottom": (82, 33, 15),
        "glows": [
            (0.15 * W, 0.90 * H, 0.80 * W, (255, 138, 61), 0.45),
            (0.88 * W, 0.12 * H, 0.65 * W, (255, 183, 3), 0.32),
            (0.52 * W, 0.48 * H, 0.45 * W, (251, 86, 7), 0.12),
        ],
        "dot": (255, 183, 3), "dotk": 0.16
    },
    "sunset-light": {
        "top": (255, 246, 238), "bottom": (252, 230, 212),
        "glows": [
            (0.15 * W, 0.90 * H, 0.80 * W, (247, 127, 0), 0.22),
            (0.88 * W, 0.12 * H, 0.65 * W, (252, 163, 17), 0.18),
            (0.52 * W, 0.48 * H, 0.45 * W, (214, 40, 40), 0.04),
        ],
        "dot": (230, 92, 0), "dotk": 0.14
    },
    "nordic-dark": {
        "top": (24, 29, 38), "bottom": (36, 44, 56),
        "glows": [
            (0.20 * W, 0.88 * H, 0.75 * W, (136, 192, 208), 0.38),
            (0.85 * W, 0.12 * H, 0.60 * W, (129, 161, 193), 0.30),
            (0.50 * W, 0.50 * H, 0.35 * W, (143, 188, 187), 0.08),
        ],
        "dot": (136, 192, 208), "dotk": 0.16
    },
    "nordic-light": {
        "top": (236, 239, 244), "bottom": (216, 222, 233),
        "glows": [
            (0.20 * W, 0.88 * H, 0.75 * W, (94, 129, 172), 0.20),
            (0.85 * W, 0.12 * H, 0.60 * W, (129, 161, 193), 0.16),
            (0.50 * W, 0.50 * H, 0.35 * W, (136, 192, 208), 0.04),
        ],
        "dot": (94, 129, 172), "dotk": 0.14
    },
    "rose-dark": {
        "top": (32, 18, 28), "bottom": (52, 28, 44),
        "glows": [
            (0.18 * W, 0.90 * H, 0.75 * W, (244, 143, 177), 0.38),
            (0.86 * W, 0.10 * H, 0.62 * W, (206, 147, 216), 0.32),
            (0.52 * W, 0.52 * H, 0.38 * W, (255, 204, 188), 0.08),
        ],
        "dot": (244, 143, 177), "dotk": 0.17
    },
    "rose-light": {
        "top": (253, 242, 246), "bottom": (246, 224, 234),
        "glows": [
            (0.18 * W, 0.90 * H, 0.75 * W, (216, 27, 96), 0.18),
            (0.86 * W, 0.10 * H, 0.62 * W, (142, 36, 170), 0.14),
            (0.52 * W, 0.52 * H, 0.38 * W, (236, 64, 122), 0.04),
        ],
        "dot": (194, 24, 91), "dotk": 0.14
    },
}

cfg = THEMES.get(mode, THEMES["tokyo-dark"])
top, bottom = cfg["top"], cfg["bottom"]
glows = cfg["glows"]
GRID, DOT, DOTK = 44, cfg["dot"], cfg["dotk"]

rows = bytearray()
for y in range(H):
    t = y / (H - 1)
    br, bg, bb = (top[i] + (bottom[i] - top[i]) * t for i in range(3))
    rows.append(0)
    gy = (y % GRID) == GRID // 2
    for x in range(W):
        r, g, b = br, bg, bb
        for cx, cy, rad, (gr, gg, gb), s in glows:
            d = math.hypot(x - cx, y - cy) / rad
            if d < 1.0:
                k = s * (1.0 - d) ** 2.2
                r += (gr - r) * k; g += (gg - g) * k; b += (gb - b) * k
        if gy and (x % GRID) == GRID // 2:
            r += (DOT[0] - r) * DOTK; g += (DOT[1] - g) * DOTK; b += (DOT[2] - b) * DOTK
        n = ((x * 7 + y * 13) % 5 - 2) * 0.35
        rows += bytes((min(255, max(0, int(r + n))), min(255, max(0, int(g + n))), min(255, max(0, int(b + n)))))

def chunk(tag, data):
    c = tag + data
    return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xffffffff)

png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0)) \
      + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b"")
with open(out, "wb") as f:
    f.write(png)
PY

  local wp
  for row in "${THEME_TABLE[@]}"; do
    wp="${row%%|*}"
    if [[ "$RENDER" == yes ]]; then
      # Updates only draw wallpapers the live system is missing (new themes)
      if [[ ! -f "$WALLPAPER_DIR/$wp.png" ]]; then
        python3 "$ROOT/root/gen-wallpaper.py" "$wp" "$ROOT$WALLPAPER_DIR/$wp.png"
      fi
    else
      arch-chroot "$ROOT" python3 /root/gen-wallpaper.py "$wp" "$WALLPAPER_DIR/$wp.png"
    fi
  done
  rm -f "$ROOT/root/gen-wallpaper.py"
  if [[ "$RENDER" == yes ]]; then rmdir "$ROOT/root" 2>/dev/null || true; fi

  # ---- Login screen: greetd + tuigreet ---------------------------------------
  mkdir -p $ROOT/etc/greetd
  cat > $ROOT/etc/greetd/config.toml <<'EOF'
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --asterisks --greeting 'TILE // welcome back' --theme 'border=magenta;text=cyan;prompt=green;time=blue;action=blue;button=magenta;container=black;input=white' --cmd start-hyprland"
user = "greeter"
EOF
  if [[ -f $ROOT/etc/pam.d/greetd ]] && ! grep -q pam_gnome_keyring $ROOT/etc/pam.d/greetd; then
    cat >> $ROOT/etc/pam.d/greetd <<'EOF'
auth       optional     pam_gnome_keyring.so
session    optional     pam_gnome_keyring.so auto_start
password   optional     pam_gnome_keyring.so
EOF
  fi

  # ---- Helper scripts --------------------------------------------------------
  cat > $ROOT/usr/local/bin/tile-powermenu <<'EOF'
#!/bin/bash
choice=$(printf '%s\n' "Lock" "Logout" "Suspend" "Reboot" "Shutdown" \
  | fuzzel --dmenu --prompt "Power ❯ " --lines 5 --width 22)
case "$choice" in
  Lock)     loginctl lock-session ;;
  Logout)   hyprctl dispatch 'hl.dsp.exit()' ;;
  Suspend)  systemctl suspend ;;
  Reboot)   systemctl reboot ;;
  Shutdown) systemctl poweroff ;;
esac
EOF

  # The Tile menu (click the logo) and the control plane: one small GTK app.
  cat > "$ROOT/usr/local/bin/tile-panel" <<'TILE_EOF'
#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""tile-panel: the Tile menu and the control plane.

  tile-panel menu       the Tile menu, under the logo in the top-left corner
  tile-panel control    the control plane, in the top-right corner
  tile-panel --daemon   stay in the background (Hyprland starts this at login)

Asking for the panel that is already open closes it, so the bar buttons work
as toggles. Escape, or a click anywhere outside the panel, closes it too.
The colours follow the current Tile theme.
"""
import glob
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import threading
from concurrent.futures import ThreadPoolExecutor
from ctypes import CDLL
from string import Template

# gtk4-layer-shell must be loaded before GTK, or it can't hook into Wayland.
try:
    CDLL("libgtk4-layer-shell.so")
    LAYER = True
except OSError:
    LAYER = False

import gi  # noqa: E402

gi.require_version("Gtk", "4.0")
if LAYER:
    try:
        gi.require_version("Gtk4LayerShell", "1.0")
        from gi.repository import Gtk4LayerShell as LayerShell
    except (ValueError, ImportError):
        LAYER = False
gi.require_version("Pango", "1.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Pango  # noqa: E402

SHARE = "/usr/local/share/tile"
CFG = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
DEVNULL = subprocess.DEVNULL

# Nerd Font icons (JetBrainsMono Nerd Font is Tile's UI font)
ICON = {
    "wifi": "\U000F05A9", "wifi-off": "\U000F05AA",
    "bt": "\U000F00AF", "bt-off": "\U000F00B2",
    "night": "\U000F0594", "dnd": "\U000F009B", "bell": "\U000F009A",
    "vol": "\U000F057E", "mute": "\U000F0581",
    "sun": "\U000F0599", "moon": "\U000F0594",
    "bat": "\U000F0079", "charging": "\U000F0084",
    "power-saver": "\U000F032A", "balanced": "\U000F05D1", "performance": "\U000F04C5",
    "latency": "\U000F0297", "awake": "\U000F0176", "speaker": "\U000F04C3",
    "lock": "\U000F033E", "sleep": "\U000F04B2", "logout": "\U000F0343",
    "restart": "\U000F0709", "power": "\U000F0425", "more": "\U000F0142",
    "info": "\U000F02FD", "panel": "\U000F062E", "apps": "\U000F003B",
    "update": "\U000F06B0", "doctor": "\U000F04D9", "palette": "\U000F03D8",
    "keys": "\U000F030C",
}
PROFILE_LABEL = {"power-saver": "Saver", "balanced": "Balanced", "performance": "Performance"}

FALLBACK = {"BG": "1e242e", "FG": "eceff4", "MUTED": "616e88", "ACCENT": "88c0d0",
            "ACCENT2": "81a1c1", "CYAN": "8fbcbb", "GREEN": "a3be8c", "YELLOW": "ebcb8b",
            "RED": "bf616a", "SEL": "3b4252", "MODE": "dark"}


# ------------------------------------------------------------- commands --
def run(*cmd, timeout=3):
    """Run a command and return its output, or '' if it fails."""
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, stdin=DEVNULL)
        return r.stdout if r.returncode == 0 else ""
    except (OSError, subprocess.SubprocessError):
        return ""


def ok(*cmd, timeout=15):
    try:
        return subprocess.run(cmd, stdin=DEVNULL, stdout=DEVNULL, stderr=DEVNULL,
                              timeout=timeout).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def spawn(*cmd):
    """Start a program that keeps running after the panel closes."""
    try:
        subprocess.Popen(cmd, stdin=DEVNULL, stdout=DEVNULL, stderr=DEVNULL, start_new_session=True)
    except OSError:
        pass


def have(cmd):
    return shutil.which(cmd) is not None


def in_terminal(title, *cmd, hold=False):
    args = ["kitty", "--class", "tile-float", "--title", title]
    if hold:
        args.append("--hold")
    spawn(*args, *cmd)


# ---------------------------------------------------------------- theme --
def read_theme():
    tid = ""
    try:
        with open(f"{CFG}/tile/theme") as f:
            tid = f.read().strip()
    except OSError:
        pass
    if not tid or not os.path.exists(f"{SHARE}/themes/{tid}.theme"):
        tid = "nordic-dark"
    theme = dict(FALLBACK, ID=tid)
    try:
        with open(f"{SHARE}/themes/{tid}.theme") as f:
            for line in f:
                key, sep, val = line.strip().partition("=")
                if sep:
                    theme[key] = val.strip('"')
    except OSError:
        pass
    return theme


def mix(a, b, f):
    """Blend two hex colours: f=0 gives a, f=1 gives b."""
    ca = [int(a[i:i + 2], 16) for i in (0, 2, 4)]
    cb = [int(b[i:i + 2], 16) for i in (0, 2, 4)]
    return "".join(f"{round(x + (y - x) * f):02x}" for x, y in zip(ca, cb))


def theme_families():
    """[(family, label, accent colour)] in the order of themes.list."""
    out, seen = [], set()
    try:
        with open(f"{SHARE}/themes.list") as f:
            rows = [line.strip().split("|", 1) for line in f if "|" in line]
    except OSError:
        rows = []
    for tid, label in rows:
        fam = tid.rsplit("-", 1)[0]
        if fam in seen:
            continue
        seen.add(fam)
        accent = "888888"
        try:
            with open(f"{SHARE}/themes/{fam}-dark.theme") as f:
                for line in f:
                    if line.startswith("ACCENT="):
                        accent = line.strip().split("=", 1)[1]
        except OSError:
            pass
        out.append((fam, label.split(" — ")[0], accent))
    return out


# Square boxes in the theme's colours, with an accent border like the windows.
CSS = Template("""
window.tile-backdrop, window.tile-backdrop > box { background: transparent; }
.frame { margin: 4px 0; }
.panel {
    background: #$PILL;
    color: #$FG;
    padding: 14px;
    border: 2px solid #$ACCENT;
    font-family: "JetBrainsMono Nerd Font Propo", "JetBrainsMono Nerd Font", monospace;
    font-size: 13px;
}
.panel.menu { padding: 6px; }
label { color: inherit; }
.dim { color: #$MUTED; }
.title { font-weight: bold; }
.small { font-size: 11px; }
.icon { font-size: 16px; min-width: 22px; }

button {
    background: none; border: none; box-shadow: none; outline: none;
    color: inherit; padding: 0; margin: 0; min-height: 0; min-width: 0;
    border-radius: 0; text-shadow: none; -gtk-icon-shadow: none;
}
.tile, .chip, .powerbtn { background: #$SURFACE; }
.tile { padding: 8px 10px; }
.tile:hover, .chip:hover, .powerbtn:hover { background: #$HOVER; }
.tile.on, .chip.on { background: #$ACCENT; color: #$BG; }
.tile.on .dim, .chip.on .dim { color: #$ONDIM; }
.more { padding: 0 4px 0 10px; color: inherit; }
.chip { padding: 6px 10px; }
.powerbtn { padding: 8px 0; font-size: 16px; }
.powerbtn.confirm { background: #$RED; color: #$BG; }
.swatch { min-width: 26px; min-height: 18px; }
.swatch.current { box-shadow: inset 0 0 0 2px #$PILL, inset 0 0 0 4px #$FG; }
.section { margin-top: 4px; }

scale { padding: 0; margin: 0 4px; }
scale trough { background: #$SURFACE; min-height: 6px; border-radius: 0; border: none; }
scale highlight { background: #$ACCENT; border-radius: 0; border: none; }
scale slider {
    background: #$FG; min-width: 12px; min-height: 16px; margin: -5px -6px;
    border-radius: 0; border: none; box-shadow: none; outline: none;
}
switch { background: #$SURFACE; border: none; border-radius: 0; min-height: 20px; }
switch:checked { background: #$ACCENT; }
switch slider { background: #$FG; border-radius: 0; border: none; box-shadow: none; min-width: 18px; min-height: 18px; margin: 1px; }
switch image { color: transparent; }

.menuitem { padding: 6px 10px; }
.menuitem:hover { background: #$ACCENT; color: #$BG; }
.menuitem:hover .dim { color: #$ONDIM; }
.menuitem.confirm { background: #$RED; color: #$BG; }
.sep { background: #$SURFACE; min-height: 1px; margin: 4px 8px; }
.note { color: #$RED; font-size: 11px; }
""")


def build_css():
    t = read_theme()
    vals = {k: t.get(k, FALLBACK[k]) for k in FALLBACK if k != "MODE"}
    vals["PILL"] = mix(vals["BG"], vals["FG"], 0.07)      # the same colour as the bar's modules
    vals["SURFACE"] = mix(vals["BG"], vals["FG"], 0.14)   # tiles, sliders and buttons on it
    vals["HOVER"] = mix(vals["BG"], vals["FG"], 0.22)
    vals["ONDIM"] = mix(vals["ACCENT"], vals["BG"], 0.65)
    swatches = "".join(f".swatch-{fam} {{ background: #{accent}; }}\n" for fam, _, accent in theme_families())
    return CSS.substitute(vals) + swatches


def css_load(provider, text):
    if hasattr(provider, "load_from_string"):   # GTK 4.12 and newer
        provider.load_from_string(text)
    else:
        provider.load_from_data(text, -1)


# -------------------------------------------------------------- state ---
def sysread(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return ""


# ----------------------------------------------------------- D-Bus ------
# Bluetooth and power profiles are read and set over D-Bus, in this process:
# much faster than starting bluetoothctl or powerprofilesctl (a Python
# program) every time, and bluetoothctl can hang while Bluetooth starts up.
_SYSTEM_BUS = None


def system_bus():
    global _SYSTEM_BUS
    if _SYSTEM_BUS is None:
        _SYSTEM_BUS = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    return _SYSTEM_BUS


def dbus_call(name, path, iface, method, args=None, reply=None):
    return system_bus().call_sync(name, path, iface, method, args,
                                  GLib.VariantType.new(reply) if reply else None,
                                  Gio.DBusCallFlags.NONE, 1500, None)


def get_prop(name, path, iface, prop):
    return dbus_call(name, path, "org.freedesktop.DBus.Properties", "Get",
                     GLib.Variant("(ss)", (iface, prop)), "(v)").unpack()[0]


def set_prop(name, path, iface, prop, value):
    dbus_call(name, path, "org.freedesktop.DBus.Properties", "Set",
              GLib.Variant("(ssv)", (iface, prop, value)))


POWER_PROFILES = [  # power-profiles-daemon's new name first, then the old one
    ("org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles",
     "org.freedesktop.UPower.PowerProfiles"),
    ("net.hadess.PowerProfiles", "/net/hadess/PowerProfiles", "net.hadess.PowerProfiles"),
]


# ------------------------------------------------------------ probes ----
# Each probe reads one thing and returns None if the machine doesn't have it.
# collect() runs them all at the same time.
def probe_wifi():
    if not have("nmcli") or "wifi" not in run("nmcli", "-t", "-f", "TYPE", "device").split():
        return None
    ssid = ""
    for line in run("nmcli", "-t", "-f", "NAME,TYPE", "connection", "show", "--active").splitlines():
        name, _, kind = line.rpartition(":")
        if kind == "802-11-wireless":
            ssid = name.replace("\\:", ":")
            break
    return {"on": run("nmcli", "radio", "wifi").strip() == "enabled", "ssid": ssid}


def probe_bt():
    objects = dbus_call("org.bluez", "/", "org.freedesktop.DBus.ObjectManager",
                        "GetManagedObjects", None, "(a{oa{sa{sv}}})").unpack()[0]
    adapter, powered, device = None, False, ""
    for path in sorted(objects):
        ifaces = objects[path]
        if adapter is None and "org.bluez.Adapter1" in ifaces:
            adapter, powered = path, bool(ifaces["org.bluez.Adapter1"].get("Powered"))
        dev = ifaces.get("org.bluez.Device1")
        if dev and dev.get("Connected") and not device:
            device = dev.get("Alias") or dev.get("Name") or ""
    if adapter is None:
        return None
    return {"on": powered, "device": device, "path": adapter}


def probe_profiles():
    for name, path, iface in POWER_PROFILES:
        try:
            names = [p.get("Profile") for p in get_prop(name, path, iface, "Profiles")]
            current = get_prop(name, path, iface, "ActiveProfile")
        except GLib.Error:
            continue
        order = [p for p in ("power-saver", "balanced", "performance") if p in names]
        if order:
            return {"list": order, "cur": current, "bus": (name, path, iface)}
    return None


def probe_vol():
    out = run("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@")
    m = re.search(r"Volume:\s*([\d.]+)", out)
    return {"v": min(float(m.group(1)), 1.0), "muted": "[MUTED]" in out} if m else None


def probe_bright():
    lines = run("brightnessctl", "-m", "-c", "backlight").splitlines()
    f = lines[0].split(",") if lines else []
    return int(f[3].rstrip("%")) if len(f) >= 4 and f[3].rstrip("%").isdigit() else None


def probe_battery():
    for bat in sorted(glob.glob("/sys/class/power_supply/BAT*")):
        cap = sysread(f"{bat}/capacity")
        if cap.isdigit():
            return {"pct": int(cap), "status": sysread(f"{bat}/status")}
    return None


def probe_limit():
    if not glob.glob("/sys/class/power_supply/BAT*") or not have("tile-battery-limit"):
        return None
    raw = run("tile-battery-limit", "--raw").split()
    return {"on": raw[0] == "on", "method": raw[1]} if len(raw) == 2 else None


PROBES = {
    "wifi": probe_wifi,
    "bt": probe_bt,
    "dnd": lambda: "do-not-disturb" in run("makoctl", "mode").split() if have("makoctl") else None,
    "night": lambda: ok("pgrep", "-x", "hyprsunset") if have("hyprsunset") else None,
    "latency": lambda: run("tile-latency", "--raw").strip() == "on" if have("tile-latency") else None,
    # keep awake = hypridle (dim, lock, sleep) stopped
    "awake": lambda: (not ok("pgrep", "-x", "hypridle")) if have("hypridle") else None,
    "outputs": lambda: audio_outputs(),
    "vol": probe_vol,
    "bright": probe_bright,
    "profiles": probe_profiles,
    "battery": probe_battery,
    "limit": probe_limit,
    "theme": lambda: read_theme()["ID"],
}
POOL = ThreadPoolExecutor(max_workers=len(PROBES))


def safe(fn):
    """One failing probe hides its own section, never the whole panel."""
    try:
        return fn()
    except Exception:  # noqa: BLE001
        return None


def collect():
    """Read everything the control plane shows, all at once. Runs off the UI thread."""
    futures = {key: POOL.submit(safe, fn) for key, fn in PROBES.items()}
    state = {key: f.result() for key, f in futures.items()}
    if state["theme"] is None:
        state["theme"] = "nordic-dark"
    return state


def audio_outputs():
    """[{id, desc, default}] for every PipeWire audio output, or []."""
    try:
        data = json.loads(run("pw-dump") or "[]")
    except ValueError:
        return []
    default = None
    for o in data:
        if o.get("type") == "PipeWire:Interface:Metadata" and \
                o.get("props", {}).get("metadata.name") == "default":
            for m in o.get("metadata") or []:
                if m.get("key") == "default.audio.sink" and isinstance(m.get("value"), dict):
                    default = m["value"].get("name")
    outs = []
    for o in data:
        props = (o.get("info") or {}).get("props") or {}
        if o.get("type") == "PipeWire:Interface:Node" and props.get("media.class") == "Audio/Sink":
            outs.append({"id": o.get("id"), "name": props.get("node.name", ""),
                         "desc": props.get("node.description") or props.get("node.nick") or props.get("node.name", "?")})
    for out in outs:
        out["default"] = out["name"] == default
    return outs


# ---------------------------------------------------------- small widgets --
def label(text="", css=(), xalign=0.0, wrap=False):
    lab = Gtk.Label(label=text, xalign=xalign)
    for c in css:
        lab.add_css_class(c)
    if wrap:
        lab.set_wrap(True)
        lab.set_max_width_chars(36)
    return lab


def hbox(spacing=8, *children):
    box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=spacing)
    for c in children:
        box.append(c)
    return box


def vbox(spacing=8, *children):
    box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=spacing)
    for c in children:
        box.append(c)
    return box


class Toggle(Gtk.Box):
    """A quick-settings tile: click to switch on/off, › for the settings app."""

    def __init__(self, title, on_toggle, on_more=None):
        super().__init__(orientation=Gtk.Orientation.HORIZONTAL)
        self.add_css_class("tile")
        self.set_hexpand(True)
        self.icon = label("", ("icon",))
        self.title = label(title, ("title",))
        self.sub = label("", ("dim", "small"))
        self.sub.set_ellipsize(Pango.EllipsizeMode.END)
        self.sub.set_max_width_chars(14)
        text = vbox(0, self.title, self.sub)
        main = Gtk.Button(child=hbox(8, self.icon, text), hexpand=True)
        main.connect("clicked", lambda *_: on_toggle())
        self.append(main)
        if on_more:
            more = Gtk.Button(label=ICON["more"])
            more.add_css_class("more")
            more.set_tooltip_text(f"{title} settings")
            more.connect("clicked", lambda *_: on_more())
            self.append(more)

    def show_state(self, on, icon, sub):
        self.icon.set_text(icon)
        self.sub.set_text(sub)
        if on:
            self.add_css_class("on")
        else:
            self.remove_css_class("on")


class ConfirmButton(Gtk.Button):
    """Runs its action on the second click, so a slip doesn't shut down the PC."""

    def __init__(self, content, tip, action, note=None, css="powerbtn", text=None):
        super().__init__(child=content)
        self.add_css_class(css)
        self.tip, self.action, self.note, self.armed = tip, action, note, False
        self.text, self.orig = text, text.get_text() if text else ""   # label to reword while armed
        self.set_tooltip_text(tip)
        self.connect("clicked", self._clicked)

    def _clicked(self, *_):
        if self.armed:
            self.action()
            return
        self.armed = True
        self.add_css_class("confirm")
        if self.text:
            self.text.set_text(f"Click again to {self.tip.lower()}")
        if self.note:
            self.note.set_text(f"Click again to {self.tip.lower()}")
            self.note.set_visible(True)
        GLib.timeout_add_seconds(3, self._disarm)

    def _disarm(self):
        self.armed = False
        self.remove_css_class("confirm")
        if self.text:
            self.text.set_text(self.orig)
        if self.note:
            self.note.set_visible(False)
        return False


# ---------------------------------------------------------------- window --
class Panel(Gtk.ApplicationWindow):
    def __init__(self, app, mode):
        super().__init__(application=app, title="tile-panel")
        self.app, self.mode = app, mode
        self.timer = None
        self.reading = False
        self.clicks = 0
        self.actions = 0
        self.closed = False
        self.updating = False
        self.pending = {}
        self.add_css_class("tile-backdrop")

        self.frame = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.frame.add_css_class("frame")
        self.panel = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        self.panel.add_css_class("panel")
        self.frame.append(self.panel)

        if LAYER:
            LayerShell.init_for_window(self)
            LayerShell.set_namespace(self, "tile-panel")
            LayerShell.set_layer(self, LayerShell.Layer.OVERLAY)
            for edge in (LayerShell.Edge.TOP, LayerShell.Edge.BOTTOM,
                         LayerShell.Edge.LEFT, LayerShell.Edge.RIGHT):
                LayerShell.set_anchor(self, edge, True)
            LayerShell.set_keyboard_mode(self, LayerShell.KeyboardMode.EXCLUSIVE)
            # A transparent layer over the screen (below the bar) holds the
            # panel; a click on the empty part closes it.
            root = Gtk.Box(hexpand=True, vexpand=True)
            self.frame.set_halign(Gtk.Align.START if mode == "menu" else Gtk.Align.END)
            self.frame.set_valign(Gtk.Align.START)
            self.frame.set_hexpand(True)
            self.frame.set_margin_start(8)
            self.frame.set_margin_end(8)
            self.frame.set_margin_top(2)
            root.append(self.frame)
            click = Gtk.GestureClick()
            click.connect("pressed", self.on_backdrop)
            root.add_controller(click)
            self.set_child(root)
        else:
            # Without layer shell: a plain undecorated window that closes
            # when it loses focus.
            self.set_decorated(False)
            self.set_child(self.frame)
            self.connect("notify::is-active", lambda *_: self.is_active() or self.close())

        keys = Gtk.EventControllerKey()
        keys.connect("key-pressed", self.on_key)
        self.add_controller(keys)
        self.connect("close-request", self.on_close)

        if mode == "menu":
            self.build_menu()
        else:
            self.build_control()

    # ---- closing
    def on_key(self, _ctl, keyval, _code, _state):
        if keyval == Gdk.KEY_Escape:
            self.close()
            return True
        return False

    def on_backdrop(self, _gesture, _n, x, y):
        w = self.get_child().pick(x, y, Gtk.PickFlags.DEFAULT)
        while w is not None:
            if w is self.frame:
                return
            w = w.get_parent()
        self.close()

    def on_close(self, *_):
        self.closed = True
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = None
        if self.app.win is self:
            self.app.win = None
        return False

    def act(self, fn):
        """Close the panel, then run fn (for items that open something)."""
        def go(*_):
            self.close()
            fn()
        return go

    # ------------------------------------------------------- Tile menu --
    def build_menu(self):
        self.panel.add_css_class("menu")
        self.panel.set_spacing(0)
        self.panel.set_size_request(260, -1)

        def item(icon, text, hint, fn, confirm=False):
            text_lab = label(text)
            row = hbox(10, label(icon, ("icon",)), text_lab)
            hint_lab = label(hint, ("dim", "small"), xalign=1.0)
            hint_lab.set_hexpand(True)
            row.append(hint_lab)
            if confirm:
                btn = ConfirmButton(row, text.rstrip("."), self.act(fn), css="menuitem", text=text_lab)
            else:
                btn = Gtk.Button(child=row)
                btn.add_css_class("menuitem")
                btn.connect("clicked", self.act(fn))
            self.panel.append(btn)

        def sep():
            s = Gtk.Box()
            s.add_css_class("sep")
            self.panel.append(s)

        item(ICON["info"], "About this computer", "",
             lambda: in_terminal("About this computer", "tile-hardware", hold=True))
        item(ICON["panel"], "Control plane", "Super+I", lambda: self.app.toggle("control"))
        sep()
        item(ICON["apps"], "Apps…", "", lambda: in_terminal("Tile apps", "tile-apps"))
        item(ICON["update"], "Check for updates…", "",
             lambda: spawn("kitty", "--class", "tile-update", "--hold", "tile-update"))
        item(ICON["doctor"], "Health check", "", lambda: in_terminal("Health check", "tile-doctor", hold=True))
        item(ICON["palette"], "Change theme…", "Super+T", lambda: spawn("tile-theme", "menu"))
        item(ICON["keys"], "Keyboard shortcuts", "Super+F1", lambda: spawn("tile-keybinds"))
        sep()
        item(ICON["lock"], "Lock screen", "Super+L", lambda: spawn("loginctl", "lock-session"))
        item(ICON["sleep"], "Sleep", "", lambda: spawn("systemctl", "suspend"))
        item(ICON["logout"], "Log out…", "", lambda: spawn("hyprctl", "dispatch", "hl.dsp.exit()"), confirm=True)
        item(ICON["restart"], "Restart…", "", lambda: spawn("systemctl", "reboot"), confirm=True)
        item(ICON["power"], "Shut down…", "", lambda: spawn("systemctl", "poweroff"), confirm=True)

    # --------------------------------------------------- control plane --
    def build_control(self):
        p = self.panel

        # Header: logo, name and version, host
        logo = Gtk.Image.new_from_file(f"{CFG}/waybar/logo.svg")
        logo.set_pixel_size(20)
        version = sysread(f"{SHARE}/version")
        head = hbox(10, logo, label("Tile", ("title",)), label(f"v{version}" if version else "", ("dim",)))
        host = label(socket.gethostname(), ("dim",), xalign=1.0)
        host.set_hexpand(True)
        head.append(host)
        p.append(head)

        # Quick toggles, two per row
        self.grid = Gtk.Grid(column_spacing=8, row_spacing=6, column_homogeneous=True)
        p.append(self.grid)
        self.t_wifi = Toggle("Wi-Fi", self.toggle_wifi, lambda: in_terminal("Wi-Fi", "nmtui"))
        self.t_bt = Toggle("Bluetooth", self.toggle_bt, lambda: spawn("blueman-manager"))
        self.t_night = Toggle("Night light", self.toggle_night)
        self.t_dnd = Toggle("Do not disturb", self.toggle_dnd)
        self.t_latency = Toggle("Low latency", self.toggle_latency)
        self.t_latency.set_tooltip_text("Fullscreen Steam games skip waiting for the screen's refresh: "
                                        "less input lag, may tear. Off if a game shows glitches.")
        self.t_awake = Toggle("Keep awake", self.toggle_awake)
        self.t_awake.set_tooltip_text("Don't dim, lock or sleep while this is on. Resets at the next login.")
        self.toggles = [self.t_wifi, self.t_bt, self.t_night, self.t_dnd, self.t_awake, self.t_latency]
        self.placed = None

        # Sliders
        self.vol_icon = Gtk.Button(label=ICON["vol"])
        self.vol_icon.add_css_class("icon")
        self.vol_icon.set_tooltip_text("Mute")
        self.vol_icon.connect("clicked", lambda *_: self.work(self.do_mute))
        self.vol = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 100, 1)
        self.vol.set_hexpand(True)
        self.vol.set_draw_value(False)
        self.vol.connect("value-changed", self.on_volume)
        sound_more = Gtk.Button(label=ICON["more"])
        sound_more.add_css_class("more")
        sound_more.set_tooltip_text("Sound settings")
        sound_more.connect("clicked", self.act(lambda: spawn("pavucontrol")))
        self.row_vol = hbox(6, self.vol_icon, self.vol, sound_more)
        p.append(self.row_vol)
        self.out_list = vbox(4)
        self.row_out = vbox(6, label("Sound output", ("dim", "small")), self.out_list)
        self.row_out.set_visible(False)
        self.out_btns = {}
        self.out_key = None
        p.append(self.row_out)

        self.bright = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 1, 100, 1)
        self.bright.set_hexpand(True)
        self.bright.set_draw_value(False)
        self.bright.connect("value-changed", self.on_bright)
        self.row_bright = hbox(6, label(ICON["sun"], ("icon",)), self.bright)
        p.append(self.row_bright)

        # Power mode
        self.row_power = vbox(6, label("Power mode", ("dim", "small")))
        self.power_box = Gtk.Box(spacing=6, homogeneous=True)
        self.row_power.append(self.power_box)
        self.power_btns = {}
        p.append(self.row_power)

        # Battery
        self.bat_label = label("", ())
        self.limit = Gtk.Switch(valign=Gtk.Align.CENTER)
        self.limit_handler = self.limit.connect("notify::active", self.on_limit)
        self.limit_sub = label("", ("dim", "small"), wrap=True)
        limit_text = vbox(0, label("Limit charge to 80%"), self.limit_sub)
        limit_text.set_hexpand(True)
        self.limit_row = hbox(10, limit_text, self.limit)
        self.row_bat = vbox(6, self.bat_label, self.limit_row)
        self.row_bat.add_css_class("section")
        p.append(self.row_bat)

        # Theme
        self.swatches = {}
        sw_box = Gtk.Box(spacing=6)
        for fam, name, accent in theme_families():
            b = Gtk.Button()
            b.add_css_class("swatch")
            b.add_css_class(f"swatch-{fam}")
            b.set_tooltip_text(name)
            b.connect("clicked", lambda _b, fam=fam: self.set_theme(fam))
            sw_box.append(b)
            self.swatches[fam] = b
        self.mode_btn = Gtk.Button()
        self.mode_btn.add_css_class("chip")
        self.mode_btn.set_hexpand(True)
        self.mode_btn.connect("clicked", lambda *_: self.work(lambda: ok("tile-theme", "toggle"), recolor=True))
        p.append(vbox(6, label("Theme", ("dim", "small")), hbox(8, sw_box, self.mode_btn)))

        # Power buttons
        self.note = label("", ("note",), xalign=0.5)
        self.note.set_visible(False)
        btns = Gtk.Box(spacing=6, homogeneous=True)
        btns.add_css_class("section")
        plain = [(ICON["lock"], "Lock screen", lambda: spawn("loginctl", "lock-session")),
                 (ICON["sleep"], "Sleep", lambda: spawn("systemctl", "suspend"))]
        for icon, tip, fn in plain:
            b = Gtk.Button(label=icon)
            b.add_css_class("powerbtn")
            b.set_tooltip_text(tip)
            b.connect("clicked", self.act(fn))
            btns.append(b)
        for icon, tip, fn in [(ICON["logout"], "Log out", lambda: spawn("hyprctl", "dispatch", "hl.dsp.exit()")),
                              (ICON["restart"], "Restart", lambda: spawn("systemctl", "reboot")),
                              (ICON["power"], "Shut down", lambda: spawn("systemctl", "poweroff"))]:
            btns.append(ConfirmButton(label(icon, xalign=0.5), tip, self.act(fn), note=self.note))
        p.append(btns)
        p.append(self.note)

        self.panel.set_size_request(340, -1)
        if self.app.cache:
            self.apply(self.app.cache)
        else:
            for w in (self.row_vol, self.row_bright, self.row_power, self.row_bat):
                w.set_visible(False)
        self.refresh()
        self.timer = GLib.timeout_add_seconds(2, self.refresh)

    # ---- state in / out
    def refresh(self):
        if self.reading or self.actions:   # a read-out or a click is still running
            return True
        self.reading = True
        clicks = self.clicks

        def job():
            state = collect()
            GLib.idle_add(self._done_reading, state, clicks)
        threading.Thread(target=job, daemon=True).start()
        return True     # keep the 2-second timer going

    def _done_reading(self, state, clicks):
        self.reading = False
        if clicks == self.clicks and not self.actions:   # nothing clicked meanwhile
            self.apply(state)
        return False                  # otherwise the click's own read-out follows

    def work(self, fn, recolor=False):
        """Run an action off the UI thread, then read the new state.
        While an action runs, read-outs are held back: an older read-out
        would otherwise flip a just-clicked toggle back for a moment."""
        self.clicks += 1
        self.actions += 1

        def job():
            safe(fn)
            GLib.idle_add(self._action_done)
            if recolor:
                GLib.idle_add(self.app.load_css)
        threading.Thread(target=job, daemon=True).start()

    def _action_done(self):
        self.actions -= 1
        if not self.actions:
            self.refresh()
        return False

    def apply(self, s):
        if self.closed:           # a late result for a panel that's already gone
            return False
        self.app.cache = s
        self.updating = True
        try:
            self._apply(s)
        finally:
            self.updating = False
        return False

    def _apply(self, s):
        # Toggles: lay out only those this machine has
        wifi, bt = s["wifi"], s["bt"]
        if wifi:
            self.t_wifi.show_state(wifi["on"], ICON["wifi"] if wifi["on"] else ICON["wifi-off"],
                                   (wifi["ssid"] or "Not connected") if wifi["on"] else "Off")
        if bt:
            self.t_bt.show_state(bt["on"], ICON["bt"] if bt["on"] else ICON["bt-off"],
                                 (bt["device"] or "On") if bt["on"] else "Off")
        if s["night"] is not None:
            self.t_night.show_state(s["night"], ICON["night"], "On" if s["night"] else "Off")
        if s["dnd"] is not None:
            self.t_dnd.show_state(s["dnd"], ICON["dnd"] if s["dnd"] else ICON["bell"],
                                  "On" if s["dnd"] else "Off")
        if s["latency"] is not None:
            self.t_latency.show_state(s["latency"], ICON["latency"], "Games" if s["latency"] else "Off")
        if s["awake"] is not None:
            self.t_awake.show_state(s["awake"], ICON["awake"], "On" if s["awake"] else "Off")
        shown = [t for t, v in zip(self.toggles, (wifi, bt, s["night"], s["dnd"], s["awake"], s["latency"]))
                 if v is not None]
        if shown != self.placed:
            for t in self.toggles:
                if t.get_parent() is not None:
                    self.grid.remove(t)
            for i, t in enumerate(shown):
                self.grid.attach(t, i % 2, i // 2, 1, 1)
            self.placed = shown

        # Volume
        vol = s["vol"]
        self.row_vol.set_visible(vol is not None)
        if vol and "vol" not in self.pending:
            self.vol.set_value(round(vol["v"] * 100))
            self.vol_icon.set_label(ICON["mute"] if vol["muted"] else ICON["vol"])
            self.vol_icon.set_tooltip_text("Unmute" if vol["muted"] else "Mute")

        # Sound outputs: only when there's a choice
        outs = s.get("outputs") or []
        self.row_out.set_visible(len(outs) > 1)
        key = [(o["id"], o["desc"]) for o in outs]
        if key != self.out_key:
            for b in self.out_btns.values():
                self.out_list.remove(b)
            self.out_btns = {}
            for o in outs:
                text = label(o["desc"])
                text.set_ellipsize(Pango.EllipsizeMode.END)
                text.set_max_width_chars(34)
                b = Gtk.Button(child=hbox(8, label(ICON["speaker"]), text))
                b.add_css_class("chip")
                b.connect("clicked", lambda _b, i=o["id"]: self.set_output(i))
                self.out_list.append(b)
                self.out_btns[o["id"]] = b
            self.out_key = key
        for o in outs:
            if o["default"]:
                self.out_btns[o["id"]].add_css_class("on")
            else:
                self.out_btns[o["id"]].remove_css_class("on")

        # Brightness
        self.row_bright.set_visible(s["bright"] is not None)
        if s["bright"] is not None and "bright" not in self.pending:
            self.bright.set_value(max(1, s["bright"]))

        # Power profiles
        prof = s["profiles"]
        self.row_power.set_visible(prof is not None)
        if prof:
            if list(self.power_btns) != prof["list"]:
                for b in self.power_btns.values():
                    self.power_box.remove(b)
                self.power_btns = {}
                for name in prof["list"]:
                    b = Gtk.Button(child=hbox(6, label(ICON[name]), label(PROFILE_LABEL[name])))
                    b.add_css_class("chip")
                    b.connect("clicked", lambda _b, n=name: self.set_profile(n))
                    self.power_box.append(b)
                    self.power_btns[name] = b
            for name, b in self.power_btns.items():
                if name == prof["cur"]:
                    b.add_css_class("on")
                else:
                    b.remove_css_class("on")

        # Battery
        bat = s["battery"]
        self.row_bat.set_visible(bat is not None)
        if bat:
            charging = bat["status"] == "Charging"
            state = {"Charging": "charging", "Discharging": "on battery", "Full": "full",
                     "Not charging": "plugged in, not charging"}.get(bat["status"], bat["status"].lower())
            self.bat_label.set_text(f"{ICON['charging'] if charging else ICON['bat']}  Battery {bat['pct']}%  ·  {state}")
            lim = s["limit"]
            self.limit_row.set_visible(lim is not None)
            if lim:
                self.limit.handler_block(self.limit_handler)
                self.limit.set_active(lim["on"])
                self.limit.handler_unblock(self.limit_handler)
                self.limit_sub.set_text("Stops charging at 80%" if lim["method"] == "threshold"
                                        else "Lenovo conservation mode: stops at about 80% (60% on some models)")

        # Theme
        cur = s["theme"]
        fam, _, mode = cur.rpartition("-")
        for f, b in self.swatches.items():
            if f == fam:
                b.add_css_class("current")
            else:
                b.remove_css_class("current")
        self.mode_btn.set_child(hbox(6, label(ICON["moon"] if mode == "dark" else ICON["sun"]),
                                     label("Dark" if mode == "dark" else "Light")))
        self.mode_btn.set_tooltip_text("Switch to light" if mode == "dark" else "Switch to dark")

    # ---- actions
    def flip(self, key, toggle, icon_on, icon_off):
        """Show the new state at once; the next read-out confirms it."""
        cur = self.app.cache.get(key)
        on = bool(cur["on"] if isinstance(cur, dict) else cur)
        if isinstance(cur, dict):
            cur["on"] = not on
        else:
            self.app.cache[key] = not on
        toggle.show_state(not on, icon_on if not on else icon_off, "On" if not on else "Off")
        return on

    def toggle_wifi(self):
        on = self.flip("wifi", self.t_wifi, ICON["wifi"], ICON["wifi-off"])
        self.work(lambda: ok("nmcli", "radio", "wifi", "off" if on else "on"))

    def toggle_bt(self):
        path = (self.app.cache.get("bt") or {}).get("path")
        on = self.flip("bt", self.t_bt, ICON["bt"], ICON["bt-off"])

        def go():
            if not on:
                ok("rfkill", "unblock", "bluetooth")
            if path:
                safe(lambda: set_prop("org.bluez", path, "org.bluez.Adapter1", "Powered", GLib.Variant("b", not on)))
        self.work(go)

    def toggle_night(self):
        on = self.flip("night", self.t_night, ICON["night"], ICON["night"])

        def go():
            if on:
                ok("hyprctl", "hyprsunset", "identity")
                ok("pkill", "-x", "hyprsunset")
            else:
                spawn("hyprsunset", "-t", "4000")
                GLib.usleep(400000)
        self.work(go)

    def toggle_dnd(self):
        self.flip("dnd", self.t_dnd, ICON["dnd"], ICON["bell"])
        self.work(lambda: ok("makoctl", "mode", "-t", "do-not-disturb"))

    def set_profile(self, name):
        prof = self.app.cache.get("profiles")
        if not prof:
            return
        prof["cur"] = name
        for n, b in self.power_btns.items():
            (b.add_css_class if n == name else b.remove_css_class)("on")
        bus = prof["bus"]
        self.work(lambda: safe(lambda: set_prop(*bus, "ActiveProfile", GLib.Variant("s", name))))

    def set_output(self, out_id):
        for i, b in self.out_btns.items():
            (b.add_css_class if i == out_id else b.remove_css_class)("on")
        self.work(lambda: ok("wpctl", "set-default", str(out_id)))

    def toggle_awake(self):
        on = self.flip("awake", self.t_awake, ICON["awake"], ICON["awake"])
        if on:
            self.work(lambda: spawn("hypridle"))
        else:
            self.work(lambda: ok("pkill", "-x", "hypridle"))

    def toggle_latency(self):
        self.flip("latency", self.t_latency, ICON["latency"], ICON["latency"])
        self.work(lambda: ok("tile-latency", "toggle"))

    def do_mute(self):
        ok("wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle")

    def debounce(self, key, value, fn):
        # Sliders send many values while dragging: apply the latest every 80 ms.
        first = key not in self.pending
        self.pending[key] = value
        if first:
            def fire():
                v = self.pending.pop(key, None)
                if v is not None:
                    threading.Thread(target=fn, args=(v,), daemon=True).start()
                return False
            GLib.timeout_add(80, fire)

    def on_volume(self, scale):
        if self.updating:
            return
        self.debounce("vol", scale.get_value(), lambda v: (
            ok("wpctl", "set-volume", "-l", "1", "@DEFAULT_AUDIO_SINK@", f"{v / 100:.2f}"),
            ok("wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "0")))

    def on_bright(self, scale):
        if self.updating:
            return
        self.debounce("bright", scale.get_value(),
                      lambda v: ok("brightnessctl", "-q", "-c", "backlight", "set", f"{int(v)}%"))

    def on_limit(self, switch, _param):
        if self.updating:
            return
        want = "on" if switch.get_active() else "off"
        self.work(lambda: ok("tile-battery-limit", want, timeout=60))

    def set_theme(self, fam):
        mode = self.app.cache.get("theme", "x-dark").rpartition("-")[2] or "dark"
        self.work(lambda: ok("tile-theme", f"{fam}-{mode}"), recolor=True)


# ------------------------------------------------------------------ app ---
class App(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="se.stromen.tile.panel",
                         flags=Gio.ApplicationFlags.HANDLES_COMMAND_LINE)
        self.win = None
        self.cache = {}
        self.held = False
        self.css = None

    def do_startup(self):
        Gtk.Application.do_startup(self)
        self.css = Gtk.CssProvider()
        Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), self.css,
                                                  Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION + 1)
        self.load_css()
        # Recolour as soon as the theme changes, also while a panel is open.
        state = Gio.File.new_for_path(f"{CFG}/tile/theme")
        self.theme_watch = state.monitor_file(Gio.FileMonitorFlags.NONE, None)
        self.theme_watch.connect("changed", lambda *_: GLib.timeout_add(150, self.load_css))

    def store(self, state):
        if not self.cache:
            self.cache = state
        return False

    def load_css(self):
        css_load(self.css, build_css())
        return False

    def do_command_line(self, cmdline):
        args = cmdline.get_arguments()[1:]
        arg = args[0] if args else "control"
        say = getattr(cmdline, "print_literal", None) or (lambda t: print(t, end=""))
        if arg in ("-h", "--help"):
            say(__doc__.strip() + "\n")
            return 0
        if arg == "--daemon":
            if not self.held:
                self.hold()
                self.held = True
                threading.Thread(target=lambda: GLib.idle_add(self.store, collect()), daemon=True).start()
            return 0
        if arg not in ("menu", "control"):
            say(f"tile-panel: unknown option {arg}\n\n{__doc__.strip()}\n")
            return 2
        self.toggle(arg)
        return 0

    def toggle(self, mode):
        if self.win is not None:
            same = self.win.mode == mode
            self.win.close()
            self.win = None
            if same:
                return
        self.load_css()
        self.win = Panel(self, mode)
        self.win.present()


if __name__ == "__main__":
    sys.exit(App().run(sys.argv))
TILE_EOF

  cat > "$ROOT/usr/local/bin/tile-battery-limit" <<'TILE_EOF'
#!/bin/bash
# SPDX-License-Identifier: MIT
# tile-battery-limit — stop the battery from charging to 100%, which keeps it
# healthy on a laptop that's plugged in most of the time.
#   tile-battery-limit             is the limit on? (no root needed)
#   tile-battery-limit on | off    turn it on or off
#   tile-battery-limit restore     apply the saved setting again (run at login)
#   tile-battery-limit --raw       "on <method>", "off <method>" or "unsupported"
# Changing it needs root. The command asks for it through polkit itself; a
# rule from Tile lets members of the wheel group do it without a password,
# and only for this command.
#
# Methods, in the order they're tried:
#   threshold     charge_control_end_threshold (ThinkPad, ASUS, Dell, ...): stops at 80%
#   long-life     charge_types "Long_Life" (Lenovo IdeaPad, Yoga, Legion on newer kernels)
#   conservation  ideapad_acpi conservation_mode (the same on older kernels)
# Lenovo's conservation mode is a fixed firmware limit: about 80% on most
# models, 60% on some.
STATE=/var/lib/tile/battery-limit
LIMIT=80
SELF=/usr/local/bin/tile-battery-limit

METHOD=""; FILE=""; START=""; TYPES=""
detect() {
  local b f
  for b in /sys/class/power_supply/BAT*; do
    [[ -e "$b/charge_control_end_threshold" ]] || continue
    METHOD=threshold; FILE="$b/charge_control_end_threshold"
    [[ -e "$b/charge_control_start_threshold" ]] && START="$b/charge_control_start_threshold"
    [[ -e "$b/charge_types" ]] && TYPES="$b/charge_types"
    return 0
  done
  for b in /sys/class/power_supply/BAT*; do
    if [[ -e "$b/charge_types" ]] && grep -q 'Long_Life' "$b/charge_types"; then
      METHOD=long-life; FILE="$b/charge_types"; return 0
    fi
  done
  for f in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode; do
    [[ -e "$f" ]] || continue
    METHOD=conservation; FILE="$f"; return 0
  done
  return 1
}

is_on() {
  case "$METHOD" in
    threshold)    (( $(cat "$FILE") <= 95 )) ;;
    long-life)    grep -q '\[Long_Life\]' "$FILE" ;;
    conservation) [[ "$(cat "$FILE")" == 1 ]] ;;
  esac
}

apply() {   # apply on|off
  case "$METHOD:$1" in
    threshold:on)
      # Some firmware wants "Custom" before it honours a threshold, and a start
      # threshold above the end one is refused.
      if [[ -n "$TYPES" ]] && grep -q 'Custom' "$TYPES"; then echo Custom > "$TYPES"; fi
      if [[ -n "$START" ]] && (( $(cat "$START") >= LIMIT )); then echo $(( LIMIT - 5 )) > "$START"; fi
      echo "$LIMIT" > "$FILE" ;;
    threshold:off)
      echo 100 > "$FILE"
      if [[ -n "$TYPES" ]] && grep -q 'Standard' "$TYPES"; then echo Standard > "$TYPES"; fi ;;
    long-life:on)     echo Long_Life > "$FILE" ;;
    long-life:off)    echo Standard > "$FILE" ;;
    conservation:on)  echo 1 > "$FILE" ;;
    conservation:off) echo 0 > "$FILE" ;;
  esac
}

cmd="${1:-status}"
case "$cmd" in
  status|--raw|on|off|restore) ;;
  -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *) echo "usage: tile-battery-limit [on|off|restore|--raw]" >&2; exit 2 ;;
esac

if ! detect; then
  [[ "$cmd" == --raw ]] && { echo unsupported; exit 0; }
  [[ "$cmd" == restore ]] && exit 0
  echo "This laptop has no charge limit the kernel can control."
  exit 1
fi

case "$cmd" in
  --raw)
    if is_on; then echo "on $METHOD"; else echo "off $METHOD"; fi
    exit 0 ;;
  status)
    if is_on; then echo "Battery limit: on ($METHOD)"; else echo "Battery limit: off ($METHOD)"; fi
    exit 0 ;;
esac

# on / off / restore change the battery: get root through polkit.
if (( EUID != 0 )); then
  [[ "$cmd" == restore && ! -f "$STATE" ]] && exit 0
  exec pkexec "$SELF" "$cmd"
fi

if [[ "$cmd" == restore ]]; then
  [[ "$(cat "$STATE" 2>/dev/null)" == on ]] || exit 0
  cmd=on
fi
apply "$cmd" || { echo "Couldn't change the battery limit." >&2; exit 1; }
mkdir -p "${STATE%/*}"
echo "$cmd" > "$STATE"
if is_on; then echo "Battery limit: on"; else echo "Battery limit: off"; fi
TILE_EOF

  cat > "$ROOT/usr/local/bin/tile-latency" <<'TILE_EOF'
#!/bin/bash
# SPDX-License-Identifier: MIT
# tile-latency — low latency mode for games.
#
# When it's on, fullscreen Steam games may tear: a frame reaches the screen
# the moment it's ready instead of waiting for the next refresh, which cuts
# input lag. It only applies while a Steam game is fullscreen and the only
# thing on its screen; the desktop and other apps are unchanged. Hyprland
# calls tearing experimental, so if a game shows glitches, turn it off again.
#
#   tile-latency                 on or off?
#   tile-latency on | off        turn it on or off
#   tile-latency toggle          switch (the control plane does this)
#   tile-latency init            apply the saved setting (Hyprland runs this on start and reload)
#   tile-latency --raw           "on" or "off"
STATE="${XDG_CONFIG_HOME:-$HOME/.config}/tile/low-latency"

is_on() { [[ "$(cat "$STATE" 2>/dev/null)" == on ]]; }
apply() { hyprctl eval "hl.config({ general = { allow_tearing = $1 } })" >/dev/null 2>&1; }
save()  { mkdir -p "${STATE%/*}"; echo "$1" > "$STATE"; }

case "${1:-status}" in
  on)     save on;  apply true;  echo "Low latency: on" ;;
  off)    save off; apply false; echo "Low latency: off" ;;
  toggle) if is_on; then save off; apply false; echo "Low latency: off"
          else save on; apply true; echo "Low latency: on"; fi ;;
  init)   if is_on; then apply true; fi ;;
  --raw)  if is_on; then echo on; else echo off; fi ;;
  status) if is_on; then echo "Low latency: on"; else echo "Low latency: off"; fi ;;
  -h|--help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//' ;;
  *) echo "usage: tile-latency [on|off|toggle|init|--raw]" >&2; exit 2 ;;
esac
TILE_EOF

  cat > "$ROOT/usr/local/bin/tile-webapp" <<'TILE_EOF'
#!/bin/bash
# SPDX-License-Identifier: MIT
# tile-webapp — turn a website into an app: its own launcher entry and icon,
# opening in a window without tabs or an address bar.
#
#   tile-webapp                              list your web apps
#   tile-webapp add <name> <url> [icon]      add one (icon: a PNG URL, or a name
#                                            from Dashboard Icons, e.g. chatgpt)
#   tile-webapp remove <name>                remove one
#   tile-webapp open <url>                   open a URL as an app window
#   tile-webapp suite google install|remove  all the Google apps at once
#                                            (also in tile-apps, under Suites)
#
# Web apps open in Google Chrome, or Brave or Chromium if Chrome isn't there,
# with your normal browser profile, so you stay signed in. Icons come from
# the Dashboard Icons collection (github.com/homarr-labs/dashboard-icons).
set -uo pipefail

DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
APPDIR="$DATA/applications"
ICONDIR="$DATA/tile/webapps"
ICONS_CDN="https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/png"

# name | URL | Dashboard Icons name
GOOGLE_SUITE=(
  "Gmail|https://mail.google.com|gmail"
  "Google Calendar|https://calendar.google.com|google-calendar"
  "Google Drive|https://drive.google.com|google-drive"
  "Google Docs|https://docs.google.com/document|google-docs"
  "Google Sheets|https://docs.google.com/spreadsheets|google-sheets"
  "Google Slides|https://docs.google.com/presentation|google-slides"
  "Google Photos|https://photos.google.com|google-photos"
  "Google Keep|https://keep.google.com|google-keep"
  "Google Meet|https://meet.google.com|google-meet"
  "Google Maps|https://maps.google.com|google-maps"
  "Google Messages|https://messages.google.com/web|google-messages"
  "Gemini|https://gemini.google.com|google-gemini"
  "YouTube|https://www.youtube.com|youtube"
)

die()  { echo "tile-webapp: $*" >&2; exit 1; }
slug() { tr '[:upper:]' '[:lower:]' <<< "$1" | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g'; }

# Open a URL as an app window in the first Chromium-based browser found.
open_app() {
  local url="$1" id
  for id in com.google.Chrome com.brave.Browser org.chromium.Chromium; do
    if flatpak info "$id" >/dev/null 2>&1; then
      exec flatpak run "$id" --app="$url"
    fi
  done
  for id in google-chrome-stable brave chromium; do
    if command -v "$id" >/dev/null; then exec "$id" --app="$url"; fi
  done
  notify-send -a Tile "Web apps need Chrome" "Install Google Chrome with tile-apps (under Browsers). Opening in your browser instead." 2>/dev/null
  exec xdg-open "$url"
}

# get_icon <slug> <icon: URL, Dashboard Icons name or empty>  -> prints the Icon= value
get_icon() {
  local s="$1" src="$2" file
  file="$ICONDIR/$s.png"
  mkdir -p "$ICONDIR"
  [[ -n "$src" ]] || src="$s"
  [[ "$src" == http* ]] || src="$ICONS_CDN/$src.png"
  if curl -fsSL --max-time 20 -o "$file.part" "$src" && [[ -s "$file.part" ]]; then
    mv -f "$file.part" "$file"
    echo "$file"
  else
    rm -f "$file.part"
    echo "applications-internet"     # generic icon from the icon theme
  fi
}

# add_app <name> <url> <icon source> [suite]
add_app() {
  local name="$1" url="$2" icon_src="${3:-}" suite="${4:-}" s icon
  [[ "$url" =~ ^https?:// ]] || die "The URL must start with https:// (got: $url)"
  s=$(slug "$name"); [[ -n "$s" ]] || die "That name has no letters or digits."
  icon=$(get_icon "$s" "$icon_src")
  mkdir -p "$APPDIR"
  {
    echo "[Desktop Entry]"
    echo "Type=Application"
    echo "Name=$name"
    echo "Comment=$name web app"
    echo "Exec=tile-webapp open $url"
    echo "Icon=$icon"
    echo "Categories=Network;"
    echo "StartupNotify=true"
    echo "X-Tile-WebApp=$s"
    [[ -n "$suite" ]] && echo "X-Tile-Suite=$suite"
  } > "$APPDIR/tile-webapp-$s.desktop"
  [[ "$icon" == /* ]] && echo "  added  $name" || echo "  added  $name (no icon found, using a generic one)"
}

remove_app() {
  local s; s=$(slug "$1")
  [[ -f "$APPDIR/tile-webapp-$s.desktop" ]] || die "No web app called \"$1\". See: tile-webapp"
  rm -f "$APPDIR/tile-webapp-$s.desktop" "$ICONDIR/$s.png"
  echo "  removed $1"
}

list_apps() {
  local f found=0 name url
  for f in "$APPDIR"/tile-webapp-*.desktop; do
    [[ -f "$f" ]] || continue
    found=1
    name=$(sed -n 's/^Name=//p' "$f" | head -n1)
    url=$(sed -n 's/^Exec=tile-webapp open //p' "$f" | head -n1)
    printf '  %-18s %s\n' "$name" "$url"
  done
  (( found )) || echo "  No web apps yet. Add one with: tile-webapp add <name> <url>"
}

suite_rows() {
  case "$1" in
    google) printf '%s\n' "${GOOGLE_SUITE[@]}" ;;
    *) die "Unknown suite: $1 (there is: google)" ;;
  esac
}

suite_installed() {   # true if any app of the suite is there
  grep -lsx "X-Tile-Suite=$1" "$APPDIR"/tile-webapp-*.desktop >/dev/null 2>&1
}

suite() {
  local name="$1" action="${2:-}" row n url icon f
  suite_rows "$name" >/dev/null
  case "$action" in
    install)
      while IFS='|' read -r n url icon; do add_app "$n" "$url" "$icon" "$name"; done < <(suite_rows "$name") ;;
    remove)
      for f in "$APPDIR"/tile-webapp-*.desktop; do
        [[ -f "$f" ]] && grep -qx "X-Tile-Suite=$name" "$f" || continue
        rm -f "$ICONDIR/$(sed -n 's/^X-Tile-WebApp=//p' "$f").png" "$f"
      done
      echo "  removed the $name apps" ;;
    --installed) suite_installed "$name" ;;
    *) die "usage: tile-webapp suite $name install|remove" ;;
  esac
}

case "${1:-list}" in
  list|--list) list_apps ;;
  add)    (( $# >= 3 )) || die "usage: tile-webapp add <name> <url> [icon]"; add_app "$2" "$3" "${4:-}" ;;
  remove) (( $# >= 2 )) || die "usage: tile-webapp remove <name>"; remove_app "$2" ;;
  open)   (( $# >= 2 )) || die "usage: tile-webapp open <url>"; open_app "$2" ;;
  suite)  (( $# >= 3 )) || die "usage: tile-webapp suite google install|remove"; suite "$2" "$3" ;;
  -h|--help) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//' ;;
  *) die "unknown command: $1 (see: tile-webapp --help)" ;;
esac
TILE_EOF

  # Lets wheel users switch the battery limit without a password (that one
  # command only); see tile-battery-limit.
  mkdir -p "$ROOT/etc/polkit-1/rules.d"
  cat > "$ROOT/etc/polkit-1/rules.d/50-tile.rules" <<'TILE_EOF'
// Tile: members of the wheel group, at the computer in an active session,
// may change the battery charge limit without a password. The rule covers
// this one command only, and it accepts nothing but on, off and restore.
polkit.addRule(function (action, subject) {
    if (action.id == "org.freedesktop.policykit.exec" &&
        action.lookup("program") == "/usr/local/bin/tile-battery-limit" &&
        subject.local && subject.active && subject.isInGroup("wheel")) {
        return polkit.Result.YES;
    }
});
TILE_EOF

  cat > $ROOT/usr/local/bin/tile-screenshot <<'EOF'
#!/bin/bash
dir="$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")/Screenshots"
mkdir -p "$dir"
file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"
if [[ "$1" == area ]]; then
  geo=$(slurp) || exit 0
  grim -g "$geo" "$file"
else
  grim "$file"
fi
wl-copy < "$file"
notify-send -i "$file" "Screenshot saved" "Copied to clipboard"
EOF

  cat > $ROOT/usr/local/bin/tile-clipboard <<'EOF'
#!/bin/bash
command -v cliphist >/dev/null || { notify-send "Clipboard history" "cliphist is not installed"; exit 0; }
cliphist list | fuzzel --dmenu --prompt "Clipboard ❯ " --width 60 | cliphist decode | wl-copy
EOF

  cat > $ROOT/usr/local/bin/tile-keybinds <<'EOF'
#!/bin/bash
fuzzel --dmenu --prompt "Shortcuts ❯ " --width 58 --lines 25 < /usr/local/share/tile/keybinds.txt >/dev/null
EOF

  cat > "$ROOT/usr/local/bin/tile-welcome" <<'EOF'
#!/bin/bash
# tile-welcome — the welcome window on the first login.
# Started by Hyprland at login. It opens a kitty window running
# "tile-welcome --page", which shows the progress of the Flathub application
# install and the essentials for getting started. Shown once per user; open
# the page again any time with: tile-welcome --page
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
MARK="$CFG/.tile-welcome-done"
README="@README_URL@"
LIST="/var/lib/tile/flatpaks"
NAMES="/usr/local/share/tile/apps.list"
DONE_FLAG="/var/lib/flatpak-firstboot.done"

if [[ "${1:-}" != "--page" ]]; then
  [[ -f "$MARK" ]] && exit 0
  mkdir -p "$CFG" && touch "$MARK"
  sleep 2
  if command -v kitty >/dev/null; then
    n=$(grep -c . "$LIST" 2>/dev/null); n=${n:-0}
    rows=$(( 27 + (n + 2) / 3 )); (( rows < 32 )) && rows=32
    exec kitty --class tile-welcome --title "Welcome to Tile" \
      -o remember_window_size=no -o initial_window_width=96c -o "initial_window_height=${rows}c" \
      tile-welcome --page
  fi
  notify-send -t 15000 "Welcome to Tile" "Press SUPER for the app launcher, SUPER + F1 for all shortcuts."
  exit 0
fi

# ---------------------------------------------------------------- the page --
C0=$'\e[0m'; DIM=$'\e[2m'; WH=$'\e[1;37m'; CY=$'\e[1;36m'
MG=$'\e[1;35m'; BL=$'\e[1;34m'; GR=$'\e[1;32m'; YL=$'\e[1;33m'
name=$(getent passwd "$USER" | cut -d: -f5); name="${name%%,*}"; name="${name:-$USER}"
mapfile -t want < <(grep -v '^[[:space:]]*$' "$LIST" 2>/dev/null)
total=${#want[@]}
declare -A label=()
for a in "${want[@]}"; do
  n=$(grep -m1 "^${a//./\\.}|" "$NAMES" 2>/dev/null | cut -d'|' -f2)
  label[$a]="${n:-${a##*.}}"
done

rep()  { local s="" i; for ((i = 0; i < $2; i++)); do s+="$1"; done; printf '%s' "$s"; }
link() { printf '\e]8;;%s\e\\%s\e]8;;\e\\' "$1" "$1"; }
line() { printf '   %s\e[K\n' "$1"; }
rule() { line "$DIM$(rep ─ 88)$C0"; }

declare -A done_app=()
status() {   # sets: have, state (installing | waiting | done | incomplete), now, current
  local installed a sub
  installed=$(flatpak list --app --system --columns=application 2>/dev/null)
  have=0; done_app=()
  for a in "${want[@]}"; do
    if grep -qxF "$a" <<< "$installed"; then have=$(( have + 1 )); done_app[$a]=1; fi
  done
  sub=$(systemctl show -p SubState --value flatpak-firstboot 2>/dev/null)
  now=""; current=""
  if (( have >= total )); then
    state="done"
  elif [[ "$sub" == "start" ]]; then
    state="installing"
    now=$(journalctl -u flatpak-firstboot -n 1 -o cat --no-pager 2>/dev/null | tr -cd '[:print:]' | cut -c1-74)
    for a in "${want[@]}"; do
      if [[ -z "${done_app[$a]:-}" && "$now" == *"$a"* ]]; then current="$a"; break; fi
    done
  elif [[ ! -f "$DONE_FLAG" ]] && systemctl is-enabled --quiet flatpak-firstboot 2>/dev/null; then
    state="waiting"        # queued until the network is up, or between retries
  else
    state="incomplete"
  fi
}

apps_grid() {   # three columns: installed, installing, pending
  local i=0 a mark cell row=""
  for a in "${want[@]}"; do
    if [[ -n "${done_app[$a]:-}" ]]; then mark="${GR}✓${C0}"
    elif [[ "$a" == "$current" ]]; then mark="${CY}›${C0}"
    else mark="${DIM}·${C0}"; fi
    cell=$(printf '%s %-26.26s' "$mark" "${label[$a]}")
    row+="$cell  "
    i=$(( i + 1 ))
    if (( i % 3 == 0 )); then line "$row"; row=""; fi
  done
  if [[ -n "$row" ]]; then line "$row"; fi
}

draw() {
  local w=40 fill t
  t=$(printf '%02d:%02d' $(( SECONDS / 60 )) $(( SECONDS % 60 )))
  fill=$(( total > 0 ? have * w / total : w ))
  printf '\e[H\n'
  printf '   %s████████╗██╗██╗     ███████╗%s\e[K\n' "$BL" "$C0"
  printf '   %s╚══██╔══╝██║██║     ██╔════╝%s\e[K\n' "$BL" "$C0"
  printf '   %s   ██║   ██║██║     █████╗  %s     %sWelcome to Tile, %s.%s\e[K\n' "$CY" "$C0" "$WH" "$name" "$C0"
  printf '   %s   ██║   ██║██║     ██╔══╝  %s     %sArch Linux with Hyprland%s\e[K\n' "$CY" "$C0" "$DIM" "$C0"
  printf '   %s   ██║   ██║███████╗███████╗%s\e[K\n' "$MG" "$C0"
  printf '   %s   ╚═╝   ╚═╝╚══════╝╚══════╝%s\e[K\n' "$MG" "$C0"
  echo
  rule
  line "${WH}Applications${C0}"
  if (( total == 0 )); then
    line "No applications were selected during the installation."
    line "Applications can be added at any time with ${WH}tile-apps${C0}."
  else
    case "$state" in
      done)
        line "Installation complete. All $total applications are installed."
        line "This window can be closed with ${WH}SUPER + Q${C0}." ;;
      installing)
        line "Installing $total applications from Flathub. This runs in the background;"
        line "the window updates automatically and can be closed at any time." ;;
      waiting)
        line "${YL}Waiting for a network connection.${C0} The installation of $total applications"
        line "starts automatically once the system is online." ;;
      incomplete)
        line "${YL}The installation finished, but $(( total - have )) of $total applications are missing.${C0}"
        line "Install them with ${WH}tile-apps${C0}, or retry: ${WH}sudo systemctl restart flatpak-firstboot${C0}" ;;
    esac
    echo -e '\e[K'
    if [[ "$state" == done ]]; then
      line "Progress  ${GR}$(rep █ "$w")${C0}  $have / $total   ${GR}Complete${C0}"
    else
      line "Progress  ${GR}$(rep █ "$fill")${DIM}$(rep ░ $(( w - fill )))${C0}  $have / $total   ${DIM}$t${C0}"
    fi
    if [[ -n "$now" ]]; then line "${DIM}Current   $now${C0}"; else line ""; fi
    echo -e '\e[K'
    apps_grid
  fi
  echo -e '\e[K'
  rule
  line "${WH}Getting started${C0}"
  line "${CY}SUPER${C0}              App launcher            ${CY}SUPER + T${C0}      Themes"
  line "${CY}SUPER + Enter${C0}      Terminal                ${CY}SUPER + F1${C0}     Keyboard shortcuts"
  line "${CY}Tile logo${C0}          Tile menu               ${CY}SUPER + I${C0}      Control plane"
  line "${CY}tile-update${C0}        Update the system       ${CY}tile-apps${C0}      Add or remove applications"
  line "${CY}tile-doctor${C0}        Check system health     ${CY}tile-kernel${C0}    Kernel status and choice"
  echo -e '\e[K'
  line "Documentation      $(link "$README")"
  printf '\e[J'
}

printf '\e[?25l\e[2J'
trap 'printf "\e[?25h"' EXIT
status; first="$state"
while true; do
  draw
  [[ "$state" == done || "$state" == incomplete ]] && break
  sleep 2
  status
done
if [[ "$first" != "done" && "$state" == "done" && $total -gt 0 ]]; then
  notify-send "Tile" "All applications are installed."
fi
read -rsn1 _   # stay open until a key is pressed (or SUPER + Q)
EOF
  sed -i "s|@README_URL@|$README_URL|" "$ROOT/usr/local/bin/tile-welcome"

  cat > "$ROOT/usr/local/bin/tile-update" <<'EOF'
#!/bin/bash
# tile-update — fetch the newest stable Tile, verify its signature, run its updater.
# The update logic lives in tile.sh itself (tile.sh --update), so the newest
# published version always does the work. See: tile-update --help
set -uo pipefail
URL="https://arch.stromen.se/tile.sh"
LOCAL="/usr/local/share/tile/tile.sh"
PUBKEY="/usr/local/share/tile/minisign.pub"

if [[ $EUID -eq 0 ]]; then
  echo "Run tile-update as your normal user — it asks for sudo when needed." >&2
  exit 1
fi

tmp=$(mktemp -d -t tile-update.XXXXXX) || exit 1
fetch() { curl -fsSL --proto '=https' --tlsv1.2 --max-time 60 -o "$2" "$1"; }
fallback() {
  # Run the installed copy instead: packages still update, Tile does not.
  local msg="$1"
  shift
  printf '\n  %s\n' "$msg"
  if [[ ! -f "$LOCAL" ]]; then
    echo "  No installed copy at $LOCAL either." >&2
    rm -rf "$tmp"
    exit 1
  fi
  export TILE_OFFLINE="$msg"
  export TILE_TMP="$tmp"
  exec bash "$LOCAL" --update "$@"
}

printf '\n  Checking %s ...\n' "$URL"
if ! fetch "$URL" "$tmp/tile.sh"; then
  fallback "Couldn't download $URL — skipping the Tile update this time." "$@"
fi
if ! { head -n 1 "$tmp/tile.sh" | grep -qx '#!/usr/bin/env bash' \
       && grep -qx 'TILE_SCRIPT="tile"' "$tmp/tile.sh" \
       && grep -Eqx 'VERSION="[0-9]+(\.[0-9]+)*"' "$tmp/tile.sh" \
       && bash -n "$tmp/tile.sh"; }; then
  fallback "The downloaded file isn't a valid tile.sh — skipping the Tile update this time." "$@"
fi

if [[ -f "$PUBKEY" ]]; then
  # Signed releases only: tile.sh must carry a valid minisign signature from
  # the key installed on this machine. Anything else is refused.
  if ! command -v minisign >/dev/null; then
    fallback "minisign is missing, so the update can't be verified. Install it: sudo pacman -S minisign" "$@"
  fi
  if ! fetch "$URL.minisig" "$tmp/tile.sh.minisig"; then
    fallback "No signature published for tile.sh — refusing to run it. Tile update blocked." "$@"
  fi
  if ! minisign -V -q -p "$PUBKEY" -m "$tmp/tile.sh" -x "$tmp/tile.sh.minisig" 2>/dev/null; then
    printf '\n  !! SIGNATURE CHECK FAILED for %s\n' "$URL"
    printf '  !! The published file was not signed with the Tile release key. It was NOT run.\n'
    if [[ "$(minisign -v 2>/dev/null | grep -oE '[0-9]+' | head -n 1)" -lt 2 ]] 2>/dev/null; then
      printf '  !! Note: minisign %s is installed; Tile 3.8+ releases need minisign 2.0 or newer.\n' "$(minisign -v 2>/dev/null | grep -oE '[0-9][0-9.]*' | head -n 1)"
      printf '  !!       Run "sudo pacman -Syu" first, then tile-update again.\n'
    fi
    fallback "Tile update blocked: bad signature on the published tile.sh." "$@"
  fi
  echo "  Signature OK (Tile release key)."
else
  echo "  This machine has no Tile signing key yet, so this one update is NOT verified."
  echo "  It installs the key; every update after this one is checked."
fi

export TILE_TMP="$tmp"
exec bash "$tmp/tile.sh" --update "$@"
EOF

  cat > "$ROOT/usr/local/bin/tile-apps" <<'EOF'
#!/bin/bash
# tile-apps — add or remove apps from Tile's catalog. See: tile-apps --help
exec bash /usr/local/share/tile/tile.sh --apps "$@"
EOF

  cat > "$ROOT/usr/local/bin/tile-dns" <<'EOF'
#!/bin/bash
# tile-dns — choose encrypted DNS (DNS over TLS). See: tile-dns --help
exec bash /usr/local/share/tile/tile.sh --dns "$@"
EOF

  cat > "$ROOT/usr/local/bin/tile-sysmon" <<'EOF'
#!/bin/bash
# Ctrl+Shift+Esc: Mission Center if it's installed
if flatpak info io.missioncenter.MissionCenter >/dev/null 2>&1; then
  exec flatpak run io.missioncenter.MissionCenter
fi
notify-send "Mission Center isn't installed" "Add it with tile-apps"
EOF

  cat > $ROOT/usr/local/bin/tile-theme <<'EOF'
#!/bin/bash
# tile-theme [menu|toggle|init|icon|<theme-id>]
# Theme data lives in /usr/local/share/tile (generated by the installer from
# one table): themes.list (id|label) and themes/<id>.theme (colour variables).
SHARE=/usr/local/share/tile
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE="$CFG/tile/theme"
cur=$(cat "$STATE" 2>/dev/null)
[[ -n "$cur" && -f "$SHARE/themes/$cur.theme" ]] || cur="nordic-dark"

case "${1:-menu}" in
  icon)
    if [[ "$cur" == *-light ]]; then echo "󰖙"; else echo "󰏘"; fi
    exit 0
    ;;
  menu)
    labels=""; count=0
    while IFS='|' read -r id name; do
      [[ -n "$id" ]] || continue
      count=$(( count + 1 ))
      if [[ "$id" == "$cur" ]]; then labels+="● $name"$'\n'; else labels+="  $name"$'\n'; fi
    done < "$SHARE/themes.list"
    picked=$(printf '%s' "$labels" | fuzzel --dmenu --prompt "Theme ❯ " --lines "$count" --width 30)
    [[ -z "$picked" ]] && exit 0
    picked="${picked#● }"
    picked="${picked#  }"
    new=""
    while IFS='|' read -r id name; do
      if [[ "$name" == "$picked" ]]; then new="$id"; break; fi
    done < "$SHARE/themes.list"
    [[ -z "$new" ]] && exit 0
    ;;
  toggle)
    family="${cur%-*}"
    if [[ "$cur" == *-dark ]]; then new="${family}-light"; else new="${family}-dark"; fi
    [[ -f "$SHARE/themes/$new.theme" ]] || new="$cur"
    ;;
  init)
    new="$cur"
    ;;
  *)
    if [[ -f "$SHARE/themes/$1.theme" ]]; then
      new="$1"
    else
      echo "usage: tile-theme [menu|toggle|init|icon|<theme-id>]"
      echo "themes:"
      cut -d'|' -f1 "$SHARE/themes.list" | sed 's/^/  /'
      exit 1
    fi
    ;;
esac

# Defines LABEL MODE BG FG MUTED ACCENT ACCENT2 CYAN GREEN YELLOW RED SEL
# BORDER SHADOW GTK_THEME ICON_THEME COLOR_SCHEME PREFER_DARK
# shellcheck source=/dev/null
source "$SHARE/themes/$new.theme"

mkdir -p "$CFG/tile"
echo "$new" > "$STATE"

ln -sfn "themes/$new.css"    "$CFG/waybar/style.css"
ln -sfn "themes/$new.svg"    "$CFG/waybar/logo.svg"
ln -sfn "themes/$new.conf"   "$CFG/kitty/theme.conf"
ln -sfn "themes/$new.ini"    "$CFG/fuzzel/fuzzel.ini"
ln -sfn "themes/$new"        "$CFG/mako/config"
ln -sfn "hyprlock/$new.conf" "$CFG/hypr/hyprlock.conf"

gsettings set org.gnome.desktop.interface color-scheme "$COLOR_SCHEME"
gsettings set org.gnome.desktop.interface gtk-theme "$GTK_THEME"
gsettings set org.gnome.desktop.interface icon-theme "$ICON_THEME"
for v in 3.0 4.0; do
  f="$CFG/gtk-$v/settings.ini"
  [[ -f "$f" ]] && sed -i -e "s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$PREFER_DARK/" \
                          -e "s/^gtk-theme-name=.*/gtk-theme-name=$GTK_THEME/" \
                          -e "s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$ICON_THEME/" "$f"
done

# Window borders + shadow. Runtime values reset on every config reload, so
# hyprland.lua runs "tile-theme init" on start and on config.reloaded.
hyprctl eval "hl.config({ general = { col = { active_border = { colors = { 'rgba(${ACCENT}ee)', 'rgba(${ACCENT2}ee)' }, angle = 45 }, inactive_border = 'rgba(${BORDER}aa)' } }, decoration = { shadow = { color = 0x${SHADOW} } } })" >/dev/null 2>&1

pkill -x swaybg
setsid -f swaybg -i "/usr/share/backgrounds/tile/$new.png" -m fill >/dev/null 2>&1

[[ "$1" == "init" ]] && exit 0

pkill -SIGUSR2 -x waybar
pkill -SIGUSR1 -x kitty
# Restart mako instead of "makoctl reload": a reload that fails keeps the old
# colours without saying so.
restart_mako() {
  local i
  pkill -x mako
  for i in 1 2 3 4 5 6 7 8 9 10; do pgrep -x mako >/dev/null || break; sleep 0.1; done
  setsid -f mako >/dev/null 2>&1
}
restart_mako
if pgrep -x nm-applet >/dev/null; then
  pkill -x nm-applet; setsid -f nm-applet --indicator >/dev/null 2>&1
fi
if pgrep -f blueman-applet >/dev/null; then
  pkill -f blueman-applet; setsid -f blueman-applet >/dev/null 2>&1
fi
notify-send -t 2000 "Tile theme" "$LABEL"
EOF
  cat > "$ROOT/usr/local/bin/tile-update-check" <<'EOF'
#!/bin/bash
# tile-update-check — counts what tile-update would bring in: Arch packages,
# Flatpak apps and a newer Tile release. It installs nothing.
#   tile-update-check           readable summary
#   tile-update-check --waybar  JSON for the Waybar badge (hidden when nothing waits)
#   tile-update-check --raw     "<packages> <flatpaks> <new tile version or ->"
# Packages are counted with checkupdates, which syncs a private copy of the
# package database, so pacman's own database is never touched. The Tile
# version is read from the first 4 KiB of the published tile.sh. That is only
# a hint; tile-update verifies the signature before running a new release.
URL="@UPDATE_URL@"
LOCAL="/usr/local/share/tile/tile.sh"
mode="${1:-}"

if [[ "$mode" == "--waybar" ]]; then
  # Waybar starts this right at login, often before the network is up.
  nm-online -q -t 60 >/dev/null 2>&1 || { echo '{"text": ""}'; exit 0; }
fi

pkgs=0; flats=0; tile_new=""
if command -v checkupdates >/dev/null; then
  pkgs=$(checkupdates 2>/dev/null | grep -c .)
fi
if command -v flatpak >/dev/null; then
  # OCI remotes (apps served from a container registry) are skipped: for them
  # "remote-ls --updates" always reports an update, because the installed copy
  # is converted locally and never has the registry's commit ID. "flatpak
  # update" handles them correctly, and tile-update still updates them.
  oci=$( { flatpak remotes --system --columns=name,url 2>/dev/null
           flatpak remotes --user --columns=name,url 2>/dev/null; } | awk '$2 ~ /^oci\+/ { print $1 }' | sort -u)
  flats=$( { flatpak remote-ls --updates --system --columns=application,origin 2>/dev/null
             flatpak remote-ls --updates --user --columns=application,origin 2>/dev/null; } |
           awk -v skip="$(echo $oci)" 'BEGIN { n = split(skip, a, " "); for (i = 1; i <= n; i++) s[a[i]] = 1 }
                                       NF && !($2 in s) { c++ } END { print c + 0 }')
fi
have=$(grep -m1 -oP '^VERSION="\K[0-9.]+(?="$)' "$LOCAL" 2>/dev/null)
pub=$(curl -fsL --proto '=https' --tlsv1.2 --max-time 15 -r 0-4095 "$URL" 2>/dev/null |
      grep -m1 -oP '^VERSION="\K[0-9]+(\.[0-9]+)*(?="$)')
if [[ -n "$have" && -n "$pub" && "$pub" != "$have" ]] &&
   [[ "$(printf '%s\n%s\n' "$have" "$pub" | sort -V | tail -n 1)" == "$pub" ]]; then
  tile_new="$pub"
fi

case "$mode" in
  --raw)
    echo "$pkgs $flats ${tile_new:--}"
    ;;
  --waybar)
    total=$(( pkgs + flats ))
    text=""; tip=""; class="pending"
    (( total > 0 )) && text="$total"
    (( pkgs > 0 ))  && tip+="$pkgs package update(s)\\n"
    (( flats > 0 )) && tip+="$flats Flatpak update(s)\\n"
    if [[ -n "$tile_new" ]]; then
      text+="${text:+ · }Tile $tile_new"; class="tile"
      tip+="Tile $tile_new is out (installed: $have)\\n"
    fi
    if [[ -z "$text" ]]; then echo '{"text": ""}'; exit 0; fi
    tip+="\\nLeft-click: run tile-update\\nRight-click: check again"
    printf '{"text": "󰚰 %s", "tooltip": "%s", "class": "%s"}\n' "$text" "$tip" "$class"
    ;;
  *)
    echo "Packages : $pkgs update(s)"
    echo "Flatpak  : $flats update(s)"
    if [[ -n "$tile_new" ]]; then echo "Tile     : $tile_new is out (installed: $have)"
    else echo "Tile     : ${have:-?} (up to date)"; fi
    ;;
esac
EOF
  sed -i "s|@UPDATE_URL@|$UPDATE_URL|" "$ROOT/usr/local/bin/tile-update-check"

  cat > "$ROOT/usr/local/bin/tile-doctor" <<'EOF'
#!/bin/bash
# tile-doctor — a read-only health check of a Tile install. It changes
# nothing; each warning is followed by the command that usually fixes it.
# Exit code: 0 when nothing failed, 1 otherwise.
if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  echo "usage: tile-doctor   (no options; checks the system and changes nothing)"
  exit 0
fi

C0=$'\e[0m'; DIM=$'\e[2m'; CY=$'\e[1;36m'; MG=$'\e[1;35m'
GR=$'\e[1;32m'; YL=$'\e[1;33m'; RD=$'\e[1;31m'
[[ -t 1 ]] || { C0=""; DIM=""; CY=""; MG=""; GR=""; YL=""; RD=""; }
WARNS=0; FAILS=0
tag()  { printf '  %s[%s%s%s]%s %s\n' "$DIM" "$1" "$2" "$DIM" "$C0" "$3"; }
hint() { if [[ -n "${1:-}" ]]; then printf '           %s-> %s%s\n' "$DIM" "$1" "$C0"; fi; }
ok()   { tag "$GR" "  OK  " "$1"; }
info() { tag "$CY" " INFO " "$1"; hint "${2:-}"; }
warn() { tag "$YL" " WARN " "$1"; hint "${2:-}"; WARNS=$(( WARNS + 1 )); }
bad()  { tag "$RD" " FAIL " "$1"; hint "${2:-}"; FAILS=$(( FAILS + 1 )); }
section() { printf '\n  %s%s%s\n' "$MG" "$1" "$C0"; }
pct() { df -P "$1" 2>/dev/null | awk 'NR == 2 { sub("%", "", $5); print $5 }'; }

ENV=/etc/tile/machine.env
LIB=/var/lib/tile
SHARE=/usr/local/share/tile
ONLINE="no"; nm-online -q -t 5 >/dev/null 2>&1 && ONLINE="yes"

printf '\n   %sTILE DOCTOR%s  %s%s%s\n' "$CY" "$C0" "$DIM" "$(uname -n)" "$C0"

# ---------------------------------------------------------------- Tile ------
section "TILE"
ver=$(grep -m1 -oP '^VERSION="\K[0-9.]+' "$SHARE/tile.sh" 2>/dev/null)
if [[ -n "$ver" ]]; then ok "Tile $ver installed"; else bad "Tile's own copy is missing ($SHARE/tile.sh)" "tile-update --force"; fi
if [[ -f "$ENV" ]]; then
  label=$(grep -m1 '^MACHINE_LABEL=' "$ENV" | cut -d= -f2- | tr -d "\\\\'\"")
  ok "Profile: ${label:-unknown}"
else
  bad "No machine profile ($ENV)" "tile-update --reconfigure"
fi
if command -v minisign >/dev/null && [[ -s "$SHARE/minisign.pub" ]]; then
  ok "Signed updates: minisign and the release key are in place"
else
  warn "Updates can't be verified (minisign or the release key is missing)" "sudo pacman -S minisign"
fi

# ---------------------------------------------------------------- System ----
section "SYSTEM"
mapfile -t failed < <(systemctl --failed --plain --no-legend --no-pager 2>/dev/null | awk '{ print $1 }')
if (( ${#failed[@]} == 0 )); then ok "No failed system services"
else bad "Failed services: ${failed[*]}" "systemctl status ${failed[0]}"; fi
mapfile -t ufailed < <(systemctl --user --failed --plain --no-legend --no-pager 2>/dev/null | awk '{ print $1 }')
if (( ${#ufailed[@]} > 0 )); then warn "Failed user services: ${ufailed[*]}" "systemctl --user status ${ufailed[0]}"; fi
if [[ -f "$LIB/services" ]]; then
  off=()
  while read -r s; do
    [[ -n "$s" ]] || continue
    systemctl is-enabled --quiet "$s" 2>/dev/null || off+=("$s")
  done < "$LIB/services"
  if (( ${#off[@]} == 0 )); then ok "All of Tile's services are enabled"
  else warn "Not enabled: ${off[*]}" "sudo systemctl enable --now ${off[0]}"; fi
fi
if [[ -d "/usr/lib/modules/$(uname -r)" ]]; then ok "Running the installed kernel ($(uname -r))"
else warn "The kernel was updated; the new one runs after a reboot" "reboot"; fi
if [[ "$(timedatectl show -p NTPSynchronized --value 2>/dev/null)" == yes ]]; then ok "Clock is synchronised"
else warn "Clock isn't synchronised (TLS and updates can fail)" "sudo systemctl restart systemd-timesyncd"; fi
for m in / /boot; do
  p=$(pct "$m"); [[ -n "$p" ]] || continue
  if   (( p >= 95 )); then bad "$m is ${p}% full" "sudo paccache -rk1   (and check: du -sh ~/* | sort -h)"
  elif (( p >= 85 )); then warn "$m is ${p}% full" "sudo paccache -rk1"
  else ok "$m is ${p}% full"; fi
done
errs=$(journalctl -b -p err -q --no-pager 2>/dev/null | grep -c .)
if (( errs > 0 )); then info "$errs error line(s) in the journal since boot (often harmless)" "journalctl -b -p err"; fi

# ---------------------------------------------------------------- Kernel ----
section "KERNEL"
if command -v tile-kernel >/dev/null; then
  read -r kstate ktext < <(tile-kernel --check)
  case "$kstate" in
    ok)   ok "$ktext" ;;
    warn) warn "$ktext" "tile-kernel" ;;
    *)    ok "Arch kernel ($(uname -r))" ;;
  esac
fi

# ---------------------------------------------------------------- Packages --
section "PACKAGES"
if [[ -e /var/lib/pacman/db.lck ]] && ! pgrep -x pacman >/dev/null; then
  bad "pacman's lock file is left over, so pacman refuses to run" "sudo rm /var/lib/pacman/db.lck"
else
  ok "pacman isn't locked"
fi
if [[ "$ONLINE" == yes ]] && command -v tile-update-check >/dev/null; then
  read -r up_p up_f up_t < <(tile-update-check --raw)
  if (( up_p + up_f == 0 )) && [[ "$up_t" == "-" ]]; then
    ok "Everything is up to date"
  else
    msg="Waiting: $up_p package(s), $up_f Flatpak(s)"
    [[ "$up_t" != "-" ]] && msg+=", Tile $up_t"
    info "$msg" "tile-update"
  fi
fi
mapfile -t pacnew < <(pacdiff -o 2>/dev/null)
if (( ${#pacnew[@]} > 0 )); then warn "${#pacnew[@]} .pacnew file(s) to merge" "sudo pacdiff"; else ok "No .pacnew files"; fi
orphans=$(pacman -Qdtq 2>/dev/null | grep -c .)
if (( orphans > 0 )); then info "$orphans orphaned package(s), no longer needed by anything" "pacman -Qdt   (remove: sudo pacman -Rns \$(pacman -Qdtq))"; fi

# ---------------------------------------------------------------- Network ---
section "NETWORK"
if [[ "$ONLINE" == yes ]]; then ok "Online"; else bad "No network connection" "nmtui   (or the network icon in the bar)"; fi
if [[ "$(readlink /etc/resolv.conf)" == *stub-resolv.conf ]]; then ok "DNS goes through systemd-resolved"
else warn "/etc/resolv.conf doesn't point to systemd-resolved" "sudo ln -sf ../run/systemd/resolve/stub-resolv.conf /etc/resolv.conf"; fi
dnsconf=/etc/systemd/resolved.conf.d/tile-dns.conf
if [[ -f "$dnsconf" ]]; then
  ok "Secure DNS: $(grep -m1 -oP '^# tile-dns: \K\S+' "$dnsconf") (DNS over TLS)"
else
  info "Secure DNS is off" "tile-dns"
fi
if [[ "$ONLINE" == yes ]]; then
  if timeout 8 getent ahosts archlinux.org >/dev/null 2>&1; then ok "Name lookups work"
  elif [[ -f "$dnsconf" ]]; then bad "Name lookups fail (a Wi-Fi login page can block encrypted DNS)" "tile-dns off, log in, then tile-dns again"
  else bad "Name lookups fail" "resolvectl status"; fi
fi
if systemctl is-active --quiet ufw; then ok "Firewall (ufw) is active"; else bad "Firewall (ufw) isn't running" "sudo systemctl enable --now ufw"; fi

# ---------------------------------------------------------------- Apps ------
section "APPS"
if [[ "$(grep -c . "$LIB/flatpaks" 2>/dev/null)" -gt 0 ]] && command -v flatpak >/dev/null; then
  have_apps=$(flatpak list --app --system --columns=application 2>/dev/null)
  missing=()
  while read -r a; do
    [[ -n "$a" ]] || continue
    grep -qxF "$a" <<< "$have_apps" || missing+=("$a")
  done < "$LIB/flatpaks"
  if (( ${#missing[@]} == 0 )); then
    ok "All $(grep -c . "$LIB/flatpaks") chosen apps are installed"
  elif systemctl is-enabled --quiet flatpak-firstboot 2>/dev/null; then
    info "First-boot app installs are still running (${#missing[@]} to go)" "tile-welcome --page"
  else
    warn "Chosen but not installed: ${missing[*]}" "tile-apps   (tick them again)"
  fi
else
  info "No Flathub apps chosen" "tile-apps"
fi

# ---------------------------------------------------------------- Snapshots -
section "SNAPSHOTS"
if [[ -f /etc/snapper/configs/root ]]; then
  n=$(snapper --csvout -c root list --columns number 2>/dev/null | tail -n +2 | grep -cv '^0$')
  if (( n > 0 )); then ok "$n snapshot(s) of / (made before and after pacman runs)"
  else warn "Snapshots are set up, but none exist yet" "sudo snapper -c root create -d manual"; fi
else
  info "Snapshots are off"
fi

# ---------------------------------------------------------------- Configs ---
section "CONFIGS"
mapfile -t tnew < <(find "${XDG_CONFIG_HOME:-$HOME/.config}" -name '*.tile-new' 2>/dev/null)
if (( ${#tnew[@]} == 0 )); then
  ok "No .tile-new files waiting"
else
  warn "${#tnew[@]} config(s) you edited have a newer Tile version waiting (.tile-new). Compare:"
  for f in "${tnew[@]}"; do f="${f%.tile-new}"; printf '           %sdiff -u %s{,.tile-new}%s\n' "$DIM" "${f/#$HOME/\~}" "$C0"; done
fi

# ---------------------------------------------------------------- Battery ---
for b in /sys/class/power_supply/BAT*; do
  [[ -d "$b" ]] || continue
  full=$(cat "$b/energy_full" 2>/dev/null || cat "$b/charge_full" 2>/dev/null)
  design=$(cat "$b/energy_full_design" 2>/dev/null || cat "$b/charge_full_design" 2>/dev/null)
  [[ -n "$full" && -n "$design" && "$design" -gt 0 ]] || continue
  [[ -n "${shown_bat:-}" ]] || { section "BATTERY"; shown_bat=1; }
  health=$(( full * 100 / design ))
  if (( health >= 70 )); then ok "${b##*/}: ${health}% of its original capacity"
  else info "${b##*/}: ${health}% of its original capacity (worn)"; fi
done

# ---------------------------------------------------------------- Summary ---
echo
if (( FAILS > 0 )); then
  printf '  %s%d problem(s), %d warning(s).%s\n\n' "$RD" "$FAILS" "$WARNS" "$C0"; exit 1
elif (( WARNS > 0 )); then
  printf '  %sNo problems, %d warning(s).%s\n\n' "$YL" "$WARNS" "$C0"
else
  printf '  %sNo problems found.%s\n\n' "$GR" "$C0"
fi
exit 0
EOF
  cat > "$ROOT/usr/local/bin/tile-kernel" <<'EOF'
#!/bin/bash
# tile-kernel — which kernel Tile boots: Arch's own (linux) or CachyOS's
# (linux-cachyos). With CachyOS, Arch's kernel stays installed and keeps its
# own boot entry as a backup.
#
#   tile-kernel               show the installed kernels and the boot default
#   tile-kernel cachyos       add CachyOS's repository and kernel, boot it by default
#   tile-kernel arch          remove the CachyOS kernel and repository again
#   tile-kernel --sync        rewrite the boot entries (run by a pacman hook)
#   tile-kernel --check       one-line health status (used by tile-doctor)
#   -y, --yes                 don't ask for confirmation
#
# Trust: CachyOS packages are signed with CachyOS's key. The key's full
# fingerprint is pinned below, and a downloaded key that doesn't match it is
# never trusted. The [cachyos] repository is added *below* Arch's repositories,
# so every package Arch also ships keeps coming from Arch; only the kernel and
# its NVIDIA module come from CachyOS.
#
# NVIDIA: a kernel module only works with the nvidia-utils version it was
# built for. Arch and CachyOS release on separate schedules, so after a driver
# update CachyOS's module can lag behind for a while. "--sync" compares the
# versions after every pacman run that touches a kernel or the driver, and
# makes Arch's kernel the boot default until they match again.

CACHYOS_FPR="882DCFE48E2051D48E2562ABF3B607488DB35A47"
CACHYOS_SERVER='https://mirror.cachyos.org/repo/$arch/$repo'
KEYSERVERS=(hkps://keyserver.ubuntu.com hkps://keys.openpgp.org)
GNUPG=/etc/pacman.d/gnupg
ENV=/etc/tile/machine.env
PACCONF=/etc/pacman.conf
BOOT=/boot
ENTRIES="$BOOT/loader/entries"
LOADER="$BOOT/loader/loader.conf"
BEGIN="# >>> tile: cachyos"
END="# <<< tile: cachyos"

C0=$'\e[0m'; DIM=$'\e[2m'; CY=$'\e[1;36m'; GR=$'\e[1;32m'; YL=$'\e[1;33m'; RD=$'\e[1;31m'; WH=$'\e[1;37m'
[[ -t 1 ]] || { C0=""; DIM=""; CY=""; GR=""; YL=""; RD=""; WH=""; }
ok()   { printf '  %s[%s  OK  %s]%s %s\n' "$DIM" "$GR" "$DIM" "$C0" "$1"; }
note() { printf '  %s[%s INFO %s]%s %s\n' "$DIM" "$CY" "$DIM" "$C0" "$1"; }
warn() { printf '  %s[%s WARN %s]%s %s\n' "$DIM" "$YL" "$DIM" "$C0" "$1"; }
die()  { printf '  %s[%s FAIL %s]%s %s\n' "$DIM" "$RD" "$DIM" "$C0" "$1"; exit 1; }

as_root() { if (( EUID != 0 )); then exec sudo "$0" "$@"; fi; }

pref() { local k; k=$(grep -m1 -oP '^KERNEL=\K\w+' "$ENV" 2>/dev/null); echo "${k:-arch}"; }
set_pref() {
  [[ -f "$ENV" ]] || return 0
  sed -i '/^KERNEL=/d' "$ENV"
  echo "KERNEL=$1" >> "$ENV"
}
installed() { pacman -Q "$1" >/dev/null 2>&1; }
pkgver() { pacman -Q "$1" 2>/dev/null | awk '{ print $2 }'; }

# ---------------------------------------------------------------- repository --
repo_present() { grep -qxF "$BEGIN" "$PACCONF" 2>/dev/null; }
repo_remove() {
  repo_present || return 0
  awk -v b="$BEGIN" -v e="$END" '$0 == b { skip = 1; next } $0 == e { skip = 0; next } !skip' \
    "$PACCONF" > "$PACCONF.tile-tmp" && mv -f "$PACCONF.tile-tmp" "$PACCONF"
}
repo_write() {   # repo_write <"Server = ..." | "Include = ...">
  repo_remove
  printf '%s\n# Added by tile-kernel for the CachyOS kernel. Keep it below the Arch\n# repositories, so packages Arch also ships keep coming from Arch.\n[cachyos]\n%s\n%s\n' \
    "$BEGIN" "$1" "$END" >> "$PACCONF"
}

key_fpr() {   # prints the fingerprint of the key in pacman's keyring, if any
  gpg --homedir "$GNUPG" --batch --with-colons --fingerprint "$CACHYOS_FPR" 2>/dev/null |
    awk -F: '$1 == "fpr" { print $10; exit }'
}
key_trust() {
  local ks i
  if [[ "$(key_fpr)" != "$CACHYOS_FPR" ]]; then
    for ks in "${KEYSERVERS[@]}"; do
      for i in 1 2; do
        pacman-key --keyserver "$ks" --recv-keys "$CACHYOS_FPR" >/dev/null 2>&1 && break 2
        sleep $(( i * 3 ))
      done
    done
  fi
  [[ "$(key_fpr)" == "$CACHYOS_FPR" ]] || return 1
  pacman-key --lsign-key "$CACHYOS_FPR" >/dev/null 2>&1
}
gpg_stop() { gpgconf --homedir "$GNUPG" --kill all >/dev/null 2>&1; return 0; }

# ---------------------------------------------------------------- boot entries --
kver_of() {   # kver_of <pkgbase>: the module directory (kernel release) of a kernel package
  local d
  for d in /usr/lib/modules/*/; do
    if [[ "$(cat "$d/pkgbase" 2>/dev/null)" == "$1" ]]; then basename "$d"; return 0; fi
  done
  return 1
}

PROBLEM=""
kernel_ok() {   # kernel_ok <pkgbase>: bootable, and (with NVIDIA) the module matches nvidia-utils
  local kver want have
  PROBLEM=""
  kver=$(kver_of "$1") || { PROBLEM="its modules are missing"; return 1; }
  if [[ -r "$BOOT" && -x "$BOOT" ]]; then
    [[ -f "$BOOT/vmlinuz-$1" && -f "$BOOT/initramfs-$1.img" ]] || { PROBLEM="its kernel or initramfs is missing from $BOOT"; return 1; }
  else
    # /boot is often readable by root only (normal users run --check through
    # tile-doctor): check the kernel image the package installs instead.
    [[ -f "/usr/lib/modules/$kver/vmlinuz" ]] || { PROBLEM="its kernel image is missing"; return 1; }
  fi
  if installed nvidia-utils; then
    want=$(pkgver nvidia-utils); want="${want#*:}"; want="${want%-*}"
    have=$(modinfo -k "$kver" -F version nvidia 2>/dev/null)
    if [[ "$have" != "$want" ]]; then
      PROBLEM="its NVIDIA module (${have:-missing}) doesn't match nvidia-utils ($want) yet"
      return 1
    fi
  fi
  return 0
}

write_entry() {   # write_entry <file> <title> <kernel image> <initramfs> <options>
  local tmp="$ENTRIES/.$1.tmp"
  printf 'title   %s\nlinux   /%s\ninitrd  /%s\noptions %s\n' "$2" "$3" "$4" "$5" > "$tmp"
  if cmp -s "$tmp" "$ENTRIES/$1"; then rm -f "$tmp"; else mv -f "$tmp" "$ENTRIES/$1"; fi
}

sync_boot() {
  local opts want="arch.conf" cur
  if [[ ! -f "$ENTRIES/arch.conf" ]]; then
    note "No $ENTRIES/arch.conf: the boot entries on this machine aren't Tile's, so they're left alone."
    return 0
  fi
  opts=$(grep -m1 '^options' "$ENTRIES/arch.conf" | sed -E 's/^options[[:space:]]+//')

  if [[ -f "$BOOT/vmlinuz-linux-cachyos" ]]; then
    write_entry cachyos.conf "Arch Linux (CachyOS kernel)" vmlinuz-linux-cachyos initramfs-linux-cachyos.img "$opts"
    if [[ -f "$BOOT/initramfs-linux-cachyos-fallback.img" ]]; then
      write_entry cachyos-fallback.conf "Arch Linux (CachyOS kernel, fallback)" vmlinuz-linux-cachyos initramfs-linux-cachyos-fallback.img "$opts"
    else
      rm -f "$ENTRIES/cachyos-fallback.conf"
    fi
  else
    rm -f "$ENTRIES/cachyos.conf" "$ENTRIES/cachyos-fallback.conf"
  fi

  if [[ "$(pref)" == cachyos && -f "$ENTRIES/cachyos.conf" ]]; then
    if kernel_ok linux-cachyos; then
      want="cachyos.conf"
    else
      warn "The CachyOS kernel can't boot safely right now: $PROBLEM."
      warn "Arch's kernel boots by default until that's fixed (usually within a day)."
    fi
  fi

  # Only manage the default when it's one of Tile's own entries
  cur=$(grep -m1 -oP '^default\s+\K\S+' "$LOADER" 2>/dev/null)
  case "$cur" in
    ""|arch.conf|cachyos.conf)
      if [[ "$cur" != "$want" ]]; then
        if grep -q '^default' "$LOADER" 2>/dev/null; then sed -i -E "s/^default\s+.*/default $want/" "$LOADER"
        else echo "default $want" >> "$LOADER"; fi
        note "Boot default: $want"
      fi
      ;;
  esac
  return 0
}

# ---------------------------------------------------------------- commands --
confirm() {   # confirm <question>  (yes when -y was given or there's no terminal)
  [[ "$YES" == yes || ! -t 0 ]] && return 0
  local r; read -rp "  $1 [Y/n]: " r
  [[ "${r,,}" != n* ]]
}

enable_cachyos() {
  local pkgs=(cachyos-keyring cachyos-mirrorlist linux-cachyos) i
  if installed linux-cachyos && repo_present; then
    set_pref cachyos; sync_boot; ok "The CachyOS kernel is already installed."; return 0
  fi
  [[ "$(uname -m)" == x86_64 ]] || die "The CachyOS kernel needs an x86_64 machine."
  if installed nvidia-open; then pkgs+=(linux-cachyos-nvidia-open); fi
  echo
  note "This adds CachyOS's package repository (below Arch's) and installs:"
  note "  ${pkgs[*]}"
  note "The whole system is updated at the same time (pacman -Syu)."
  confirm "Continue?" || { note "Nothing was changed."; return 0; }

  note "Fetching CachyOS's signing key ($CACHYOS_FPR)"
  if ! key_trust; then
    gpg_stop; set_pref arch
    die "Couldn't get CachyOS's signing key, or it didn't match the pinned fingerprint. Nothing was changed."
  fi
  ok "Key verified against the pinned fingerprint"
  repo_write "Server = $CACHYOS_SERVER"   # one server until cachyos-mirrorlist is installed
  set_pref cachyos
  for i in 1 2 3; do
    pacman -Syu --needed --noconfirm "${pkgs[@]}" && break
    if (( i == 3 )); then
      repo_remove; set_pref arch; sync_boot
      pacman-key --delete "$CACHYOS_FPR" >/dev/null 2>&1; gpg_stop
      die "Installing the CachyOS kernel failed. The repository was removed again; Arch's kernel is unchanged."
    fi
    warn "Attempt $i of 3 failed, retrying in $(( i * 5 )) s"; sleep $(( i * 5 ))
  done
  repo_write "Include = /etc/pacman.d/cachyos-mirrorlist"
  gpg_stop
  sync_boot
  ok "CachyOS kernel installed. It boots by default from the next reboot; Arch's kernel stays in the boot menu."
}

disable_cachyos() {
  local pkgs=()
  installed linux || die "Arch's kernel (linux) isn't installed, so the CachyOS kernel can't be removed safely."
  mapfile -t pkgs < <(pacman -Qq linux-cachyos linux-cachyos-headers linux-cachyos-nvidia-open \
                        cachyos-keyring cachyos-mirrorlist 2>/dev/null)
  if (( ${#pkgs[@]} == 0 )) && ! repo_present; then
    set_pref arch; sync_boot; ok "The CachyOS kernel isn't installed."; return 0
  fi
  echo
  note "This removes: ${pkgs[*]:-nothing} and the [cachyos] repository."
  confirm "Continue?" || { note "Nothing was changed."; return 0; }
  set_pref arch
  if (( ${#pkgs[@]} > 0 )); then pacman -Rns --noconfirm "${pkgs[@]}" || die "Removing the packages failed."; fi
  repo_remove
  pacman-key --delete "$CACHYOS_FPR" >/dev/null 2>&1
  gpg_stop
  sync_boot
  ok "CachyOS kernel removed. Arch's kernel boots by default."
}

status() {
  local p label running
  running=$(uname -r)
  echo
  printf '  %sKERNELS%s\n' "$WH" "$C0"
  for p in linux linux-cachyos; do
    if [[ "$p" == linux ]]; then label="Arch   "; else label="CachyOS"; fi
    if installed "$p"; then
      printf '  %s  %-14s %-22s' "$label" "$p" "$(pkgver "$p")"
      [[ "$(kver_of "$p")" == "$running" ]] && printf '  %srunning%s' "$GR" "$C0"
      echo
    else
      printf '  %s  %-14s %snot installed%s\n' "$label" "$p" "$DIM" "$C0"
    fi
  done
  echo
  printf '  Preferred    : %s\n' "$(pref)"
  printf '  Boot default : %s\n' "$(grep -m1 -oP '^default\s+\K\S+' "$LOADER" 2>/dev/null || echo "only visible to root: sudo tile-kernel")"
  printf '  Repository   : %s\n' "$(repo_present && echo "[cachyos] added" || echo "not added")"
  echo
  printf '  %sChange it: tile-kernel cachyos | tile-kernel arch%s\n\n' "$DIM" "$C0"
}

check() {   # prints: ok <text> | warn <text> | off
  if [[ "$(pref)" != cachyos ]]; then
    if installed linux-cachyos; then echo "warn The CachyOS kernel is installed, but Tile's profile says Arch"; else echo "off"; fi
    return 0
  fi
  installed linux-cachyos || { echo "warn CachyOS kernel chosen but not installed"; return 0; }
  if kernel_ok linux-cachyos; then echo "ok CachyOS kernel $(pkgver linux-cachyos), Arch's kernel as backup"
  else echo "warn CachyOS kernel can't boot safely: $PROBLEM (Arch's kernel boots meanwhile)"; fi
}

YES="no"; cmd=""
for a in "$@"; do
  case "$a" in
    -y|--yes) YES="yes" ;;
    -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) cmd="$a" ;;
  esac
done
case "$cmd" in
  "")        status ;;
  --check)   check ;;
  --sync)    as_root "$@"; sync_boot ;;
  cachyos)   as_root "$@"; enable_cachyos ;;
  arch)      as_root "$@"; disable_cachyos ;;
  *)         echo "usage: tile-kernel [cachyos | arch | --sync | --check] [-y]"; exit 1 ;;
esac
EOF

  # Keeps the boot entries and the boot default right after kernel or NVIDIA
  # driver updates. Runs after mkinitcpio's hook (90-), so the images exist.
  mkdir -p "$ROOT/etc/pacman.d/hooks"
  cat > "$ROOT/etc/pacman.d/hooks/95-tile-kernel.hook" <<'EOF'
# Written by Tile: keeps the boot entries in step with the installed kernels.
[Trigger]
Type = Package
Operation = Install
Operation = Upgrade
Operation = Remove
Target = linux
Target = linux-cachyos
Target = nvidia-utils
Target = nvidia-open
Target = linux-cachyos-nvidia-open

[Action]
Description = Checking Tile's boot entries...
When = PostTransaction
Exec = /usr/local/bin/tile-kernel --sync
EOF

  # App names for the welcome window (id|name)
  printf '%s\n' "${APP_TABLE[@]}" | cut -d'|' -f1,2 > "$ROOT/usr/local/share/tile/apps.list"
  cat > "$ROOT/usr/local/bin/tile-hardware" <<'EOF'
#!/bin/bash
# tile-hardware (also: tilefetch) — the machine at a glance, in the colours of
# the active Tile theme. Reads only; needs no root.
#   tile-hardware            logo + specs
#   tile-hardware --no-logo  specs only
SHARE=/usr/local/share/tile
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
SHOW_LOGO="yes"
# Numbers are read and printed with a decimal point (hyprctl prints 164.95600),
# whatever the format locale is (sv_SE uses a decimal comma).
export LC_NUMERIC=C
case "${1:-}" in
  --no-logo) SHOW_LOGO="no" ;;
  -h|--help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
esac

# ---------------------------------------------------------------- colours --
theme=$(cat "$CFG/tile/theme" 2>/dev/null)
if [[ -f "$SHARE/themes/$theme.theme" ]]; then
  # shellcheck source=/dev/null
  source "$SHARE/themes/$theme.theme"
fi
: "${ACCENT:=7aa2f7}" "${ACCENT2:=bb9af7}" "${CYAN:=7dcfff}" "${GREEN:=9ece6a}"
: "${YELLOW:=e0af68}" "${RED:=f7768e}" "${MUTED:=565f89}" "${FG:=c0caf5}" "${LABEL:=Tile}"
rgb() { printf '\e[38;2;%d;%d;%dm' "0x${1:0:2}" "0x${1:2:2}" "0x${1:4:2}"; }
if [[ -t 1 ]]; then
  C0=$'\e[0m'; B=$'\e[1m'
  A1=$(rgb "$ACCENT"); A2=$(rgb "$ACCENT2"); A3=$(rgb "$CYAN"); MU=$(rgb "$MUTED")
  OKC=$(rgb "$GREEN"); WC=$(rgb "$YELLOW"); BC=$(rgb "$RED")
else
  C0=""; B=""; A1=""; A2=""; A3=""; MU=""; OKC=""; WC=""; BC=""
fi

# ---------------------------------------------------------------- helpers --
human() { numfmt --to=iec-i --suffix=B --format='%.1f' "$1" 2>/dev/null | sed 's/\([0-9]\)\([KMGT]\)/\1 \2/'; }
bar() {   # bar <percent> -> 12-cell meter, colour by level
  local p=$1 n=$(( $1 * 12 / 100 )) c="$OKC" s=""
  (( p >= 70 )) && c="$WC"; (( p >= 90 )) && c="$BC"
  s="$c$(printf '%*s' "$n" '' | tr ' ' '#' | sed 's/#/■/g')$MU$(printf '%*s' $(( 12 - n )) '' | tr ' ' '#' | sed 's/#/■/g')$C0"
  printf '%s' "$s"
}
INFO=()
row()   { [[ -n "$2" ]] && INFO+=("$(printf '%s%-10s%s %s' "$A1$B" "$1" "$C0" "$2")"); }
blank() { INFO+=(""); }

# ---------------------------------------------------------------- system --
os=$( . /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-Linux}" )   # subshell: os-release sets LOGO, NAME, ...
tile_ver=$(cat "$SHARE/version" 2>/dev/null)
host=$(uname -n)
INFO+=("$A1$B$USER$C0$MU@$C0$A2$B$host$C0")
INFO+=("$MU$(printf '%*s' $(( ${#USER} + ${#host} + 1 )) '' | tr ' ' '-' | sed 's/-/─/g')$C0")

row "OS" "$os $(uname -m)${tile_ver:+ $MU·$C0 Tile $tile_ver}"

vendor=$(cat /sys/devices/virtual/dmi/id/sys_vendor 2>/dev/null)
product=$(cat /sys/devices/virtual/dmi/id/product_name 2>/dev/null)
pver=$(cat /sys/devices/virtual/dmi/id/product_version 2>/dev/null)
if [[ -z "$product" || "$product" =~ (To be filled|System Product Name|Default string) ]]; then
  vendor=$(cat /sys/devices/virtual/dmi/id/board_vendor 2>/dev/null)
  product=$(cat /sys/devices/virtual/dmi/id/board_name 2>/dev/null)
fi
[[ "$vendor" == LENOVO && -n "$pver" ]] && product="$pver"   # Lenovo keeps the model name here
row "Host" "$(echo "$vendor $product" | sed -E 's/ +/ /g; s/^ //')"

kver=$(uname -r)
kname=""
for d in /usr/lib/modules/"$kver"; do
  case "$(cat "$d/pkgbase" 2>/dev/null)" in
    linux-cachyos*) kname=" ${MU}(CachyOS)${C0}" ;;
    linux)          kname=" ${MU}(Arch)${C0}" ;;
  esac
done
row "Kernel" "$kver$kname"

up=$(cut -d. -f1 /proc/uptime); d=$(( up / 86400 )); h=$(( up % 86400 / 3600 )); m=$(( up % 3600 / 60 ))
ut=""; (( d > 0 )) && ut+="$d d "; (( h > 0 )) && ut+="$h h "; ut+="$m min"
row "Uptime" "$ut"

np=$(pacman -Qq 2>/dev/null | wc -l)
nf=$(flatpak list --app --columns=application 2>/dev/null | grep -c .)
row "Packages" "$np ${MU}pacman${C0}$( (( nf > 0 )) && printf ' %s·%s %s %sflatpak%s' "$MU" "$C0" "$nf" "$MU" "$C0")"

hv=$(hyprctl version 2>/dev/null | grep -m1 -oP 'Hyprland \K[0-9][0-9.]*' || true)
row "Desktop" "Hyprland${hv:+ $hv} ${MU}·${C0} $LABEL"

case "${TERM:-}" in
  xterm-kitty) term="kitty" ;;
  foot*)       term="foot" ;;
  *)           term="${TERM_PROGRAM:-${TERM:-?}}" ;;
esac
row "Terminal" "$term ${MU}·${C0} ${SHELL##*/}"

blank
# ---------------------------------------------------------------- hardware --
cpu=$(grep -m1 '^model name' /proc/cpuinfo | cut -d: -f2- |
      sed -E 's/\((R|TM|tm)\)//g; s/ CPU//; s/ [0-9]+-Core Processor//; s/ with Radeon.*//; s/ Processor//; s/@.*//; s/ +/ /g; s/^ //; s/ $//')
mhz=$(cat /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq 2>/dev/null)
ghz=""; [[ -n "$mhz" ]] && ghz=$(awk -v k="$mhz" 'BEGIN { printf "%.1f GHz", k / 1000000 }')
row "CPU" "$cpu ${MU}(${C0}$(nproc)${MU})${C0}${ghz:+ ${MU}@${C0} $ghz}"

if command -v lspci >/dev/null; then
  while IFS= read -r g; do
    name=$(sed -E 's/.*\[([^]]+)\][^[]*$/\1/' <<< "$g")
    case "$g" in
      *NVIDIA*)                gv="NVIDIA" ;;
      *AMD*|*ATI*|*Radeon*)    gv="AMD" ;;
      *Intel*)                 gv="Intel" ;;
      *VMware*)                gv="VMware" ;;
      *)                       gv="" ;;
    esac
    [[ "$name" == "$g" ]] && name=$(sed -E 's/^[^:]+:[^:]+: //' <<< "$g")
    [[ -n "$gv" && "$name" != "$gv"* ]] && name="$gv $name"
    row "GPU" "$name"
  done < <(lspci 2>/dev/null | grep -E 'VGA|3D controller|Display controller' | sed 's/ (rev [0-9a-f]*)//')
fi

mt=$(awk '/^MemTotal/ { print $2 * 1024 }' /proc/meminfo)
ma=$(awk '/^MemAvailable/ { print $2 * 1024 }' /proc/meminfo)
mu=$(( mt - ma )); mp=$(( mu * 100 / mt ))
row "Memory" "$(bar "$mp") $(human "$mu") ${MU}/${C0} $(human "$mt") ${MU}(${mp}%)${C0}"

read -r dsize dused < <(df -B1 --output=size,used / 2>/dev/null | tail -n 1)
if [[ -n "$dsize" ]]; then
  dp=$(( dused * 100 / dsize ))
  src=$(findmnt -no SOURCE / | sed 's/\[.*//')
  fs=$(findmnt -no FSTYPE /)
  enc=""; [[ "$(lsblk -no TYPE "$src" 2>/dev/null | head -n 1)" == crypt ]] && enc=" ${MU}·${C0} LUKS2"
  row "Disk" "$(bar "$dp") $(human "$dused") ${MU}/${C0} $(human "$dsize") ${MU}(${dp}%)${C0} ${MU}·${C0} $fs$enc"
fi

if command -v hyprctl >/dev/null; then
  while read -r out mode; do
    res="${mode%@*}"; hz=$(printf '%.0f' "${mode#*@}" 2>/dev/null)
    row "Display" "$res ${MU}@${C0} ${hz} Hz ${MU}($out)${C0}"
  done < <(hyprctl monitors 2>/dev/null | awk '/^Monitor/ { o = $2 } /^\t[0-9]+x[0-9]+@/ { print o, $1 }')
fi

for b in /sys/class/power_supply/BAT*; do
  [[ -d "$b" ]] || continue
  cap=$(cat "$b/capacity" 2>/dev/null); st=$(cat "$b/status" 2>/dev/null)
  bc="$OKC"; (( cap <= 20 )) && bc="$BC"
  row "Battery" "$bc${cap}%$C0 ${MU}·${C0} ${st,,}"
done

blank
# ---------------------------------------------------------------- tile --
dns="off"; dconf=/etc/systemd/resolved.conf.d/tile-dns.conf
if [[ -f "$dconf" ]]; then
  case "$(sed -n 's/^# tile-dns: //p' "$dconf")" in
    cloudflare) dns="Cloudflare" ;; adguard) dns="AdGuard DNS" ;; quad9) dns="Quad9" ;; *) dns="on" ;;
  esac
  dns+=" ${MU}(DNS over TLS)${C0}"
fi
row "DNS" "$dns"
sec=()
[[ -n "${enc:-}" ]] && sec+=("encrypted disk")
systemctl is-active --quiet ufw 2>/dev/null && sec+=("firewall")
[[ -s "$SHARE/minisign.pub" ]] && sec+=("signed updates")
[[ -f /etc/snapper/configs/root ]] && sec+=("snapshots")
row "Security" "$(IFS='|'; echo "${sec[*]}" | sed "s/|/ ${MU}·${C0} /g")"

blank
sw=""
for c in "$ACCENT" "$ACCENT2" "$CYAN" "$GREEN" "$YELLOW" "$RED" "$FG" "$MUTED"; do
  [[ -n "$C0" ]] && sw+="$(rgb "$c")███$C0 "
done
[[ -n "$sw" ]] && INFO+=("$sw")

# ---------------------------------------------------------------- output --
# The logo is Tile's layout: one tall window and two stacked ones.
L1="$A1"; L2="$A2"; L3="$A3"
ART=(
  "${L1}▄██████▄${C0}  ${L2}▄██████▄${C0}"
  "${L1}████████${C0}  ${L2}████████${C0}"
  "${L1}████████${C0}  ${L2}████████${C0}"
  "${L1}████████${C0}  ${L2}▀██████▀${C0}"
  "${L1}████████${C0}          "
  "${L1}████████${C0}  ${L3}▄██████▄${C0}"
  "${L1}████████${C0}  ${L3}████████${C0}"
  "${L1}████████${C0}  ${L3}████████${C0}"
  "${L1}▀██████▀${C0}  ${L3}▀██████▀${C0}"
  ""
  "${MU}    t  i  l  e${C0}    "
)
echo
if [[ "$SHOW_LOGO" == yes ]]; then
  n=$(( ${#ART[@]} > ${#INFO[@]} ? ${#ART[@]} : ${#INFO[@]} ))
  for (( i = 0; i < n; i++ )); do
    if (( i < ${#ART[@]} )) && [[ -n "${ART[$i]}" ]]; then printf '   %s' "${ART[$i]}"; else printf '   %18s' ""; fi
    printf '     %s\n' "${INFO[$i]:-}"
  done
else
  printf '   %s\n' "${INFO[@]}"
fi
echo
EOF
  printf '#!/bin/bash\nexec tile-hardware "$@"\n' > "$ROOT/usr/local/bin/tilefetch"
  cat > "$ROOT/usr/local/bin/tile-scaling" <<'EOF'
#!/bin/bash
# tile-scaling — display scaling per screen (makes text and windows bigger).
#   tile-scaling                 pick a screen and a scale from a menu
#   tile-scaling 1.25            set the scale of the only (or first) screen
#   tile-scaling eDP-1 1.25      set the scale of one screen
#   tile-scaling reset           every screen back to scale 1
#   tile-scaling --status        screens, current scale and the suggestion
# The choice is saved in ~/.config/tile/scaling (a file Tile never replaces)
# and applied by Hyprland on every start and config reload ("tile-scaling init"),
# so hyprland.lua itself stays untouched.
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE="$CFG/tile/scaling"
export LC_NUMERIC=C

C0=$'\e[0m'; DIM=$'\e[2m'; CY=$'\e[1;36m'; GR=$'\e[1;32m'; YL=$'\e[1;33m'; WH=$'\e[1;37m'; MG=$'\e[1;35m'
[[ -t 1 ]] || { C0=""; DIM=""; CY=""; GR=""; YL=""; WH=""; MG=""; }

# Scales Hyprland handles cleanly: the scaled size must come out in whole pixels.
CANDIDATES=(1 1.25 1.333333 1.5 1.6 1.666667 1.75 2)

declare -a NAMES=() W=() H=() MMW=() CUR=()
read_monitors() {
  local line name="" w h mw cur
  while IFS= read -r line; do
    if [[ "$line" =~ ^Monitor\ ([^ ]+) ]]; then name="${BASH_REMATCH[1]}"; w=""; h=""; mw=0; cur=1
    elif [[ "$line" =~ ^[[:space:]]+([0-9]+)x([0-9]+)@ && -z "$w" ]]; then w="${BASH_REMATCH[1]}"; h="${BASH_REMATCH[2]}"
    elif [[ "$line" =~ physical\ size\ \(mm\):\ ([0-9]+)x ]]; then mw="${BASH_REMATCH[1]}"
    elif [[ "$line" =~ ^[[:space:]]+scale:\ ([0-9.]+) ]]; then
      cur="${BASH_REMATCH[1]}"
      NAMES+=("$name"); W+=("$w"); H+=("$h"); MMW+=("$mw"); CUR+=("$cur")
    fi
  done < <(hyprctl monitors 2>/dev/null)
}

valid() {   # valid <w> <h> <scale>: whole-pixel result?
  awk -v w="$1" -v h="$2" -v s="$3" 'BEGIN {
    a = w / s; b = h / s
    exit !((a - int(a + 0.5)) ^ 2 < 0.0004 && (b - int(b + 0.5)) ^ 2 < 0.0004) }'
}
scales_for() { local s; for s in "${CANDIDATES[@]}"; do valid "$1" "$2" "$s" && echo "$s"; done; }

suggest() {   # suggest <w> <h> <width mm>: scale for about 140 pixels per inch
  local w="$1" h="$2" mm="$3" target best="1" s
  if (( mm < 100 )); then echo 1; return; fi   # unknown size (VMs, projectors)
  target=$(awk -v w="$w" -v mm="$mm" 'BEGIN { p = w / (mm / 25.4); t = p / 140; print (t < 1 ? 1 : t) }')
  best=$(for s in $(scales_for "$w" "$h"); do awk -v s="$s" -v t="$target" 'BEGIN { d = s - t; print (d < 0 ? -d : d), s }'; done | sort -n | head -n 1 | cut -d' ' -f2)
  echo "${best:-1}"
}
ppi() { awk -v w="$1" -v mm="$2" 'BEGIN { if (mm < 100) print "?"; else printf "%.0f", w / (mm / 25.4) }'; }
pct() { awk -v s="$1" 'BEGIN { printf "%.0f%%", s * 100 }'; }
logical() { awk -v w="$1" -v h="$2" -v s="$3" 'BEGIN { printf "%dx%d", w / s + 0.5, h / s + 0.5 }'; }

saved() { awk -v n="$1" '$1 == n { print $2 }' "$STATE" 2>/dev/null; }
save() {    # save <name> <scale>
  mkdir -p "$(dirname "$STATE")"
  { grep -v "^$1 " "$STATE" 2>/dev/null; [[ "$2" != 1 ]] && echo "$1 $2"; } > "$STATE.tmp"
  mv -f "$STATE.tmp" "$STATE"
}
apply() {   # apply <name> <scale>
  hyprctl eval "hl.monitor({ output = '$1', mode = 'highrr', position = 'auto', scale = '$2' })" >/dev/null 2>&1
}

init() {    # re-apply saved scales (Hyprland start and config reload)
  local name scale
  [[ -s "$STATE" ]] || return 0
  while read -r name scale; do
    [[ -n "$name" && -n "$scale" ]] && apply "$name" "$scale"
  done < "$STATE"
}

set_scale() {   # set_scale <name> <scale>
  local name="$1" scale="$2" i found=""
  for i in "${!NAMES[@]}"; do [[ "${NAMES[$i]}" == "$name" ]] && found="$i"; done
  [[ -n "$found" ]] || { echo "No screen called \"$name\". Screens: ${NAMES[*]}"; exit 1; }
  if ! valid "${W[$found]}" "${H[$found]}" "$scale"; then
    echo "Scale $scale doesn't fit ${W[$found]}x${H[$found]} in whole pixels. Options: $(scales_for "${W[$found]}" "${H[$found]}" | tr '\n' ' ')"
    exit 1
  fi
  apply "$name" "$scale"; save "$name" "$scale"
  printf '  %s%s%s at scale %s%s%s (%s, looks like %s)\n' "$WH" "$name" "$C0" "$CY" "$scale" "$C0" "$(pct "$scale")" "$(logical "${W[$found]}" "${H[$found]}" "$scale")"
  if [[ "$scale" != 1 ]]; then
    printf '  %sTip: if Steam or another XWayland app looks blurry, set its own UI scaling instead.%s\n' "$DIM" "$C0"
  fi
}

status() {
  local i
  echo
  printf '  %sSCREENS%s\n' "$MG" "$C0"
  for i in "${!NAMES[@]}"; do
    printf '  %s%-10s%s %4sx%-5s %4s ppi   scale %s%-9s%s suggested %s\n' "$WH" "${NAMES[$i]}" "$C0" \
      "${W[$i]}" "${H[$i]}" "$(ppi "${W[$i]}" "${MMW[$i]}")" "$CY" "${CUR[$i]}" "$C0" \
      "$(suggest "${W[$i]}" "${H[$i]}" "${MMW[$i]}")"
  done
  echo
}

menu() {
  local i m=0 choice opts=() s sug cur n=1 line
  if (( ${#NAMES[@]} > 1 )); then
    status
    read -rp "  Which screen? [1-${#NAMES[@]}, Enter = 1]: " choice
    choice="${choice:-1}"
    [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#NAMES[@]} )) || { echo "  Nothing changed."; exit 0; }
    m=$(( choice - 1 ))
  fi
  sug=$(suggest "${W[$m]}" "${H[$m]}" "${MMW[$m]}")
  cur=$(saved "${NAMES[$m]}"); cur="${cur:-1}"
  echo
  printf '  %s%s%s  %sx%s, %s ppi\n\n' "$WH" "${NAMES[$m]}" "$C0" "${W[$m]}" "${H[$m]}" "$(ppi "${W[$m]}" "${MMW[$m]}")"
  mapfile -t opts < <(scales_for "${W[$m]}" "${H[$m]}")
  for s in "${opts[@]}"; do
    line=$(printf '%-9s %5s   looks like %s' "$s" "$(pct "$s")" "$(logical "${W[$m]}" "${H[$m]}" "$s")")
    printf '  %s[%d]%s %s' "$MG" "$n" "$C0" "$line"
    [[ "$s" == "$cur" ]] && printf '  %s<- current%s' "$GR" "$C0"
    [[ "$s" == "$sug" && "$s" != "$cur" ]] && printf '  %s<- suggested%s' "$YL" "$C0"
    echo
    n=$(( n + 1 ))
  done
  echo
  read -rp "  Scale [1-${#opts[@]}, Enter = keep]: " choice
  [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#opts[@]} )) || { echo "  Nothing changed."; exit 0; }
  set_scale "${NAMES[$m]}" "${opts[choice-1]}"
}

case "${1:-}" in
  init) init; exit 0 ;;
  -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
esac
command -v hyprctl >/dev/null && hyprctl monitors >/dev/null 2>&1 || { echo "tile-scaling needs a running Hyprland session."; exit 1; }
read_monitors
(( ${#NAMES[@]} > 0 )) || { echo "No screens found."; exit 1; }
case "${1:-}" in
  "")        menu ;;
  --status)  status ;;
  reset)     for n in "${NAMES[@]}"; do apply "$n" 1; done; rm -f "$STATE"; echo "  Every screen is back to scale 1." ;;
  *)
    if [[ $# -ge 2 ]]; then set_scale "$1" "$2"
    else set_scale "${NAMES[0]}" "$1"; fi
    ;;
esac
EOF
  chmod 755 "$ROOT/usr/local/bin/tilefetch"
  chmod 755 $ROOT/usr/local/bin/tile-*

  cat > $ROOT/usr/local/share/tile/keybinds.txt <<'EOF'
SUPER (tap)          App launcher
SUPER + Space        App launcher
SUPER + Enter        Terminal (kitty)
SUPER + B            Browser (Firefox)
SUPER + E            Files (Nautilus)
SUPER + Q            Close window
SUPER + F            Fullscreen
SUPER + V            Float / unfloat window
SUPER + J            Flip split direction
SUPER + Arrows       Move focus
SUPER + Shift+Arrows Move window
SUPER + 1..0         Go to workspace 1-10
SUPER + Shift+1..0   Send window to workspace
SUPER + Scroll       Next / previous workspace
SUPER + Mouse drag   Move window (right button: resize)
SUPER + S            Scratchpad (hidden workspace)
SUPER + C            Clipboard history
SUPER + I            Control plane
SUPER + T            Theme selector menu
SUPER + Shift + T    Toggle Dark / Light for current theme
Ctrl + Shift + Esc   System monitor (Mission Center)
SUPER + L            Lock screen
SUPER + Escape       Power menu
Print                Screenshot of an area
Shift + Print        Screenshot of the whole screen
SUPER + Shift + S    Screenshot of an area
3-finger swipe       Switch workspace (touchpad)
SUPER + F1           This cheat sheet
EOF

  # ---- Hyprland (Lua config, Hyprland 0.57+) -------------------------------
  cat > "$S/hypr/hyprland.lua" <<'EOF'
-- ~/.config/hypr/hyprland.lua — Tile desktop

local terminal    = "kitty"
local fileManager = "nautilus"
local browser     = "firefox"
local menu        = "pkill fuzzel || fuzzel"
local mainMod     = "SUPER"

-- Border/shadow colours below are the Tokyo Night defaults. The chosen
-- theme is applied by `tile-theme init` (hyprctl eval) on start and after
-- every config reload.

hl.monitor({
    output   = "",
    mode     = "highrr",      -- the highest refresh rate each screen offers
    position = "auto",
    scale    = "1",
})

hl.env("XCURSOR_THEME", "Adwaita")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("XDG_DATA_DIRS", (os.getenv("HOME") or "") .. "/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:/usr/local/share:/usr/share")

hl.on("hyprland.start", function()
    hl.exec_cmd("tile-scaling init")
    hl.exec_cmd("tile-theme init")
    hl.exec_cmd("tile-latency init")
    hl.exec_cmd("waybar")
    hl.exec_cmd("mako")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    hl.exec_cmd("nm-applet --indicator")
    hl.exec_cmd("blueman-applet")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("tile-panel --daemon")
    hl.exec_cmd("tile-battery-limit restore")
    hl.exec_cmd("tile-welcome")
end)

hl.on("config.reloaded", function()
    hl.exec_cmd("tile-scaling init")
    hl.exec_cmd("tile-theme init")
    hl.exec_cmd("tile-latency init")
end)

hl.config({
    general = {
        gaps_in  = 3,
        gaps_out = 8,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(7aa2f7ee)", "rgba(bb9af7ee)" }, angle = 45 },
            inactive_border = "rgba(414868aa)",
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout = "dwindle",
    },

    decoration = {
        rounding       = 12,
        rounding_power = 2,
        active_opacity   = 1.0,
        inactive_opacity = 0.95,
        shadow = {
            enabled      = true,
            range        = 12,
            render_power = 3,
            color        = 0xee0b0c12,
        },
        blur = {
            enabled  = true,
            size     = 6,
            passes   = 2,
            vibrancy = 0.1696,
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    misc = {
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
    },

    input = {
        kb_layout = "@XKB_LAYOUT@",
        kb_variant = "@XKB_VARIANT@",
        numlock_by_default = true,
        follow_mouse = 1,
        sensitivity  = 0,
        touchpad = {
            natural_scroll = true,
        },
    },
})

hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })
hl.curve("easy",           { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })

hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  spring = "easy",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true,  speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

-- Apps
hl.bind("Super_L", hl.dsp.exec_cmd(menu), { release = true })
hl.bind(mainMod .. " + Space",     hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + Return",    hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + B",         hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + E",         hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + C",         hl.dsp.exec_cmd("tile-clipboard"))
hl.bind(mainMod .. " + I",         hl.dsp.exec_cmd("tile-panel control"))
hl.bind(mainMod .. " + T",         hl.dsp.exec_cmd("tile-theme menu"))
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("tile-theme toggle"))
hl.bind("CTRL + SHIFT + Escape",   hl.dsp.exec_cmd("tile-sysmon"))
hl.bind(mainMod .. " + F1",        hl.dsp.exec_cmd("tile-keybinds"))
hl.bind(mainMod .. " + L",         hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind(mainMod .. " + Escape",    hl.dsp.exec_cmd("tile-powermenu"))

-- Windows
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))

-- Focus / move
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mainMod .. " + " .. dir,           hl.dsp.focus({ direction = dir }))
    hl.bind(mainMod .. " + SHIFT + " .. dir,   hl.dsp.window.move({ direction = dir }))
end

-- Workspaces 1-10
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Scratchpad
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("tile-screenshot area"))

-- Mouse
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + mouse:272",  hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273",  hl.dsp.window.resize(), { mouse = true })

-- Screenshots
hl.bind("Print",         hl.dsp.exec_cmd("tile-screenshot area"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("tile-screenshot screen"))

-- Media & Hardware keys
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- Window rules
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Steam games (Proton) may tear for lower input lag. This only takes effect
-- while low latency mode is on (tile-latency), which allows tearing.
hl.window_rule({
    name      = "games-low-latency",
    match     = { class = "^(steam_app_.*)$" },
    immediate = true,
})

hl.window_rule({
    name  = "float-settings-tools",
    match = { class = "^(org.pulseaudio.pavucontrol|pavucontrol|blueman-manager|nm-connection-editor|tile-welcome|tile-float|se.stromen.tile.panel)$" },
    float = true,
})
EOF
  sed -i -e "s|@XKB_LAYOUT@|$XKB_LAYOUT|" -e "s|@XKB_VARIANT@|${XKB_VARIANT:-}|" "$S/hypr/hyprland.lua"

  # ---- Idle (hypridle) -------------------------------------------------------
  {
    cat <<'EOF'
general {
    lock_cmd = pidof hyprlock || hyprlock
    before_sleep_cmd = loginctl lock-session
    after_sleep_cmd = hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })'
}
EOF
    if [[ "$IS_LAPTOP" == "yes" ]]; then
      cat <<'EOF'

listener {
    timeout = 150
    on-timeout = brightnessctl -s set 10
    on-resume = brightnessctl -r
}
EOF
    fi
    cat <<'EOF'

listener {
    timeout = 300
    on-timeout = loginctl lock-session
}

listener {
    timeout = 330
    on-timeout = hyprctl dispatch 'hl.dsp.dpms({ action = "disable" })'
    on-resume = hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })'
}
EOF
    if [[ "$IS_LAPTOP" == "yes" ]]; then
      cat <<'EOF'

listener {
    timeout = 1800
    on-timeout = systemctl suspend
}
EOF
    fi
  } > "$S/hypr/hypridle.conf"

  # ---- Top bar (Waybar with live network traffic) ----------------------------
  local right='"custom/updates", "tray", "pulseaudio", "network", "custom/control"'
  [[ "$IS_LAPTOP" == "yes" ]] && right='"custom/updates", "tray", "power-profiles-daemon", "pulseaudio", "network", "battery", "custom/control"'
  cat > "$S/waybar/config.jsonc" <<EOF
{
    "layer": "top",
    "position": "top",
    "height": 34,
    "margin-top": 8,
    "margin-left": 8,
    "margin-right": 8,
    "spacing": 8,

    "modules-left": ["image#logo", "hyprland/workspaces"],
    "modules-center": ["clock"],
    "modules-right": [$right],

    "image#logo": {
        "exec": "echo \"\$HOME/.config/waybar/logo.svg\"",
        "size": 16,
        "on-click": "tile-panel menu",
        "on-click-right": "pkill fuzzel || fuzzel",
        "tooltip": false
    },
    "hyprland/workspaces": {
        "format": "{id}",
        "on-click": "activate",
        "persistent-workspaces": { "*": 5 }
    },
    "clock": {
        "format": "{:%H:%M}",
        "format-alt": "{:%A %d %B  %H:%M}",
        "tooltip-format": "<tt>{calendar}</tt>"
    },
    "pulseaudio": {
        "format": "{icon} {volume}%",
        "format-muted": "󰖁 muted",
        "format-icons": { "default": ["", "", ""] },
        "scroll-step": 5,
        "on-click": "pavucontrol",
        "on-click-right": "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
    },
    "network": {
        "interval": 2,
        "format-wifi": "  {essid}  ↓{bandwidthDownBytes} ↑{bandwidthUpBytes}",
        "format-ethernet": "󰈀 wired  ↓{bandwidthDownBytes} ↑{bandwidthUpBytes}",
        "format-disconnected": "󰖪 offline",
        "tooltip-format": "{ifname}  {ipaddr}\nDown: {bandwidthDownBits}  Up: {bandwidthUpBits}",
        "on-click": "nm-connection-editor"
    },
    "battery": {
        "states": { "warning": 25, "critical": 10 },
        "format": "{icon} {capacity}%",
        "format-charging": "󰂄 {capacity}%",
        "format-icons": ["󰁺", "󰁼", "󰁾", "󰂀", "󰁹"]
    },
    "power-profiles-daemon": {
        "format": "{icon}",
        "tooltip-format": "Power profile: {profile}",
        "format-icons": {
            "default": "󰗑",
            "performance": "󰓅",
            "balanced": "󰗑",
            "power-saver": "󰌪"
        }
    },
    "tray": { "spacing": 10, "icon-size": 16 },
    "custom/updates": {
        "exec": "tile-update-check --waybar",
        "return-type": "json",
        "interval": 3600,
        "signal": 8,
        "on-click": "kitty --class tile-update --hold tile-update",
        "on-click-right": "pkill -RTMIN+8 -x waybar"
    },
    "custom/theme": {
        "exec": "tile-theme icon",
        "interval": 2,
        "on-click": "tile-theme menu",
        "on-click-right": "tile-theme toggle",
        "tooltip": true,
        "tooltip-format": "Left-click: Theme menu (SUPER+T)\nRight-click: Dark/Light (SUPER+Shift+T)"
    },
    "custom/power": {
        "format": "",
        "on-click": "tile-powermenu",
        "tooltip": false
    },
    "custom/control": {
        "format": "󰒓",
        "on-click": "tile-panel control",
        "on-click-right": "tile-powermenu",
        "tooltip": true,
        "tooltip-format": "Control plane (SUPER+I)\nRight-click: power menu"
    }
}
EOF

  # ---- 10 themes (5 dark + 5 light), all generated from THEME_TABLE ----------
  local id label bg fg muted accent accent2 cyan green yellow red sel border shadow
  local icons gtk_theme icon_theme scheme prefer_dark lock_dim
  : > $ROOT/usr/local/share/tile/themes.list
  for row in "${THEME_TABLE[@]}"; do
    IFS='|' read -r id label bg fg muted accent accent2 cyan green yellow red sel border shadow <<< "$row"
    if [[ "$id" == *-light ]]; then
      icons=Papirus;      gtk_theme=Adwaita;      icon_theme=Papirus-Light; scheme=prefer-light; prefer_dark=0; lock_dim=0.85
    else
      icons=Papirus-Dark; gtk_theme=Adwaita-dark; icon_theme=Papirus-Dark;  scheme=prefer-dark;  prefer_dark=1; lock_dim=0.6
    fi
    printf '%s|%s\n' "$id" "$label" >> $ROOT/usr/local/share/tile/themes.list

    # Colour variables for tile-theme (Hyprland borders, GTK, notifications)
    cat > "$ROOT/usr/local/share/tile/themes/$id.theme" <<EOF
LABEL="$label"
MODE=${id##*-}
BG=$bg
FG=$fg
MUTED=$muted
ACCENT=$accent
ACCENT2=$accent2
CYAN=$cyan
GREEN=$green
YELLOW=$yellow
RED=$red
SEL=$sel
BORDER=$border
SHADOW=$shadow
GTK_THEME=$gtk_theme
ICON_THEME=$icon_theme
COLOR_SCHEME=$scheme
PREFER_DARK=$prefer_dark
EOF

    cat > "$S/waybar/themes/$id.css" <<EOF
* {
    font-family: "JetBrainsMono Nerd Font Propo", "JetBrainsMono Nerd Font", "Noto Sans", sans-serif;
    font-size: 13px;
    border: none;
    min-height: 0;
}

window#waybar {
    background: transparent;
    color: #${fg};
}

/* Pixel corners, like the Tile logo: each pill is a square box, and two
   shadows in the same colour add a strip above and below it, 3px narrower on
   each side. That leaves a 3x3 notch in every corner. */
#image.logo, #workspaces, #clock, #tray, #pulseaudio, #network,
#battery, #power-profiles-daemon, #custom-updates, #custom-theme, #custom-power, #custom-control {
    background: mix(#${bg}, #${fg}, 0.07);
    border-radius: 0;
    margin: 3px 0;
    box-shadow: 0 -6px 0 -3px mix(#${bg}, #${fg}, 0.07), 0 6px 0 -3px mix(#${bg}, #${fg}, 0.07);
    padding: 0 14px;
}

#image.logo { padding: 0 12px; }
#workspaces { padding: 0 5px; }
#workspaces button {
    color: #${muted};
    padding: 0 7px;
    margin: 4px 1px;
    border-radius: 0;
    background: transparent;
    box-shadow: none;
    text-shadow: none;
}
#workspaces button.active {
    color: #${bg};
    background: #${accent};
    box-shadow: 0 -4px 0 -2px #${accent}, 0 4px 0 -2px #${accent};
}
#workspaces button:hover {
    color: #${fg};
    background: mix(#${bg}, #${accent}, 0.3);
    box-shadow: 0 -4px 0 -2px mix(#${bg}, #${accent}, 0.3), 0 4px 0 -2px mix(#${bg}, #${accent}, 0.3);
}
#clock { font-weight: bold; }
#network { color: #${cyan}; }
#network.disconnected { color: #${red}; }
#pulseaudio.muted { color: #${muted}; }
#battery.charging { color: #${green}; }
#battery.warning:not(.charging) { color: #${yellow}; }
#battery.critical:not(.charging) { color: #${red}; }

#power-profiles-daemon, #custom-theme, #custom-power, #custom-control { padding: 0 12px; min-width: 16px; }
#custom-control { color: #${accent}; }
#power-profiles-daemon.performance { color: #${red}; }
#power-profiles-daemon.balanced    { color: #${accent}; }
#power-profiles-daemon.power-saver { color: #${green}; }
#custom-theme { color: #${accent2}; }
#custom-updates { color: #${yellow}; }
#custom-updates.tile { color: #${accent}; }
#custom-power { color: #${red}; }

tooltip {
    background: #${bg};
    border: 1px solid #${accent};
    border-radius: 0;
}
tooltip label { color: #${fg}; }
EOF

    # The Tile logo in this theme's colours (the bar's app launcher)
    cat > "$S/waybar/themes/$id.svg" <<EOF
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 180 180" shape-rendering="crispEdges">
<polygon fill="#${accent}" points="10,0 70,0 70,10 80,10 80,170 70,170 70,180 10,180 10,170 0,170 0,10 10,10"/>
<polygon fill="#${accent2}" points="110,0 170,0 170,10 180,10 180,70 170,70 170,80 110,80 110,70 100,70 100,10 110,10"/>
<polygon fill="#${cyan}" points="110,100 170,100 170,110 180,110 180,170 170,170 170,180 110,180 110,170 100,170 100,110 110,110"/>
</svg>
EOF

    cat > "$S/fuzzel/themes/$id.ini" <<EOF
[main]
font=JetBrainsMono Nerd Font:size=12
dpi-aware=no
icon-theme=$icons
terminal=kitty
prompt="❯ "
width=36
lines=9
line-height=32px
horizontal-pad=22
vertical-pad=16
inner-pad=12
layer=overlay

[colors]
background=${bg}f2
text=${fg}ff
prompt=${accent}ff
input=${fg}ff
match=${accent2}ff
selection=${sel}ff
selection-text=${fg}ff
selection-match=${cyan}ff
border=${accent}ff

[border]
width=2
radius=12
EOF

    cat > "$S/mako/themes/$id" <<EOF
font=JetBrainsMono Nerd Font 11
background-color=#${bg}ee
text-color=#${fg}
border-color=#${accent}
border-size=2
border-radius=12
padding=12
margin=12
width=360
default-timeout=5000
icons=1
max-icon-size=48

[urgency=high]
border-color=#${red}
default-timeout=0

[mode=do-not-disturb]
invisible=1
EOF

    cat > "$S/kitty/themes/$id.conf" <<EOF
foreground #${fg}
background #${bg}
selection_foreground #${bg}
selection_background #${accent}
cursor #${fg}
url_color #${cyan}
color0  #${bg}
color8  #${muted}
color1  #${red}
color9  #${red}
color2  #${green}
color10 #${green}
color3  #${yellow}
color11 #${yellow}
color4  #${accent}
color12 #${accent}
color5  #${accent2}
color13 #${accent2}
color6  #${cyan}
color14 #${cyan}
color7  #${fg}
color15 #${fg}
EOF

    cat > "$S/hypr/hyprlock/$id.conf" <<EOF
\$font = JetBrainsMono Nerd Font

general {
    hide_cursor = true
}

animations {
    enabled = true
    bezier = linear, 1, 1, 0, 0
    animation = fadeIn, 1, 5, linear
    animation = fadeOut, 1, 5, linear
    animation = inputFieldDots, 1, 2, linear
}

background {
    monitor =
    path = screenshot
    blur_passes = 3
    brightness = $lock_dim
}

input-field {
    monitor =
    size = 20%, 5%
    outline_thickness = 3
    inner_color = rgba(${bg}99)
    outer_color = rgba(${accent}ee) rgba(${accent2}ee) 45deg
    check_color = rgba(${green}ee) rgba(${cyan}ee) 120deg
    fail_color = rgba(${red}ee) rgba(${red}99) 40deg
    font_color = rgb(${fg})
    fade_on_empty = false
    rounding = 15
    font_family = \$font
    placeholder_text = Password...
    fail_text = \$PAMFAIL
    dots_spacing = 0.3
    position = 0, -40
    halign = center
    valign = center
}

label {
    monitor =
    text = \$TIME
    color = rgba(${fg}ff)
    font_size = 96
    font_family = \$font
    position = 0, 160
    halign = center
    valign = center
}

label {
    monitor =
    text = cmd[update:60000] date +"%A %d %B"
    color = rgba(${fg}cc)
    font_size = 22
    font_family = \$font
    position = 0, 70
    halign = center
    valign = center
}
EOF
  done

  # ---- Terminal (kitty) ------------------------------------------------------
  cat > "$S/kitty/kitty.conf" <<'EOF'
font_family      JetBrainsMono Nerd Font
font_size        11.0
background_opacity 0.92
window_padding_width 12
confirm_os_window_close 0
enable_audio_bell no
cursor_shape beam

include theme.conf
EOF

  # Default active theme
  ln -sfn "themes/$DEFAULT_THEME.css"    "$S/waybar/style.css"
  ln -sfn "themes/$DEFAULT_THEME.svg"    "$S/waybar/logo.svg"
  ln -sfn "themes/$DEFAULT_THEME.conf"   "$S/kitty/theme.conf"
  ln -sfn "themes/$DEFAULT_THEME.ini"    "$S/fuzzel/fuzzel.ini"
  ln -sfn "themes/$DEFAULT_THEME"        "$S/mako/config"
  ln -sfn "hyprlock/$DEFAULT_THEME.conf" "$S/hypr/hyprlock.conf"
  echo "$DEFAULT_THEME" > "$S/tile/theme"

  # ---- Dark GTK theme + default apps -----------------------------------------
  for v in 3.0 4.0; do
    cat > "$S/gtk-$v/settings.ini" <<'EOF'
[Settings]
gtk-application-prefer-dark-theme=1
gtk-theme-name=Adwaita-dark
gtk-icon-theme-name=Papirus-Dark
gtk-cursor-theme-name=Adwaita
gtk-cursor-theme-size=24
gtk-font-name=Noto Sans 10
EOF
  done

  cat > "$S/mimeapps.list" <<'EOF'
[Default Applications]
x-scheme-handler/http=firefox.desktop
x-scheme-handler/https=firefox.desktop
text/html=firefox.desktop
application/pdf=firefox.desktop
inode/directory=org.gnome.Nautilus.desktop
EOF

  mkdir -p $ROOT/etc/dconf/profile $ROOT/etc/dconf/db/local.d
  printf 'user-db:user\nsystem-db:local\n' > $ROOT/etc/dconf/profile/user
  cat > $ROOT/etc/dconf/db/local.d/00-tile <<'EOF'
[org/gnome/desktop/interface]
color-scheme='prefer-dark'
gtk-theme='Adwaita-dark'
icon-theme='Papirus-Dark'
cursor-theme='Adwaita'
cursor-size=24
font-name='Noto Sans 10'
monospace-font-name='JetBrainsMono Nerd Font 11'
EOF
  if [[ "$RENDER" == no ]]; then arch-chroot "$ROOT" dconf update; fi

  # ---- Tile bookkeeping (read by tile-update) ---------------------------------
  echo "$VERSION" > "$ROOT/usr/local/share/tile/version"
  if [[ -n "$TILE_PUBKEY" ]]; then
    printf 'untrusted comment: Tile release key\n%s\n' "$TILE_PUBKEY" > "$ROOT/usr/local/share/tile/minisign.pub"
  fi
  write_lists "$ROOT/var/lib/tile"
  if [[ "$RENDER" == no ]]; then
    install -m 644 "${BASH_SOURCE[0]}" "$ROOT/usr/local/share/tile/tile.sh"
    mkdir -p "$ROOT/etc/tile"
    write_machine_env "$ROOT/etc/tile/machine.env"
  fi
}

do_configure() {
  if [[ "$DNS_PROVIDER" != off ]]; then
    write_dns_conf /mnt/etc/systemd/resolved.conf.d/tile-dns.conf "$DNS_PROVIDER"
  fi
  declare -p USERNAME FULLNAME HOSTNAME TIMEZONE LANG_LOCALE FORMAT_LOCALE \
             KERNEL_PARAMS CRYPT_UUID SERVICES BOOT_TIMEOUT MKINIT_HOOKS \
             > /mnt/root/install.env

  cat > /mnt/root/setup.sh <<'CHROOT'
set -euo pipefail
source /root/install.env

# Time & locale
ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
hwclock --systohc
for loc in "$LANG_LOCALE" "$FORMAT_LOCALE"; do
  sed -i "s/^#\(${loc} UTF-8\)/\1/" /etc/locale.gen
done
locale-gen
cat > /etc/locale.conf <<EOF
LANG=$LANG_LOCALE
LC_TIME=$FORMAT_LOCALE
LC_NUMERIC=$FORMAT_LOCALE
LC_MONETARY=$FORMAT_LOCALE
LC_PAPER=$FORMAT_LOCALE
LC_MEASUREMENT=$FORMAT_LOCALE
LC_ADDRESS=$FORMAT_LOCALE
LC_TELEPHONE=$FORMAT_LOCALE
LC_NAME=$FORMAT_LOCALE
EOF

# Hostname
echo "$HOSTNAME" > /etc/hostname
cat > /etc/hosts <<EOF
127.0.0.1   localhost
::1         localhost
127.0.1.1   $HOSTNAME.localdomain $HOSTNAME
EOF

# Initramfs
sed -Ei "s/^HOOKS=.*/HOOKS=($MKINIT_HOOKS)/" /etc/mkinitcpio.conf
mkinitcpio -P

# systemd-boot
bootctl install
cat > /boot/loader/loader.conf <<EOF
default arch.conf
timeout $BOOT_TIMEOUT
console-mode max
editor no
EOF
OPTIONS="rd.luks.name=$CRYPT_UUID=cryptroot rd.luks.options=discard root=/dev/mapper/cryptroot rootflags=subvol=@ rw $KERNEL_PARAMS"
cat > /boot/loader/entries/arch.conf <<EOF
title   Arch Linux
linux   /vmlinuz-linux
initrd  /initramfs-linux.img
options $OPTIONS
EOF
if [[ -f /boot/initramfs-linux-fallback.img ]]; then
cat > /boot/loader/entries/arch-fallback.conf <<EOF
title   Arch Linux (fallback)
linux   /vmlinuz-linux
initrd  /initramfs-linux-fallback.img
options $OPTIONS
EOF
fi

# zram swap
cat > /etc/systemd/zram-generator.conf <<EOF
[zram0]
zram-size = min(ram / 2, 8192)
compression-algorithm = zstd
EOF

# User + sudo
useradd -m -G wheel,video,input -c "$FULLNAME" -s /bin/bash "$USERNAME"
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel
passwd -l root

# Pacman tweaks + multilib
sed -Ei 's/^#?ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf
sed -i 's/^#Color/Color/' /etc/pacman.conf
sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' /etc/pacman.conf
for i in 1 2 3; do pacman -Sy --noconfirm && break; echo "Database sync failed, retrying"; sleep $(( i * 5 )); done

# Firewall
sed -i 's/^DEFAULT_INPUT_POLICY=.*/DEFAULT_INPUT_POLICY="DROP"/;
        s/^DEFAULT_OUTPUT_POLICY=.*/DEFAULT_OUTPUT_POLICY="ACCEPT"/' /etc/default/ufw
sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf

# Services
for s in "${SERVICES[@]}"; do
  systemctl enable "$s" || echo "WARNING: could not enable $s"
done
CHROOT

  arch-chroot /mnt bash /root/setup.sh
}

do_user() {
  printf '%s:%s\n' "$USERNAME" "$USER_PASS" | arch-chroot /mnt chpasswd
  rm -f /mnt/root/setup.sh /mnt/root/install.env
}

do_windows() {
  mount -o ro "$WIN_ESP" /tmp/winesp
  mkdir -p /mnt/boot/EFI
  cp -r /tmp/winesp/EFI/Microsoft /mnt/boot/EFI/
  umount /tmp/winesp
}

# tile-kernel (written by do_desktop) does the work, the same way it does on an
# installed system: pinned key, [cachyos] below Arch's repos, boot entries.
do_cachyos() {
  # snapper can't reach its D-Bus service inside the chroot: skip snap-pac here
  arch-chroot /mnt env SNAP_PAC_SKIP=y /usr/local/bin/tile-kernel cachyos --yes
}

do_flatpaks() {
  retry 3 arch-chroot /mnt flatpak remote-add --if-not-exists flathub "$FLATHUB" || return 1
  (( ${#FLATPAKS[@]} > 0 )) || return 0
  # --or-update lets a second attempt skip the apps the first one finished.
  retry 3 arch-chroot /mnt flatpak install -y --noninteractive --or-update --system flathub "${FLATPAKS[@]}"
}

# Web app suites, made as the new user (they live in ~/.local/share).
do_webapps() {
  local s
  for s in "${SUITES[@]}"; do
    arch-chroot /mnt runuser -u "$USERNAME" -- env HOME="/home/$USERNAME" \
      tile-webapp suite "${s#tile.suite.}" install || return 1
  done
}

do_finalize() {
  local install_line=""
  if (( ${#FLATPAKS[@]} > 0 )); then
    install_line="ExecStart=/usr/bin/flatpak install -y --noninteractive --or-update --system flathub ${FLATPAKS[*]}"
  fi
  if [[ "$FLATPAK_OK" == "no" || "$NVIDIA" == "yes" ]]; then
    cat > /mnt/etc/systemd/system/flatpak-firstboot.service <<EOF
[Unit]
Description=Install Flatpak apps on first boot
Wants=network-online.target
After=network-online.target
ConditionPathExists=!/var/lib/flatpak-firstboot.done

[Service]
Type=oneshot
ExecStart=/usr/bin/flatpak remote-add --if-not-exists flathub $FLATHUB
$install_line
ExecStart=/usr/bin/flatpak update -y --noninteractive --system
ExecStartPost=/usr/bin/touch /var/lib/flatpak-firstboot.done
ExecStartPost=/usr/bin/systemctl disable flatpak-firstboot.service
Restart=on-failure
RestartSec=60
TimeoutStartSec=0

[Install]
WantedBy=multi-user.target
EOF
    arch-chroot /mnt systemctl enable flatpak-firstboot.service
  fi
  # systemd-resolved answers all DNS (encrypted when secure DNS is on). The link
  # is made from outside arch-chroot, where /etc/resolv.conf is bind-mounted.
  ln -sf ../run/systemd/resolve/stub-resolv.conf /mnt/etc/resolv.conf
  if [[ "$SNAPSHOTS" == yes ]]; then
    arch-chroot /mnt snapper --no-dbus -c root create -d "Tile v$VERSION fresh install" || true
  fi
  cp "$LOG" /mnt/var/log/arch-install.log || true
  sync
  umount -R /mnt
  cryptsetup close cryptroot
}

# =============================================================================
#  MACHINE PROFILE + RENDER MODE (shared by the installer and tile-update)
# =============================================================================
# /etc/tile/machine.env remembers what this machine is, so tile-update can
# regenerate exactly the configs the installer would write for it.
MACHINE_ENV_KEYS=(MACHINE MACHINE_LABEL HW_CPU HW_GPU_BASE HW_NVIDIA HW_NVIDIA_MODERN
                  HW_LAPTOP HW_GAMING HW_POWERD HW_EXTRA_PARAMS BOOT_TIMEOUT SNAPSHOTS
                  APPS DNS_PROVIDER KERNEL KEYMAP XKB_LAYOUT XKB_VARIANT TIMEZONE)

write_machine_env() {
  local key
  {
    echo "# Tile machine profile: written by tile.sh, read by tile-update."
    echo "# Change it with: tile-update --reconfigure"
    for key in "${MACHINE_ENV_KEYS[@]}"; do
      [[ -v "$key" ]] || continue
      printf '%s=%q\n' "$key" "${!key}"
    done
  } > "$1"
}

# Package / app / service lists for this machine (used to spot what a new
# Tile version adds).
write_lists() {
  local dir="$1"
  mkdir -p "$dir"
  printf '%s\n' "${COMMON_PKGS[@]}" "${EXTRA_PKGS[@]}" "${MACHINE_PKGS[@]}" > "$dir/packages"
  local -a apps=()
  read -ra apps <<< "${APPS-}"
  only_flatpaks "${apps[@]}" > "$dir/flatpaks"
  printf '%s\n' "${APP_TABLE[@]%%|*}" > "$dir/catalog"
  printf '%s\n' "${COMMON_SERVICES[@]}" "${MACHINE_SERVICES[@]}" > "$dir/services"
  if [[ "$SNAPSHOTS" == yes ]]; then
    printf '%s\n' "${SNAPSHOT_PKGS[@]}" >> "$dir/packages"
    echo "snapper-cleanup.timer" >> "$dir/services"
  fi
}

# tile.sh --render <dir> [machine.env]
# Writes every Tile-managed file for this machine into <dir> (a fake root),
# without touching the live system. Wallpapers are only generated when the
# live system is missing one.
render_mode() {
  local out="$1" env="${2:-/etc/tile/machine.env}"
  if [[ ! -f "$env" ]]; then
    echo "tile.sh --render: no machine profile at $env" >&2
    return 3
  fi
  # shellcheck source=/dev/null
  source "$env"
  compose_profile
  ROOT="$out"
  RENDER="yes"
  mkdir -p "$ROOT"
  do_desktop
}

# Interactive: detect + pick the profile, then save it to $1.
machine_setup() {
  unset APPS DNS_PROVIDER
  FW_BITS=$(cat /sys/firmware/efi/fw_platform_size 2>/dev/null || echo "64")
  select_profile
  SNAPSHOTS="no"
  if [[ -f /etc/snapper/configs/root ]]; then SNAPSHOTS="yes"; fi
  local cur="arch"
  if pacman -Q linux-cachyos >/dev/null 2>&1; then cur="cachyos"; fi
  echo
  pick_kernel "$cur" "current"
  write_machine_env "$1"
}
# =============================================================================
#  UPDATE MODE — tile.sh --update (started by /usr/local/bin/tile-update)
# =============================================================================
# Runs as the normal user and uses sudo for system changes. The launcher
# downloads the newest tile.sh first, so the newest update logic always runs.
#
# Publishing an update = bump VERSION at the top of tile.sh and push it to
# https://arch.stromen.se/tile.sh. Machines only apply Tile changes when the
# published VERSION is higher than the one they have installed.

# Live system prefix. Empty on a real system; tests point it at a fake root.
SYS="${TILE_SYSROOT:-}"

# Folders Tile owns on the system (replaced on update, old copy backed up).
TILE_PREFIXES=(usr/local/bin usr/local/share/tile etc/greetd etc/dconf etc/skel etc/pacman.d/hooks etc/polkit-1/rules.d usr/share/backgrounds/tile)
# Files in ~/.config that tile-theme owns (theme symlinks, current theme, GTK
# settings it edits). tile-update never touches them; "tile-theme init" does.
THEME_OWNED=(waybar/style.css waybar/logo.svg kitty/theme.conf fuzzel/fuzzel.ini mako/config
             hypr/hyprlock.conf tile/theme gtk-3.0/settings.ini gtk-4.0/settings.ini)
KEEP_BACKUPS=5

update_usage() {
  cat <<EOF
tile-update — update the system, Flatpak apps and Tile itself

Usage: tile-update [options]
  (no options)    Arch news, pacman -Syu, Flatpak update, then Tile if a new version is published
  --check         Show what would be updated; change nothing
  --system        Only Arch news + packages + Flatpak (skip Tile)
  --tile          Only Tile (skip packages + Flatpak)
  --replace       Overwrite configs you edited with Tile's version (yours are backed up)
  --force         Re-apply Tile even if the version hasn't changed
  --reconfigure   Answer the hardware questions again (e.g. to add gaming apps)
  -y, --yes       Don't ask for confirmation
  -h, --help      This help

Configs you edited are kept; Tile's new version is saved next to them as *.tile-new.
Backups: ~/.local/state/tile/backups (your configs), /var/lib/tile/backups (system files).
Related: tile-apps (add or remove apps), tile-dns (encrypted DNS).
EOF
}

# ver_gt A B -> true if version A is newer than B
ver_gt() {
  [[ "$1" != "$2" && "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1)" == "$1" ]]
}

in_list() {   # in_list <word> <list...>
  local needle="$1" item
  shift
  for item in "$@"; do [[ "$item" == "$needle" ]] && return 0; done
  return 1
}

prune_backups() {   # prune_backups <dir> [sudo]
  local dir="$1" use_sudo="${2:-}" old
  [[ -d "$dir" ]] || return 0
  while IFS= read -r old; do
    [[ -n "$old" ]] || continue
    if [[ -n "$use_sudo" ]]; then sudo rm -rf -- "$old"; else rm -rf -- "$old"; fi
  done < <(find "$dir" -mindepth 1 -maxdepth 1 -type d | sort | head -n -"$KEEP_BACKUPS")
}

# ----------------------------- 1. Arch news ----------------------------------
NEWS_PY='
import sys, xml.etree.ElementTree as ET
from email.utils import parsedate_to_datetime
since = int(sys.argv[1])
try:
    root = ET.fromstring(sys.stdin.read())
except Exception:
    sys.exit(0)
items = []
for it in root.iter("item"):
    try:
        ts = int(parsedate_to_datetime(it.findtext("pubDate")).timestamp())
    except Exception:
        continue
    if ts > since:
        items.append((ts, (it.findtext("title") or "").strip(), (it.findtext("link") or "").strip()))
for ts, title, link in sorted(items, reverse=True)[:5]:
    print(f"{ts}\t{title}\t{link}")
'

show_arch_news() {
  local stamp="$STATE_DIR/news-seen" since now feed news ts title link
  now=$(date +%s)
  since=$(( now - 14 * 86400 ))            # first run: last two weeks
  if [[ -f "$stamp" ]]; then since=$(cat "$stamp"); fi
  feed=$(curl -fsSL --max-time 15 https://archlinux.org/feeds/news/ 2>/dev/null || true)
  if [[ -z "$feed" ]]; then
    warn "Couldn't fetch Arch news — check https://archlinux.org/news/ before big updates."
    return 0
  fi
  news=$(python3 -c "$NEWS_PY" "$since" <<< "$feed" 2>/dev/null || true)
  if [[ -z "$news" ]]; then
    ok "No new Arch news"
  else
    while IFS=$'\t' read -r ts title link; do
      printf '  %s[%s NEWS %s]%s %s%s%s  %s\n' "$DIM" "$YL" "$DIM" "$C0" "$DIM" "$(date -d "@$ts" +%Y-%m-%d)" "$C0" "$title"
      printf '           %s%s%s\n' "$DIM" "$link" "$C0"
    done <<< "$news"
    if [[ "$CHECK" == no && "$ASSUME_YES" == no ]]; then
      local go
      echo
      confirm go "Arch news above may need manual steps. Continue with the update?" y
      [[ "$go" == yes ]] || { note "Stopped. Nothing was changed."; exit 0; }
    fi
  fi
  if [[ "$CHECK" == no ]]; then echo "$now" > "$stamp"; fi
}

# ----------------------------- 2. Packages -----------------------------------
update_packages() {
  local pending count
  if [[ "$CHECK" == yes ]]; then
    pending=$(checkupdates 2>/dev/null || true)
    if [[ -z "$pending" ]]; then ok "Packages are up to date"; return 0; fi
    count=$(wc -l <<< "$pending")
    note "$count package update(s) available:"
    head -n 15 <<< "$pending" | sed 's/^/      /'
    (( count > 15 )) && printf '      %s... and %d more%s\n' "$DIM" $(( count - 15 )) "$C0"
    return 0
  fi

  local args=(-Syu)
  [[ "$ASSUME_YES" == yes ]] && args+=(--noconfirm)
  if ! sudo pacman "${args[@]}"; then
    die "pacman -Syu failed. Fix the problem above, then run tile-update again."
  fi
  ok "Packages updated"

  # A new kernel is only used after a reboot
  if [[ ! -d "/usr/lib/modules/$(uname -r)" ]]; then REBOOT="yes"; fi

  local pacnew=()
  mapfile -t pacnew < <(pacdiff -o 2>/dev/null || true)
  if (( ${#pacnew[@]} > 0 )); then
    warn "${#pacnew[@]} .pacnew file(s) need a look — run: sudo pacdiff"
  fi
}

# ----------------------------- 3. Flatpak ------------------------------------
update_flatpaks() {
  command -v flatpak >/dev/null || return 0
  if [[ "$CHECK" == yes ]]; then
    local count
    count=$(flatpak remote-ls --updates --system 2>/dev/null | wc -l || true)
    if [[ "$count" == 0 ]]; then ok "Flatpak apps are up to date"; else note "$count Flatpak update(s) available"; fi
    return 0
  fi
  if retry 2 sudo flatpak update -y --noninteractive --system; then ok "Flatpak apps updated"
  else warn "Flatpak update failed — try again later: flatpak update"; fi
  if [[ -n "$(flatpak list --user --app --columns=application 2>/dev/null || true)" ]]; then
    flatpak update -y --noninteractive --user || warn "Per-user Flatpak update failed"
  fi
}

# ----------------------------- 4. Tile ---------------------------------------
# Lines of $1 that are not in $2 (both files; missing $2 = everything is new)
new_lines() {
  if [[ -f "$2" ]]; then comm -23 <(grep -v '^[[:space:]]*$' "$1" | sort -u) <(sort -u "$2")
  else grep -v '^[[:space:]]*$' "$1" | sort -u; fi
}

tile_update() {
  local installed env stage ts first_lists="no"
  installed=$(cat "$SYS/usr/local/share/tile/version" 2>/dev/null || echo "0")
  local from="v$installed"
  if [[ "$installed" == 0 ]]; then from="before v3.1"; fi
  note "Installed: ${WH}${from}${C0}   Published: ${WH}v${VERSION}${C0}"

  if [[ -n "${TILE_OFFLINE:-}" ]]; then
    if [[ "$TILE_OFFLINE" == 1 ]]; then
      warn "Couldn't download the published tile.sh — skipping the Tile update this time."
    else
      warn "$TILE_OFFLINE"
    fi
    return 0
  fi
  if [[ "$FORCE" == no && "$RECONFIGURE" == no ]] && ! ver_gt "$VERSION" "$installed"; then
    if ver_gt "$installed" "$VERSION"; then
      warn "Installed Tile (v$installed) is newer than the published one — nothing to do."
    else
      ok "Tile is up to date (v$installed)"
    fi
    return 0
  fi

  # --- machine profile (one-time setup on machines installed before 3.1) ---
  env="$SYS/etc/tile/machine.env"
  if [[ ! -f "$env" || "$RECONFIGURE" == yes ]]; then
    echo
    if [[ "$RECONFIGURE" == yes ]]; then note "Re-answering the hardware questions for this machine."
    else note "This machine has no Tile profile yet — one-time setup."; fi
    machine_setup "$UPD_TMP/machine.env"
    env="$UPD_TMP/machine.env"
  fi

  # Profiles from before 3.3 have no app selection or DNS choice yet: take the
  # apps that are installed now, and the DNS that is configured now.
  local envtmp="$UPD_TMP/machine.env.new" installed_now row id
  unset APPS DNS_PROVIDER
  KERNEL="arch"
  # shellcheck source=/dev/null
  source "$env"            # MACHINE_LABEL etc. for the plan below
  cp "$env" "$envtmp"
  if [[ -z "${APPS+x}" ]]; then
    APPS=""
    installed_now=$(flatpak list --app --system --columns=application 2>/dev/null || true)
    for row in "${APP_TABLE[@]}"; do
      id="${row%%|*}"
      if grep -qxF "$id" <<< "$installed_now"; then APPS+="${APPS:+ }$id"; fi
    done
    printf 'APPS=%q\n' "$APPS" >> "$envtmp"
  fi
  if [[ -z "${DNS_PROVIDER+x}" ]]; then
    DNS_PROVIDER=$(dns_current)
    if [[ "$DNS_PROVIDER" == off ]]; then DNS_NOTE="yes"; fi
    printf 'DNS_PROVIDER=%q\n' "$DNS_PROVIDER" >> "$envtmp"
  fi
  # Profiles from before 3.6 have no kernel choice: keep what's installed.
  if ! grep -q '^KERNEL=' "$env"; then
    KERNEL="arch"
    if pacman -Q linux-cachyos >/dev/null 2>&1; then KERNEL="cachyos"; else KERNEL_NOTE="yes"; fi
    printf 'KERNEL=%q\n' "$KERNEL" >> "$envtmp"
  fi
  if ! cmp -s "$env" "$envtmp"; then env="$envtmp"; fi

  # --- render the new Tile into a staging root ---
  stage="$UPD_TMP/stage"
  STEP=0; TOTAL=0
  _run hard "Building Tile v$VERSION" render_mode "$stage" "$env"

  # --- what changes on the system ---
  local rel live src p
  SYS_CHANGED=()
  while IFS= read -r -d '' p; do
    rel="${p#"$stage"/}"
    [[ "$rel" == usr/local/share/tile/version ]] && continue
    live="$SYS/$rel"
    if [[ -L "$p" ]]; then
      if [[ ! -L "$live" || "$(readlink "$live")" != "$(readlink "$p")" ]]; then SYS_CHANGED+=("$rel"); fi
    elif ! cmp -s "$p" "$live"; then
      SYS_CHANGED+=("$rel")
    fi
  done < <(for pre in "${TILE_PREFIXES[@]}"; do
             if [[ -e "$stage/$pre" ]]; then find "$stage/$pre" \( -type f -o -type l \) -print0; fi
           done)

  # --- what changes in ~/.config ---
  local skel="$stage/etc/skel/.config" cfg="$HOME/.config" manifest="$STATE_DIR/manifest"
  local first_user="no" h cur
  declare -A OLD_HASH=() NEW_HASH=()
  if [[ -f "$manifest" ]]; then
    while read -r h rel; do OLD_HASH["$rel"]="$h"; done < "$manifest"
  else
    first_user="yes"
  fi
  if [[ "$first_user" == yes && "$REPLACE" == no ]]; then
    echo
    note "First Tile update on this machine: there's no record of which configs you edited."
    if [[ "$CHECK" == yes ]]; then
      note "(A real run asks whether to replace them, with a backup.)"
    elif [[ "$ASSUME_YES" == yes ]]; then
      REPLACE="yes"
    else
      confirm REPLACE "Replace Tile's configs in ~/.config with the new versions? Yours are backed up first." y
    fi
  fi
  U_NEW=(); U_UPDATE=(); U_KEEP=(); U_SAME=(); U_MINE=()
  while IFS= read -r -d '' p; do
    rel="${p#"$skel"/}"
    [[ -L "$p" ]] && continue
    in_list "$rel" "${THEME_OWNED[@]}" && continue
    h=$(sha256sum < "$p"); h="${h%% *}"
    NEW_HASH["$rel"]="$h"
    if [[ ! -e "$cfg/$rel" ]]; then U_NEW+=("$rel"); continue; fi
    cur=$(sha256sum < "$cfg/$rel"); cur="${cur%% *}"
    if [[ "$cur" == "$h" ]]; then U_SAME+=("$rel")                                   # already current
    elif [[ "${OLD_HASH[$rel]:-}" == "$cur" || "$REPLACE" == yes ]]; then U_UPDATE+=("$rel")  # untouched by you
    elif [[ "${OLD_HASH[$rel]:-}" == "$h" ]]; then U_MINE+=("$rel")                  # you edited, Tile didn't change it
    else U_KEEP+=("$rel"); fi                                                        # both changed: .tile-new
  done < <(find "$skel" \( -type f -o -type l \) -print0)

  # --- packages / apps / services this version adds ---
  local lists="$stage/var/lib/tile" applied="$SYS/var/lib/tile"
  [[ -f "$applied/packages" ]] || first_lists="yes"
  local add_pkgs=() add_flat=() add_svc=() cand=() installed_apps item
  mapfile -t cand < <(new_lines "$lists/packages" "$applied/packages")
  if (( ${#cand[@]} > 0 )); then mapfile -t add_pkgs < <(pacman -T "${cand[@]}" 2>/dev/null || true); fi
  installed_apps=$(flatpak list --app --system --columns=application 2>/dev/null || true)
  while IFS= read -r item; do
    [[ -n "$item" ]] || continue
    grep -qxF "$item" <<< "$installed_apps" || add_flat+=("$item")
  done < <(new_lines "$lists/flatpaks" "$applied/flatpaks")
  while IFS= read -r item; do
    [[ -n "$item" ]] || continue
    systemctl is-enabled --quiet "$item" 2>/dev/null || add_svc+=("$item")
  done < <(new_lines "$lists/services" "$applied/services")
  # Apps new to the catalog are announced, never installed unasked
  NEW_APPS=()
  if [[ -f "$applied/catalog" ]]; then
    while IFS= read -r item; do
      if [[ -n "$item" ]]; then NEW_APPS+=("$(app_name "$item")"); fi
    done < <(new_lines "$lists/catalog" "$applied/catalog")
  fi

  # --- the plan ---
  local plan=("From     : $from" "To       : v$VERSION" "Profile  : ${MACHINE_LABEL:-unknown}")
  plan+=("System   : ${#SYS_CHANGED[@]} file(s) changed")
  plan+=("Configs  : ${#U_UPDATE[@]} updated, ${#U_NEW[@]} new, ${#U_KEEP[@]} kept (you edited)")
  (( ${#add_pkgs[@]} > 0 )) && wrap_into plan "Packages :" "${add_pkgs[@]}"
  (( ${#add_flat[@]} > 0 )) && wrap_into plan "Apps     :" "${add_flat[@]}"
  (( ${#add_svc[@]} > 0 ))  && wrap_into plan "Services :" "${add_svc[@]}"
  (( ${#NEW_APPS[@]} > 0 )) && wrap_into plan "New apps :" "${NEW_APPS[@]}"
  echo
  box "TILE UPDATE PLAN" "${plan[@]}"
  if (( ${#U_KEEP[@]} > 0 )); then
    note "Edited by you (kept; Tile's version goes next to it as .tile-new):"
    printf '      ~/.config/%s\n' "${U_KEEP[@]}"
  fi
  if [[ "$first_lists" == yes && ( ${#add_pkgs[@]} -gt 0 || ${#add_flat[@]} -gt 0 ) ]]; then
    note "First update: listed packages/apps above are ones Tile expects but aren't installed."
  fi

  if [[ "$CHECK" == yes ]]; then
    note "Check only — nothing was changed."
    return 0
  fi
  if [[ "$ASSUME_YES" == no ]]; then
    local go
    confirm go "Apply Tile v$VERSION?" y
    [[ "$go" == yes ]] || { note "Tile update skipped."; return 0; }
  fi

  ts=$(date +%Y%m%d-%H%M%S)

  # --- apply: system files (atomic replace, previous copy backed up) ---
  local sbk="$SYS/var/lib/tile/backups/$ts" mode dconf_changed="no"
  for rel in "${SYS_CHANGED[@]}"; do
    live="$SYS/$rel"; src="$stage/$rel"
    if [[ -e "$live" || -L "$live" ]]; then
      sudo mkdir -p "$(dirname "$sbk/$rel")"
      sudo cp -a "$live" "$sbk/$rel"
    fi
    sudo mkdir -p "$(dirname "$live")"
    if [[ -L "$src" ]]; then
      sudo ln -sfn "$(readlink "$src")" "$live"
    else
      mode=644
      [[ "$rel" == usr/local/bin/* ]] && mode=755
      sudo install -m "$mode" "$src" "$live.tile-tmp"
      sudo mv -f "$live.tile-tmp" "$live"
    fi
    if [[ "$rel" == etc/dconf/* ]]; then dconf_changed="yes"; fi
  done
  if [[ "$dconf_changed" == yes && -z "$SYS" ]]; then sudo dconf update; fi
  (( ${#SYS_CHANGED[@]} > 0 )) && ok "System files updated (${#SYS_CHANGED[@]})"
  prune_backups "$SYS/var/lib/tile/backups" sudo

  # --- apply: packages, apps, services this version adds ---
  if (( ${#add_pkgs[@]} > 0 )); then
    local go="yes"
    [[ "$first_lists" == yes && "$ASSUME_YES" == no ]] && confirm go "Install the missing packages listed above?" n
    if [[ "$go" == yes ]]; then
      if retry 3 sudo pacman -S --needed --noconfirm "${add_pkgs[@]}"; then ok "Installed ${#add_pkgs[@]} package(s)"
      else warn "Some packages couldn't be installed — see the output above"; fi
    fi
  fi
  if (( ${#add_flat[@]} > 0 )); then
    local go="yes"
    [[ "$first_lists" == yes && "$ASSUME_YES" == no ]] && confirm go "Install the missing apps listed above?" n
    if [[ "$go" == yes ]]; then
      if retry 3 sudo flatpak install -y --noninteractive --or-update --system flathub "${add_flat[@]}"; then ok "Installed ${#add_flat[@]} app(s)"
      else warn "Some apps couldn't be installed — try again later"; fi
    fi
  fi
  if (( ${#add_svc[@]} > 0 )); then
    for item in "${add_svc[@]}"; do
      sudo systemctl enable "$item" >/dev/null 2>&1 || warn "Couldn't enable $item"
    done
    ok "Enabled ${#add_svc[@]} service(s) — active after the next reboot"
  fi

  # --- apply: ~/.config ---
  local ubk="$STATE_DIR/backups/$ts" dst
  for rel in "${U_NEW[@]}" "${U_UPDATE[@]}"; do
    dst="$cfg/$rel"
    if [[ -e "$dst" ]]; then
      mkdir -p "$(dirname "$ubk/$rel")"
      cp -a "$dst" "$ubk/$rel"
    fi
    mkdir -p "$(dirname "$dst")"
    cp "$skel/$rel" "$dst.tile-tmp"
    mv -f "$dst.tile-tmp" "$dst"
    rm -f "$dst.tile-new"
  done
  for rel in "${U_KEEP[@]}"; do cp "$skel/$rel" "$cfg/$rel.tile-new"; done
  for rel in "${U_SAME[@]}"; do rm -f "$cfg/$rel.tile-new"; done
  prune_backups "$STATE_DIR/backups"

  # Manifest: hash of what Tile installed. Edited files keep their old entry,
  # so they stay "edited" until you take Tile's version (or --replace).
  {
    for rel in "${U_NEW[@]}" "${U_UPDATE[@]}" "${U_SAME[@]}"; do printf '%s %s\n' "${NEW_HASH[$rel]}" "$rel"; done
    for rel in "${U_KEEP[@]}" "${U_MINE[@]}"; do
      if [[ -n "${OLD_HASH[$rel]:-}" ]]; then printf '%s %s\n' "${OLD_HASH[$rel]}" "$rel"; fi
    done
  } > "$manifest.tmp"
  mv -f "$manifest.tmp" "$manifest"
  ok "Configs updated (${#U_UPDATE[@]} updated, ${#U_NEW[@]} new, ${#U_KEEP[@]} kept)"

  # --- record the new state (version last: a failed run retries next time) ---
  sudo mkdir -p "$SYS/var/lib/tile" "$SYS/etc/tile"
  sudo install -m 644 "$lists/packages" "$lists/flatpaks" "$lists/services" "$lists/catalog" "$SYS/var/lib/tile/"
  if [[ "$env" != "$SYS/etc/tile/machine.env" ]]; then sudo install -m 644 "$env" "$SYS/etc/tile/machine.env"; fi
  sudo install -m 644 "$TILE_SELF" "$SYS/usr/local/share/tile/tile.sh"
  printf '%s\n' "$VERSION" | sudo tee "$SYS/usr/local/share/tile/version" >/dev/null
  TILE_UPDATED="$from -> v$VERSION"
  if [[ -d "$ubk" ]]; then USER_BACKUP="$ubk"; fi
  apply_kernel_choice
  if [[ "$RECONFIGURE" == yes ]]; then apply_boot_settings; fi
}

# --reconfigure can change the hardware profile, and with it the kernel
# parameters and initramfs hooks (NVIDIA drops "kms", for example). Packages
# follow through the lists; this brings /boot and mkinitcpio.conf along.
apply_boot_settings() {
  local conf="$SYS/etc/mkinitcpio.conf" entries="$SYS/boot/loader/entries" f cur changed="no" esc
  compose_profile
  cur=$(grep -m1 -oP '^HOOKS=\(\K[^)]*' "$conf" 2>/dev/null)
  if [[ -n "$MKINIT_HOOKS" && -n "$cur" && "$cur" != "$MKINIT_HOOKS" ]]; then
    sudo sed -Ei "s/^HOOKS=.*/HOOKS=($MKINIT_HOOKS)/" "$conf"
    note "Initramfs hooks: $MKINIT_HOOKS"
    if sudo mkinitcpio -P >/dev/null 2>&1; then ok "Initramfs rebuilt"; else warn "mkinitcpio -P failed: run it by hand and check the output"; fi
    changed="yes"
  fi
  esc=$(printf '%s' "$KERNEL_PARAMS" | sed 's/[&|\\]/\\&/g')
  for f in "$entries/arch.conf" "$entries/arch-fallback.conf"; do
    sudo test -f "$f" || continue
    if ! sudo grep -qE "^options .* rw ${KERNEL_PARAMS//./\\.}\$" "$f"; then
      sudo sed -Ei "s|^(options .* rw)( .*)?\$|\1 $esc|" "$f"
      changed="yes"
    fi
  done
  if [[ "$changed" == yes ]]; then
    sudo "$SYS/usr/local/bin/tile-kernel" --sync >/dev/null 2>&1 || true   # copies the options to the CachyOS entry
    ok "Boot settings updated for the new profile (kernel: $KERNEL_PARAMS)"
    REBOOT="yes"
  fi
  return 0
}

# The kernel choice in machine.env (set with --reconfigure) vs. what's installed.
# tile-kernel does the work; it's the same command the installer uses.
apply_kernel_choice() {
  local have="arch" tk="$SYS/usr/local/bin/tile-kernel" go
  if pacman -Q linux-cachyos >/dev/null 2>&1; then have="cachyos"; fi
  [[ "${KERNEL:-arch}" == "$have" ]] && return 0
  if [[ "$KERNEL" == cachyos ]]; then
    echo
    note "Adding the CachyOS kernel. Arch's kernel stays installed as a backup."
    if sudo "$tk" cachyos --yes; then ok "CachyOS kernel installed: it boots by default after a reboot"; REBOOT="yes"
    else warn "The CachyOS kernel couldn't be installed; Arch's kernel is still used. Retry with: tile-kernel cachyos"; fi
  elif [[ "$RECONFIGURE" == yes ]]; then
    echo
    confirm go "Remove the CachyOS kernel and its repository?" y
    if [[ "$go" == yes ]]; then
      if sudo "$tk" arch --yes; then ok "CachyOS kernel removed"; else warn "Removing the CachyOS kernel failed: see the output above"; fi
    fi
  fi
  return 0
}

# ----------------------------- 5. Reload -------------------------------------
reload_desktop() {
  [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || return 0
  exec 9>&-       # done changing things: release the lock (swaybg must not inherit it)
  hyprctl reload >/dev/null 2>&1 || true        # also re-runs "tile-theme init"
  tile-theme init >/dev/null 2>&1 || true
  pkill -SIGUSR2 -x waybar 2>/dev/null || true
  pkill -SIGUSR1 -x kitty 2>/dev/null || true   # open terminals re-read kitty.conf and the theme colours
  pkill -x mako 2>/dev/null && { sleep 0.5; setsid -f mako >/dev/null 2>&1; } || true   # restart: picks up new colours
  ok "Desktop reloaded"
}

update_main() {
  CHECK="no"; ASSUME_YES="no"; REPLACE="no"; FORCE="no"; RECONFIGURE="no"
  local do_sys="yes" do_tile="yes" arg
  for arg in "$@"; do
    case "$arg" in
      --check)       CHECK="yes" ;;
      --system)      do_tile="no" ;;
      --tile)        do_sys="no" ;;
      --replace)     REPLACE="yes" ;;
      --force)       FORCE="yes" ;;
      --reconfigure) RECONFIGURE="yes"; do_sys="no" ;;
      -y|--yes)      ASSUME_YES="yes" ;;
      -h|--help)     update_usage; return 0 ;;
      *)             update_usage; return 1 ;;
    esac
  done
  [[ $EUID -ne 0 ]] || die "Run tile-update as your normal user, not root."

  STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/tile"
  mkdir -p "$STATE_DIR"
  TILE_SELF=$(readlink -f "${BASH_SOURCE[0]}")
  UPD_TMP="${TILE_TMP:-$(mktemp -d -t tile-update.XXXXXX)}"
  REBOOT="no"; TILE_UPDATED=""; USER_BACKUP=""; SUDO_KEEPALIVE=""
  SYS_CHANGED=(); U_NEW=(); U_UPDATE=(); U_KEEP=(); U_SAME=(); U_MINE=(); NEW_APPS=(); DNS_NOTE="no"; KERNEL_NOTE="no"
  trap 'cursor_on; [[ -n "$SUDO_KEEPALIVE" ]] && { pkill -P "$SUDO_KEEPALIVE" 2>/dev/null; kill "$SUDO_KEEPALIVE" 2>/dev/null; }; rm -rf "$UPD_TMP"' EXIT

  exec 9>"${XDG_RUNTIME_DIR:-/tmp}/tile-update.lock"
  flock -n 9 || die "Another tile-update is still running in another terminal."

  printf '\n   %sTILE UPDATE%s  %sv%s // %s%s\n' "$CY" "$C0" "$DIM" "$VERSION" "$(uname -n)" "$C0"
  printf '   %s%s%s\n' "$DIM" "$(rep ─ 66)" "$C0"
  [[ "$CHECK" == yes ]] && note "Check mode: nothing will be changed."

  if [[ "$CHECK" == no ]]; then
    sudo -v || die "sudo is needed for system updates."
    # fd 9 (the lock) is closed in here, so this loop never holds the lock
    ( exec 9>&-; while kill -0 "$$" 2>/dev/null; do sudo -n true 2>/dev/null; sleep 45; done ) &
    SUDO_KEEPALIVE=$!
  fi

  if [[ "$do_sys" == yes ]]; then
    section "1/4" "ARCH NEWS";  show_arch_news
    section "2/4" "PACKAGES";   update_packages
    section "3/4" "FLATPAK";    update_flatpaks
  fi
  if [[ "$do_tile" == yes ]]; then
    section "4/4" "TILE";       tile_update
  fi
  if [[ "$CHECK" == no && -n "$TILE_UPDATED" ]]; then reload_desktop; fi

  local summary=()
  if [[ "$do_sys" == yes ]]; then summary+=("System   : $( [[ $CHECK == yes ]] && echo "checked" || echo "packages + Flatpak updated")"); fi
  if [[ "$do_tile" == yes ]]; then summary+=("Tile     : ${TILE_UPDATED:-no change}"); fi
  if (( ${#U_KEEP[@]} > 0 )) && [[ -n "$TILE_UPDATED" ]]; then
    summary+=("Kept     : ${#U_KEEP[@]} config(s) you edited -> see *.tile-new")
  fi
  [[ -n "$USER_BACKUP" ]] && summary+=("Backup   : ${USER_BACKUP/#$HOME/\~}")
  [[ "$REBOOT" == yes ]] && summary+=("Reboot   : recommended (new kernel installed)")
  (( ${#NEW_APPS[@]} > 0 )) && summary+=("New apps : ${#NEW_APPS[@]} in the catalog -> add them with tile-apps")
  [[ "$DNS_NOTE" == yes ]] && summary+=("New      : secure DNS -> set it up with tile-dns")
  [[ "$KERNEL_NOTE" == yes && -n "$TILE_UPDATED" ]] && summary+=("New      : CachyOS kernel option -> tile-kernel")
  echo
  box "$( [[ $CHECK == yes ]] && echo "CHECK COMPLETE" || echo "UPDATE COMPLETE" )" "${summary[@]}"
  if [[ -n "$TILE_UPDATED" ]] && (( ${#U_KEEP[@]} > 0 )); then
    note "Compare and merge, e.g.:"
    printf '      diff -u ~/.config/%s{,.tile-new}\n' "${U_KEEP[@]}"
  fi
  echo
  # Refresh the update badge in the bar
  if [[ "$CHECK" == no ]]; then pkill -RTMIN+8 -x waybar 2>/dev/null || true; fi
}

# =============================================================================
#  APPS MODE — tile.sh --apps (started by /usr/local/bin/tile-apps)
# =============================================================================
apps_usage() {
  cat <<EOF
tile-apps — add or remove apps from Tile's catalog (Flathub)

Usage: tile-apps            Show the checklist; ticked = installed
       tile-apps --list     List the catalog and what's installed

Removed apps keep their settings in ~/.var/app/<app id>.
EOF
}

installed_catalog_apps() {   # catalog ids that are installed (Flatpaks system-wide, suites for this user)
  local installed row id
  installed=$(flatpak list --app --system --columns=application 2>/dev/null || true)
  for row in "${APP_TABLE[@]}"; do
    id="${row%%|*}"
    if is_suite "$id"; then
      if tile-webapp suite "${id#tile.suite.}" --installed 2>/dev/null; then echo "$id"; fi
    elif grep -qxF "$id" <<< "$installed"; then echo "$id"; fi
  done
}

apps_main() {
  local arg list_only="no" id go row name cat _def
  local -a cur=() chosen=() add=() remove=() add_names=() remove_names=()
  for arg in "$@"; do
    case "$arg" in
      --list)    list_only="yes" ;;
      -h|--help) apps_usage; return 0 ;;
      *)         apps_usage; return 1 ;;
    esac
  done
  [[ $EUID -ne 0 ]] || die "Run tile-apps as your normal user, not root."
  command -v flatpak >/dev/null || die "Flatpak isn't installed."
  mapfile -t cur < <(installed_catalog_apps)

  if [[ "$list_only" == yes ]]; then
    for row in "${APP_TABLE[@]}"; do
      IFS='|' read -r id name cat _def <<< "$row"
      if in_list "$id" "${cur[@]}"; then printf '  %s[x]%s ' "$GR" "$C0"; else printf '  [ ] '; fi
      printf '%-15s %s%-12s %s%s\n' "$name" "$DIM" "$cat" "$id" "$C0"
    done
    return 0
  fi

  printf '\n   %sTILE APPS%s  %sticked = installed%s\n' "$CY" "$C0" "$DIM" "$C0"
  pick_apps "${cur[@]}"
  need_chrome
  read -ra chosen <<< "$APPS"
  for id in "${chosen[@]}"; do in_list "$id" "${cur[@]}" || { add+=("$id"); add_names+=("$(app_name "$id")"); }; done
  for id in "${cur[@]}"; do in_list "$id" "${chosen[@]}" || { remove+=("$id"); remove_names+=("$(app_name "$id")"); }; done

  if (( ${#add[@]} == 0 && ${#remove[@]} == 0 )); then
    ok "No changes."
    return 0
  fi
  local plan=()
  (( ${#add[@]} > 0 ))    && wrap_into plan "Install  :" "${add_names[@]}"
  (( ${#remove[@]} > 0 )) && wrap_into plan "Remove   :" "${remove_names[@]}"
  echo
  box "APP CHANGES" "${plan[@]}"
  if (( ${#remove[@]} > 0 )); then note "Removed apps keep their settings in ~/.var/app (delete a folder there to wipe one)."; fi
  confirm go "Apply these changes?" y
  [[ "$go" == yes ]] || { note "Nothing was changed."; return 0; }
  local -a add_flat=() rm_flat=()
  mapfile -t add_flat < <(only_flatpaks "${add[@]}")
  mapfile -t rm_flat < <(only_flatpaks "${remove[@]}")
  if (( ${#add_flat[@]} + ${#rm_flat[@]} > 0 )); then
    sudo -v || die "sudo is needed to install or remove apps."
  fi

  if (( ${#add_flat[@]} > 0 )); then
    retry 3 sudo flatpak remote-add --if-not-exists --system flathub "$FLATHUB"
    if retry 3 sudo flatpak install -y --noninteractive --or-update --system flathub "${add_flat[@]}"; then ok "Installed the Flatpak apps"
    else warn "Some apps couldn't be installed — check the output above."; fi
  fi
  if (( ${#rm_flat[@]} > 0 )); then
    if sudo flatpak uninstall -y --noninteractive --system "${rm_flat[@]}"; then ok "Removed the Flatpak apps"
    else warn "Some apps couldn't be removed — check the output above."; fi
    sudo flatpak uninstall -y --noninteractive --unused --system >/dev/null 2>&1 || true
  fi
  # Suites are web apps in your own folder: no sudo needed
  for id in $(only_suites "${add[@]}"); do
    if tile-webapp suite "${id#tile.suite.}" install; then ok "Added: $(app_name "$id")"
    else warn "$(app_name "$id") couldn't be added completely — run tile-apps again."; fi
  done
  for id in $(only_suites "${remove[@]}"); do
    if tile-webapp suite "${id#tile.suite.}" remove >/dev/null; then ok "Removed: $(app_name "$id")"
    else warn "$(app_name "$id") couldn't be removed."; fi
  done

  # Remember the choice, so tile-update never re-adds or drops these apps
  set_machine_env APPS "$APPS"
  if [[ -d "$SYS/var/lib/tile" ]]; then
    only_flatpaks "${chosen[@]}" | sudo tee "$SYS/var/lib/tile/flatpaks" >/dev/null
  fi
  return 0
}

# =============================================================================
#  DNS MODE — tile.sh --dns (started by /usr/local/bin/tile-dns)
# =============================================================================
dns_usage() {
  cat <<EOF
tile-dns — encrypted DNS (DNS over TLS) through systemd-resolved

Usage: tile-dns                              Pick a DNS service
       tile-dns cloudflare|adguard|quad9|off Switch directly
       tile-dns --status                     Show what's in use

Wi-Fi with a login page (hotels, trains, cafés) often blocks encrypted DNS:
run "tile-dns off", log in, then switch back.
EOF
}

dns_current() {
  local conf="$SYS/etc/systemd/resolved.conf.d/tile-dns.conf" id
  if [[ -f "$conf" ]]; then
    id=$(sed -n 's/^# tile-dns: //p' "$conf")
    echo "${id:-custom}"
  else
    echo "off"
  fi
}

dns_main() {
  local want="" status_only="no" arg current conf tmp link restart_nm="no"
  local stub="../run/systemd/resolve/stub-resolv.conf"
  conf="$SYS/etc/systemd/resolved.conf.d/tile-dns.conf"
  for arg in "$@"; do
    case "$arg" in
      cloudflare|adguard|quad9|off) want="$arg" ;;
      --status)  status_only="yes" ;;
      -h|--help) dns_usage; return 0 ;;
      *)         dns_usage; return 1 ;;
    esac
  done
  [[ $EUID -ne 0 ]] || die "Run tile-dns as your normal user, not root."
  current=$(dns_current)

  printf '\n   %sTILE DNS%s  %sin use: %s%s\n' "$CY" "$C0" "$DIM" "$(dns_label "$current")" "$C0"
  if [[ "$status_only" == yes ]]; then
    resolvectl status 2>/dev/null | sed -n '1,/^$/p' | sed 's/^/  /'
    return 0
  fi
  if [[ -z "$want" ]]; then
    echo
    note "DNS over TLS encrypts every name lookup, so the network or your ISP"
    note "can't see or change which sites you look up."
    pick_dns "$current" "current"
    want="$DNS_PROVIDER"
  fi
  if [[ "$want" == "$current" ]]; then
    ok "Already using $(dns_label "$want")."
    return 0
  fi
  sudo -v || die "sudo is needed to change DNS settings."

  # Machines installed before Tile 3.3: hand DNS over to systemd-resolved
  if ! systemctl is-enabled --quiet systemd-resolved 2>/dev/null; then
    sudo systemctl enable --now systemd-resolved
  fi
  link=$(readlink "$SYS/etc/resolv.conf" 2>/dev/null || true)
  if [[ "$link" != "$stub" && "$link" != "/run/systemd/resolve/stub-resolv.conf" ]]; then
    sudo ln -sf "$stub" "$SYS/etc/resolv.conf"
    restart_nm="yes"
  fi

  if [[ "$want" == off ]]; then
    sudo rm -f "$conf"
  else
    tmp=$(mktemp)
    write_dns_conf "$tmp" "$want"
    sudo mkdir -p "$(dirname "$conf")"
    sudo install -m 644 "$tmp" "$conf"
    rm -f "$tmp"
  fi
  sudo systemctl restart systemd-resolved
  if [[ "$restart_nm" == yes ]]; then
    note "Restarting NetworkManager, so the network reconnects briefly..."
    sudo systemctl restart NetworkManager
    sleep 4
  fi
  set_machine_env DNS_PROVIDER "$want"

  sleep 1
  if resolvectl query archlinux.org >/dev/null 2>&1; then
    ok "DNS: $(dns_label "$want") — lookups work."
  else
    warn "DNS: $(dns_label "$want") — but lookups are failing right now."
    warn "On Wi-Fi with a login page? Run: tile-dns off, log in, then switch back."
  fi
}
# =============================================================================
#  ENTRY POINT
# =============================================================================
install_usage() {
  cat <<EOF
Tile v$VERSION — Arch + Hyprland installer and updater

  bash tile.sh                     Install (run as root from the Arch ISO)
  bash tile.sh --update [opts]     Update this machine (what tile-update runs)
  bash tile.sh --apps              Add or remove apps (what tile-apps runs)
  bash tile.sh --dns [service]     Choose encrypted DNS (what tile-dns runs)
  bash tile.sh --render DIR [ENV]  Write Tile's files for this machine into DIR
  bash tile.sh --version           Print the version
EOF
}

case "${1:-}" in
  "")          ;;                                        # install, below
  --update)    shift; update_main "$@" || exit $?; exit 0 ;;
  --apps)      shift; apps_main "$@" || exit $?; exit 0 ;;
  --dns)       shift; dns_main "$@" || exit $?; exit 0 ;;
  --render)    render_mode "${2:?usage: tile.sh --render DIR [machine.env]}" "${3:-/etc/tile/machine.env}" || exit $?; exit 0 ;;
  --version)   echo "$VERSION"; exit 0 ;;
  -h|--help)   install_usage; exit 0 ;;
  *)           install_usage; exit 1 ;;
esac

# =============================================================================
#  PHASE 0 — BOOT SEQUENCE
# =============================================================================
printf '\e[2J\e[H'
glitch
printf '\e[2J\e[H'
banner

[[ $EUID -eq 0 ]] || die "Run as root (default on the Arch ISO)."

section "PHASE 0" "BOOT SEQUENCE"
printf '  '; typeout "Initializing tiling deployment core..."; printf '\n'; pause 0.2

[[ -d /sys/firmware/efi/efivars ]] || die "Not booted in UEFI mode. Enable UEFI and disable CSM/Legacy in BIOS."
FW_BITS=$(cat /sys/firmware/efi/fw_platform_size 2>/dev/null || echo "64")
ok "$(dots "Firmware" "UEFI ${FW_BITS}-bit")"

loadkeys "$KEYMAP"
ok "$(dots "Keymap" "$KEYMAP")"

curl -fsSI --max-time 8 https://archlinux.org >/dev/null 2>&1 || die "No uplink. Wi-Fi: iwctl -> station wlan0 connect \"SSID\""
ok "$(dots "Uplink" "archlinux.org reachable")"

timedatectl set-ntp true
ok "$(dots "Clock sync" "NTP enabled")"

umount -R /mnt 2>/dev/null || true
umount /tmp/winesp 2>/dev/null || true
cryptsetup close cryptroot 2>/dev/null || true
ok "$(dots "Workspace" "clean")"

# =============================================================================
#  PHASE 1 — SYSTEM SCAN & AUTO-DETECTION
# =============================================================================
section "PHASE 1" "SYSTEM SCAN"
select_profile

# =============================================================================
#  PHASE 2 — TARGET ACQUISITION & IDENTITY
# =============================================================================
section "PHASE 2" "TARGET ACQUISITION"

pick_keyboard
ok "Keyboard: ${CY}$KB_NAME${C0} (console $KEYMAP, desktop $XKB_LAYOUT)"
echo
pick_timezone
ok "Time zone: ${CY}$TIMEZONE${C0} (local time $(TZ="$TIMEZONE" date +%H:%M))"
echo

printf '  %sAvailable drives:%s\n' "$DIM" "$C0"
lsblk -dpno NAME,SIZE,MODEL,TRAN -e 7,11 | sed "s/^/    ${CY}►${C0} /"
echo
ask "Drive to ERASE and install on (e.g. /dev/nvme0n1): " DISK
[[ -b "$DISK" ]] || die "$DISK is not a block device."

ISO_DEV=$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null || true)
if [[ -n "$ISO_DEV" && "$ISO_DEV" == "$DISK"* ]]; then
  die "$DISK is the USB stick you booted from. Pick an internal drive."
fi

CONFIRM_WORD="ERASE"
if lsblk -lno FSTYPE,PARTTYPE "$DISK" | grep -qiE "ntfs|bitlocker|$MSR_GUID"; then
  echo
  lsblk -po NAME,SIZE,FSTYPE,LABEL,MODEL "$DISK" | sed 's/^/    /'
  warn "${YL}WINDOWS DETECTED on this drive!${C0}"
  warn "For dual boot, install Arch on a separate drive."
  CONFIRM_WORD="ERASE WINDOWS"
fi

echo
while true; do
  ask "Username [user]: " USERNAME
  USERNAME="${USERNAME:-user}"
  USERNAME="${USERNAME,,}"
  [[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] && break
  warn "Lowercase letters, digits, underscores, or dashes only (must start with a letter)."
done
ask "Display name [${USERNAME^}]: " FULLNAME
FULLNAME="${FULLNAME:-${USERNAME^}}"
ok "Operator: ${CY}${USERNAME}${C0} (${FULLNAME})"

echo
while true; do
  ask "Hostname [${DEFAULT_HOSTNAME}]: " HOSTNAME
  HOSTNAME="${HOSTNAME:-$DEFAULT_HOSTNAME}"
  HOSTNAME="${HOSTNAME,,}"
  [[ "$HOSTNAME" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]] && break
  warn "Letters, digits and dashes only (cannot start/end with a dash)."
done
ok "Hostname: ${CY}${HOSTNAME}${C0}"

echo
note "Snapshots save the system before and after every pacman update,"
note "so a bad update can be rolled back with snapper."
confirm SNAPSHOTS "Set up Btrfs snapshots?" y
if [[ "$SNAPSHOTS" == yes ]]; then ok "Snapshots: ${CY}on${C0} (snapper + snap-pac)"
else ok "Snapshots: ${DIM}off${C0}"; fi

echo
note "CachyOS's kernel is tuned for low latency (smoother frame times under load)."
note "It comes from CachyOS's own repository, signed with their key, and Arch's"
note "kernel stays installed as a second boot entry."
if [[ "$(kernel_default)" == cachyos ]]; then pick_kernel cachyos "recommended"; else pick_kernel arch "default"; fi
ok "Kernel: ${CY}$(kernel_label "$KERNEL")${C0}"

echo
mapfile -t DEF_APPS < <(default_apps)
pick_apps "${DEF_APPS[@]}"
need_chrome
read -ra SEL_APPS <<< "$APPS"
ok "Apps: ${CY}${#SEL_APPS[@]}${C0} selected"

echo
note "Secure DNS encrypts every name lookup (DNS over TLS), so the network"
note "or your ISP can't see or change which sites you look up."
pick_dns "$DEFAULT_DNS" "recommended"
ok "DNS: ${CY}$(dns_label "$DNS_PROVIDER")${C0}"

WIN_ESP=""
ADD_WINDOWS="no"
if [[ "$IS_LAPTOP" == "no" ]]; then
  mkdir -p /tmp/winesp
  while read -r part ptype; do
    [[ "${ptype,,}" == "$ESP_GUID" ]] || continue
    [[ "$part" == "$DISK"* ]] && continue
    if mount -o ro "$part" /tmp/winesp 2>/dev/null; then
      [[ -f /tmp/winesp/EFI/Microsoft/Boot/bootmgfw.efi ]] && WIN_ESP="$part"
      umount /tmp/winesp
    fi
    [[ -n "$WIN_ESP" ]] && break
  done < <(lsblk -lnpo NAME,PARTTYPE)

  echo
  if [[ -n "$WIN_ESP" ]]; then
    note "Windows boot manager found on $WIN_ESP"
    ask "Add Windows to the Arch boot menu? [Y/n]: " yn
    [[ "${yn,,}" == "n" ]] || ADD_WINDOWS="yes"
  else
    note "No Windows EFI found on other drives — use your motherboard boot menu for Windows."
  fi
fi

# ----------------------------- Assemble the build ----------------------------
SUBVOLS=(@ @home @log @pkg)
PKGS=("${COMMON_PKGS[@]}" "${MACHINE_PKGS[@]}")
SERVICES=("${COMMON_SERVICES[@]}" "${MACHINE_SERVICES[@]}")
mapfile -t FLATPAKS < <(only_flatpaks "${SEL_APPS[@]}")
mapfile -t SUITES < <(only_suites "${SEL_APPS[@]}")
if [[ "$SNAPSHOTS" == yes ]]; then
  SUBVOLS+=(@snapshots)
  PKGS+=("${SNAPSHOT_PKGS[@]}")
  SERVICES+=(snapper-cleanup.timer)
fi

DISK_BYTES=$(lsblk -bdno SIZE "$DISK")
DISK_GIB=$(( DISK_BYTES / 1024 / 1024 / 1024 ))
ZRAM_MIB=$(( RAM_MIB / 2 < 8192 ? RAM_MIB / 2 : 8192 ))

APP_NAMES=()
for f in "${SEL_APPS[@]}"; do APP_NAMES+=("$(app_name "$f")"); done

PLAN=(
  "Profile  : $MACHINE_LABEL"
  "Drive    : $DISK (~${DISK_GIB} GiB, ENTIRE DRIVE)"
  "  [1] EFI   1 GiB FAT32 -> /boot"
  "  [2] ROOT  ~$(( DISK_GIB - 1 )) GiB LUKS2 -> Btrfs"
  "            ${SUBVOLS[*]}"
  "Swap     : zram ~$(( ZRAM_MIB / 1024 )) GiB (compressed RAM)"
  "Snapshots: $( [[ $SNAPSHOTS == yes ]] && echo "snapper + snap-pac (keeps the last 10)" || echo "off")"
  "Hostname : $HOSTNAME"
  "Operator : $USERNAME (sudo) / root locked"
  "Desktop  : Hyprland / Waybar / 10 themes (5 dark + 5 light)"
  "Login    : greetd + tuigreet"
  "Firewall : ufw on (incoming blocked, outgoing allowed)"
  "DNS      : $(dns_label "$DNS_PROVIDER")"
  "Keyboard : $KB_NAME (console $KEYMAP, desktop $XKB_LAYOUT)"
  "Time zone: $TIMEZONE"
  "Locale   : English UI / ${FORMAT_LOCALE%%.*} formats (dates, numbers)"
  "Kernel   : $(kernel_label "$KERNEL")"
  "Cmdline  : $KERNEL_PARAMS"
)
wrap_into PLAN "Drivers  :" "${MACHINE_PKGS[@]}"
if (( ${#APP_NAMES[@]} > 0 )); then wrap_into PLAN "Apps     :" "${APP_NAMES[@]}"
else PLAN+=("Apps     : none (add later with tile-apps)"); fi
if [[ "$IS_LAPTOP" == "no" ]]; then
  PLAN+=("Windows  : $( [[ $ADD_WINDOWS == yes ]] && echo "in boot menu (read-only copy)" || echo "not in boot menu")")
fi
echo
box "DEPLOYMENT PLAN" "${PLAN[@]}"

echo
printf '  %s!! ALL DATA ON %s WILL BE DESTROYED !!%s\n\n' "$RD" "$DISK" "$C0"
ask "Type ${RD}${CONFIRM_WORD}${C0} to arm the deployment: " CONFIRM
[[ "$CONFIRM" == "$CONFIRM_WORD" ]] || die "Aborted by operator. Nothing was changed."
ok "${RD}Deployment ARMED${C0}"

# =============================================================================
#  PHASE 3 — CREDENTIALS
# =============================================================================
section "PHASE 3" "CREDENTIALS"
note "Disk encryption key — typed at every boot ($KB_NAME layout, $KEYMAP)."
ask_password "Encryption key" LUKS_PASS
ok "Encryption key stored in memory"
echo
note "Login password for '$USERNAME' (also unlocks lock screen + keyring)."
ask_password "User password" USER_PASS
ok "Credentials locked"

echo
cursor_off
for i in 3 2 1; do
  printf '\r  %sDEPLOYING IN %s%s%s ...  %s(Ctrl+C to abort)%s' "$YL" "$WH" "$i" "$YL" "$DIM" "$C0"
  sleep 1
done
printf '\r\e[K'
cursor_on

if [[ "$DISK" =~ [0-9]$ ]]; then PART="${DISK}p"; else PART="$DISK"; fi
ESP="${PART}1"
CRYPT="${PART}2"

# =============================================================================
#  PHASE 4 — DEPLOYMENT
# =============================================================================
# The step list is built first, so the [NN/TT] counter is always right.
STEPS=()
add_step() { STEPS+=("$1|$2|$3"); }   # hard|soft  label  function

add_step hard "Wiping + partitioning"    do_partition
add_step hard "Formatting EFI"           do_esp
add_step hard "Encrypting drive (LUKS2)" do_luks
add_step hard "Building Btrfs volumes"   do_btrfs
add_step hard "Syncing package keyring"  do_keyring
add_step hard "Installing base system"   do_pacstrap
add_step soft "Installing extras"        do_extras
[[ "$SNAPSHOTS" == yes ]]   && add_step hard "Configuring snapshots" do_snapper
add_step hard "Writing fstab"            do_fstab
add_step hard "Building Tile desktop"    do_desktop
add_step hard "Configuring system"       do_configure
[[ "$KERNEL" == cachyos ]]  && add_step soft "Installing CachyOS kernel" do_cachyos
add_step hard "Creating operator"        do_user
[[ "$ADD_WINDOWS" == yes ]] && add_step soft "Linking Windows boot" do_windows
add_step soft "Deploying Flatpak apps"   do_flatpaks
(( ${#SUITES[@]} > 0 ))     && add_step soft "Adding web apps" do_webapps
add_step hard "Finalizing"               do_finalize
TOTAL=${#STEPS[@]}

# Runs in the main shell after each step (steps themselves run in a subshell).
after_step() {
  case "$1" in
    do_luks)
      unset LUKS_PASS
      CRYPT_UUID=$(blkid -s UUID -o value "$CRYPT")
      ;;
    do_extras)
      [[ "$LAST_OK" == yes ]] || warn "Some extras were skipped — desktop remains functional."
      ;;
    do_user)
      unset USER_PASS
      ;;
    do_windows)
      [[ "$LAST_OK" == yes ]] || warn "Couldn't add Windows — use your motherboard boot menu instead."
      ;;
    do_flatpaks)
      FLATPAK_OK="$LAST_OK"
      ;;
    do_webapps)
      [[ "$LAST_OK" == yes ]] || warn "Some web apps couldn't be added — add them later with tile-apps."
      ;;
    do_cachyos)
      if [[ "$LAST_OK" != yes ]]; then
        KERNEL="arch"
        warn "The CachyOS kernel couldn't be installed. Arch's kernel is used; try later with: tile-kernel cachyos"
      fi
      ;;
  esac
  return 0
}

FLATPAK_OK="yes"
CRYPT_UUID=""
DEPLOY_START=$SECONDS
section "PHASE 4" "DEPLOYMENT"

for step in "${STEPS[@]}"; do
  IFS='|' read -r step_mode step_label step_fn <<< "$step"
  _run "$step_mode" "$step_label" "$step_fn"
  after_step "$step_fn"
done

ELAPSED=$(fmt_time $(( SECONDS - DEPLOY_START )))

# =============================================================================
#  PHASE 5 — COMPLETE
# =============================================================================
done_banner
echo
SUMMARY=(
  "Profile  : $MACHINE_LABEL"
  "Hostname : $HOSTNAME"
  "Operator : $USERNAME"
  "Keyboard : $KB_NAME / $TIMEZONE"
  "Desktop  : Hyprland (Tile) / 10 themes / scale 1 (tile-scaling)"
  "Snapshots: $( [[ $SNAPSHOTS == yes ]] && echo "on (baseline snapshot taken)" || echo "off")"
  "Kernel   : $(kernel_label "$KERNEL")"
  "Duration : $ELAPSED"
  "Log      : /var/log/arch-install.log"
)
box "DEPLOYMENT COMPLETE" "${SUMMARY[@]}"

NEXT=(
  "1. Remove the USB stick when the screen goes black"
  "2. Type your encryption key at the boot prompt"
  "3. Log in as '$USERNAME' on the Tile login screen"
  "4. SUPER+T: Theme menu | SUPER+Shift+T: Dark/Light toggle"
  "5. Wi-Fi, sound, battery: SUPER+I opens the control plane"
  "6. Keep everything up to date: tile-update"
  "7. Apps: tile-apps  |  Encrypted DNS: tile-dns"
)
n=8
if [[ "$FLATPAK_OK" == "no" || "$NVIDIA" == "yes" ]]; then
  NEXT+=("$n. Apps finish installing in the background once online"
         "   (watch: journalctl -fu flatpak-firstboot)")
  n=$(( n + 1 ))
fi
if [[ "$SNAPSHOTS" == yes ]]; then
  NEXT+=("$n. Snapshots: sudo snapper list"
         "   undo an update: sudo snapper undochange <pre>..<post>")
fi
echo
box "NEXT" "${NEXT[@]}"

if [[ -n "$WIN_ESP" ]]; then
  echo
  box "DUAL BOOT" \
    "* BIOS: put 'Linux Boot Manager' first in the boot order" \
    "* Windows clock off? Run in Windows (admin terminal):" \
    "  reg add HKLM\\System\\CurrentControlSet\\Control\\" \
    "  TimeZoneInformation /v RealTimeIsUniversal /d 1" \
    "  /t REG_DWORD /f"
fi
if [[ "$NVIDIA" == "yes" ]]; then
  NV_LINES=("* Check driver status: nvidia-smi")
  if [[ "$KERNEL" == cachyos ]]; then
    NV_LINES+=("* If CachyOS's NVIDIA module lags behind a driver update,"
               "  Arch's kernel boots until it catches up (tile-kernel)")
  fi
  if [[ "$HYBRID" == "yes" ]]; then
    NV_LINES+=("* Offload an app to the dGPU: prime-run <app>"
               "* Steam games pick the dGPU automatically")
  fi
  echo
  box "NVIDIA" "${NV_LINES[@]}"
elif [[ "$NOUVEAU" == "yes" ]]; then
  echo
  box "NVIDIA (NOUVEAU)" \
    "* Open-source nouveau + NVK driver is in use" \
    "* Legacy proprietary drivers for older cards: see the AUR"
fi

echo
ask "Press ${GR}ENTER${C0} to reboot into your new system (Ctrl+C to stay): " _
printf '\n  %sSee you on the other side.%s\n\n' "$CY" "$C0"
sleep 1
reboot
