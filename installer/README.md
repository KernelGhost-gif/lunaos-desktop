# LunaOS graphical installer preview

This directory builds a **graphical, bootable x86-64 installer ISO**. The live environment launches a native Qt 6 / QML installer with an original LunaOS visual system: atmospheric navy surfaces, mineral teal and violet accents, a guided setup rail, disk cards, account setup, destructive-operation review, and live installation progress.

The installer uses `lsblk` to enumerate whole disks, excludes mounted or undersized targets, and requires a separate erase acknowledgement. The `--demo` mode uses an in-memory QEMU disk entry and never invokes the privileged backend.

> **Preview status:** the installed system is a Debian 13 (Trixie) base with the LunaOS Qt desktop shell. The custom LunaOS kernel, integrated SELinux/Landlock/seccomp application runtime, signed verified-boot chain, dm-verity root, and A/B updater are not yet delivered. Some desktop surfaces remain preview implementations. This is not a security-certified operating system.

## Build

On Ubuntu 24.04 x86-64:

```sh
sudo apt-get update
sudo apt-get install cmake ninja-build g++ libssl-dev \
  qt6-base-dev qt6-declarative-dev qt6-wayland-dev qt6-svg-dev \
  live-build debootstrap xorriso squashfs-tools grub-pc-bin \
  grub-efi-amd64-bin mtools dosfstools
cmake -S shell -B shell/build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build shell/build --parallel
cmake -S installer/gui -B installer/gui/build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build installer/gui/build --parallel
sudo ./installer/build-iso.sh
```

The output is `dist/lunaos-desktop-installer-amd64.iso`, with a SHA-256 checksum. Installing the target system requires internet access to download Debian packages.

## Safe preview

```sh
xvfb-run -a -s "-screen 0 1440x900x24" \
  ./installer/gui/build/lunaos-installer --demo \
  --screenshot lunaos-installer-preview.png
```

## Validation

GitHub Actions builds the shell and installer, runs static safety checks, captures the real Qt window in safe preview mode, builds the hybrid ISO, boots the ISO in UEFI QEMU against a disposable virtual disk, and uploads both screenshots alongside the ISO.

The QEMU smoke test verifies that the live installer screen is visible. It does **not** perform a full destructive installation. Never point the installer at a real disk during tests.

## Disk layout

The installer uses GPT with a BIOS boot partition, an EFI System Partition, and an ext4 root partition. It accepts only whole disks of at least 16 GiB and refuses mounted targets. **The selected disk is fully erased.** Back up important data before installing.

## License

Original LunaOS project files in this repository are GPL-3.0-only. Third-party packages retain their own licenses.
