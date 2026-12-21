# Hardware Drivers & App Compatibility

> **Status: architecture & tooling layer.** This document describes how LunaOS supports broad Linux hardware and third-party apps (Ubuntu, Debian, Flatpak, AppImage, legacy X11) without sacrificing its immutable root or default-deny boundaries.

## Hardware & Driver Support

LunaOS builds on a maintained upstream **Linux LTS kernel** paired with two reviewed Kconfig fragments:

- [`security/kernel/lunaos-security.config`](../security/kernel/lunaos-security.config) — hardening, LSM stacking, lockdown, and forced module signatures (`CONFIG_MODULE_SIG_FORCE=y`).
- [`security/kernel/lunaos-drivers.config`](../security/kernel/lunaos-drivers.config) — broad hardware enablement covering:
  - **Graphics:** Intel (`i915` / `xe`), AMD (`amdgpu`), Nouveau, `virtio-gpu`, `simpledrm`, Mesa/Vulkan userspace
  - **Storage:** NVMe, SATA/AHCI, VirtIO, SD/MMC
  - **Connectivity:** Intel (`iwlwifi`), Qualcomm (`ath11k`/`ath12k`), Realtek (`rtw89`, `r8169`), MediaTek (`mt7921e`), Bluetooth (`btusb`)
  - **Audio & Media:** Intel HDA, Realtek codecs, HDMI audio, Sound Open Firmware (SOF), USB audio, UVC webcams
  - **Peripherals:** xHCI/EHCI USB, USB4/Thunderbolt, HID/I2C-HID touchpads, ACPI battery/thermals

### Honest limits on drivers
- **Signed modules only:** Third-party out-of-tree kernel modules (such as NVIDIA's proprietary kernel driver) must be signed with a trusted LunaOS key or enrolled via UEFI MOK. Unsigned kernel modules are refused while kernel lockdown is enabled.
- **No Windows-only binary drivers:** Drivers without Linux kernel support cannot be loaded natively.
- **Firmware packages:** Non-free redistributable firmware (Wi-Fi/GPU/Bluetooth blobs) should be shipped in a separate signed, versioned, auditable firmware image.

## Third-Party App Support (Ubuntu, Debian, Flatpak, AppImage)

LunaOS keeps its core OS root immutable (`dm-verity`) and runs third-party ecosystems in isolated user-space layers — **never** by modifying the base OS tree directly:

| App format | How it runs | Isolation level |
|---|---|---|
| **Native LunaOS apps** | Signed package manifest + dedicated UID + seccomp/Landlock/SELinux | Highest (strictest policy) |
| **Flatpak (Flathub)** | Bubblewrap sandbox + XDG Desktop Portals + Wayland-native | High (portal-mediated) |
| **Ubuntu `.deb` / `apt`** | Isolated Ubuntu rootfs container (via Distrobox/Podman or ORBIT) with Wayland socket bridge | Compatibility container |
| **Debian `.deb` / `apt`** | Isolated Debian rootfs container (via Distrobox/Podman or ORBIT) with Wayland socket bridge | Compatibility container |
| **AppImage** | Read-only FUSE/mount inside a confined user namespace | Compatibility sandbox |
| **Legacy X11 apps** | Per-app isolated Xwayland satellite (never a shared unrestricted X11 server) | Isolated legacy boundary |

### CLI Helper (`scripts/luna-pkg`)

```sh
scripts/luna-pkg status                  # Show available runtimes & detected hardware
scripts/luna-pkg install-flatpak <id>    # Install an app via Flatpak (user scope)
scripts/luna-pkg ubuntu-exec <command>   # Run inside an isolated Ubuntu container
scripts/luna-pkg debian-exec <command>   # Run inside an isolated Debian container
scripts/luna-pkg list-drivers            # Inspect active DRM/net/audio/battery sysfs nodes
```

The wrapper **fails closed**: if `flatpak`, `distrobox`, or `podman` is missing, it explains what is missing rather than falling back to unsafe host modifications.
