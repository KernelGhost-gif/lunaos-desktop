#!/usr/bin/env python3
"""Static contract checks for the LunaOS Qt 6 / QML desktop shell.

Runs without Qt installed to verify CMake listings, file existence,
SVG well-formedness, and balanced braces in QML/C++ sources.
"""
from __future__ import annotations

import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    raise SystemExit(1)


def check_balanced_braces(path: Path) -> None:
    text = path.read_text(encoding="utf-8")
    # Single-pass strip of comments and string literals so URLs like image:// stay intact.
    pattern = re.compile(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|//[^\n]*|/\*.*?\*/', flags=re.S)
    cleaned = pattern.sub(lambda m: "" if m.group(0).startswith(("/",)) else '""', text)
    depth = 0
    for ch in cleaned:
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth < 0:
                fail(f"{path.relative_to(SHELL)}: unexpected '}}'")
    if depth != 0:
        fail(f"{path.relative_to(SHELL)}: unbalanced braces (depth={depth})")


def main() -> None:
    cmake_path = SHELL / "CMakeLists.txt"
    if not cmake_path.is_file():
        fail("shell/CMakeLists.txt is missing")
    cmake_text = cmake_path.read_text(encoding="utf-8")

    # Verify every QML, C++, and resource file referenced in CMakeLists.txt exists.
    refs = re.findall(r"\b((?:qml|src)/[A-Za-z0-9_./-]+\.(?:qml|cpp|h|svg))", cmake_text)
    if not refs:
        fail("no QML/C++ file references found in CMakeLists.txt")
    for rel in refs:
        target = SHELL / rel
        if not target.is_file():
            fail(f"CMakeLists.txt references missing file: {rel}")

    # Verify all QML/C++ files under shell/ have balanced braces.
    qml_files = sorted(SHELL.rglob("*.qml"))
    cpp_files = sorted(list(SHELL.rglob("*.cpp")) + list(SHELL.rglob("*.h")))
    if not qml_files or not cpp_files:
        fail("expected both QML and C++ source files under shell/")

    for path in qml_files + cpp_files:
        check_balanced_braces(path)

    # Verify every QML file compiles clean TapHandler bindings and SVGs parse as XML.
    svg_files = sorted(SHELL.rglob("*.svg"))
    if not svg_files:
        fail("expected SVG assets under shell/qml/assets/")
    for qml in qml_files:
        qtext = qml.read_text(encoding="utf-8")
        for m in re.finditer(r"TapHandler\s*\{\s*if\s*\(", qtext):
            fail(f"{qml.relative_to(SHELL)}: TapHandler missing 'onTapped:' before statement")
        for m in re.finditer(r"font\.pixelSize:\s*\d+\.\d+", qtext):
            fail(f"{qml.relative_to(SHELL)}: font.pixelSize must be an integer ({m.group(0)})")
    for svg in svg_files:
        try:
            ET.parse(svg)
        except ET.ParseError as exc:
            fail(f"invalid SVG {svg.relative_to(SHELL)}: {exc}")

    # Check relative SVG/image references in QML resolve to real files.
    for qml in qml_files:
        text = qml.read_text(encoding="utf-8")
        for match in re.findall(r'"(\.\./assets/(?:app-icons|icons|wallpapers)/[A-Za-z0-9_./-]+\.svg)"', text):
            resolved = (qml.parent / match).resolve()
            if not resolved.is_file():
                fail(f"{qml.relative_to(SHELL)} references missing asset: {match}")
        for icon in re.findall(r'"image://lunaos-icons/([a-z0-9-]+)"', text):
            icon_path = SHELL / "qml" / "assets" / "icons" / f"{icon}.svg"
            if not icon_path.is_file():
                fail(f"{qml.relative_to(SHELL)} references missing icon: {icon}.svg")

    # Guard regressions in terminal interactivity and window input isolation.
    terminal = (SHELL / "qml" / "pages" / "TerminalPage.qml").read_text(encoding="utf-8")
    terminal_service = (SHELL / "src" / "common" / "TerminalService.cpp").read_text(encoding="utf-8")
    app_window = (SHELL / "qml" / "windows" / "AppWindow.qml").read_text(encoding="utf-8")
    external_chrome = (SHELL / "qml" / "components" / "WindowChrome.qml").read_text(encoding="utf-8")
    if "forkpty" not in terminal_service or "sendInput" not in terminal:
        fail("Terminal must use an interactive PTY and forward user input")
    if "echoMode: terminalService.inputEchoEnabled ? TextInput.Normal : TextInput.Password" not in terminal:
        fail("Terminal must mask input while the PTY has echo disabled")
    if "enabled: root.active" not in app_window or "onPressed: root.activated()" not in app_window:
        fail("Inactive app windows must not accept content input and clicks must activate the top window")
    if "opacity: 1" not in app_window or "property: \"opacity\"; to: 1" in app_window:
        fail("Application windows must be opaque during updates and activation")
    if "dragStartX + translation.x" not in external_chrome:
        fail("External window dragging must apply translation from a fixed drag origin")
    window_model = (SHELL / "src" / "common" / "WindowModel.cpp").read_text(encoding="utf-8")
    if "resizeWindow" not in window_model or "windows.resizeWindow" not in external_chrome:
        fail("External Wayland windows must support resize operations")
    account_helper = (SHELL / "packaging" / "scripts" / "lunaos-account-helper").read_text(encoding="utf-8")
    account_service = (SHELL / "src" / "common" / "AccountService.cpp").read_text(encoding="utf-8")
    if "useradd" not in account_helper or "getpwnam" not in account_service or "pam_authenticate" not in account_service:
        fail("Linux accounts must use system users and PAM rather than a shell-only account database")
    if "accounts.json" in account_service:
        fail("Shell-local accounts.json storage must not be used")
    if "os.chmod(PRIMARY_FILE.parent, 0o755)" not in account_helper:
        fail("The primary Linux identity marker must be readable by the unprivileged desktop")
    desktop_surface = (SHELL / "qml" / "desktop" / "DesktopSurface.qml").read_text(encoding="utf-8")
    if re.search(r"\bDesktopWidgets\s*\{", desktop_surface):
        fail("Desktop dashboard widgets must not be rendered on the desktop surface")
    terminal_smoke = (SHELL / "tests" / "terminal_service_smoke.cpp").read_text(encoding="utf-8")
    if "stty -echo" not in terminal_smoke or "LUNAOS_PTY_SMOKE_OK" not in terminal_smoke:
        fail("Terminal PTY smoke test must verify both input echo state and command output")

    # Verify Compositor loads QtWayland.Compositor and main.cpp loads its QRC URL.
    comp_text = (SHELL / "qml" / "Compositor.qml").read_text(encoding="utf-8")
    if "WaylandCompositor" not in comp_text or "XdgShell" not in comp_text or "defaultSeat" not in comp_text:
        fail("Compositor.qml must define WaylandCompositor, XdgShell and use its default seat")
    if "window: Window {" not in comp_text or "sizeFollowsWindow: true" not in comp_text:
        fail("WaylandOutput must be explicitly attached to the compositor QQuickWindow")
    main_text = (SHELL / "src" / "main.cpp").read_text(encoding="utf-8")
    if "wayland-client-smoke" not in main_text or "windows.rowCount() > 0" not in main_text:
        fail("A connected external Wayland client must be tested through the compositor")
    if "qrc:/qt/qml/LunaOS/qml/Compositor.qml" not in main_text:
        fail("main.cpp must load qrc:/qt/qml/LunaOS/qml/Compositor.qml")

    print(f"LunaOS Qt/QML shell static validation: PASS ({len(qml_files)} QML, {len(cpp_files)} C++, {len(svg_files)} SVG)")


if __name__ == "__main__":
    main()
