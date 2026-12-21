# Formal verification and property testing

## Scope

The proof harnesses call production functions from the workspace. They do not model Linux kernel internals, hardware isolation, filesystem races inside a running kernel, or the correctness of the syscalls after a filter is installed.

| Proof | Production function(s) | Property | Current assumptions / limits |
|---|---|---|---|
| `verify_seccomp_invariants` | `luna_policyc::compile_seccomp`, `evaluate_seccomp`, `is_hard_banned_syscall` | Arch mismatch and x32 ABI return KILL_PROCESS; allow-list contains no hard-banned syscall; unknown syscall returns KILL_PROCESS. | Fixed x86_64 proof initially; the generated AArch64 table is covered by deterministic tests. Does not ask the Linux verifier to load the emitted BPF. |
| `verify_portal_state_machine` | `CapabilityGrant::issue`, `revoke`, `authorize` | Once grants cannot replay; wrong app/resource identity cannot authorize; revoked or expired grants cannot authorize. | One grant, bounded operation sequence. Kernel peer credentials and pidfd/socket lifetime are outside the pure model. |
| `verify_landlock_path_confinement` | `normalize_absolute_path`, `path_is_strictly_beneath` | Relative, NUL, dot/dotdot, repeated slash and prefix-confusion inputs do not become granted paths. | String-level proof only. Runtime path resolution and mount namespaces are kernel behavior covered separately by live tests. |
| `verify_egress_ssrf_and_allowlist` | `is_public_ip`, `validate_destination`, `normalize_host` | Private/reserved IP literals and unlisted host/protocol/port combinations are denied. IPv4-mapped IPv6 is unwrapped. | Finite address-class assumptions must match the production classifier. Does not prove a DNS resolver or socket connection uses the pinned returned address; those are not yet implemented. |
| `verify_tuf_rollback_monotonicity` | `metadata_gate` used by `verify_signed_metadata` | Bad signature, zero/regressed version or expired metadata is rejected without arithmetic wrap-around. | This is a TUF-inspired signed-envelope gate, not full TUF root/targets/snapshot/timestamp role verification or threshold key management. |

## Kani configuration

The GitHub workflow installs `kani-verifier`, runs `cargo kani setup`, then executes proof harnesses with a bounded unwind. Kani is a bounded model checker: each proof is meaningful only for the function body and bounds actually compiled. CI stores the tool version and logs. A proof failure, timeout or unsupported construct is a failure, not a skipped green check.

Recommended commands:

    cargo kani -p luna-policyc --default-unwind 12
    cargo kani -p luna-portald --default-unwind 12
    cargo kani -p luna-egressd --default-unwind 12
    cargo kani -p luna-launchd --default-unwind 12

## Proptest

The ordinary unit tests include deterministic property suites for path traversal, portal frame lengths and IPv4 loopback classification. Proptest is not a substitute for Kani; it samples finite examples and complements bounded symbolic checking.

## Fuzzing

The `fuzz/` package uses cargo-fuzz/libFuzzer against the actual crate exports. CI runs short bounded smoke sessions and replays the checked-in corpus. The nightly workflow runs longer jobs and stores crash artifacts. A fuzzer that only checks “does not panic” is insufficient: targets assert compiler, grant, parser and egress invariants.

## Live-kernel boundary

The pure core can prove the policy compiler's decisions. It cannot establish that a host kernel exposes Landlock ABI 5, that SELinux is enforcing, that a cgroup hierarchy is delegated, or that a syscall wrapper's ABI struct is correct on every architecture. The live-kernel workflow reports a capability matrix and fails when a control expected on that runner is not enforced.

## Explicitly unverified

- Kernel C implementation, LSM hook ordering, filesystem implementation and syscall ABI correctness.
- Hardware isolation, speculative side channels, firmware trust and TPM measurements.
- Complete process namespace orchestration, UID/GID mapping, mount-root assembly and cgroup delegation.
- Real SELinux policy load/enforcement and proof that generated CIL is accepted by the selected policy base.
- KVM/QEMU hypervisor isolation, virtio-vsock authentication and production microVM boot image.
- End-to-end TUF role hierarchy, threshold keys, metadata delegation, freshness service and offline root rotation.
- Actual Wayland compositor integration and trusted prompt provenance.
- Live FD proxy portal and instant revocation of active resource handles. Closing an FD after SCM_RIGHTS delivery does not revoke the receiver's copy.

A passing proof must never be described as a proof of the whole OS.
