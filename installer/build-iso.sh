#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
set -Eeuo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
OUT=${1:-"$ROOT/dist"}
WORK=$(mktemp -d -t lunaos-desktop-live.XXXXXXXX)
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT

[[ $EUID -eq 0 ]] || { echo "Run with sudo: sudo ./installer/build-iso.sh" >&2; exit 1; }
command -v lb >/dev/null || { echo "live-build is required." >&2; exit 1; }
[[ -x "$ROOT/installer/gui/build/lunaos-installer" ]] || { echo "Build the Qt installer first." >&2; exit 1; }
[[ -x "$ROOT/shell/build/lunaos-desktop" ]] || { echo "Build the LunaOS desktop shell first." >&2; exit 1; }

cd "$WORK"
lb config \
  --mode debian \
  --distribution trixie \
  --architectures amd64 \
  --binary-images iso-hybrid \
  --bootloader grub \
  --archive-areas "main contrib non-free-firmware" \
  --apt-recommends false \
  --debian-installer false \
  --security false \
  --linux-packages none \
  --initsystem systemd \
  --iso-application "LunaOS Desktop Installer" \
  --iso-publisher "LunaOS Project" \
  --iso-volume "LUNAOS_GUI_01" \
  --bootappend-live "boot=live components username=luna hostname=lunaos quiet"

mkdir -p config/package-lists config/includes.chroot/usr/local/bin \
  config/includes.chroot/usr/local/sbin config/includes.chroot/usr/share/lunaos/installer \
  config/includes.chroot/etc/skel config/includes.chroot/etc/systemd/system/getty@tty1.service.d \
  config/includes.chroot/etc/sudoers.d

cat > config/package-lists/lunaos-desktop.list.chroot <<'PACKAGES'
live-boot
live-config
live-config-systemd
systemd-sysv
sudo
whiptail
util-linux
parted
dosfstools
e2fsprogs
debootstrap
grub2-common
grub-pc-bin
grub-efi-amd64-bin
efibootmgr
network-manager
ca-certificates
linux-image-amd64
xserver-xorg
xinit
dbus-x11
libqt6core6
libqt6gui6
libqt6qml6
libqt6quick6
libqt6quickcontrols2-6
libqt6svg6
libqt6waylandcompositor6
qml6-module-qtquick
qml6-module-qtquick-controls
qml6-module-qtquick-layouts
qml6-module-qtquick-window
qml6-module-qtquick-templates
fonts-dejavu-core
PACKAGES

install -m 0755 "$ROOT/installer/gui/build/lunaos-installer" config/includes.chroot/usr/local/bin/lunaos-installer
install -m 0755 "$ROOT/installer/lib/lunaos-install" config/includes.chroot/usr/local/sbin/lunaos-install
install -m 0755 "$ROOT/installer/bin/lunaos-session" config/includes.chroot/usr/share/lunaos/installer/lunaos-session
install -m 0755 "$ROOT/shell/build/lunaos-desktop" config/includes.chroot/usr/share/lunaos/installer/lunaos-desktop

cat > config/includes.chroot/etc/skel/.bash_profile <<'PROFILE'
if [ "$(tty 2>/dev/null || true)" = "/dev/tty1" ] && [ -z "${LUNAOS_INSTALLER_STARTED:-}" ]; then
  export LUNAOS_INSTALLER_STARTED=1
  exec startx /usr/local/bin/lunaos-installer -- :0 vt1
fi
PROFILE

cat > config/includes.chroot/etc/systemd/system/getty@tty1.service.d/autologin.conf <<'GETTY'
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin luna --noclear %I $TERM
GETTY

cat > config/includes.chroot/etc/sudoers.d/lunaos-installer <<'SUDOERS'
Defaults:luna env_keep += "LUNAOS_DISK_ERASE_CONFIRM"
luna ALL=(root) NOPASSWD: /usr/local/sbin/lunaos-install
SUDOERS
chmod 0440 config/includes.chroot/etc/sudoers.d/lunaos-installer

lb build
ISO=$(find "$WORK" -maxdepth 1 -type f \( -name '*.hybrid.iso' -o -name 'live-image-amd64.hybrid.iso' \) | head -n 1)
[[ -n "$ISO" && -s "$ISO" ]] || { echo "live-build did not produce an ISO." >&2; exit 1; }
mkdir -p "$OUT"
cp "$ISO" "$OUT/lunaos-desktop-installer-amd64.iso"
sha256sum "$OUT/lunaos-desktop-installer-amd64.iso" > "$OUT/lunaos-desktop-installer-amd64.iso.sha256"
echo "Created $OUT/lunaos-desktop-installer-amd64.iso"
