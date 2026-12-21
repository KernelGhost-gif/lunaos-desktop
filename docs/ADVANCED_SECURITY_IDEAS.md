# Advanced security ideas for LunaOS

These ideas extend standard Linux hardening with stronger boundaries and operational controls. They are candidates, not claims that the current repository has implemented them.

## 1. Risk-tiered execution: containers by default, microVMs for hostile code

A namespace container shares the host kernel. That is useful isolation, but a kernel vulnerability may cross every container boundary. Add two execution tiers:

- **Standard tier:** dedicated ORBIT container, SELinux domain, Landlock ruleset, seccomp allow-list, cgroup limits and brokered portals.
- **High-risk tier:** KVM microVM for browser content renderers, unknown executables, document converters, build scripts and user-supplied code. Give the guest a minimal kernel/rootfs, no host devices, no host network and a narrow virtio-vsock portal. Keep shared folders, clipboard, drag-and-drop and GPU passthrough disabled unless a reviewed design proves they are safe.

This spends more memory and startup time where a kernel escape would have the greatest impact. It does not eliminate hypervisor vulnerabilities; the VMM and device model become part of the trusted computing base and require fuzzing.

## 2. A capability policy compiler, not scattered handwritten rules

Define one signed, versioned application manifest and compile it into a set of enforcement artifacts: ORBIT namespace/mount/cgroup setup, SELinux app domain and file labels, Landlock filesystem/network rules, seccomp allow-list, network-egress policy, portal capabilities and audit policy digest.

The compiler must fail closed if any required control is unsupported. It should emit a human-readable “why allowed / why denied” explanation and a deterministic digest of all generated policy. The broker checks that digest at launch and records it in the audit trail. This prevents the UI, installer and launcher from interpreting permission intent differently.

The app-manifest schema lives at security/policies/app-manifest.schema.json.

## 3. Short-lived, identity-bound capabilities

A grant should not be a global boolean such as “camera allowed.” Bind it to the verified publisher, package digest, app instance, resource, permitted operation, session, expiry and policy generation.

The broker should authenticate the caller using Unix socket peer credentials and, where available, a pidfd-backed process identity. A capability token should be audience-bound to the one broker/service that can use it, non-transferable where possible, rate-limited and single-purpose. Do not treat a PID alone as a stable identity because PIDs are reused.

A permission revocation increments the app's policy generation and terminates or reconfigures the associated portal session. File descriptors already granted directly cannot always be revoked from the receiver; use short-lived descriptors or proxy portals for resources where immediate revocation is a requirement.

## 4. Network access as an explicit capability

Default to no network interface or route in the app namespace. When network is granted, route traffic through a host-controlled per-app egress broker that uses app identity and policy digest. Support destination, port, protocol, DNS and duration constraints. Deny access to loopback services, link-local metadata endpoints, private host management networks and other apps unless separately granted.

A broker should normalize and resolve destinations carefully, handle DNS rebinding, and enforce policy on the actual connection destination rather than trusting a hostname string supplied once by the UI. Do not give the application CAP_NET_ADMIN, raw sockets or direct access to host firewall control.

## 5. Ephemeral-by-default application state

Use a read-only, content-addressed app image and a fresh writable overlay per launch. Persist only the app's designated data directory and explicit user-selected files. Offer a “private session” mode that discards the complete writable overlay, caches and temporary credentials on exit.

A clean overlay reduces persistence and makes rollback/recovery easier. It does not replace malware scanning or data backups, and deleting state is not secure erasure on SSDs or copy-on-write storage.

## 6. Compartmentalize the desktop session

Separate the compositor, shell, notification service, portal broker, secrets service and application installer into distinct unprivileged services and SELinux domains. The shell should not be able to read app secrets. A compromised notification renderer should not be able to install packages. The compositor should hand out only the surfaces, input and capture permissions needed by a client.

Legacy X11 apps should run inside a compatibility microVM or at least a separate restricted display server, not on the primary unrestricted desktop display. Shared D-Bus should be replaced by narrow typed interfaces and explicit portal endpoints.

## 7. Boot-state-bound secrets and recovery

Use TPM 2.0 measured boot to bind disk-unlock or high-value service secrets to an approved boot state, with recovery keys held separately. Measurements should include bootloader, kernel, initramfs, command line and policy bundle. A failed measurement should trigger a controlled recovery path, not automatic destruction of data. Provide a user-visible way to inspect boot integrity and rotate/revoke keys.

Measured boot alone records state; the verifier and secret-release policy determine whether the measurement is trusted. Keep an offline recovery path for firmware updates and lost TPMs.

## 8. Security regression corpus

Maintain small, reproducible malicious-app fixtures and run them inside disposable VMs on every runtime change. Test cross-app /proc, /sys, /dev, Unix socket, shared-memory and filesystem visibility; symlink, hardlink, magic-link and concurrent rename races; denied namespace, mount, ptrace, BPF, perf, keyring and module operations; descriptor inheritance and stale capability tokens; DNS rebinding and private-network bypass; fork bombs, memory pressure, disk exhaustion and orphaned descendants; portal revocation and broker crashes; tampered packages, compromised mirrors, stale metadata and update rollback.

Store the exact kernel version, configuration hash, ORBIT commit, app policy digest and VM image digest with every test result. A test must distinguish a prevented attack from one that could not run because the test environment lacked the relevant kernel facility.

## 9. Supply-chain quarantine and staged activation

Install packages into an isolated staging area. Verify signatures, TUF metadata freshness, hashes, publisher identity, dependency closure, SBOM and policy compatibility before activation. Scan and statically inspect content in a disposable sandbox. Promote to the content-addressed store only after all checks pass.

For updates, use A/B slots and retain a known-good bootable system image until health checks pass. The update client itself should have a minimal signed update role and no arbitrary root shell interface.

## 10. Privacy-preserving security telemetry

Generate structured local security events for policy denials, unexpected syscalls, broker failures, failed integrity checks and sandbox teardown errors. Keep telemetry local by default. Users should be able to inspect and export a redacted diagnostic bundle. Do not upload document names, URLs, microphone history or process arguments to a remote service by default.

## 11. Monotonic policy-attenuation algebra & live "ratchet mode"

*Status: pure-core primitives implemented in `crates/luna-policyc/src/confinement.rs`; runtime launcher integration pending.*

Allow an application or supervisor to tighten its sandbox *after* startup (for example, right after loading a config or finishing initialization) while proving mathematically that authority can never widen. Define a partial order over execution tiers (`StandardContainer < MicroVm`), Landlock plans, and cgroup v2 resource profiles, and fail closed on any downgrade, unhandled right drop, path expansion, or resource cap increase.

## 12. Kernel-free policy explanation ("Why Allowed / Why Denied")

*Status: pure-core explainers implemented in `crates/luna-policyc/src/confinement.rs`; desktop UI integration pending.*

Every denial or grant in the desktop permissions inspector should be backed by a deterministic explainer wired directly to the exact enforcement model (`evaluate_seccomp` and `compile_landlock_plan`). Explanations report the precise rule or invariant triggered (e.g., `WxMemoryMapping`, `X32AbiBit`, `HardBanned`, `NoCoveringRule`, `AccessNotGranted`) so the UI never disagrees with what the kernel actually enforces.

## 13. Policy-generation revocation epochs

*Status: pure-core `RevocationEpoch` and `EpochBoundGrant` implemented in `crates/luna-portald/src/lib.rs`; broker transport integration pending.*

Bind every issued capability grant to a monotonically increasing, overflow-safe `u64` policy generation. When a user revokes a permission or updates an app's manifest, incrementing the epoch invalidates every prior grant in O(1) without tracking individual tokens or trusting cached state inside the app.

## 14. Hardware memory-safety profiles (ARM MTE & CET/GCS)

*Status: proposed.*

On capable hardware, add opt-in strict enforcement profiles that enable synchronous ARM Memory Tagging Extension (MTE) for user-space allocators and hardware shadow stacks (x86_64 Intel CET / ARM GCS) for system brokers and high-risk desktop services. Treat hardware tag/control-flow faults as immediate `KILL_PROCESS` security events recorded in local telemetry.

## 15. Differential seccomp oracle testing (verifier vs live kernel)

*Status: proposed.*

Pair `luna-policyc::evaluate_seccomp` with a disposable Linux harness that installs the exact compiled BPF program and invokes sampled syscall vectors across both `x86_64` and `aarch64`. Any divergence between the pure-core model and actual kernel enforcement fails CI, catching subtle ABI, offset, jump-target, or x32-bit bugs before they ship.

## 16. Canary honey-paths & tripwire capabilities

*Status: proposed.*

Mount synthetic, zero-authority decoy credentials and sentinel files inside selected app sandboxes. Legitimate code has no reason to open them; any access immediately emits a high-confidence local security alert, increments the app's `RevocationEpoch`, and optionally quarantines future launches into the `MicroVm` tier.

## 17. Local append-only policy transparency log

*Status: proposed.*

Maintain a local, hash-chained transparency log recording every activated package digest, publisher key ID, compiled policy digest, and execution tier on the device. Even if an online update key or installer component is temporarily compromised, offline verification can detect silent retroactive policy widening or missing activation entries.

## 18. Clipboard taint tracking & semantic egress gates

*Status: proposed.*

Tag clipboard payloads copied from password managers, terminal secrets, or marked private surfaces with ephemeral sensitivity metadata inside the Wayland compositor broker. Warn or require explicit step-up confirmation before pasting tainted content into network-exposed apps or legacy compatibility tiers, without exposing clipboard contents to background listeners.

## 19. Ephemeral cryptographic shred-on-exit for private sessions

*Status: proposed (addresses the SSD/CoW erasure limitation noted in idea #5).*

Encrypt each private-session writable overlay with a fresh in-memory random symmetric key held solely by the runtime supervisor (never written to disk or swap). On exit, zeroize and discard the key so residual ciphertext blocks on SSDs and copy-on-write filesystems become cryptographically unrecoverable without waiting for TRIM or full-device overwrite.

## 20. Single-use, MIME-typed transfer envelopes for drag-and-drop

*Status: proposed.*

Replace ambient clipboard and drag-and-drop access with explicit, single-use transfer envelopes scoped to the target window identity, a declared MIME type allow-list, byte-size ceiling, and short TTL. Strip dangerous metadata or active content via a disposable converter microVM before handing the sanitized payload to the recipient app.

## Prioritization

1. Correct per-app identity and sandbox launch boundary.
2. Landlock plus per-profile seccomp allow-list plus SELinux enforcing.
3. Brokered portal permissions and network-off-by-default.
4. Immutable verified base image and signed rollback-resistant updates.
5. Adversarial regression corpus and fuzzing.
6. KVM microVM tier for explicitly high-risk code.
7. TPM-bound secrets, privacy-preserving audit UX and independently reviewed attestation.

A feature is not “done” until its policy is enforced by the kernel or trusted broker and a negative integration test proves the forbidden operation fails.
