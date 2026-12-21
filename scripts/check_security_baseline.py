#!/usr/bin/env python3
"""Static consistency checks for LunaOS hardening reference files.

This is not a kernel build, runtime security test, or sandbox certification.
"""
from __future__ import annotations

import json
import re
import sys
import tomllib
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]


def fail(message: str) -> None:
    print(f"FAIL: {message}", file=sys.stderr)
    raise SystemExit(1)


def read_text(relative: str) -> str:
    path = ROOT / relative
    try:
        return path.read_text(encoding="utf-8")
    except OSError as exc:
        fail(f"cannot read {relative}: {exc}")


def parse_kconfig(text: str) -> dict[str, str]:
    values: dict[str, str] = {}
    for line_number, line in enumerate(text.splitlines(), start=1):
        disabled = re.fullmatch(r"# (CONFIG_[A-Z0-9_]+) is not set", line.strip())
        if disabled:
            key, value = disabled.group(1), "n"
        else:
            match = re.fullmatch(r"(CONFIG_[A-Z0-9_]+)=(.*)", line.strip())
            if not match:
                continue
            key, value = match.groups()
        if key in values:
            fail(f"duplicate kernel setting {key} on line {line_number}")
        values[key] = value
    return values


def parse_sysctl(text: str) -> dict[str, str]:
    values: dict[str, str] = {}
    for line_number, line in enumerate(text.splitlines(), start=1):
        stripped = line.split("#", 1)[0].strip()
        if not stripped:
            continue
        if "=" not in stripped:
            fail(f"invalid sysctl line {line_number}")
        key, value = (part.strip() for part in stripped.split("=", 1))
        if key in values:
            fail(f"duplicate sysctl key {key} on line {line_number}")
        values[key] = value
    return values


def check_paths(paths: object, field: str) -> None:
    if not isinstance(paths, list) or not paths:
        fail(f"{field} must be a non-empty array")
    for value in paths:
        if not isinstance(value, str):
            fail(f"{field} entries must be strings")
        path = PurePosixPath(value)
        if not path.is_absolute() or value == "/" or ".." in path.parts:
            fail(f"{field} contains an unsafe path: {value!r}")


def main() -> None:
    kconfig = parse_kconfig(read_text("security/kernel/lunaos-security.config"))
    required_kernel = {
        "CONFIG_SECURITY": "y",
        "CONFIG_SECURITY_SELINUX": "y",
        "CONFIG_SECURITY_SELINUX_BOOTPARAM": "n",
        "CONFIG_SECURITY_SELINUX_DEVELOP": "n",
        "CONFIG_SECURITY_SELINUX_DISABLE": "n",
        "CONFIG_SECURITY_SELINUX_CHECKREQPROT_VALUE": "0",
        "CONFIG_SECURITY_LANDLOCK": "y",
        "CONFIG_SECURITY_YAMA": "y",
        "CONFIG_SECURITY_LOCKDOWN_LSM": "y",
        "CONFIG_LOCK_DOWN_KERNEL_FORCE_CONFIDENTIALITY": "y",
        "CONFIG_SECCOMP": "y",
        "CONFIG_SECCOMP_FILTER": "y",
        "CONFIG_HARDENED_USERCOPY": "y",
        "CONFIG_FORTIFY_SOURCE": "y",
        "CONFIG_STRICT_KERNEL_RWX": "y",
        "CONFIG_STRICT_MODULE_RWX": "y",
        "CONFIG_STACKPROTECTOR_STRONG": "y",
        "CONFIG_RANDOMIZE_BASE": "y",
        "CONFIG_INIT_ON_ALLOC_DEFAULT_ON": "y",
        "CONFIG_INIT_ON_FREE_DEFAULT_ON": "y",
        "CONFIG_BPF_UNPRIV_DEFAULT_OFF": "y",
        "CONFIG_MODULE_SIG": "y",
        "CONFIG_MODULE_SIG_FORCE": "y",
        "CONFIG_MODULE_SIG_ALL": "y",
        "CONFIG_DEBUG_FS": "n",
        "CONFIG_PROC_KCORE": "n",
        "CONFIG_KEXEC": "n",
    }
    for key, expected in required_kernel.items():
        actual = kconfig.get(key)
        if actual != expected:
            fail(f"{key} must be {expected!r}, found {actual!r}")

    expected_lsm = "landlock,lockdown,yama,integrity,selinux"
    if kconfig.get("CONFIG_LSM", "").strip('"') != expected_lsm:
        fail("CONFIG_LSM does not match the reviewed LunaOS LSM order")

    sysctls = parse_sysctl(read_text("security/sysctl/99-lunaos-hardening.conf"))
    required_sysctls = {
        "kernel.kptr_restrict": "2",
        "kernel.dmesg_restrict": "1",
        "kernel.perf_event_paranoid": "3",
        "kernel.yama.ptrace_scope": "2",
        "kernel.unprivileged_bpf_disabled": "1",
        "kernel.kexec_load_disabled": "1",
        "fs.suid_dumpable": "0",
        "fs.protected_hardlinks": "1",
        "fs.protected_symlinks": "1",
        "fs.protected_fifos": "2",
        "fs.protected_regular": "2",
        "net.core.bpf_jit_harden": "2",
    }
    for key, expected in required_sysctls.items():
        actual = sysctls.get(key)
        if actual != expected:
            fail(f"{key} must be {expected!r}, found {actual!r}")

    try:
        policy = tomllib.loads(read_text("security/policies/default-app.toml"))
    except tomllib.TOMLDecodeError as exc:
        fail(f"default app policy is not valid TOML: {exc}")

    try:
        manifest_schema = json.loads(read_text("security/policies/app-manifest.schema.json"))
    except json.JSONDecodeError as exc:
        fail(f"application manifest schema is not valid JSON: {exc}")
    permission_schema = manifest_schema.get("properties", {}).get("permissions", {})
    explicit_permissions = {
        "camera", "microphone", "screen_capture", "clipboard_read",
        "clipboard_write", "location", "notifications", "removable_devices",
    }
    if not explicit_permissions.issubset(set(permission_schema.get("required", []))):
        fail("application manifest schema must require every permission decision explicitly")
    permission_properties = permission_schema.get("properties", {})
    for permission in explicit_permissions:
        definition = permission_properties.get(permission, {})
        if definition.get("type") != "boolean" or definition.get("default") is not False:
            fail(f"application permission {permission} must be a boolean defaulting to denied")

    if policy.get("schema_version") != 1:
        fail("default app policy schema_version must be 1")
    if policy.get("trust_level") != "untrusted":
        fail("default app policy must classify the example as untrusted")

    isolation = policy.get("isolation", {})
    if isolation.get("backend") != "orbit" or isolation.get("network_mode") != "none":
        fail("default app policy must use ORBIT with network disabled")

    filesystem = policy.get("filesystem", {})
    check_paths(filesystem.get("read_only_paths"), "filesystem.read_only_paths")
    check_paths(filesystem.get("read_write_paths"), "filesystem.read_write_paths")
    if filesystem.get("host_paths") != []:
        fail("default app policy must not expose host paths")

    permissions = policy.get("permissions", {})
    if not permissions or any(value is not False for value in permissions.values()):
        fail("all default app permissions must be explicitly false")

    sandbox = policy.get("sandbox", {})
    if sandbox.get("landlock") != "required":
        fail("Landlock must be required by the default app policy")
    if not sandbox.get("seccomp_profile") or not sandbox.get("selinux_domain"):
        fail("default app policy must name a seccomp profile and SELinux domain")
    if sandbox.get("capabilities") != [] or sandbox.get("devices") != []:
        fail("default app policy must grant no capabilities or devices")
    if sandbox.get("inherited_descriptors") != []:
        fail("default app policy must inherit no descriptors")

    resources = policy.get("resources", {})
    if resources.get("memory_max_bytes", 0) <= 0:
        fail("a positive memory limit is required")
    if resources.get("pids_max", 0) < 2:
        fail("pids_max must permit the init process and at least one child")
    if not 1 <= resources.get("cpu_quota_percent", 0) <= 100:
        fail("cpu_quota_percent must be between 1 and 100")

    print("LunaOS static security baseline: PASS")
    print("Scope: reference configuration and example policy consistency only.")
    print("Not tested: Kconfig merge, kernel boot, SELinux, Landlock, seccomp, ORBIT or escape resistance.")


if __name__ == "__main__":
    main()
