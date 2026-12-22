#!/usr/bin/env python3
from pathlib import Path

root = Path(__file__).resolve().parents[2]
read = lambda p: (root / p).read_text()
qml = read("installer/gui/Main.qml")
cpp = read("installer/gui/main.cpp")
cmake = read("installer/gui/CMakeLists.txt")
installer = read("installer/lib/lunaos-install")
builder = read("installer/build-iso.sh")
session = read("installer/bin/lunaos-session")

checks = {
    "native Qt Quick application": "qt_add_executable(lunaos-installer main.cpp)" in cmake,
    "guided multi-step interface": "StackLayout" in qml and "SETUP JOURNEY" in qml,
    "real disk discovery": 'start("lsblk"' in cpp and "blockdevices" in cpp,
    "mounted drive exclusion": '"eligible", !mounted && !small' in cpp,
    "16 GiB minimum": "16.0 * 1024 * 1024 * 1024" in cpp,
    "safe preview blocks disk writes": "if (m_demo)" in cpp and "disk writes are disabled" in cpp,
    "explicit erase acknowledgement": "eraseConfirmed" in qml and "I understand that the selected disk will be erased." in qml,
    "destructive action warning": "All files and partitions on " in qml and "This action cannot be undone" in qml,
    "shared guarded backend": "LUNAOS_DISK_ERASE_CONFIRM" in installer and 'lsblk -dnro TYPE' in installer,
    "hybrid boot media": "iso-hybrid" in builder and "--bootloader grub-pc" in builder,
    "desktop runtime included": "lunaos-desktop" in builder and "lunaos-installer" in builder,
    "Wayland session wrapper": "lunaos-desktop --socket-name" in session,
    "preview status disclosed": "not yet delivered by this preview" in installer,
}
failed = [name for name, ok in checks.items() if not ok]
for name, ok in checks.items():
    print(f"{'PASS' if ok else 'FAIL'} {name}")
if failed:
    raise SystemExit(f"{len(failed)} graphical installer checks failed")
