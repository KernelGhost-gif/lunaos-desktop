#![no_main]
use arbitrary::Arbitrary;
use libfuzzer_sys::fuzz_target;
use luna_policyc::{
    compile_cgroup_profile, compile_landlock_plan, compile_seccomp, evaluate_seccomp,
    hard_banned_syscalls, is_hard_banned_syscall, normalize_absolute_path, Arch,
    FsAccess, SeccompData, SECCOMP_RET_KILL_PROCESS,
};

#[derive(Arbitrary, Debug)]
struct FuzzPolicy {
    architecture: u8,
    profile: String,
    path: String,
    pids_max: u32,
    memory_max: u64,
    cpu_percent: u32,
    io_weight: u32,
}

fuzz_target!(|data: &[u8]| {
    if data.len() > 16 * 1024 {
        return;
    }
    let mut unstructured = arbitrary::Unstructured::new(data);
    if let Ok(input) = FuzzPolicy::arbitrary(&mut unstructured) {
        let arch = if input.architecture & 1 == 0 {
            Arch::X86_64
        } else {
            Arch::Aarch64
        };

        // Compile exact production policy code from structured manifest-like fields.
        if let Ok(program) = compile_seccomp(arch, &input.profile) {
            for syscall in hard_banned_syscalls(arch) {
                assert_eq!(
                    evaluate_seccomp(
                        &program,
                        SeccompData {
                            arch: arch.audit_arch(),
                            nr: *syscall,
                            args: [0; 6],
                        },
                    ),
                    SECCOMP_RET_KILL_PROCESS
                );
            }
            let nr: u32 = input.pids_max;
            if is_hard_banned_syscall(arch, nr) {
                assert_eq!(
                    evaluate_seccomp(
                        &program,
                        SeccompData {
                            arch: arch.audit_arch(),
                            nr,
                            args: [0; 6],
                        },
                    ),
                    SECCOMP_RET_KILL_PROCESS
                );
            }
            assert_eq!(
                evaluate_seccomp(
                    &program,
                    SeccompData {
                        arch: arch.audit_arch() ^ 1,
                        nr: 0,
                        args: [0; 6],
                    },
                ),
                SECCOMP_RET_KILL_PROCESS
            );
        }

        if let Ok(path) = normalize_absolute_path(&input.path) {
            assert!(!path.as_str().split('/').any(|part| part == "." || part == ".."));
            assert!(!path.as_str().contains('\0'));
        }

        if let Ok(plan) = compile_landlock_plan(&[(
            input.path.clone(),
            FsAccess::READ_ONLY,
        )]) {
            assert_eq!(plan.minimum_abi(), 5);
        }

        if let Ok(cgroup) = compile_cgroup_profile(
            input.pids_max,
            input.memory_max,
            input.cpu_percent,
            input.io_weight,
        ) {
            assert_eq!(cgroup.memory_swap_max(), 0);
            assert!(cgroup.pids_max() >= 2);
            assert!(cgroup.cpu_quota_us() <= cgroup.cpu_period_us() * 10);
            assert!((1..=10_000).contains(&cgroup.io_weight()));
        }
    }
});
