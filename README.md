# LunaOS Desktop

This repository contains **only the LunaOS desktop shell**: the native Qt 6 / QML / C++20 Wayland compositor, desktop applications, shell services, visual assets, packaging and shell-focused tests.

The operating-system and security core is maintained separately at [KernelGhost-gif/lunaos](https://github.com/KernelGhost-gif/lunaos). Core crates, kernel policy files and core fuzzing harnesses are intentionally not vendored or duplicated in this repository.

## Repository layout

| Path | Purpose |
|---|---|
| **shell/** | Native Qt 6 / QML / C++20 desktop shell and applications |
| **docs/DESKTOP_UX.md** | Desktop interaction, accessibility and visual design direction |
| **docs/ORBIT_INTEGRATION.md** | Contract for integrating the shell with the separately maintained runtime |
| **oss-fuzz/** | Google OSS-Fuzz project integration template and build files |
| **.github/workflows/** | Shell build, screenshot, ISO and fuzz-smoke CI |

## Build the desktop shell

~~~sh
sudo apt install cmake ninja-build g++ libssl-dev \
  qt6-base-dev qt6-declarative-dev qt6-wayland-dev qt6-svg-dev

cmake -S shell -B shell/build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build shell/build --parallel
~~~

## Validate the QML shell

~~~sh
python3 shell/tests/validate_qml_shell.py
~~~

## Run the desktop-entry parser tests

~~~sh
clang++ -std=c++20 -Wall -Wextra -Werror -pedantic \
  -Ishell/src/common shell/tests/desktop_entry_parser_test.cpp \
  -o /tmp/luna-desktop-entry-test
/tmp/luna-desktop-entry-test
~~~

## Fuzzing

A C++ libFuzzer target exercises the same bounded freedesktop .desktop parser used by the shell's application catalogue. The GitHub fuzz-smoke workflow runs it with AddressSanitizer and UndefinedBehaviorSanitizer. The oss-fuzz/ directory contains the project configuration, Dockerfile and build script intended for submission to Google OSS-Fuzz.

OSS-Fuzz service coverage is not active merely because these files are present. The project must be accepted into google/oss-fuzz, and oss-fuzz/project.yaml must be updated with a real maintainer Google-account email before submission.

## License

GPL-3.0-only. See LICENSE.
