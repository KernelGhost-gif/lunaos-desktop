# LunaOS threat model

## Status and scope

This is the initial system threat model. It must be updated whenever the boot chain, app model, kernel configuration, permission broker or update system changes. The controls listed as targets are not yet implemented by this repository.

## Assets

- Integrity and availability of the kernel, boot chain and system image.
- Confidentiality and integrity of each user's files, credentials, messages and application state.
- Isolation between apps and between user sessions.
- Integrity of signed packages, app manifests, update metadata and release artifacts.
- Firmware, disk-encryption and update-signing keys.
- Microphone, camera, screen, keyboard, clipboard, network and attached-device access.
- System availability and responsiveness under malicious resource consumption.
- Audit records needed to investigate an incident.

## Adversaries

1. A malicious or compromised desktop application.
2. A malicious document, media file, browser page, archive or plugin processed by an otherwise trusted app.
3. A local unprivileged user attempting to observe or modify another app or user.
4. A remote network attacker attempting exploitation, credential theft, replay or denial of service.
5. A compromised package mirror, build worker, CI credential or update server.
6. A malicious or compromised app repository maintainer.
7. A privileged local attacker attempting to load kernel code, alter boot state or access memory.
8. A malicious or compromised peripheral or DMA-capable device.
9. A compromised firmware, CPU microcode or hardware trust anchor.

## Security goals

- A compromised app is confined to its own data, explicitly granted resources and bounded resource budget.
- Apps cannot infer or access other apps' memory, files, credentials or IPC by default.
- Applications cannot change kernel state, mount host filesystems, create host namespaces, load code into the kernel, ptrace unrelated processes or access debugging interfaces.
- Network and device permissions are absent by default and cannot be granted by an app itself.
- The system boots only an authorized kernel and system image, and updates cannot be silently rolled back.
- Package authenticity and freshness are checked before installation.
- A compromised mirror or one compromised online signing key cannot authorize arbitrary software.
- The UI cannot bypass a denial or mint permissions; all grants are checked by a separate broker.
- Missing enforcement support causes an untrusted application launch to fail rather than fall back to weaker isolation.

## Security invariants

1. No desktop component runs as root.
2. Every app has a unique OS identity and a separate ORBIT sandbox.
3. No app starts with ambient capabilities or inherited privileged descriptors.
4. The host filesystem and another app's data are not mounted inside an app sandbox.
5. Network access is off by default; no host networking, DNS or route is inherited implicitly.
6. The filesystem view is read-only except for app-specific state and explicit user grants.
7. SELinux is enforcing. Permissive mode is development-only and must never appear in a release image.
8. Landlock is required for the application filesystem policy. Unsupported or underspecified policies fail closed.
9. Seccomp validates the audit architecture and uses a per-profile allow-list. A broad deny-list is not an acceptable final app boundary.
10. The seccomp filter, Landlock rules and SELinux domain are installed before untrusted app code executes.
11. cgroup limits exist before the app is released from its launch handshake.
12. User-selected files are passed as narrowly scoped file descriptors rather than exposing their parent directories.
13. Revoking a brokered device/session closes its access path and terminates or reconfigures dependent streams.
14. Updates must pass signature, digest, metadata freshness and rollback checks before activation.
15. Release signing keys are isolated from ordinary source code and build jobs.
16. CI results distinguish unit tests, kernel integration tests, privileged VM tests, fuzzing and independent security review.

## Assumptions and limitations

- The kernel, firmware and hardware implement their published isolation properties. A kernel exploit, malicious firmware or broken CPU/MMU can defeat many software boundaries.
- Secure Boot authenticates boot components but does not make those components vulnerability-free.
- TPM measurements record boot state; they do not themselves prevent a compromised system from booting. Secrets should be sealed to expected measurements and released only after local policy checks.
- Namespaces and containers share a kernel. They reduce exposure but cannot provide the same kernel boundary as a separately virtualized machine.
- Landlock cannot restrict every filesystem-related operation and does not replace SELinux, DAC, namespaces or a careful mount layout.
- Seccomp reduces the syscall attack surface but is not a substitute for memory safety or kernel hardening.
- Side channels, speculative-execution behavior, malicious peripheral firmware and physical attacks require hardware-specific assessment.
- Denial of service can never be eliminated completely; resource controls reduce blast radius.
- A compromised authorized release-signing threshold can still publish malicious updates.
- IPE's trust model is not yet the general-purpose package trust solution for LunaOS. Its use must be based on an explicit package-signing and executable-integrity design.

## Out of scope for the initial desktop threat model

- Nation-state physical attacks against the device and invasive chip-level attacks.
- Protection against a fully compromised kernel or malicious firmware already trusted by Secure Boot.
- Confidentiality against all microarchitectural side channels.
- Guaranteed availability under power loss, hardware failure or a network-wide denial-of-service.
- Enterprise fleet remote attestation and policy orchestration until that subsystem has a separate threat model.

## Required validation

Before calling a release secure enough for general use, require:

- Kernel configuration merge and boot verification on every supported architecture.
- SELinux policy tests, enforcing-mode checks and negative authorization tests.
- Landlock and seccomp positive/negative integration tests for each app profile.
- Tests that prove app A cannot see app B's files, processes, sockets, environment or shared-memory objects.
- Resource-exhaustion, descriptor-leak, process-storm and namespace-escape tests in disposable VMs.
- Malformed package/archive, symlink, hardlink and TOCTOU tests against the package installer.
- Secure Boot, module signature, dm-verity, update rollback and recovery tests.
- Fuzzing of parsers, IPC protocols, package installation and privileged broker interfaces.
- Independent review of the privileged TCB and external penetration testing.

A green CI run is necessary but insufficient. No release may claim “unbreakable,” “the most secure,” or “escape-proof.”
