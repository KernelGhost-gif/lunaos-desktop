//! Monotonic confinement primitives: non-downgradable execution tiers,
//! policy-attenuation checks, and kernel-free "why allowed / why denied"
//! explanations grounded directly in the compiled enforcement artifacts.

use crate::{
    Arch, CLONE_FORBIDDEN_FLAGS, CgroupProfile, FsAccess, LandlockPlan, PROT_WRITE_EXEC,
    PolicyError, SECCOMP_RET_ALLOW, SeccompData, SeccompProgram, X32_SYSCALL_BIT, evaluate_seccomp,
    is_hard_banned_syscall, normalize_absolute_path, path_is_strictly_beneath,
};

/// Execution isolation tiers ordered from least to strongest boundary.
#[derive(Clone, Copy, Debug, Eq, Ord, PartialEq, PartialOrd)]
pub enum ExecutionTier {
    /// Dedicated container namespace, SELinux domain, Landlock, seccomp, cgroup v2.
    StandardContainer,
    /// KVM microVM with minimal guest kernel/rootfs and virtio-vsock portal.
    MicroVm,
}

/// Risk signals extracted from a reviewed application manifest or launcher context.
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct RiskSignals {
    pub untrusted_code: bool,
    pub parses_complex_media: bool,
    pub legacy_x11: bool,
    pub requires_jit: bool,
    pub network_exposed: bool,
    pub unknown_publisher: bool,
}

/// Determine the minimum required isolation tier for the provided risk signals.
/// Any high-risk signal escalates execution to a dedicated microVM.
pub const fn required_tier(signals: &RiskSignals) -> ExecutionTier {
    if signals.untrusted_code
        || signals.parses_complex_media
        || signals.legacy_x11
        || signals.requires_jit
        || signals.network_exposed
        || signals.unknown_publisher
    {
        ExecutionTier::MicroVm
    } else {
        ExecutionTier::StandardContainer
    }
}

/// Fail closed if a selected runtime tier would weaken the required boundary.
pub fn verify_no_tier_downgrade(
    required: ExecutionTier,
    selected: ExecutionTier,
) -> Result<(), PolicyError> {
    if selected < required {
        return Err(PolicyError::TierDowngrade);
    }
    Ok(())
}

/// Return true iff `tightened` grants no greater resource authority than `baseline`
/// and preserves the zero-swap invariant.
pub fn is_cgroup_attenuation(baseline: &CgroupProfile, tightened: &CgroupProfile) -> bool {
    tightened.memory_swap_max() == 0
        && tightened.pids_max() <= baseline.pids_max()
        && tightened.memory_max() <= baseline.memory_max()
        && tightened.cpu_period_us() == baseline.cpu_period_us()
        && tightened.cpu_quota_us() <= baseline.cpu_quota_us()
        && tightened.io_weight() <= baseline.io_weight()
}

/// Return true iff `tightened` is monotonically more restrictive than `baseline`:
/// it never lowers the required Landlock ABI, never stops handling a previously
/// handled right, and every allowed rule is dominated by a baseline rule covering
/// the same path or an ancestor with at least those access bits.
pub fn is_landlock_attenuation(baseline: &LandlockPlan, tightened: &LandlockPlan) -> bool {
    if tightened.minimum_abi() < baseline.minimum_abi() {
        return false;
    }
    if tightened.handled_fs_access() & baseline.handled_fs_access() != baseline.handled_fs_access()
    {
        return false;
    }
    if tightened.handled_net_access() & baseline.handled_net_access()
        != baseline.handled_net_access()
    {
        return false;
    }
    tightened.rules().iter().all(|candidate| {
        let candidate_path = candidate.path().as_str();
        let candidate_bits = candidate.access().bits();
        baseline.rules().iter().any(|base| {
            let base_path = base.path().as_str();
            let path_covered =
                candidate_path == base_path || path_is_strictly_beneath(base_path, candidate_path);
            let rights_covered = candidate_bits & !base.access().bits() == 0;
            path_covered && rights_covered
        })
    })
}

/// Reason a syscall was permitted or killed by a compiled seccomp program.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum SyscallReason {
    Allowlisted,
    ArchitectureMismatch,
    X32AbiBit,
    HardBanned,
    WxMemoryMapping,
    ForbiddenCloneFlags,
    NotAllowlisted,
}

/// Human-readable explanation paired with the exact verifier decision.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct SyscallExplanation {
    pub allowed: bool,
    pub reason: SyscallReason,
    pub summary: &'static str,
}

/// Explain why a compiled seccomp program allows or kills a syscall invocation.
/// Ground-truth enforcement always comes from `evaluate_seccomp`.
pub fn explain_syscall(program: &SeccompProgram, data: SeccompData) -> SyscallExplanation {
    let allowed = evaluate_seccomp(program, data) == SECCOMP_RET_ALLOW;
    if allowed {
        return SyscallExplanation {
            allowed: true,
            reason: SyscallReason::Allowlisted,
            summary: "syscall is in the strict profile allow-list with safe arguments",
        };
    }
    let arch = program.arch();
    if data.arch != arch.audit_arch() {
        return SyscallExplanation {
            allowed: false,
            reason: SyscallReason::ArchitectureMismatch,
            summary: "syscall audit architecture does not match the compiled policy",
        };
    }
    if arch == Arch::X86_64 && data.nr & X32_SYSCALL_BIT != 0 {
        return SyscallExplanation {
            allowed: false,
            reason: SyscallReason::X32AbiBit,
            summary: "x32 ABI syscall number bit is denied on x86_64",
        };
    }
    if is_hard_banned_syscall(arch, data.nr) {
        return SyscallExplanation {
            allowed: false,
            reason: SyscallReason::HardBanned,
            summary: "syscall is unconditionally banned by the baseline security policy",
        };
    }
    let calls = arch.syscall_numbers();
    if (data.nr == calls.mmap || data.nr == calls.mprotect)
        && (data.args[2] as u32) & PROT_WRITE_EXEC == PROT_WRITE_EXEC
    {
        return SyscallExplanation {
            allowed: false,
            reason: SyscallReason::WxMemoryMapping,
            summary: "simultaneous writable and executable memory mappings (W^X) are denied",
        };
    }
    if data.nr == calls.clone && (data.args[0] as u32) & CLONE_FORBIDDEN_FLAGS != 0 {
        return SyscallExplanation {
            allowed: false,
            reason: SyscallReason::ForbiddenCloneFlags,
            summary: "clone flags include forbidden namespace or ptrace controls",
        };
    }
    SyscallExplanation {
        allowed: false,
        reason: SyscallReason::NotAllowlisted,
        summary: "syscall is absent from the strict default-deny allow-list",
    }
}

/// Reason a filesystem access check was permitted or denied under a Landlock plan.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum FsDecisionReason {
    MatchedRule,
    InvalidPath,
    NoCoveringRule,
    AccessNotGranted,
}

/// Human-readable explanation for a Landlock access check.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct FsExplanation {
    pub allowed: bool,
    pub reason: FsDecisionReason,
    pub summary: &'static str,
}

/// Explain whether `plan` permits `requested` access to `path`.
pub fn explain_landlock_access(
    plan: &LandlockPlan,
    path: &str,
    requested: FsAccess,
) -> FsExplanation {
    let Ok(normalized) = normalize_absolute_path(path) else {
        return FsExplanation {
            allowed: false,
            reason: FsDecisionReason::InvalidPath,
            summary: "path failed strict absolute canonicalization",
        };
    };
    let target = normalized.as_str();
    let mut saw_covering_rule = false;
    let requested_bits = requested.bits();
    for rule in plan.rules() {
        let base = rule.path().as_str();
        if target == base || path_is_strictly_beneath(base, target) {
            saw_covering_rule = true;
            if requested_bits & !rule.access().bits() == 0 {
                return FsExplanation {
                    allowed: true,
                    reason: FsDecisionReason::MatchedRule,
                    summary: "path and requested rights are covered by an explicit Landlock rule",
                };
            }
        }
    }
    if saw_covering_rule {
        FsExplanation {
            allowed: false,
            reason: FsDecisionReason::AccessNotGranted,
            summary: "path matches a rule, but the requested access bits exceed its grant",
        }
    } else {
        FsExplanation {
            allowed: false,
            reason: FsDecisionReason::NoCoveringRule,
            summary: "no Landlock rule covers this path (default deny)",
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{compile_cgroup_profile, compile_landlock_plan, compile_seccomp};

    #[test]
    fn execution_tier_escalates_and_never_downgrades() {
        assert_eq!(
            required_tier(&RiskSignals::default()),
            ExecutionTier::StandardContainer
        );
        let hostile = RiskSignals {
            parses_complex_media: true,
            ..RiskSignals::default()
        };
        assert_eq!(required_tier(&hostile), ExecutionTier::MicroVm);
        assert!(
            verify_no_tier_downgrade(ExecutionTier::MicroVm, ExecutionTier::StandardContainer)
                .is_err()
        );
        assert!(
            verify_no_tier_downgrade(ExecutionTier::StandardContainer, ExecutionTier::MicroVm)
                .is_ok()
        );
        assert!(verify_no_tier_downgrade(ExecutionTier::MicroVm, ExecutionTier::MicroVm).is_ok());
    }

    #[test]
    fn cgroup_attenuation_enforces_monotonic_bounds() {
        let base = compile_cgroup_profile(128, 512 * 1024 * 1024, 50, 200).unwrap();
        let tighter = compile_cgroup_profile(64, 256 * 1024 * 1024, 25, 100).unwrap();
        let wider_io = compile_cgroup_profile(64, 256 * 1024 * 1024, 25, 300).unwrap();
        let wider_pids = compile_cgroup_profile(256, 256 * 1024 * 1024, 25, 100).unwrap();
        assert!(is_cgroup_attenuation(&base, &tighter));
        assert!(is_cgroup_attenuation(&base, &base));
        assert!(!is_cgroup_attenuation(&base, &wider_io));
        assert!(!is_cgroup_attenuation(&base, &wider_pids));
    }

    #[test]
    fn landlock_attenuation_blocks_path_and_right_expansion() {
        let base =
            compile_landlock_plan(&[("/var/lib/luna/app1".to_owned(), FsAccess::READ_WRITE)])
                .unwrap();
        let sub_ro =
            compile_landlock_plan(&[("/var/lib/luna/app1/cache".to_owned(), FsAccess::READ_ONLY)])
                .unwrap();
        // READ_ONLY includes EXECUTE (bit 0) which READ_WRITE does not grant.
        assert!(!is_landlock_attenuation(&base, &sub_ro));

        let base_ro =
            compile_landlock_plan(&[("/var/lib/luna/app1".to_owned(), FsAccess::READ_ONLY)])
                .unwrap();
        assert!(is_landlock_attenuation(&base_ro, &sub_ro));

        let sibling =
            compile_landlock_plan(&[("/var/lib/luna/app1_other".to_owned(), FsAccess::READ_ONLY)])
                .unwrap();
        assert!(!is_landlock_attenuation(&base_ro, &sibling));
    }

    #[test]
    fn syscall_and_fs_explanations_match_enforcement() {
        let program = compile_seccomp(Arch::X86_64, "strict-desktop-v1").unwrap();
        let calls = Arch::X86_64.syscall_numbers();
        let allowed = explain_syscall(
            &program,
            SeccompData {
                arch: Arch::X86_64.audit_arch(),
                nr: calls.read,
                args: [0; 6],
            },
        );
        assert!(allowed.allowed);
        assert_eq!(allowed.reason, SyscallReason::Allowlisted);

        let wx = explain_syscall(
            &program,
            SeccompData {
                arch: Arch::X86_64.audit_arch(),
                nr: calls.mmap,
                args: [0, 0, PROT_WRITE_EXEC as u64, 0, 0, 0],
            },
        );
        assert!(!wx.allowed);
        assert_eq!(wx.reason, SyscallReason::WxMemoryMapping);

        let x32 = explain_syscall(
            &program,
            SeccompData {
                arch: Arch::X86_64.audit_arch(),
                nr: X32_SYSCALL_BIT | calls.read,
                args: [0; 6],
            },
        );
        assert!(!x32.allowed);
        assert_eq!(x32.reason, SyscallReason::X32AbiBit);

        let plan = compile_landlock_plan(&[("/var/lib/luna/app1".to_owned(), FsAccess::READ_ONLY)])
            .unwrap();
        assert_eq!(
            explain_landlock_access(&plan, "/var/lib/luna/app1/doc.txt", FsAccess::READ_ONLY)
                .reason,
            FsDecisionReason::MatchedRule
        );
        assert_eq!(
            explain_landlock_access(&plan, "/var/lib/luna/app1/doc.txt", FsAccess::READ_WRITE)
                .reason,
            FsDecisionReason::AccessNotGranted
        );
        assert_eq!(
            explain_landlock_access(&plan, "/etc/passwd", FsAccess::READ_ONLY).reason,
            FsDecisionReason::NoCoveringRule
        );
        assert_eq!(
            explain_landlock_access(&plan, "/var/lib/luna/app1/../app2", FsAccess::READ_ONLY)
                .reason,
            FsDecisionReason::InvalidPath
        );
    }
}

#[cfg(kani)]
mod kani_proofs {
    use super::*;
    use crate::compile_cgroup_profile;

    #[kani::proof]
    fn verify_tier_latch_and_cgroup_attenuation() {
        let signals = RiskSignals {
            untrusted_code: kani::any(),
            parses_complex_media: kani::any(),
            legacy_x11: kani::any(),
            requires_jit: kani::any(),
            network_exposed: kani::any(),
            unknown_publisher: kani::any(),
        };
        let req = required_tier(&signals);
        if signals.untrusted_code
            || signals.parses_complex_media
            || signals.legacy_x11
            || signals.requires_jit
            || signals.network_exposed
            || signals.unknown_publisher
        {
            assert_eq!(req, ExecutionTier::MicroVm);
            assert!(verify_no_tier_downgrade(req, ExecutionTier::StandardContainer).is_err());
        }
        assert!(verify_no_tier_downgrade(req, req).is_ok());

        let base_pids: u32 = kani::any();
        let next_pids: u32 = kani::any();
        let base_io: u32 = kani::any();
        let next_io: u32 = kani::any();
        let mem = 64 * 1024 * 1024_u64;
        if let (Ok(base), Ok(next)) = (
            compile_cgroup_profile(base_pids, mem, 50, base_io),
            compile_cgroup_profile(next_pids, mem, 50, next_io),
        ) {
            let attenuated = is_cgroup_attenuation(&base, &next);
            if next_pids > base_pids || next_io > base_io {
                assert!(!attenuated);
            }
            if next_pids <= base_pids && next_io <= base_io {
                assert!(attenuated);
            }
        }
    }
}
