# LunaOS Desktop Shell (`shell/`)

Native **Qt 6 / QML / C++20 Wayland compositor** for LunaOS, structured after the same Qt 6 architecture as `brainos-desktop`.

> **Design note:** The shell delivers a polished, macOS-caliber desktop experience (thin translucent top menu bar, floating parabolic glass dock, rounded windows with left-aligned traffic-light controls, Spotlight search, Control Center, and vibrancy sidebars) using original LunaOS visual assets and zero Apple trademarks. The shell runs unprivileged and never enforces security boundaries itself. The OS/security core is maintained separately in [KernelGhost-gif/lunaos](https://github.com/KernelGhost-gif/lunaos); this repository does not vendor or duplicate those core crates.

## Structure

- `CMakeLists.txt` — Qt 6.4+ CMake build (`Core`, `Gui`, `Qml`, `Quick`, `QuickControls2`, `WaylandCompositor`)
- `src/main.cpp` — Compositor entrypoint with `--socket-name`, `--preview-windows`, and `--screenshot <path>` support
- `src/common/` — `LunaState`, `PermissionBrokerModel`, `WindowModel`, `IconProvider`
- `qml/Compositor.qml` — `WaylandCompositor`, `XdgShell`, `XdgDecorationManagerV1`, `WaylandOutput`
- `qml/theme/Theme.qml` — Singleton design tokens (Dark & Light, 4 accent palettes, reduced transparency & reduced motion)
- `qml/system/` — `MenuBar.qml`, `ControlCenter.qml`, `Spotlight.qml`, `PermissionDialog.qml`
- `qml/dock/Dock.qml` — Floating frosted glass dock with hover magnification & running indicators
- `qml/windows/AppWindow.qml` — Rounded window frame with left-aligned traffic-light controls & corner resize
- `qml/pages/` — `PrivacyCenterPage.qml`, `FilesPage.qml`, `TerminalPage.qml`, `SettingsPage.qml`, `AboutPage.qml`
- `qml/assets/` — Original LunaOS crescent mark, SVG wallpapers (*Midnight Tide*, *Lunar Horizon*, *Silver Mist*), and vector icons
- `packaging/` — `lunaos-session` wrapper and hardened systemd unit (`NoNewPrivileges=yes`, `ProtectSystem=strict`)

## Build on Linux (Qt 6.4+)

```sh
sudo apt install cmake ninja-build g++ \
  qt6-base-dev qt6-declarative-dev qt6-wayland-dev qt6-wayland-dev-tools

cmake -S shell -B shell/build -G Ninja
cmake --build shell/build
```

## Capture a live compositor screenshot

```sh
QT_QPA_PLATFORM=offscreen ./shell/build/lunaos-desktop \
  --preview-windows \
  --screenshot lunaos-desktop.png \
  --screenshot-delay 2600
```

## Static validation (no Qt required)

```sh
python3 shell/tests/validate_qml_shell.py
```


## Shell fuzzing

The freedesktop desktop-entry parser is shared with the fuzz target under shell/fuzz and built by the Google OSS-Fuzz integration under the repository's oss-fuzz directory. The regular CI workflow also runs parser unit tests and a short libFuzzer sanitizer campaign.
