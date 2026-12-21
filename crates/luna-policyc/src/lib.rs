#![forbid(unsafe_code)]
#![deny(warnings)]

//! Pure, deterministic policy compilation. No syscalls, FFI, environment reads,
//! filesystem access, or mutable global state are permitted in this crate.

use std::fmt;

pub mod confinement;
pub use confinement::{
    ExecutionTier, FsDecisionReason, FsExplanation, RiskSignals, SyscallExplanation, SyscallReason,
    explain_landlock_access, explain_syscall, is_cgroup_attenuation, is_landlock_attenuation,
    required_tier, verify_no_tier_downgrade,
};

pub const SECCOMP_RET_KILL_PROCESS: u32 = 0x8000_0000;
pub const SECCOMP_RET_ALLOW: u32 = 0x7fff_0000;
const BPF_LD_W_ABS: u16 = 0x20;
const BPF_JMP_JEQ_K: u16 = 0x15;
const BPF_JMP_JSET_K: u16 = 0x45;
const BPF_ALU_AND_K: u16 = 0x54;
const BPF_RET_K: u16 = 0x06;
const ARCH_OFFSET: u32 = 4;
const NR_OFFSET: u32 = 0;
const ARG0_OFFSET: u32 = 16;
const ARG2_OFFSET: u32 = 32;
const X32_SYSCALL_BIT: u32 = 0x4000_0000;
const MAX_BPF_INSNS: usize = 4096;
const PROT_WRITE_EXEC: u32 = 0x6;

// Namespace, ptrace and process-control flags forbidden in clone().
const CLONE_FORBIDDEN_FLAGS: u32 = 0x0000_0080
    | 0x0000_2000
    | 0x0002_0000
    | 0x0080_0000
    | 0x0200_0000
    | 0x0400_0000
    | 0x0800_0000
    | 0x1000_0000
    | 0x2000_0000
    | 0x4000_0000;

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Arch {
    X86_64,
    Aarch64,
}

impl Arch {
    pub const fn audit_arch(self) -> u32 {
        match self {
            Self::X86_64 => 0xc000_003e,
            Self::Aarch64 => 0xc000_00b7,
        }
    }

    const fn syscall_numbers(self) -> Syscalls {
        match self {
            Self::X86_64 => Syscalls {
                read: 0,
                write: 1,
                close: 3,
                fstat: 5,
                mmap: 9,
                mprotect: 10,
                munmap: 11,
                brk: 12,
                rt_sigaction: 13,
                rt_sigprocmask: 14,
                rt_sigreturn: 15,
                pread64: 17,
                pwrite64: 18,
                readv: 19,
                writev: 20,
                nanosleep: 35,
                getpid: 39,
                execve: 59,
                exit: 60,
                getuid: 102,
                getgid: 104,
                geteuid: 107,
                getegid: 108,
                getppid: 110,
                sigaltstack: 131,
                clock_gettime: 228,
                futex: 202,
                set_tid_address: 218,
                exit_group: 231,
                openat: 257,
                newfstatat: 262,
                readlinkat: 267,
                set_robust_list: 273,
                getrandom: 318,
                rseq: 334,
                clone: 56,
                restart_syscall: 219,
            },
            Self::Aarch64 => Syscalls {
                read: 63,
                write: 64,
                close: 57,
                fstat: 80,
                mmap: 222,
                mprotect: 226,
                munmap: 215,
                brk: 214,
                rt_sigaction: 134,
                rt_sigprocmask: 135,
                rt_sigreturn: 139,
                pread64: 67,
                pwrite64: 68,
                readv: 65,
                writev: 66,
                nanosleep: 101,
                getpid: 172,
                execve: 221,
                exit: 93,
                getuid: 174,
                getgid: 176,
                geteuid: 175,
                getegid: 177,
                getppid: 173,
                sigaltstack: 132,
                clock_gettime: 113,
                futex: 98,
                set_tid_address: 96,
                exit_group: 94,
                openat: 56,
                newfstatat: 79,
                readlinkat: 78,
                set_robust_list: 99,
                getrandom: 278,
                rseq: 293,
                clone: 220,
                restart_syscall: 128,
            },
        }
    }
}

#[derive(Clone, Copy)]
struct Syscalls {
    read: u32,
    write: u32,
    close: u32,
    fstat: u32,
    mmap: u32,
    mprotect: u32,
    munmap: u32,
    brk: u32,
    rt_sigaction: u32,
    rt_sigprocmask: u32,
    rt_sigreturn: u32,
    pread64: u32,
    pwrite64: u32,
    readv: u32,
    writev: u32,
    nanosleep: u32,
    getpid: u32,
    execve: u32,
    exit: u32,
    getuid: u32,
    getgid: u32,
    geteuid: u32,
    getegid: u32,
    getppid: u32,
    sigaltstack: u32,
    clock_gettime: u32,
    futex: u32,
    set_tid_address: u32,
    exit_group: u32,
    openat: u32,
    newfstatat: u32,
    readlinkat: u32,
    set_robust_list: u32,
    getrandom: u32,
    rseq: u32,
    clone: u32,
    restart_syscall: u32,
}

impl Syscalls {
    fn allowlist(self) -> Vec<u32> {
        vec![
            self.read,
            self.write,
            self.close,
            self.fstat,
            self.mmap,
            self.mprotect,
            self.munmap,
            self.brk,
            self.rt_sigaction,
            self.rt_sigprocmask,
            self.rt_sigreturn,
            self.pread64,
            self.pwrite64,
            self.readv,
            self.writev,
            self.nanosleep,
            self.getpid,
            self.execve,
            self.exit,
            self.getuid,
            self.getgid,
            self.geteuid,
            self.getegid,
            self.getppid,
            self.sigaltstack,
            self.clock_gettime,
            self.futex,
            self.set_tid_address,
            self.exit_group,
            self.openat,
            self.newfstatat,
            self.readlinkat,
            self.set_robust_list,
            self.getrandom,
            self.rseq,
            self.clone,
            self.restart_syscall,
        ]
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
#[repr(C)]
pub struct BpfInsn {
    pub code: u16,
    pub jt: u8,
    pub jf: u8,
    pub k: u32,
}

impl BpfInsn {
    const fn new(code: u16, jt: u8, jf: u8, k: u32) -> Self {
        Self { code, jt, jf, k }
    }
    const fn load(offset: u32) -> Self {
        Self::new(BPF_LD_W_ABS, 0, 0, offset)
    }
    const fn ret(value: u32) -> Self {
        Self::new(BPF_RET_K, 0, 0, value)
    }
    const fn jeq(value: u32, jf: u8) -> Self {
        Self::new(BPF_JMP_JEQ_K, 0, jf, value)
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum PolicyError {
    UnknownProfile,
    UnsupportedArchitecture,
    ProgramTooLarge,
    InvalidPath,
    PathOutsideBoundary,
    InvalidAppId,
    InvalidCategories,
    InvalidResourceLimits,
    ArithmeticOverflow,
    TierDowngrade,
}

impl fmt::Display for PolicyError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{self:?}")
    }
}
impl std::error::Error for PolicyError {}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct SeccompProgram {
    arch: Arch,
    instructions: Vec<BpfInsn>,
    allowed_syscalls: Vec<u32>,
}

impl SeccompProgram {
    pub fn arch(&self) -> Arch {
        self.arch
    }
    pub fn instructions(&self) -> &[BpfInsn] {
        &self.instructions
    }
    pub fn allowed_syscalls(&self) -> &[u32] {
        &self.allowed_syscalls
    }
}

pub fn hard_banned_syscalls(arch: Arch) -> &'static [u32] {
    match arch {
        Arch::X86_64 => &[
            16, 101, 134, 135, 165, 166, 175, 176, 246, 248, 249, 250, 272, 298, 303, 304, 308,
            310, 311, 320, 321, 323, 425, 426, 427, 428, 429, 430, 431, 432, 433, 435, 436, 437,
            438, 440, 442,
        ],
        Arch::Aarch64 => &[
            29, 39, 40, 92, 97, 104, 105, 106, 117, 217, 218, 219, 241, 264, 265, 268, 270, 271,
            273, 280, 282, 294, 425, 426, 427, 428, 429, 430, 431, 432, 433, 435, 436, 437, 438,
            440, 442,
        ],
    }
}

pub fn is_hard_banned_syscall(arch: Arch, nr: u32) -> bool {
    hard_banned_syscalls(arch).contains(&nr)
}

fn emit_specialized(instructions: &mut Vec<BpfInsn>, nr: u32, kind: u8) {
    match kind {
        1 => {
            // mmap/mprotect: reject simultaneous PROT_WRITE | PROT_EXEC.
            instructions.push(BpfInsn::new(BPF_JMP_JEQ_K, 0, 5, nr));
            instructions.push(BpfInsn::load(ARG2_OFFSET));
            instructions.push(BpfInsn::new(BPF_ALU_AND_K, 0, 0, PROT_WRITE_EXEC));
            instructions.push(BpfInsn::new(BPF_JMP_JEQ_K, 0, 1, PROT_WRITE_EXEC));
            instructions.push(BpfInsn::ret(SECCOMP_RET_KILL_PROCESS));
            instructions.push(BpfInsn::ret(SECCOMP_RET_ALLOW));
        }
        2 => {
            // clone(): forbid namespace and ptrace-related flags; clone3 is not allowlisted.
            instructions.push(BpfInsn::new(BPF_JMP_JEQ_K, 0, 4, nr));
            instructions.push(BpfInsn::load(ARG0_OFFSET));
            instructions.push(BpfInsn::new(BPF_JMP_JSET_K, 0, 1, CLONE_FORBIDDEN_FLAGS));
            instructions.push(BpfInsn::ret(SECCOMP_RET_KILL_PROCESS));
            instructions.push(BpfInsn::ret(SECCOMP_RET_ALLOW));
        }
        _ => {
            instructions.push(BpfInsn::jeq(nr, 1));
            instructions.push(BpfInsn::ret(SECCOMP_RET_ALLOW));
        }
    }
}

fn build_seccomp_program(arch: Arch, profile: &str) -> Result<SeccompProgram, PolicyError> {
    if profile != "strict-desktop-v1" {
        return Err(PolicyError::UnknownProfile);
    }
    let calls = arch.syscall_numbers();
    let allowlist = calls.allowlist();
    if allowlist.iter().any(|nr| is_hard_banned_syscall(arch, *nr)) {
        return Err(PolicyError::UnsupportedArchitecture);
    }

    let mut instructions = Vec::with_capacity(160);
    // Architecture discrimination must be the first operation.
    instructions.push(BpfInsn::load(ARCH_OFFSET));
    instructions.push(BpfInsn::new(BPF_JMP_JEQ_K, 1, 0, arch.audit_arch()));
    instructions.push(BpfInsn::ret(SECCOMP_RET_KILL_PROCESS));

    instructions.push(BpfInsn::load(NR_OFFSET));
    if arch == Arch::X86_64 {
        // x32 shares AUDIT_ARCH_X86_64 but uses the x32 syscall-number bit.
        instructions.push(BpfInsn::new(BPF_JMP_JSET_K, 0, 1, X32_SYSCALL_BIT));
        instructions.push(BpfInsn::ret(SECCOMP_RET_KILL_PROCESS));
    }

    for nr in &allowlist {
        if *nr == calls.mmap || *nr == calls.mprotect {
            emit_specialized(&mut instructions, *nr, 1);
        } else if *nr == calls.clone {
            emit_specialized(&mut instructions, *nr, 2);
        } else {
            emit_specialized(&mut instructions, *nr, 0);
        }
    }
    // Unknown syscalls, ioctl, socket, connect, clone3, mount and namespace APIs die here.
    instructions.push(BpfInsn::ret(SECCOMP_RET_KILL_PROCESS));

    if instructions.len() > MAX_BPF_INSNS || instructions.len() > u16::MAX as usize {
        return Err(PolicyError::ProgramTooLarge);
    }
    Ok(SeccompProgram {
        arch,
        instructions,
        allowed_syscalls: allowlist,
    })
}

pub fn compile_seccomp(arch: Arch, profile: &str) -> Result<SeccompProgram, PolicyError> {
    let result = build_seccomp_program(arch, profile)?;
    verify_seccomp_program(&result)?;
    Ok(result)
}

pub fn verify_seccomp_program(program: &SeccompProgram) -> Result<(), PolicyError> {
    let ins = program.instructions();
    if ins.len() < 5
        || ins[0] != BpfInsn::load(ARCH_OFFSET)
        || ins[1] != BpfInsn::new(BPF_JMP_JEQ_K, 1, 0, program.arch.audit_arch())
        || ins[2] != BpfInsn::ret(SECCOMP_RET_KILL_PROCESS)
        || ins.last() != Some(&BpfInsn::ret(SECCOMP_RET_KILL_PROCESS))
        || program
            .allowed_syscalls
            .iter()
            .any(|n| is_hard_banned_syscall(program.arch, *n))
    {
        return Err(PolicyError::UnsupportedArchitecture);
    }
    for nr in hard_banned_syscalls(program.arch) {
        if evaluate_seccomp(
            program,
            SeccompData {
                arch: program.arch.audit_arch(),
                nr: *nr,
                args: [0; 6],
            },
        ) != SECCOMP_RET_KILL_PROCESS
        {
            return Err(PolicyError::UnsupportedArchitecture);
        }
    }
    Ok(())
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct SeccompData {
    pub arch: u32,
    pub nr: u32,
    pub args: [u64; 6],
}

pub fn evaluate_seccomp(program: &SeccompProgram, data: SeccompData) -> u32 {
    let ins = &program.instructions;
    let mut accumulator = 0_u32;
    let mut pc = 0_usize;
    let mut steps = 0_usize;
    while pc < ins.len() && steps <= ins.len() {
        steps += 1;
        let current = ins[pc];
        match current.code {
            BPF_LD_W_ABS => {
                accumulator = match current.k {
                    ARCH_OFFSET => data.arch,
                    NR_OFFSET => data.nr,
                    ARG0_OFFSET => data.args[0] as u32,
                    ARG2_OFFSET => data.args[2] as u32,
                    _ => return SECCOMP_RET_KILL_PROCESS,
                };
                pc += 1;
            }
            BPF_JMP_JEQ_K => {
                pc += 1 + if accumulator == current.k {
                    current.jt as usize
                } else {
                    current.jf as usize
                };
            }
            BPF_JMP_JSET_K => {
                pc += 1 + if accumulator & current.k != 0 {
                    current.jt as usize
                } else {
                    current.jf as usize
                };
            }
            BPF_ALU_AND_K => {
                accumulator &= current.k;
                pc += 1;
            }
            BPF_RET_K => return current.k,
            _ => return SECCOMP_RET_KILL_PROCESS,
        }
    }
    SECCOMP_RET_KILL_PROCESS
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NormalizedPath(String);

impl NormalizedPath {
    pub fn as_str(&self) -> &str {
        &self.0
    }
}

fn validate_absolute_path(path: &str) -> Result<(), PolicyError> {
    let bytes = path.as_bytes();
    if bytes.len() < 2 || bytes[0] != b'/' || bytes[bytes.len() - 1] == b'/' {
        return Err(PolicyError::InvalidPath);
    }
    let mut comp_len = 0_usize;
    let mut dot_count = 0_usize;
    let mut i = 1_usize;
    while i < bytes.len() {
        let b = bytes[i];
        if b == b'\0' || b == b'\\' {
            return Err(PolicyError::InvalidPath);
        }
        if b == b'/' {
            if comp_len == 0 || (dot_count == comp_len && comp_len <= 2) {
                return Err(PolicyError::InvalidPath);
            }
            comp_len = 0;
            dot_count = 0;
        } else {
            comp_len += 1;
            if b == b'.' {
                dot_count += 1;
            }
        }
        i += 1;
    }
    if comp_len == 0 || (dot_count == comp_len && comp_len <= 2) {
        return Err(PolicyError::InvalidPath);
    }
    Ok(())
}

pub fn normalize_absolute_path(path: &str) -> Result<NormalizedPath, PolicyError> {
    validate_absolute_path(path)?;
    Ok(NormalizedPath(path.to_owned()))
}

pub fn path_is_strictly_beneath(parent: &str, child: &str) -> bool {
    // Do not rely on callers to have normalized either operand. In particular,
    // a raw child containing ".." must never be reported as inside a jail.
    let parent_valid = parent == "/" || validate_absolute_path(parent).is_ok();
    if !parent_valid || validate_absolute_path(child).is_err() {
        return false;
    }
    if parent == "/" {
        return child.len() > 1;
    }
    let p = parent.as_bytes();
    let c = child.as_bytes();
    if c.len() <= p.len() + 1 || c[p.len()] != b'/' {
        return false;
    }
    let mut idx = 0_usize;
    while idx < p.len() {
        if c[idx] != p[idx] {
            return false;
        }
        idx += 1;
    }
    true
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct FsAccess(u64);
impl FsAccess {
    pub const fn bits(self) -> u64 {
        self.0
    }
    pub const READ_ONLY: Self = Self((1 << 0) | (1 << 2) | (1 << 3));
    pub const READ_WRITE: Self = Self(
        (1 << 2)
            | (1 << 3)
            | (1 << 1)
            | (1 << 4)
            | (1 << 5)
            | (1 << 7)
            | (1 << 8)
            | (1 << 9)
            | (1 << 10)
            | (1 << 12)
            | (1 << 13)
            | (1 << 14),
    );
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct LandlockPathRule {
    path: NormalizedPath,
    access: FsAccess,
}

impl LandlockPathRule {
    pub fn path(&self) -> &NormalizedPath {
        &self.path
    }
    pub fn access(&self) -> FsAccess {
        self.access
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct LandlockPlan {
    minimum_abi: u32,
    handled_fs_access: u64,
    handled_net_access: u64,
    rules: Vec<LandlockPathRule>,
}

impl LandlockPlan {
    pub fn minimum_abi(&self) -> u32 {
        self.minimum_abi
    }
    pub fn handled_fs_access(&self) -> u64 {
        self.handled_fs_access
    }
    pub fn handled_net_access(&self) -> u64 {
        self.handled_net_access
    }
    pub fn rules(&self) -> &[LandlockPathRule] {
        &self.rules
    }
}

pub fn compile_landlock_plan(rules: &[(String, FsAccess)]) -> Result<LandlockPlan, PolicyError> {
    if rules.is_empty() {
        return Err(PolicyError::InvalidPath);
    }
    let mut compiled = Vec::with_capacity(rules.len());
    for (path, access) in rules {
        let normalized = normalize_absolute_path(path)?;
        if !matches!(access.0, x if x == FsAccess::READ_ONLY.0 || x == FsAccess::READ_WRITE.0) {
            return Err(PolicyError::InvalidPath);
        }
        compiled.push(LandlockPathRule {
            path: normalized,
            access: *access,
        });
    }
    // ABI 5 covers all 16 filesystem access bits (0..=15), including EXECUTE
    // (bit 0), REFER, TRUNCATE and IOCTL_DEV, plus TCP connect/bind controls.
    let handled_fs =
        FsAccess::READ_ONLY.0 | FsAccess::READ_WRITE.0 | (1 << 6) | (1 << 11) | (1 << 15);
    let handled_net = (1 << 0) | (1 << 1);
    Ok(LandlockPlan {
        minimum_abi: 5,
        handled_fs_access: handled_fs,
        handled_net_access: handled_net,
        rules: compiled,
    })
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CgroupProfile {
    pids_max: u32,
    memory_max: u64,
    memory_swap_max: u64,
    cpu_quota_us: u64,
    cpu_period_us: u64,
    io_weight: u32,
}

impl CgroupProfile {
    pub fn pids_max(&self) -> u32 {
        self.pids_max
    }
    pub fn memory_max(&self) -> u64 {
        self.memory_max
    }
    pub fn memory_swap_max(&self) -> u64 {
        self.memory_swap_max
    }
    pub fn cpu_quota_us(&self) -> u64 {
        self.cpu_quota_us
    }
    pub fn cpu_period_us(&self) -> u64 {
        self.cpu_period_us
    }
    pub fn io_weight(&self) -> u32 {
        self.io_weight
    }
}

pub fn compile_cgroup_profile(
    pids_max: u32,
    memory_max: u64,
    cpu_percent: u32,
    io_weight: u32,
) -> Result<CgroupProfile, PolicyError> {
    if !(2..=65_536).contains(&pids_max)
        || memory_max < 16 * 1024 * 1024
        || !(1..=1000).contains(&cpu_percent)
        || !(1..=10_000).contains(&io_weight)
    {
        return Err(PolicyError::InvalidResourceLimits);
    }
    let period = 100_000_u64;
    let quota = period
        .checked_mul(cpu_percent as u64)
        .ok_or(PolicyError::ArithmeticOverflow)?
        / 100;
    Ok(CgroupProfile {
        pids_max,
        memory_max,
        memory_swap_max: 0,
        cpu_quota_us: quota,
        cpu_period_us: period,
        io_weight,
    })
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CilPolicy {
    pub module: String,
    pub process_context: String,
    pub data_context: String,
}

fn cil_identifier(app_id: &str) -> Result<String, PolicyError> {
    if app_id.is_empty()
        || app_id.len() > 96
        || !app_id
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'.' || b == b'-')
    {
        return Err(PolicyError::InvalidAppId);
    }
    // Hex-encode every byte, including punctuation and underscores, so distinct
    // package IDs cannot collide after mapping into the SELinux identifier alphabet.
    let mut encoded = String::with_capacity(1 + app_id.len() * 2);
    encoded.push('a');
    for byte in app_id.bytes() {
        use std::fmt::Write as _;
        let _ = write!(encoded, "{byte:02x}");
    }
    Ok(encoded)
}

pub fn generate_selinux_cil(
    app_id: &str,
    category_a: u16,
    category_b: u16,
) -> Result<CilPolicy, PolicyError> {
    let id = cil_identifier(app_id)?;
    if category_a == category_b || category_a > 1023 || category_b > 1023 {
        return Err(PolicyError::InvalidCategories);
    }
    let domain = format!("luna_app_{id}_t");
    let data_type = format!("luna_app_{id}_data_t");
    let module = format!(
        "(type {domain})\n(type {data_type})\n         (typeattributeset domain ({domain}))\n         (typeattributeset file_type ({data_type}))\n         (allow {domain} {data_type} (dir (getattr open read search add_name remove_name write)))\n         (allow {domain} {data_type} (file (create getattr open read write append map unlink rename)))\n"
    );
    let categories = if category_a < category_b {
        format!("c{category_a},c{category_b}")
    } else {
        format!("c{category_b},c{category_a}")
    };
    Ok(CilPolicy {
        module,
        process_context: format!("system_u:system_r:{domain}:s0:{categories}"),
        data_context: format!("system_u:object_r:{data_type}:s0:{categories}"),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    #[test]
    fn bpf_checks_architecture_first_and_defaults_to_kill() {
        for arch in [Arch::X86_64, Arch::Aarch64] {
            let program = compile_seccomp(arch, "strict-desktop-v1").unwrap();
            assert_eq!(program.instructions()[0], BpfInsn::load(ARCH_OFFSET));
            assert_eq!(
                *program.instructions().last().unwrap(),
                BpfInsn::ret(SECCOMP_RET_KILL_PROCESS)
            );
            assert_eq!(
                evaluate_seccomp(
                    &program,
                    SeccompData {
                        arch: 0,
                        nr: 0,
                        args: [0; 6]
                    }
                ),
                SECCOMP_RET_KILL_PROCESS
            );
        }
    }

    #[test]
    fn x32_and_dangerous_syscalls_are_killed() {
        let p = compile_seccomp(Arch::X86_64, "strict-desktop-v1").unwrap();
        assert_eq!(
            evaluate_seccomp(
                &p,
                SeccompData {
                    arch: Arch::X86_64.audit_arch(),
                    nr: X32_SYSCALL_BIT,
                    args: [0; 6]
                }
            ),
            SECCOMP_RET_KILL_PROCESS
        );
        for nr in hard_banned_syscalls(Arch::X86_64) {
            assert_eq!(
                evaluate_seccomp(
                    &p,
                    SeccompData {
                        arch: Arch::X86_64.audit_arch(),
                        nr: *nr,
                        args: [0; 6]
                    }
                ),
                SECCOMP_RET_KILL_PROCESS
            );
        }
    }

    #[test]
    fn wx_mappings_and_namespace_clone_flags_are_killed() {
        let p = compile_seccomp(Arch::X86_64, "strict-desktop-v1").unwrap();
        let mmap = Arch::X86_64.syscall_numbers().mmap;
        assert_eq!(
            evaluate_seccomp(
                &p,
                SeccompData {
                    arch: Arch::X86_64.audit_arch(),
                    nr: mmap,
                    args: [0, 0, 6, 0, 0, 0]
                }
            ),
            SECCOMP_RET_KILL_PROCESS
        );
        assert_eq!(
            evaluate_seccomp(
                &p,
                SeccompData {
                    arch: Arch::X86_64.audit_arch(),
                    nr: mmap,
                    args: [0, 0, 5, 0, 0, 0]
                }
            ),
            SECCOMP_RET_ALLOW
        );
        let clone = Arch::X86_64.syscall_numbers().clone;
        assert_eq!(
            evaluate_seccomp(
                &p,
                SeccompData {
                    arch: Arch::X86_64.audit_arch(),
                    nr: clone,
                    args: [0x1000_0000, 0, 0, 0, 0, 0]
                }
            ),
            SECCOMP_RET_KILL_PROCESS
        );
        assert_eq!(
            evaluate_seccomp(
                &p,
                SeccompData {
                    arch: Arch::X86_64.audit_arch(),
                    nr: clone,
                    args: [0x0001_0000, 0, 0, 0, 0, 0]
                }
            ),
            SECCOMP_RET_ALLOW
        );
    }

    #[test]
    fn path_prefix_confusion_is_rejected() {
        assert!(path_is_strictly_beneath(
            "/var/lib/luna/app1",
            "/var/lib/luna/app1/data"
        ));
        assert!(!path_is_strictly_beneath(
            "/var/lib/luna/app1",
            "/var/lib/luna/app1_evil"
        ));
        assert!(!path_is_strictly_beneath(
            "/var/lib/luna/app1",
            "/var/lib/luna/app1/../app2"
        ));
        assert!(!path_is_strictly_beneath(
            "/var/lib/luna/app1",
            "/var/lib/luna/app1/./data"
        ));
        assert!(normalize_absolute_path("/var/lib/luna/app1/../app2").is_err());
        assert!(normalize_absolute_path("relative/path").is_err());
        assert!(normalize_absolute_path("/safe/\0bad").is_err());
    }

    proptest! {
        #[test]
        fn normalization_never_accepts_parent_component(prefix in "[a-z]{1,12}") {
            let candidate = format!("/var/lib/{prefix}/../escape");
            prop_assert!(normalize_absolute_path(&candidate).is_err());
        }
    }

    #[test]
    fn cgroup_has_zero_swap_and_bounded_quota() {
        let p = compile_cgroup_profile(128, 512 * 1024 * 1024, 25, 100).unwrap();
        assert_eq!(p.memory_swap_max, 0);
        assert_eq!(p.cpu_quota_us, 25_000);
        assert_eq!(p.cpu_period_us, 100_000);
        assert_eq!(p.io_weight(), 100);
    }

    #[test]
    fn landlock_plan_handles_all_required_abi5_rights() {
        let ro_plan =
            compile_landlock_plan(&[("/var/lib/luna/app1".to_owned(), FsAccess::READ_ONLY)])
                .unwrap();
        let rw_plan =
            compile_landlock_plan(&[("/var/lib/luna/app1".to_owned(), FsAccess::READ_WRITE)])
                .unwrap();
        let all_fs_abi5 = (1_u64 << 16) - 1;
        let all_net_abi5 = (1_u64 << 2) - 1;
        for plan in [ro_plan, rw_plan] {
            assert_eq!(plan.minimum_abi(), 5);
            assert_eq!(plan.handled_fs_access(), all_fs_abi5);
            assert_eq!(plan.handled_net_access(), all_net_abi5);
            for rule in plan.rules() {
                assert_eq!(rule.access().bits() & !plan.handled_fs_access(), 0);
            }
        }
    }

    #[test]
    fn cil_has_unique_domain_and_mcs_contexts() {
        let p = generate_selinux_cil("org.lunaos.editor", 11, 12).unwrap();
        let expected_id = cil_identifier("org.lunaos.editor").unwrap();
        assert!(p.module.contains(&format!("luna_app_{expected_id}_t")));
        assert!(p.process_context.ends_with(":s0:c11,c12"));
        let dash = generate_selinux_cil("org.foo-bar", 21, 22).unwrap();
        let underscore = generate_selinux_cil("org.foo_bar", 21, 22).unwrap();
        assert_ne!(dash.module, underscore.module);
        assert_ne!(dash.process_context, underscore.process_context);
        assert_ne!(
            p.process_context,
            generate_selinux_cil("org.lunaos.editor", 13, 14)
                .unwrap()
                .process_context
        );
    }
}

#[cfg(kani)]
mod kani_proofs {
    use super::*;

    #[kani::proof]
    #[kani::unwind(48)]
    fn verify_seccomp_x86_64_invariants() {
        let arch = Arch::X86_64;
        // Skip the 37 redundant concrete evaluations inside verify_seccomp_program;
        // this harness proves the invariant universally across all u32 syscalls.
        let program = build_seccomp_program(arch, "strict-desktop-v1").unwrap();
        let ins = program.instructions();
        assert_eq!(ins[0], BpfInsn::load(ARCH_OFFSET));
        assert_eq!(ins[1], BpfInsn::new(BPF_JMP_JEQ_K, 1, 0, arch.audit_arch()));
        assert_eq!(ins[2], BpfInsn::ret(SECCOMP_RET_KILL_PROCESS));
        assert_eq!(ins.last(), Some(&BpfInsn::ret(SECCOMP_RET_KILL_PROCESS)));
        let nr: u32 = kani::any();
        let runtime_arch: u32 = kani::any();
        let arg0: u32 = kani::any();
        let arg2: u32 = kani::any();
        let action = evaluate_seccomp(
            &program,
            SeccompData {
                arch: runtime_arch,
                nr,
                args: [u64::from(arg0), 0, u64::from(arg2), 0, 0, 0],
            },
        );
        if runtime_arch != arch.audit_arch() || is_hard_banned_syscall(arch, nr) {
            assert_eq!(action, SECCOMP_RET_KILL_PROCESS);
        }
        if action == SECCOMP_RET_ALLOW {
            assert!(!is_hard_banned_syscall(arch, nr));
        }
        if nr & X32_SYSCALL_BIT != 0 {
            assert_eq!(action, SECCOMP_RET_KILL_PROCESS);
        }
    }

    #[kani::proof]
    #[kani::unwind(48)]
    fn verify_seccomp_aarch64_invariants() {
        let arch = Arch::Aarch64;
        let program = build_seccomp_program(arch, "strict-desktop-v1").unwrap();
        let ins = program.instructions();
        assert_eq!(ins[0], BpfInsn::load(ARCH_OFFSET));
        assert_eq!(ins[1], BpfInsn::new(BPF_JMP_JEQ_K, 1, 0, arch.audit_arch()));
        assert_eq!(ins[2], BpfInsn::ret(SECCOMP_RET_KILL_PROCESS));
        assert_eq!(ins.last(), Some(&BpfInsn::ret(SECCOMP_RET_KILL_PROCESS)));
        let nr: u32 = kani::any();
        let runtime_arch: u32 = kani::any();
        let arg0: u32 = kani::any();
        let arg2: u32 = kani::any();
        let action = evaluate_seccomp(
            &program,
            SeccompData {
                arch: runtime_arch,
                nr,
                args: [u64::from(arg0), 0, u64::from(arg2), 0, 0, 0],
            },
        );
        if runtime_arch != arch.audit_arch() || is_hard_banned_syscall(arch, nr) {
            assert_eq!(action, SECCOMP_RET_KILL_PROCESS);
        }
        if action == SECCOMP_RET_ALLOW {
            assert!(!is_hard_banned_syscall(arch, nr));
        }
    }

    #[kani::proof]
    #[kani::unwind(30)]
    fn verify_landlock_path_confinement() {
        let choice: u8 = kani::any();
        let path = match choice % 4 {
            0 => "/var/lib/luna/app1/data",
            1 => "var/lib/luna/app1/data",
            2 => "/var/lib/luna/app1/../app2",
            _ => "/var/lib/luna/app1/\0escape",
        };
        if choice % 4 == 0 {
            let normalized = normalize_absolute_path(path).unwrap();
            assert!(path_is_strictly_beneath(
                "/var/lib/luna/app1",
                normalized.as_str()
            ));
        } else {
            assert!(normalize_absolute_path(path).is_err());
        }
        assert!(!path_is_strictly_beneath(
            "/var/lib/luna/app1",
            "/var/lib/luna/app1_evil"
        ));
    }
}
