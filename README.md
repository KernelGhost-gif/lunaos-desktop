# LunaOS Desktop

Native **Qt 6 / QML / C++20 Wayland compositor shell** for [LunaOS](https://github.com/KernelGhost-gif/lunaos).

## Architecture & Integration

- **Core OS & Security Foundations:** [KernelGhost-gif/lunaos](https://github.com/KernelGhost-gif/lunaos) (`luna-policyc`, `luna-portald`, `luna-egressd`, `luna-launchd`, `luna-sys`, kernel hardening, and security policies).
- **Desktop Shell (`shell/`):** Unprivileged Wayland compositor (`WaylandCompositor`, `XdgShell`, `XdgDecorationManagerV1`), frosted glass UI, dock, menu bar, Control Center, Spotlight, and native QML apps.
- **Hardware & App Compatibility:** [docs/HARDWARE_AND_APPS.md](docs/HARDWARE_AND_APPS.md) and [scripts/luna-pkg](scripts/luna-pkg) for Flatpak, isolated Ubuntu/Debian containers, AppImage, and per-app Xwayland.

## Build & Run (Ubuntu 24.04 / Qt 6.4+)

```sh
cmake -S shell -B shell/build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build shell/build --parallel
```

## Static Validation

```sh
python3 shell/tests/validate_qml_shell.py
```
