# LunaOS implementation roadmap

The roadmap is ordered by trust dependency. Visual polish must not outrun the security foundations.

## Stage 0 — repository baseline (started)

- [x] Choose a top-level license and document third-party license boundaries.
- [x] Publish an explicit threat model and architecture.
- [x] Record ORBIT's actual experimental status and integration gates.
- [x] Add a reviewed starting kernel configuration fragment and sysctl reference.
- [x] Add a default-deny app policy example and static CI validation.
- [ ] Select supported architectures and a pinned upstream Linux LTS branch.
- [ ] Build a reproducible kernel toolchain and publish the build provenance format.

**Exit gate:** all repository baseline checks pass, and maintainers approve the supported-hardware and kernel-version matrix.

## Stage 1 — trusted boot and immutable base

- UEFI Secure Boot with project-controlled signing and revocation process.
- Signed bootloader, kernel and initramfs; kernel lockdown and forced module-signature verification.
- TPM 2.0 measured boot and local policy checks for sealing disk/update secrets.
- Read-only dm-verity system partitions with signed root hashes.
- A/B updates, power-loss-safe activation and rollback protection.
- Full-disk encryption and per-user/per-app data-key separation.

**Exit gate:** tested cold boot, tamper detection, recovery, rollback rejection and key revocation on each supported device class.

## Stage 2 — hardened ORBIT runtime

- Pin and audit the ORBIT dependency.
- Close the process setup, descriptor, rootfs extraction and cleanup gaps.
- Add Landlock before app exec and per-profile seccomp allow-lists.
- Add SELinux app domains and strict network/device defaults.
- Make app UID, cgroup and rootfs identity unique per instance.
- Add escape, race, resource exhaustion and crash-injection tests.

**Exit gate:** independent reviewers cannot cross app boundaries in the supported adversarial test suite. Residual risks are published.

## Stage 3 — package and permission broker

- Signed package manifests with immutable package digests.
- App policy schema, versioning and compatibility enforcement.
- Narrow file, camera, microphone, screen, clipboard, network and device portals.
- Short-lived, revocable broker tokens and audited grants.
- Safe install/remove/upgrade staging with symlink, hardlink and TOCTOU protections.
- No app store package can request a permission the user interface cannot explain.

**Exit gate:** permission denial, expiry and revocation tests pass for every portal.

## Stage 4 — trusted update and supply chain

- TUF-compliant root/targets/snapshot/timestamp metadata with threshold signatures.
- Offline root keys, role separation, revocation and key-rotation drills.
- Signed SBOM, provenance and build attestations for every release.
- Reproducible build comparisons and dependency allow-listing.
- Vulnerability intake, patch SLAs, emergency rollback and security advisory process.

**Exit gate:** compromise drills for one online key and one mirror do not permit arbitrary installation or rollback.

## Stage 5 — desktop shell and hardware integrations

- Wayland desktop shell, compositor, launcher, dock/task switcher, settings and accessibility.
- Typed portals with visible capture/use indicators.
- Per-app privacy dashboard and permissions manager.
- Power, audio, networking, graphics, Bluetooth, printing and removable-device services.
- UI performance and reliability testing on reference hardware.

**Exit gate:** visual, accessibility, reliability and performance budgets pass without granting broader app privileges.

## Stage 6 — independent assurance

- Kernel and broker fuzzing.
- Syzkaller/KASAN-enabled disposable test kernels where appropriate.
- Adversarial sandbox escape review and external penetration testing.
- Recovery, secure update and signing-key compromise drills.
- Public security documentation, SBOM, license inventory and reproducible release process.

**Exit gate:** publish a release-specific security report with verified controls, unverified controls, known issues and supported hardware.

## Release rule

No milestone is complete because a design document exists or a CI workflow is green. A control is marked **implemented** only after code exists, the active boot/runtime configuration enables it, and a test proves the expected behavior on the target system.
