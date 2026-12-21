# ORBIT integration contract

## Why ORBIT

LunaOS uses [ORBIT](https://github.com/KernelGhost-gif/orbit) as its Linux-native container runtime and orchestration foundation rather than implementing namespace, cgroup, OverlayFS and container lifecycle primitives from scratch.

ORBIT's current README describes an experimental Rust prototype with OCI launch, namespaces, cgroup v2, OverlayFS, seccomp, networking and control-plane components. Its own architecture and release-readiness documents explicitly identify unfinished hostile-workload isolation, a seccomp deny-list rather than a complete allow-list, API authentication gaps and other unverified production controls.

**The current ORBIT tree is not yet an acceptable security boundary for hostile desktop applications.** LunaOS must gate adoption on the following integration work and verification.

## Intended topology

- One ORBIT container per app instance. Never place unrelated desktop apps in the same container merely to save memory.
- The desktop process does not receive host root or ORBIT's privileged control socket.
- A small LunaOS launch broker verifies the app package and manifest, then invokes ORBIT using a structured API/argument vector. Never concatenate app-controlled strings into a shell command.
- Each app gets its own UID/GID mapping, PID/mount/IPC/UTS/network namespaces, cgroup v2 leaf and private root filesystem.
- The container has no veth, host route or network egress by default. A policy-authorized network broker creates a constrained path only after explicit user permission.
- The app's writable state is mounted separately from its read-only package image.
- SELinux labels and a Landlock ruleset are applied before app code runs. The seccomp profile is installed after all required setup syscalls and before the final app exec.
- The ORBIT control plane remains local to the device unless a separate authenticated remote-management design is approved.

## Required ORBIT hardening gates

### Gate A — strict process setup

- Preserve the single-threaded re-exec setup boundary. Do not run unsafe child setup code after forking a multithreaded Tokio process.
- Replace PID-only lifecycle assumptions with pidfd-based signaling/reaping where supported, with a tested compatibility path.
- Ensure user/group maps and every cgroup controller are applied before the child is released.
- Close all non-allowlisted descriptors and prevent descriptor inheritance across exec.
- Verify private mount propagation, read-only host views, /proc and /sys layout, /dev construction and namespace teardown under failure injection.
- Use openat2-style directory-FD resolution with RESOLVE_BENEATH and RESOLVE_NO_MAGICLINKS for archive extraction and privileged path operations. Lexical path normalization is not a race-free boundary.

### Gate B — filesystem confinement

- Add Landlock restrictions in the final child before executing untrusted code.
- Query the Landlock ABI and explicitly negotiate supported access rights. The required policy must not silently omit a right that the target kernel cannot enforce.
- The default profile is read-only system content plus a small app-specific writable data directory and temporary directory.
- No host home directory, SSH agent, browser profile, desktop runtime directory or credential directory is inherited.
- Open only explicitly granted files/directories and pass file descriptors through the portal broker.
- Test symlink, hardlink, rename, mount, magic-link and concurrent path-replacement attacks.

### Gate C — seccomp allow-list

- Replace the current deny-list baseline with a per-profile allow-list.
- Validate seccomp_data.arch before checking syscall numbers; terminate on an unexpected audit architecture.
- Keep profiles small and generated from reviewed app requirements, not from unconstrained runtime auto-learning.
- Block namespace creation/entry, mount APIs, kernel module operations, BPF/perf interfaces, keyring operations, kernel execution interfaces, ptrace and other unnecessary attack-surface syscalls.
- Add negative tests for each denied syscall and compatibility tests for every supported libc/architecture.
- JIT runtimes require a distinct profile and memory policy; do not weaken the default profile to accommodate every application.

### Gate D — mandatory access control and identity

- Integrate with a release SELinux policy in enforcing mode.
- Assign dedicated app domains and labels, including separate service/broker domains.
- Deny app-to-app access and prohibit untrusted transitions into privileged domains.
- Ensure no app UID or group is shared with another app.
- Exercise policy with AVC denial tests and verify the active LSM stack at boot.

### Gate E — network and devices

- Network isolation is the default. Add explicit allow-list policies by app identity and destination/port through a host broker/firewall.
- Avoid giving an app CAP_NET_ADMIN, raw sockets or access to the host network namespace.
- Do not pass /dev wholesale. Pass specific device FDs through brokers and test revocation.
- Authenticate broker and agent IPC, validate peer credentials, cap message sizes and apply rate limits.
- The current ORBIT network/control-plane features must not be treated as authenticated remote management until mutual TLS, node identity, authorization and replay protection are implemented.

### Gate F — resource containment and lifecycle

- Enforce CPU, memory, swap, PID and I/O limits before app execution.
- Verify OOM handling, cgroup cleanup, descendant reaping and process-storm behavior.
- Ensure app exit and broker failure cannot leave privileged helper processes or mounted host resources behind.
- Audit lifecycle transitions and deny stale/replayed control messages.

## Security acceptance criteria

ORBIT is accepted as a LunaOS app backend only when every gate has reproducible integration tests on each supported architecture, and a separate adversarial test suite attempts container escape, filesystem traversal, namespace abuse, syscall abuse, resource exhaustion and descriptor theft. Passing ORBIT unit tests or a normal container smoke test is not enough.

Keep the ORBIT dependency separately versioned and pinned to a reviewed commit. Record its license and all third-party notices in the final software bill of materials. Do not silently import or vendor code without preserving SPDX notices.
