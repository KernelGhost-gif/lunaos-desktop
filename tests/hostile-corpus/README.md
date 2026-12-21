# Hostile application regression corpus

These sources are adversarial inputs. The supported live runner currently enforces real Landlock, seccomp and close_range behavior through the Rust integration tests in crates/luna-sys/tests/live_kernel.rs. The C sources are compiled as separate binaries by CI so they can be routed through the same runner once a full app-exec supervisor is implemented.

The current runner does not claim to enforce application namespaces, a delegated cgroup v2 hierarchy, SELinux enforcing policy, dm-verity, Secure Boot, a production KVM microVM or Wayland portals. Those are reported as deferred controls, not passed tests.

| Binary source | Attack | Live runner disposition |
|---|---|---|
| attack_fs_escape.c | Reads host files and follows a symlink outside the app root | The live Landlock probe denies /etc/passwd; full C binary launch remains gated on static cross-root execution runner |
| attack_priv_esc.c | Attempts namespace creation, ptrace and BPF | The live seccomp probe verifies a forbidden syscall is terminated with SIGSYS; the source enumerates further syscalls |
| attack_fd_leak.c | Enumerates inherited descriptors and attempts to use them | close_range probe proves an unapproved descriptor is closed; application PID/FD namespace test remains pending |
| attack_net_exfil.c | Attempts raw sockets and direct DNS/network egress | Live seccomp probe proves socket is killed; DNS/egress daemon not yet wired to sockets |
| attack_dos_exhaust.c | Attempts bounded fork and memory pressure | Not executed without a dedicated cgroup-v2 sandbox and parent supervisor; never run an unbounded fork bomb on a shared runner |
| attack_portal_revocation.c | Attempts token replay and use after revocation | Pure production state-machine tests and Kani proof cover the grant transitions; no socket server yet |
| attack_fail_closed.c | Attempts to launch after signature/integrity failure or missing KVM | Launchd tests cover signature rejection and metadata gate; no production launch API is exposed |

A CI success means only the steps explicitly executed by that workflow passed. The live kernel tests are evidence for those specific kernel operations, not a whole-system escape certification.
