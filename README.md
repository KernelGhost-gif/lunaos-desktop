# LunaOS Desktop

**Full LunaOS Desktop edition** combining the complete [LunaOS](https://github.com/KernelGhost-gif/lunaos) core (security policies, Rust enforcement crates, hardening configs, fuzzing, and hostile-kernel corpus) with the native **Qt 6 / QML / C++20 Wayland desktop shell** (`shell/`).

> The pure core repository without QML/desktop UI lives at [KernelGhost-gif/lunaos](https://github.com/KernelGhost-gif/lunaos).

## Repository layout

| Path | Purpose |
|---|---|
| `crates/` | Rust core crates (`luna-policyc`, `luna-portald`, `luna-egressd`, `luna-launchd`, `luna-sys`) |
| `shell/` | Native Qt 6 / QML / C++20 Wayland compositor shell and apps |
| `security/` | Kernel hardening & driver Kconfig fragments, boot policy, sysctls, and app manifest schemas |
| `scripts/` | `check_security_baseline.py` and `luna-pkg` compatibility helper |
| `docs/` | Architecture, threat model, roadmap, desktop UX, decisions, and hardware/apps compatibility |
| `tests/` | Hostile attack corpus |
| `fuzz/` | LibFuzzer targets and seed corpora |
| `.github/workflows/` | Core security/Rust/verification CI plus `qt-shell.yml` |

## Checks

### Static security baseline
```sh
python3 scripts/check_security_baseline.py
```

### Static QML shell validation
```sh
python3 shell/tests/validate_qml_shell.py
```

### Build Qt 6 / QML shell (Ubuntu 24.04 / Qt 6.4+)
```sh
cmake -S shell -B shell/build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build shell/build --parallel
```

## License

Original LunaOS project files in this repository are licensed under **GPL-3.0-only**; see [LICENSE](LICENSE).

## Graphical installer preview

A native Qt 6 / QML graphical installer preview is available under [`installer/`](installer/README.md). It shares the guarded whole-disk installation backend with the core LunaOS repository, builds hybrid BIOS/UEFI media, and has a QEMU live-boot screenshot workflow. The image installs a Debian 13-based preview, not a completed or security-certified LunaOS release; see the installer README for limitations.
