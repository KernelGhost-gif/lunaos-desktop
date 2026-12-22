#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
set -Eeuo pipefail
ISO=${1:?usage: installer-qemu-smoke.sh IMAGE.iso [SCREENSHOT.png]}
SCREENSHOT=${2:-screenshots/lunaos-installer.png}
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
mkdir -p "$(dirname "$SCREENSHOT")"
command -v qemu-system-x86_64 >/dev/null
command -v socat >/dev/null
command -v python3 >/dev/null
OVMF=$(find /usr/share/OVMF /usr/share/ovmf -type f \( -name 'OVMF_CODE_4M.fd' -o -name 'OVMF_CODE.fd' \) 2>/dev/null | head -n 1)
[[ -n "$OVMF" ]] || { echo 'OVMF firmware was not found.' >&2; exit 1; }
WORK=$(mktemp -d)
MON="$WORK/monitor.sock"
DISK="$WORK/test-disk.img"
RAW="$WORK/installer.ppm"
LOG="$WORK/qemu.log"
truncate -s 24G "$DISK"
qemu-system-x86_64 \
    -machine q35,accel=tcg -m 3072 -smp 2 \
    -bios "$OVMF" \
    -drive "if=virtio,file=$DISK,format=raw" \
    -cdrom "$ISO" -boot order=d \
    -display vnc=127.0.0.1:2 \
    -monitor "unix:$MON,server,nowait" \
    -serial none \
    -netdev user,id=net0 -device virtio-net-pci,netdev=net0 \
    -no-reboot -no-shutdown >"$LOG" 2>&1 &
QEMU_PID=$!
cleanup() { kill "$QEMU_PID" 2>/dev/null || true; wait "$QEMU_PID" 2>/dev/null || true; rm -rf "$WORK"; }
trap cleanup EXIT
for _ in $(seq 1 60); do
    [[ -S "$MON" ]] && break
    kill -0 "$QEMU_PID" 2>/dev/null || { cat "$LOG"; exit 1; }
    sleep 1
done
[[ -S "$MON" ]] || { cat "$LOG"; echo 'QEMU monitor did not start.' >&2; exit 1; }
# Give UEFI, the live kernel, systemd, and the installer session time to start.
sleep "${LUNAOS_QEMU_BOOT_WAIT:-120}"
printf 'screendump %s\n' "$RAW" | socat - "UNIX-CONNECT:$MON" >/dev/null
[[ -s "$RAW" ]] || { cat "$LOG"; echo 'QEMU did not produce a framebuffer screenshot.' >&2; exit 1; }
python3 - "$RAW" "$SCREENSHOT" <<'PY'
from PIL import Image
import sys
source, target = sys.argv[1:]
image = Image.open(source).convert("RGB")
if image.width < 640 or image.height < 400:
    raise SystemExit(f"unexpected framebuffer dimensions: {image.size}")
sample = image.resize((160, 100))
pixels = list(sample.getdata())
non_dark = sum(1 for r, g, b in pixels if max(r, g, b) > 35) / len(pixels)
unique = len(set(pixels))
if non_dark < 0.08 or unique < 16:
    raise SystemExit(f"installer framebuffer appears blank (non-dark={non_dark:.1%}, unique={unique})")
image.save(target)
print(f"QEMU screenshot: {target} ({image.width}x{image.height}, non-dark={non_dark:.1%}, colors={unique})")
PY
