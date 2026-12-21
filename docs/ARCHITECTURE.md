# LunaOS architecture

## Design target

LunaOS is a Linux desktop OS in which the application boundary is a kernel-enforced boundary, not a visual permission prompt. The desktop should be polished, but the shell is unprivileged and never enforces security itself.

This is the target architecture, not a description of a completed product. This repository currently contains no bootable image or runtime implementation.

## Trust zones

1. **Firmware and hardware.** UEFI Secure Boot, firmware updates, TPM 2.0 measurements, CPU/MMU isolation and IOMMU/DMA remapping where supported.
2. **Boot trust chain.** A signed bootloader verifies the kernel and initramfs. Kernel lockdown and signed-module enforcement prevent runtime modification of the trusted kernel. Measured boot records state; remote attestation is optional and must not leak user data.
3. **Kernel enforcement.** Linux namespaces, cgroup v2, SELinux MAC, Landlock, seccomp-BPF, capabilities, LSM hooks and memory-protection mitigations enforce process boundaries.
4. **Privileged control plane.** A minimal app-launch broker translates signed app manifests into ORBIT and kernel policy. It accepts typed, bounded requests, not arbitrary shell commands or mount operations.
5. **Per-app execution.** Each app instance receives a unique unprivileged identity, private mount/PID/IPC/UTS/network namespaces, a dedicated cgroup, a private root filesystem and narrowly scoped permissions.
6. **Desktop session.** The compositor, shell, settings app and permission UI run without root. Untrusted apps communicate with sensitive host services only through restricted portals.
7. **Applications and data.** Packages are signed and verified. App data is private to the app identity and encrypted at rest where appropriate.

## Application launch path

    Signed package + signed app manifest
                    |
                    v
         Unprivileged desktop shell
                    |
          typed launch / permission request
                    |
                    v
         Narrow privileged app broker
             |                 |
             | verify policy   | audit decision
             v                 v
          ORBIT runtime      append-only audit log
                    |
                    v
          Linux isolation boundary
          - user + PID + mount + IPC + UTS namespaces
          - network namespace (no route by default)
          - cgroup v2 resource limits
          - private OverlayFS root
                    |
                    v
          SELinux domain + Landlock rules + seccomp allow-list
                    |
                    v
              Application entry point

The diagram shows the intended end state. The existing ORBIT prototype does not yet implement every item in this chain. See ORBIT integration.

## One app, one isolation identity

The default policy is one sandbox and one OS identity per installed app, with separate sandbox instances for separate app sessions when practical. Never use a shared UID for unrelated apps. An app must not see another app's process, memory, files, IPC endpoints, credentials, network namespace or writable overlay.

The launcher should:

- Validate a signed manifest and resolve its immutable package digest before launch.
- Allocate a dedicated UID/GID and SELinux domain. The app must have no ambient Linux capabilities.
- Create a fresh mount namespace with private propagation, a read-only system view and an app-specific writable data directory.
- Start one ORBIT container for the app instance and attach it to CPU, memory, process and I/O controls in cgroup v2.
- Use a private network namespace with no veth, route or DNS by default. Network permission must be explicit and implemented by a narrowly scoped broker/firewall rule.
- Install a per-app seccomp allow-list after architecture validation. The filter must deny unknown syscalls, namespace creation, privilege transitions and unnecessary kernel attack-surface interfaces unless a reviewed profile proves they are needed.
- Apply Landlock restrictions before executing app code. Each child process inherits the restrictions; additional restrictions may be stacked, but a running process must not be able to broaden them.
- Close all unintended inherited file descriptors and pass approved files/devices as explicit descriptors.
- Fail closed when a required kernel facility is missing or the profile cannot be enforced.

A container is not a complete security boundary against kernel vulnerabilities. The design combines independent controls and keeps the host kernel attack surface small.

## Filesystem and integrity model

- The immutable operating-system root is mounted read-only and verified with dm-verity. A signed manifest authenticates the root hash.
- A/B system slots allow atomic updates and recovery. Boot metadata prevents an attacker from rolling back to a vulnerable image.
- Application packages are content-addressed, signature-verified and unpacked into a staging area before activation.
- fs-verity protects selected independently updated executable files and large immutable assets. Where supported, IMA appraisal verifies signed executable content.
- IPE is a candidate for immutable-integrity policy enforcement, but it is not a baseline requirement for a general-purpose desktop yet. Current kernel documentation notes that its trust model is better suited to fixed-function systems until package ecosystems and executable-signing workflows mature.
- App writable state lives outside the immutable package tree. No app receives a bind mount of the host home directory by default.

## Permission portals

Sensitive resources are brokered, not mounted wholesale into an app:

- **Files:** an app receives a descriptor for a user-selected file or directory, not ambient access to the host filesystem.
- **Camera and microphone:** a session-scoped PipeWire portal grants only the selected device and stream. A visible indicator remains active while capture is in use.
- **Screen sharing:** the compositor mediates capture and displays an always-visible sharing indicator.
- **Clipboard:** reads and writes are mediated by the compositor, with clear user intent and no background scraping.
- **Network:** no network by default; DNS and transport access are granted by app identity and destination policy.
- **Devices:** USB, serial, Bluetooth, GPU and other device access is mediated by dedicated brokers. An app never receives broad /dev access.
- **Notifications and secrets:** explicit per-app channels and short-lived credentials; secrets are never placed in world-readable environment variables or generic app directories.

A permission UI only records user intent. The broker validates the request, and the kernel enforces the resulting policy.

## IPC and session isolation

Use Wayland-native clients and session-scoped IPC. D-Bus services must expose narrow interfaces and validate caller identity, message size, object paths and file descriptors. Do not expose the session bus or unrestricted desktop control socket to an untrusted app. Avoid a shared X11 server for untrusted applications; legacy X11 compatibility must run in a separately confined compatibility boundary.

## Control plane and audit

The desktop shell communicates with a small local broker over an authenticated Unix-domain socket. The broker checks peer credentials, validates a versioned request schema, applies authorization independently of UI state, and rate-limits requests. It emits structured audit events for grant, denial, revocation, app start, app stop, policy change and update actions. Logs must not include secrets or unnecessary document names.

The broker should not implement arbitrary remote administration. Any future multi-device control plane must use mutually authenticated transport, explicit node identity, replay protection, authorization and bounded commands.

## Update and release trust

Updates follow TUF-style metadata roles, signed targets, freshness checks, threshold authorization for root metadata and rollback protection. Release artifacts include an SBOM, provenance attestations, build logs and test results. Release signing keys stay offline or in dedicated hardware-backed signing services; they are never stored in the source repository or ordinary CI variables. Reproducible builds are used to compare independently built artifacts.

## Desktop shell

The shell is Wayland-first and unprivileged. It uses the same permission broker as every other client. Window management, launcher, dock, settings, accessibility and notification surfaces are composed around explicit application identity and permission state. See DESKTOP_UX.md.

## Security boundary statement

A compromised application must not be able to access another application's data, alter the host filesystem, control unrelated windows, capture input or screen content without a grant, persist outside its app data area, exhaust host resources without bounded impact, or silently gain network/device access. A kernel or broker compromise can cross multiple boundaries; this is why kernel hardening, narrow privileged code, signed updates, auditing and independent security testing remain mandatory.
