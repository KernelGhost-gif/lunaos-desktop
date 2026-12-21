# Security baseline

This document explains the first hardening inputs in security/. They are reference inputs for a future LunaOS image, not a ready-to-boot configuration. The target Linux LTS branch and supported architectures have not yet been selected.

## Kernel configuration

security/kernel/lunaos-security.config is a Kconfig fragment. It enables the core security framework, SELinux, Landlock, seccomp, kernel lockdown, Yama, strict memory permissions, stack protection, memory initialization and module signature enforcement.

The intended LSM order is:

    landlock,lockdown,yama,integrity,selinux

SELinux is the primary system-wide mandatory access-control policy. The release image must ship a complete labeled policy and boot in enforcing mode. The fragment disables SELinux development/permissive support and the boot-time switch that can disable SELinux. Do not ship a permissive policy as a release workaround.

The fragment must be merged into the exact pinned upstream kernel tree with the kernel's merge_config.sh tooling. Review the resulting .config, check every requested symbol and unmet dependency, build the kernel, and verify the active LSM list on the running target. A text fragment passing the Python checker does not prove that Kconfig accepted or enabled every option.

Architecture-specific hardening, including ARM64 PAN/PXN/BTI/PAC or x86 SMEP/SMAP/IBT and the relevant Kconfig options, must be reviewed for every supported target. Do not copy architecture settings blindly between x86_64 and arm64.

## Boot chain

The reference kernel command line enables the intended LSM stack and kernel-lockdown confidentiality mode. A release image additionally needs:

- UEFI Secure Boot with a controlled key-enrollment and revocation process.
- Signed bootloader, kernel, initramfs and any boot-time policy artifacts.
- Kernel lockdown and forced module signature verification.
- TPM 2.0 measurements of firmware, bootloader, kernel, initramfs and security-relevant configuration where the platform supports it.
- Disk encryption with recovery and key-rotation procedures.
- dm-verity for immutable system partitions, with the root hash covered by authenticated boot/update metadata.
- A/B update slots with atomic activation, recovery and rollback protection.

Secure Boot authenticates the next stage; measured boot records measurements. Neither removes software vulnerabilities. TPM measurements do not stop a system from booting a modified image by themselves; they allow policy to detect the state and can gate secret release.

## Runtime sysctl policy

security/sysctl/99-lunaos-hardening.conf restricts kernel pointer disclosure, dmesg, perf events, ptrace and unprivileged BPF; disables kexec loading; disables set-user-ID core dumps; and enables protected hardlink, symlink, FIFO and regular-file behavior.

The sysctl file must be applied after confirming the matching kernel feature exists. Missing sysctl keys are an image integration error; the boot process must not silently ignore security-critical settings.

The file deliberately does not disable all user namespaces: ORBIT requires user namespaces for the rootless identity mapping design. The launcher must still validate the kernel's user-namespace behavior and apply a dedicated policy.

## App sandbox stack

The default app policy is intentionally restrictive:

- ORBIT container per app instance.
- Dedicated UID/GID, PID, mount, IPC, UTS and network namespaces.
- No network interface or route by default.
- No capabilities and no device nodes by default.
- Read-only application/system files, app-specific writable state and temporary space.
- SELinux app domain in enforcing mode.
- Landlock required, with ABI negotiation and explicit access masks.
- Per-profile seccomp allow-list, architecture validation and fail-closed behavior.
- CPU, memory, process and I/O limits before application code starts.

The example profile is a specification only. It is not loaded by a policy engine in this repository. The matching runtime and negative tests are roadmap work.

## fs-verity, IMA and IPE

dm-verity verifies read-only block devices. fs-verity verifies file contents on supported filesystems and can be combined with signature verification, IMA appraisal or policy enforcement. IMA appraisal is a candidate for enforcing signed executable content.

Integrity Policy Enforcement (IPE) is a promising additional kernel control because it can make decisions using immutable file properties, including dm-verity roots and fs-verity digests. However, current upstream documentation describes IPE as better suited to fixed-function systems and notes gaps for general-purpose package ecosystems and JIT-generated code. LunaOS will evaluate it only after package signing, file identity, JIT policy and key management are designed end to end. It is not enabled by this baseline.

## Update supply chain

Adopt The Update Framework (TUF) for metadata roles, threshold signatures, key rotation, expiry/freshness and rollback resistance. Root keys stay offline; online keys have limited roles; signing keys are separated by purpose. Each release should include an SBOM, provenance, source revision, toolchain identity, reproducible-build comparison and test results.

A compromised mirror must not be able to substitute arbitrary packages. A single compromised online key must not be sufficient to publish a release. A stale client must reject rollback and report when fresh metadata cannot be obtained.

## Evidence required before release

1. A Kconfig merge report and archived final .config for every architecture.
2. Boot evidence showing Secure Boot state, lockdown state and active LSM order.
3. SELinux enforcing-mode test and negative policy tests.
4. Landlock ABI negotiation tests and denied filesystem access tests.
5. Seccomp allow-list tests, including wrong-architecture rejection.
6. App-to-app and app-to-host isolation tests.
7. Resource exhaustion, process storm, descriptor, mount and cleanup tests.
8. dm-verity/fs-verity tamper tests, signature verification and rollback attempts.
9. TUF key-compromise, expiry, mirror substitution and recovery drills.
10. Independent security review of the privileged broker and app runtime.

A static policy check or successful CI run is not a substitute for these gates.
