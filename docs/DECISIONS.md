# LunaOS engineering decisions

This log records decisions that affect security boundaries. A decision is not evidence of implementation; verification status is recorded separately.

## ADR-001: Keep the verified core dependency-light and unsafe-free

**Decision:** Policy normalization, BPF bytecode generation and interpretation, Landlock planning, CIL text generation, capability state transitions, metadata monotonicity checks and IP classification live in pure Rust crates with `#![forbid(unsafe_code)]`.

**Rationale:** The same production functions can be exercised by ordinary tests, property tests, Kani and libFuzzer without a kernel or FFI. Kernel calls remain in `luna-sys`.

**Trade-off:** The pure layer cannot prove that a kernel accepts or enforces the generated policy. The syscall edge and live-kernel tests remain separate proof obligations.

## ADR-002: Strict seccomp allow-list, fixed profiles

**Decision:** Unrecognized profiles fail compilation. A fixed syscall allow-list is compiled per architecture. Unknown syscalls and architecture mismatches return `KILL_PROCESS`. The x32 ABI bit is rejected on x86_64. ioctl is denied in the baseline profile rather than attempting an incomplete ioctl allow-list; this denies TIOCSTI/TIOCLINUX and all other ioctl requests.

**Rationale:** A fixed allow-list avoids manifest-controlled instruction growth and jump-offset overflow. No syscall is admitted merely because a manifest requested it.

**Trade-off:** Some desktop applications require profile-specific compatibility syscalls, JITs or ioctls. They must receive separately reviewed profiles; the baseline is intentionally restrictive.

## ADR-003: Landlock ABI floor is 5

**Decision:** The standard filesystem profile requires Landlock ABI 5. Any lower ABI, missing syscall or failed ruleset operation aborts launch. TCP network rights are handled by the ruleset with no direct TCP grants; direct app networking is separately blocked by seccomp.

**Rationale:** ABI 5 includes filesystem ioctl mediation in addition to earlier REFER, TRUNCATE and TCP port controls. The application boundary must not silently lose one of these controls.

**Trade-off:** Older kernels cannot run the strict app profile. They need a supported-kernel update, not an implicit downgrade.

## ADR-004: File portal descriptors are broker endpoints, not raw file handles

**Decision:** Raw file descriptors to user data are not treated as instantly revocable. Where live revocation is required, pass a broker-proxied endpoint and keep the underlying resource in the broker. Capability grants are immutable after Revoked, Expired or Consumed.

**Rationale:** Closing a descriptor in the sender does not revoke a descriptor already duplicated into another process by SCM_RIGHTS.

**Trade-off:** Proxying adds IPC overhead, latency and service complexity. Some file APIs may offer a one-shot direct descriptor, but they must not claim live revocation.

## ADR-005: Egress is exact-host, exact-port and IP-pinned

**Decision:** Only explicitly listed normalized ASCII hostnames, protocols and ports are eligible. DNS is resolved once by the broker; every returned address must be public and the broker connects to a validated numeric address. Numeric hostname encodings and ambiguous Unicode hostnames are rejected.

**Rationale:** This avoids DNS rebinding and parser differentials between DNS, URL, SNI and socket destinations.

**Trade-off:** Internationalized names must arrive as validated IDNA A-labels. Mixed public/private DNS answers are rejected in full.

## ADR-006: No runtime downgrade

**Decision:** A request for a microVM never falls back to ORBIT or a process sandbox. ORBIT is not trusted to enforce LunaOS's seccomp/Landlock policy by itself. A direct Linux runtime is test-only until the full namespace/cgroup/mount setup is proven.

**Rationale:** Different execution tiers have different trust boundaries. Silent fallback invalidates the caller's risk decision.

**Trade-off:** A missing KVM device or unavailable ORBIT pre-exec hook makes launch fail. Availability is sacrificed for containment.

## ADR-007: GitHub Actions must preserve SHA-256 Git object format

**Decision:** CI initializes Git with `--object-format=sha256` and fetches the branch ref directly. It does not use `actions/checkout`, which initialized SHA-1 in this repository and failed with a hash-algorithm mismatch.

**Rationale:** The repository's object format is part of the build substrate and must not be rewritten for CI convenience.

## ADR-008: Live revocation uses a proxied resource channel

**Decision:** The portal state machine can revoke future authorizations instantly, but cannot revoke the authority of a raw file FD already delivered via SCM_RIGHTS. The initial portal API exposes a channel handle whose actual file operations are mediated by the broker. SCM_RIGHTS is used for transport of the channel endpoint only.

**Rationale:** This is the only honest way to combine FD passing with revocation semantics on Linux.

**Trade-off:** The broker is a trusted component and requires backpressure, request limits and crash recovery tests.

## ADR-009: Pin package identity during fs-verity measurement

**Decision:** Open installed package paths from the filesystem root with openat2 and `RESOLVE_BENEATH | RESOLVE_NO_MAGICLINKS | RESOLVE_NO_SYMLINKS`; verify that the pinned descriptor is a regular file; measure fs-verity on that same descriptor; and require the SHA-256 algorithm identifier as well as the digest length.

**Rationale:** A path-based `O_NOFOLLOW` only protects the final component and permits intermediate symlink traversal. Verifying a digest after re-resolving a pathname introduces a TOCTOU window.

**Trade-off:** Kernels without openat2 or the required resolution flags cannot use the strict installer path. Non-UTF-8 package paths are rejected by this initial API.

## ADR-010: Bind signer identity and peer process identity

**Decision:** Signed metadata verification receives both a trusted Ed25519 public key and the expected publisher key ID, and rejects a mismatch. Unix portal clients must be authenticated with both SO_PEERCRED and SO_PEERPIDFD. No PID-only fallback is accepted.

**Rationale:** A valid signature alone does not prove that the selected key is authorized for the publisher identity the package claims. SO_PEERPIDFD pins the actual connected process and avoids PID-reuse ambiguity.

**Trade-off:** SO_PEERPIDFD requires Linux 6.5 or later and the strict portal authentication path fails closed when unsupported. Trust-root metadata must still map a key ID to the correct public key; full TUF root delegation and threshold key rotation remain separate work.
