#![deny(unsafe_op_in_unsafe_fn)]
#![deny(warnings)]

//! Audited Linux syscall boundary. Pure policy decisions live in luna-policyc.
//! This crate is the only workspace crate permitted to use unsafe Rust.

#[cfg(not(target_os = "linux"))]
compile_error!("luna-sys requires Linux");

use luna_policyc::{BpfInsn, LandlockPlan, SeccompProgram};
use std::ffi::CString;
use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Write};
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd, RawFd};
use std::os::unix::fs::OpenOptionsExt;
use std::path::{Path, PathBuf};

const SECCOMP_SET_MODE_FILTER: libc::c_uint = 1;
const SECCOMP_FILTER_FLAG_TSYNC: libc::c_uint = 1;
const LANDLOCK_CREATE_RULESET_VERSION: libc::c_uint = 1;
const SO_PEERPIDFD: libc::c_int = 77;
const LANDLOCK_RULE_PATH_BENEATH: libc::c_uint = 1;
const LANDLOCK_CREATE_RULESET_SYSCALL: libc::c_long = 444;
const LANDLOCK_ADD_RULE_SYSCALL: libc::c_long = 445;
const LANDLOCK_RESTRICT_SELF_SYSCALL: libc::c_long = 446;
const OPENAT2_SYSCALL: libc::c_long = 437;
const CLONE3_SYSCALL: libc::c_long = 435;
const PIDFD_OPEN_SYSCALL: libc::c_long = 434;
const FS_IOC_MEASURE_VERITY: libc::c_ulong = 0xc004_6686;
const FS_VERITY_HASH_ALG_SHA256: u16 = 1;
const KVM_GET_API_VERSION: libc::c_ulong = 0xae00;
const KVM_API_VERSION: i32 = 12;
const CLOSE_RANGE: libc::c_long = 436;
const PR_CAP_AMBIENT: libc::c_int = 47;
const PR_CAP_AMBIENT_CLEAR_ALL: libc::c_ulong = 4;
const PR_CAP_LAST_CAP_MAX: libc::c_ulong = 63;
const RESOLVE_NO_MAGICLINKS: u64 = 0x02;
const RESOLVE_NO_SYMLINKS: u64 = 0x04;
const RESOLVE_BENEATH: u64 = 0x08;

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct PeerCredentials {
    pub pid: libc::pid_t,
    pub uid: libc::uid_t,
    pub gid: libc::gid_t,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct KvmInfo {
    pub api_version: i32,
}

#[derive(Clone, Debug)]
pub struct CgroupV2 {
    path: PathBuf,
}

impl CgroupV2 {
    pub fn create(
        root: &Path,
        name: &str,
        profile: &luna_policyc::CgroupProfile,
    ) -> io::Result<Self> {
        if name.is_empty()
            || !name
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
        {
            return Err(io::Error::new(
                io::ErrorKind::InvalidInput,
                "invalid cgroup name",
            ));
        }
        let controllers = fs::read_to_string(root.join("cgroup.controllers"))?;
        for required in ["cpu", "memory", "pids", "io"] {
            if !controllers.split_whitespace().any(|v| v == required) {
                return Err(io::Error::new(
                    io::ErrorKind::Unsupported,
                    format!("cgroup controller {required} is unavailable"),
                ));
            }
        }
        let path = root.join(name);
        fs::create_dir(&path)?;
        let writes = [
            ("memory.max", profile.memory_max().to_string()),
            ("memory.swap.max", profile.memory_swap_max().to_string()),
            ("pids.max", profile.pids_max().to_string()),
            (
                "cpu.max",
                format!("{} {}", profile.cpu_quota_us(), profile.cpu_period_us()),
            ),
            ("io.weight", format!("default {}", profile.io_weight())),
        ];
        for (file, value) in writes {
            if let Err(error) = fs::write(path.join(file), value) {
                let _ = fs::remove_dir(&path);
                return Err(error);
            }
        }
        Ok(Self { path })
    }

    pub fn attach_pid(&self, pid: u32) -> io::Result<()> {
        if pid == 0 {
            return Err(io::Error::new(
                io::ErrorKind::InvalidInput,
                "PID must be non-zero",
            ));
        }
        fs::write(self.path.join("cgroup.procs"), pid.to_string())
    }

    pub fn attach_current(&self) -> io::Result<()> {
        self.attach_pid(std::process::id())
    }

    pub fn path(&self) -> &Path {
        &self.path
    }

    pub fn remove(self) -> io::Result<()> {
        fs::remove_dir(self.path)
    }
}

#[repr(C)]
struct LandlockRulesetAttr {
    handled_access_fs: u64,
    handled_access_net: u64,
}

#[repr(C)]
struct LandlockPathBeneathAttr {
    allowed_access: u64,
    parent_fd: i32,
    _padding: u32,
}

#[repr(C)]
struct OpenHow {
    flags: u64,
    mode: u64,
    resolve: u64,
}

#[repr(C)]
struct CapHeader {
    version: u32,
    pid: i32,
}

#[repr(C)]
#[derive(Clone, Copy)]
struct CapData {
    effective: u32,
    permitted: u32,
    inheritable: u32,
}

#[repr(C)]
struct FsVerityDigest {
    digest_algorithm: u16,
    digest_size: u16,
    digest: [u8; 32],
}

#[repr(align(8))]
struct ControlBuffer([u8; 64]);

fn last_errno() -> io::Error {
    io::Error::last_os_error()
}

fn close_fd(fd: RawFd) {
    if fd >= 0 {
        // SAFETY: fd is owned by this crate's local syscall path and is closed exactly once.
        unsafe {
            libc::close(fd);
        }
    }
}

/// The strict confinement setup must run in a freshly re-execed,
/// single-threaded helper. Landlock restrictions and Linux credentials are
/// thread-scoped; existing sibling threads would otherwise retain authority.
pub fn require_single_threaded() -> io::Result<()> {
    let tasks = fs::read_dir("/proc/self/task")?;
    let mut count = 0_usize;
    for task in tasks {
        task?;
        count += 1;
        if count > 1 {
            return Err(io::Error::new(
                io::ErrorKind::WouldBlock,
                "security setup requires a single-threaded re-exec helper",
            ));
        }
    }
    if count != 1 {
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "cannot determine current thread count",
        ));
    }
    Ok(())
}

pub fn set_no_new_privs() -> io::Result<()> {
    // SAFETY: PR_SET_NO_NEW_PRIVS takes scalar arguments and no pointers.
    let result = unsafe { libc::prctl(libc::PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) };
    if result == -1 {
        return Err(last_errno());
    }
    Ok(())
}

pub fn set_dumpable(enabled: bool) -> io::Result<()> {
    let value = i32::from(enabled);
    // SAFETY: PR_SET_DUMPABLE takes a scalar integer argument.
    let result = unsafe { libc::prctl(libc::PR_SET_DUMPABLE, value, 0, 0, 0) };
    if result == -1 {
        return Err(last_errno());
    }
    Ok(())
}

pub fn drop_all_capabilities() -> io::Result<()> {
    require_single_threaded()?;
    // Drop the bounding set before clearing the effective, permitted and inheritable sets.
    for capability in 0..=PR_CAP_LAST_CAP_MAX {
        // SAFETY: PR_CAPBSET_DROP consumes only a scalar capability number.
        let result = unsafe { libc::prctl(libc::PR_CAPBSET_DROP, capability, 0, 0, 0) };
        if result == -1 {
            let error = last_errno();
            if error.raw_os_error() != Some(libc::EINVAL) {
                return Err(error);
            }
        }
    }
    // SAFETY: PR_CAP_AMBIENT_CLEAR_ALL uses scalar arguments and does not dereference pointers.
    let ambient = unsafe { libc::prctl(PR_CAP_AMBIENT, PR_CAP_AMBIENT_CLEAR_ALL, 0, 0, 0) };
    if ambient == -1 {
        let error = last_errno();
        if error.raw_os_error() != Some(libc::EINVAL) {
            return Err(error);
        }
    }
    let header = CapHeader {
        version: 0x2008_0522,
        pid: 0,
    };
    let data = [CapData {
        effective: 0,
        permitted: 0,
        inheritable: 0,
    }; 2];
    // SAFETY: header and data follow Linux capability ABI v3, and both pointers remain valid for the syscall.
    let result = unsafe { libc::syscall(libc::SYS_capset, &header, data.as_ptr()) };
    if result == -1 {
        return Err(last_errno());
    }
    Ok(())
}

fn close_range(first: u32, last: u32) -> io::Result<()> {
    if first > last {
        return Ok(());
    }
    // SAFETY: close_range consumes scalar descriptor bounds and flags.
    let result = unsafe { libc::syscall(CLOSE_RANGE, first, last, 0_u32) };
    if result == -1 {
        return Err(last_errno());
    }
    Ok(())
}

pub fn descriptor_is_open(fd: RawFd) -> io::Result<bool> {
    if fd < 0 {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "descriptor must be non-negative",
        ));
    }
    // SAFETY: F_GETFD reads descriptor flags and does not dereference user pointers.
    let result = unsafe { libc::fcntl(fd, libc::F_GETFD) };
    if result >= 0 {
        return Ok(true);
    }
    let error = last_errno();
    if error.raw_os_error() == Some(libc::EBADF) {
        return Ok(false);
    }
    Err(error)
}

pub fn close_range_except(keep: &[RawFd]) -> io::Result<()> {
    let mut descriptors = keep
        .iter()
        .copied()
        .filter(|fd| *fd >= 3)
        .collect::<Vec<_>>();
    descriptors.sort_unstable();
    descriptors.dedup();
    let mut first = 3_u32;
    for fd in descriptors {
        let end = u32::try_from(fd).map_err(|_| {
            io::Error::new(
                io::ErrorKind::InvalidInput,
                "negative or invalid descriptor",
            )
        })?;
        if first < end {
            close_range(first, end - 1)?;
        }
        first = end
            .checked_add(1)
            .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "descriptor overflow"))?;
    }
    close_range(first, u32::MAX)
}

pub fn install_seccomp(program: &SeccompProgram) -> io::Result<()> {
    let filters = program
        .instructions()
        .iter()
        .map(|instruction: &BpfInsn| libc::sock_filter {
            code: instruction.code,
            jt: instruction.jt,
            jf: instruction.jf,
            k: instruction.k,
        })
        .collect::<Vec<_>>();
    if filters.is_empty() || filters.len() > u16::MAX as usize {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "invalid seccomp program length",
        ));
    }
    let filter_program = libc::sock_fprog {
        len: filters.len() as u16,
        filter: filters.as_ptr() as *mut libc::sock_filter,
    };
    // SAFETY: the sock_fprog points to a live, correctly laid out filter array for the duration of seccomp().
    let result = unsafe {
        libc::syscall(
            libc::SYS_seccomp,
            SECCOMP_SET_MODE_FILTER,
            SECCOMP_FILTER_FLAG_TSYNC,
            &filter_program as *const libc::sock_fprog,
        )
    };
    if result == -1 {
        return Err(last_errno());
    }
    // With SECCOMP_FILTER_FLAG_TSYNC, a positive TID is a synchronization
    // failure (the offending thread), not success. Treat only zero as success.
    if result != 0 {
        return Err(io::Error::new(
            io::ErrorKind::WouldBlock,
            format!("seccomp TSYNC failed on thread {result}"),
        ));
    }
    Ok(())
}

pub fn landlock_abi() -> io::Result<u32> {
    // SAFETY: VERSION mode explicitly requires a null attr pointer and zero size.
    let result = unsafe {
        libc::syscall(
            LANDLOCK_CREATE_RULESET_SYSCALL,
            std::ptr::null::<LandlockRulesetAttr>(),
            0_usize,
            LANDLOCK_CREATE_RULESET_VERSION,
        )
    };
    if result == -1 {
        return Err(last_errno());
    }
    u32::try_from(result)
        .map_err(|_| io::Error::new(io::ErrorKind::InvalidData, "invalid Landlock ABI version"))
}

fn open_path_beneath_root(path: &str) -> io::Result<OwnedFd> {
    let relative = path.strip_prefix('/').ok_or_else(|| {
        io::Error::new(
            io::ErrorKind::InvalidInput,
            "Landlock path must be absolute",
        )
    })?;
    let relative = CString::new(relative.as_bytes())
        .map_err(|_| io::Error::new(io::ErrorKind::InvalidInput, "NUL in path"))?;
    // SAFETY: open() receives a static NUL-terminated root path and scalar flags.
    let root_fd = unsafe { libc::open(c"/".as_ptr(), libc::O_PATH | libc::O_CLOEXEC) };
    if root_fd == -1 {
        return Err(last_errno());
    }
    let how = OpenHow {
        flags: (libc::O_PATH | libc::O_CLOEXEC) as u64,
        mode: 0,
        resolve: RESOLVE_BENEATH | RESOLVE_NO_MAGICLINKS | RESOLVE_NO_SYMLINKS,
    };
    // SAFETY: root_fd is a valid directory FD; relative is NUL-terminated; how is fully initialized.
    let result = unsafe {
        libc::syscall(
            OPENAT2_SYSCALL,
            root_fd,
            relative.as_ptr(),
            &how as *const OpenHow,
            std::mem::size_of::<OpenHow>(),
        )
    };
    let error = if result == -1 {
        Some(last_errno())
    } else {
        None
    };
    close_fd(root_fd);
    if let Some(error) = error {
        return Err(error);
    }
    let raw = i32::try_from(result)
        .map_err(|_| io::Error::new(io::ErrorKind::InvalidData, "invalid path FD"))?;
    // SAFETY: openat2 returned a newly owned descriptor on success.
    Ok(unsafe { OwnedFd::from_raw_fd(raw) })
}

/// Open an absolute path without following symlinks or magic links in any
/// component. The returned descriptor pins the resolved inode across later
/// verification, avoiding path re-resolution races after validation.
pub fn open_file_readonly_beneath(path: &Path) -> io::Result<File> {
    let relative = path
        .to_str()
        .and_then(|value| value.strip_prefix('/'))
        .filter(|value| !value.is_empty())
        .ok_or_else(|| {
            io::Error::new(io::ErrorKind::InvalidInput, "path must be absolute UTF-8")
        })?;
    let relative = CString::new(relative.as_bytes())
        .map_err(|_| io::Error::new(io::ErrorKind::InvalidInput, "NUL in path"))?;
    // SAFETY: open() receives a static NUL-terminated root path and scalar flags.
    let root_fd = unsafe { libc::open(c"/".as_ptr(), libc::O_PATH | libc::O_CLOEXEC) };
    if root_fd == -1 {
        return Err(last_errno());
    }
    let how = OpenHow {
        flags: (libc::O_RDONLY | libc::O_CLOEXEC | libc::O_NONBLOCK | libc::O_NOCTTY) as u64,
        mode: 0,
        resolve: RESOLVE_BENEATH | RESOLVE_NO_MAGICLINKS | RESOLVE_NO_SYMLINKS,
    };
    // SAFETY: root_fd is a valid directory FD; relative is NUL-terminated; how is fully initialized.
    let result = unsafe {
        libc::syscall(
            OPENAT2_SYSCALL,
            root_fd,
            relative.as_ptr(),
            &how as *const OpenHow,
            std::mem::size_of::<OpenHow>(),
        )
    };
    let error = if result == -1 {
        Some(last_errno())
    } else {
        None
    };
    close_fd(root_fd);
    if let Some(error) = error {
        return Err(error);
    }
    let raw = i32::try_from(result)
        .map_err(|_| io::Error::new(io::ErrorKind::InvalidData, "invalid verified file FD"))?;
    // SAFETY: openat2 returned a newly owned read-only descriptor on success.
    let file = unsafe { File::from_raw_fd(raw) };
    if !file.metadata()?.is_file() {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "verified package path is not a regular file",
        ));
    }
    Ok(file)
}

pub fn apply_landlock_plan(plan: &LandlockPlan) -> io::Result<()> {
    require_single_threaded()?;
    // Never let a manually constructed plan lower the project security floor.
    let required_abi = plan.minimum_abi().max(5);
    let required_fs_access = (1_u64 << 16) - 1;
    let required_net_access = (1_u64 << 2) - 1;
    if plan.handled_fs_access() & required_fs_access != required_fs_access
        || plan.handled_net_access() & required_net_access != required_net_access
        || plan.handled_fs_access() & !required_fs_access != 0
        || plan.handled_net_access() & !required_net_access != 0
        || plan
            .rules()
            .iter()
            .any(|rule| rule.access().bits() & !plan.handled_fs_access() != 0)
    {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "Landlock plan is missing required handled rights or contains invalid grants",
        ));
    }
    let abi = landlock_abi()?;
    if abi < required_abi {
        return Err(io::Error::new(
            io::ErrorKind::Unsupported,
            format!("Landlock ABI {abi} is below required {required_abi}"),
        ));
    }
    set_no_new_privs()?;
    let attr = LandlockRulesetAttr {
        handled_access_fs: plan.handled_fs_access(),
        handled_access_net: plan.handled_net_access(),
    };
    // SAFETY: attr is a valid Landlock ruleset attribute and the size matches its ABI layout.
    let ruleset = unsafe {
        libc::syscall(
            LANDLOCK_CREATE_RULESET_SYSCALL,
            &attr as *const LandlockRulesetAttr,
            std::mem::size_of::<LandlockRulesetAttr>(),
            0_u32,
        )
    };
    if ruleset == -1 {
        return Err(last_errno());
    }
    let ruleset_fd = ruleset as RawFd;

    for rule in plan.rules() {
        let path_fd = match open_path_beneath_root(rule.path().as_str()) {
            Ok(fd) => fd,
            Err(error) => {
                close_fd(ruleset_fd);
                return Err(error);
            }
        };
        let beneath = LandlockPathBeneathAttr {
            allowed_access: rule.access().bits(),
            parent_fd: path_fd.as_raw_fd(),
            _padding: 0,
        };
        // SAFETY: path_fd is an O_PATH descriptor and beneath points to a valid path-beneath rule.
        let added = unsafe {
            libc::syscall(
                LANDLOCK_ADD_RULE_SYSCALL,
                ruleset_fd,
                LANDLOCK_RULE_PATH_BENEATH,
                &beneath as *const LandlockPathBeneathAttr,
                0_u32,
            )
        };
        if added == -1 {
            let error = last_errno();
            drop(path_fd);
            close_fd(ruleset_fd);
            return Err(error);
        }
    }
    // SAFETY: ruleset_fd remains open and was created by landlock_create_ruleset.
    let restricted = unsafe { libc::syscall(LANDLOCK_RESTRICT_SELF_SYSCALL, ruleset_fd, 0_u32) };
    let error = if restricted == -1 {
        Some(last_errno())
    } else {
        None
    };
    close_fd(ruleset_fd);
    if let Some(error) = error {
        return Err(error);
    }
    Ok(())
}

pub fn set_mounts_private() -> io::Result<()> {
    require_single_threaded()?;
    // SAFETY: mount with null source/type/data is valid for MS_REC | MS_PRIVATE propagation change.
    let result = unsafe {
        libc::mount(
            std::ptr::null(),
            c"/".as_ptr(),
            std::ptr::null(),
            (libc::MS_REC | libc::MS_PRIVATE) as libc::c_ulong,
            std::ptr::null(),
        )
    };
    if result == -1 {
        return Err(last_errno());
    }
    Ok(())
}

pub fn unshare_namespaces(flags: libc::c_int) -> io::Result<()> {
    require_single_threaded()?;
    if flags & libc::CLONE_NEWPID != 0 {
        return Err(io::Error::new(
            io::ErrorKind::Unsupported,
            "CLONE_NEWPID requires the clone3/re-exec supervisor path",
        ));
    }
    // SAFETY: flags are supplied by the trusted launch plan, not application input.
    let result = unsafe { libc::unshare(flags) };
    if result == -1 {
        return Err(last_errno());
    }
    Ok(())
}

pub fn clone3_supported() -> bool {
    // A zero-sized clone_args request is rejected before a child can be created.
    // ENOSYS means the kernel does not implement clone3; EINVAL means it does.
    // SAFETY: null pointer and size zero are intentionally invalid and cannot create a task.
    let result = unsafe { libc::syscall(CLONE3_SYSCALL, std::ptr::null::<u8>(), 0_usize) };
    if result == 0 {
        return false;
    }
    last_errno().raw_os_error() == Some(libc::EINVAL)
}

pub fn pidfd_open(pid: libc::pid_t) -> io::Result<OwnedFd> {
    if pid <= 0 {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "PID must be positive",
        ));
    }
    // SAFETY: pid and flags are scalar pidfd_open arguments.
    let result = unsafe { libc::syscall(PIDFD_OPEN_SYSCALL, pid, 0_u32) };
    if result == -1 {
        return Err(last_errno());
    }
    let raw = i32::try_from(result)
        .map_err(|_| io::Error::new(io::ErrorKind::InvalidData, "invalid pidfd"))?;
    // SAFETY: pidfd_open returned a newly owned descriptor.
    Ok(unsafe { OwnedFd::from_raw_fd(raw) })
}

#[derive(Debug)]
pub struct PeerProcess {
    pub credentials: PeerCredentials,
    pidfd: OwnedFd,
}

impl PeerProcess {
    pub fn pidfd(&self) -> RawFd {
        self.pidfd.as_raw_fd()
    }
}

/// Obtain both SO_PEERCRED and the kernel-pinned SO_PEERPIDFD for the same
/// connected Unix socket. No PID-only fallback is permitted: ENOPROTOOPT,
/// ENODATA, or any malformed result must prevent portal authorization.
pub fn peer_process(socket_fd: RawFd) -> io::Result<PeerProcess> {
    let credentials = peer_credentials(socket_fd)?;
    let mut raw_pidfd: RawFd = -1;
    let mut length = std::mem::size_of::<RawFd>() as libc::socklen_t;
    // SAFETY: raw_pidfd and length are valid output buffers of exactly sizeof(int).
    // SO_PEERPIDFD creates one pidfd for the peer bound to this socket.
    let result = unsafe {
        libc::getsockopt(
            socket_fd,
            libc::SOL_SOCKET,
            SO_PEERPIDFD,
            &mut raw_pidfd as *mut RawFd as *mut libc::c_void,
            &mut length,
        )
    };
    if result == -1 {
        return Err(last_errno());
    }
    if length as usize != std::mem::size_of::<RawFd>() || raw_pidfd < 0 {
        if raw_pidfd >= 0 {
            close_fd(raw_pidfd);
        }
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "SO_PEERPIDFD returned an invalid descriptor result",
        ));
    }
    // SAFETY: successful SO_PEERPIDFD returned one newly allocated descriptor.
    let pidfd = unsafe { OwnedFd::from_raw_fd(raw_pidfd) };
    // Require close-on-exec even if the kernel's pidfd installation flags differ.
    // SAFETY: F_GETFD reads descriptor flags and does not dereference user pointers.
    let flags = unsafe { libc::fcntl(pidfd.as_raw_fd(), libc::F_GETFD) };
    if flags == -1 {
        return Err(last_errno());
    }
    if flags & libc::FD_CLOEXEC == 0 {
        // SAFETY: F_SETFD writes only the close-on-exec descriptor flag.
        let changed =
            unsafe { libc::fcntl(pidfd.as_raw_fd(), libc::F_SETFD, flags | libc::FD_CLOEXEC) };
        if changed == -1 {
            return Err(last_errno());
        }
    }
    Ok(PeerProcess { credentials, pidfd })
}

pub fn peer_credentials(socket_fd: RawFd) -> io::Result<PeerCredentials> {
    let mut credentials = libc::ucred {
        pid: 0,
        uid: 0,
        gid: 0,
    };
    let mut length = std::mem::size_of::<libc::ucred>() as libc::socklen_t;
    // SAFETY: credentials and length are valid output buffers for SO_PEERCRED.
    let result = unsafe {
        libc::getsockopt(
            socket_fd,
            libc::SOL_SOCKET,
            libc::SO_PEERCRED,
            &mut credentials as *mut libc::ucred as *mut libc::c_void,
            &mut length,
        )
    };
    if result == -1 {
        return Err(last_errno());
    }
    if length as usize != std::mem::size_of::<libc::ucred>() || credentials.pid <= 0 {
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "invalid SO_PEERCRED response",
        ));
    }
    Ok(PeerCredentials {
        pid: credentials.pid,
        uid: credentials.uid,
        gid: credentials.gid,
    })
}

fn cmsg_space_for_fd() -> usize {
    let raw = std::mem::size_of::<libc::cmsghdr>() + std::mem::size_of::<RawFd>();
    (raw + std::mem::size_of::<usize>() - 1) & !(std::mem::size_of::<usize>() - 1)
}

pub fn send_fd(socket_fd: RawFd, sent_fd: RawFd) -> io::Result<()> {
    let mut payload = [0_u8; 1];
    let mut iov = libc::iovec {
        iov_base: payload.as_mut_ptr() as *mut libc::c_void,
        iov_len: payload.len(),
    };
    let mut control = ControlBuffer([0; 64]);
    let header_len = std::mem::size_of::<libc::cmsghdr>();
    let space = cmsg_space_for_fd();
    // SAFETY: the buffer is explicitly aligned and large enough for one cmsghdr and one RawFd.
    unsafe {
        let header = control.0.as_mut_ptr() as *mut libc::cmsghdr;
        (*header).cmsg_len = header_len + std::mem::size_of::<RawFd>();
        (*header).cmsg_level = libc::SOL_SOCKET;
        (*header).cmsg_type = libc::SCM_RIGHTS;
        std::ptr::write(
            control.0.as_mut_ptr().add(header_len) as *mut RawFd,
            sent_fd,
        );
    }
    // SAFETY: all pointers in msghdr refer to live local buffers for the duration of sendmsg.
    let mut message: libc::msghdr = unsafe { std::mem::zeroed() };
    message.msg_iov = &mut iov;
    message.msg_iovlen = 1;
    message.msg_control = control.0.as_mut_ptr() as *mut libc::c_void;
    message.msg_controllen = space;
    // SAFETY: message references valid payload/control buffers and socket_fd is caller-owned.
    let sent = unsafe { libc::sendmsg(socket_fd, &message, libc::MSG_NOSIGNAL) };
    if sent == -1 {
        return Err(last_errno());
    }
    if sent != 1 {
        return Err(io::Error::new(
            io::ErrorKind::WriteZero,
            "SCM_RIGHTS frame was not sent",
        ));
    }
    Ok(())
}

fn cmsg_align(length: usize) -> usize {
    let alignment = std::mem::size_of::<usize>();
    (length + alignment - 1) & !(alignment - 1)
}

/// Close every descriptor installed by recvmsg when rejecting malformed or
/// oversized ancillary data. SCM_RIGHTS duplicates FDs into this process
/// before userspace validates the message, so returning early leaks them.
fn close_received_rights(control: &ControlBuffer, control_len: usize) {
    let header_size = std::mem::size_of::<libc::cmsghdr>();
    let aligned_header_size = cmsg_align(header_size);
    let mut offset = 0_usize;
    let bound = control_len.min(control.0.len());

    while offset.saturating_add(header_size) <= bound {
        // SAFETY: offset and header_size are bounded by the recvmsg control buffer;
        // read_unaligned avoids depending on ancillary-message alignment.
        let header = unsafe {
            std::ptr::read_unaligned(control.0.as_ptr().add(offset).cast::<libc::cmsghdr>())
        };
        let message_len = header.cmsg_len;
        if message_len < header_size || message_len > bound - offset {
            break;
        }
        if header.cmsg_level == libc::SOL_SOCKET && header.cmsg_type == libc::SCM_RIGHTS {
            let data_start = offset.saturating_add(aligned_header_size);
            let data_end = offset.saturating_add(message_len);
            let mut cursor = data_start;
            while cursor.saturating_add(std::mem::size_of::<RawFd>()) <= data_end {
                // SAFETY: cursor points to a complete RawFd payload inside the validated
                // SCM_RIGHTS cmsg_len range reported by the kernel.
                let fd = unsafe {
                    std::ptr::read_unaligned(control.0.as_ptr().add(cursor).cast::<RawFd>())
                };
                close_fd(fd);
                cursor = cursor.saturating_add(std::mem::size_of::<RawFd>());
            }
        }
        let step = cmsg_align(message_len);
        if step == 0 || offset.saturating_add(step) <= offset {
            break;
        }
        offset = offset.saturating_add(step);
    }
}

pub fn receive_one_fd(socket_fd: RawFd) -> io::Result<OwnedFd> {
    let mut payload = [0_u8; 1];
    let mut iov = libc::iovec {
        iov_base: payload.as_mut_ptr() as *mut libc::c_void,
        iov_len: payload.len(),
    };
    let mut control = ControlBuffer([0; 64]);
    // SAFETY: msghdr is zero-initialized before assigning its valid output buffers.
    let mut message: libc::msghdr = unsafe { std::mem::zeroed() };
    message.msg_iov = &mut iov;
    message.msg_iovlen = 1;
    message.msg_control = control.0.as_mut_ptr() as *mut libc::c_void;
    message.msg_controllen = control.0.len();
    // SAFETY: recvmsg writes only into the live message, iovec and aligned control buffers.
    let received = unsafe { libc::recvmsg(socket_fd, &mut message, libc::MSG_CMSG_CLOEXEC) };
    if received == -1 {
        return Err(last_errno());
    }
    if received != 1 || message.msg_flags & (libc::MSG_CTRUNC | libc::MSG_TRUNC) != 0 {
        close_received_rights(&control, message.msg_controllen);
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "truncated or malformed SCM_RIGHTS frame",
        ));
    }

    let header_len = std::mem::size_of::<libc::cmsghdr>();
    if message.msg_controllen != cmsg_space_for_fd() {
        close_received_rights(&control, message.msg_controllen);
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "SCM_RIGHTS frame must contain exactly one descriptor",
        ));
    }
    // SAFETY: recvmsg returned the exact control-buffer size for one FD and the buffer is aligned.
    let header = unsafe { std::ptr::read_unaligned(control.0.as_ptr().cast::<libc::cmsghdr>()) };
    if header.cmsg_level != libc::SOL_SOCKET
        || header.cmsg_type != libc::SCM_RIGHTS
        || header.cmsg_len != header_len + std::mem::size_of::<RawFd>()
    {
        close_received_rights(&control, message.msg_controllen);
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "unexpected ancillary data",
        ));
    }
    // SAFETY: the header validated the exact one-FD payload length inside the aligned control buffer.
    let raw_fd = unsafe {
        std::ptr::read_unaligned(
            control
                .0
                .as_ptr()
                .add(cmsg_align(header_len))
                .cast::<RawFd>(),
        )
    };
    if raw_fd < 0 {
        close_received_rights(&control, message.msg_controllen);
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "invalid received FD",
        ));
    }
    // SAFETY: SCM_RIGHTS created a new descriptor owned by this receiver.
    let owned = unsafe { OwnedFd::from_raw_fd(raw_fd) };
    // MSG_CMSG_CLOEXEC must have applied; if it did not, OwnedFd closes on return.
    // SAFETY: fcntl F_GETFD consumes only the descriptor and returns descriptor flags.
    let flags = unsafe { libc::fcntl(owned.as_raw_fd(), libc::F_GETFD) };
    if flags == -1 || flags & libc::FD_CLOEXEC == 0 {
        return Err(io::Error::new(
            io::ErrorKind::PermissionDenied,
            "received FD is not close-on-exec",
        ));
    }
    Ok(owned)
}

pub fn lock_exclusive(file: &File) -> io::Result<()> {
    // SAFETY: flock applies an advisory lock to a valid open file descriptor.
    let result = unsafe { libc::flock(file.as_raw_fd(), libc::LOCK_EX) };
    if result == -1 {
        return Err(last_errno());
    }
    Ok(())
}

pub fn unlock(file: &File) -> io::Result<()> {
    // SAFETY: flock unlock applies to a valid open file descriptor.
    let result = unsafe { libc::flock(file.as_raw_fd(), libc::LOCK_UN) };
    if result == -1 {
        return Err(last_errno());
    }
    Ok(())
}

pub fn measure_fsverity_sha256(file: &File) -> io::Result<[u8; 32]> {
    let mut digest = FsVerityDigest {
        digest_algorithm: 0,
        digest_size: 32,
        digest: [0; 32],
    };
    // SAFETY: digest has room for the requested 32-byte SHA-256 fs-verity digest.
    let result = unsafe { libc::ioctl(file.as_raw_fd(), FS_IOC_MEASURE_VERITY, &mut digest) };
    if result == -1 {
        return Err(last_errno());
    }
    if digest.digest_algorithm != FS_VERITY_HASH_ALG_SHA256 || digest.digest_size != 32 {
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "fs-verity returned a digest other than SHA-256",
        ));
    }
    Ok(digest.digest)
}

pub fn probe_kvm() -> io::Result<KvmInfo> {
    let file = OpenOptions::new().read(true).write(true).open("/dev/kvm")?;
    // SAFETY: KVM_GET_API_VERSION has no pointer argument and writes no memory.
    let version = unsafe { libc::ioctl(file.as_raw_fd(), KVM_GET_API_VERSION) };
    if version == -1 {
        return Err(last_errno());
    }
    if version != KVM_API_VERSION {
        return Err(io::Error::new(
            io::ErrorKind::Unsupported,
            format!("unexpected KVM API version {version}"),
        ));
    }
    Ok(KvmInfo {
        api_version: version,
    })
}

pub fn apply_hardening(
    landlock: &LandlockPlan,
    seccomp: &SeccompProgram,
    keep_fds: &[RawFd],
) -> io::Result<()> {
    require_single_threaded()?;
    set_no_new_privs()?;
    set_dumpable(false)?;
    drop_all_capabilities()?;
    apply_landlock_plan(landlock)?;
    close_range_except(keep_fds)?;
    install_seccomp(seccomp)
}

pub fn read_version_file(path: &Path) -> io::Result<Option<u64>> {
    let mut file = match OpenOptions::new()
        .read(true)
        .custom_flags(libc::O_CLOEXEC | libc::O_NOFOLLOW)
        .open(path)
    {
        Ok(file) => file,
        Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(None),
        Err(error) => return Err(error),
    };
    let mut text = String::new();
    file.read_to_string(&mut text)?;
    let trimmed = text.trim();
    if trimmed.is_empty() {
        return Ok(None);
    }
    let value = trimmed
        .parse::<u64>()
        .map_err(|_| io::Error::new(io::ErrorKind::InvalidData, "invalid rollback counter"))?;
    Ok(Some(value))
}

pub fn atomic_write_version(path: &Path, version: u64) -> io::Result<()> {
    let parent = path.parent().ok_or_else(|| {
        io::Error::new(
            io::ErrorKind::InvalidInput,
            "rollback counter requires a parent directory",
        )
    })?;
    let file_name = path
        .file_name()
        .and_then(|value| value.to_str())
        .ok_or_else(|| {
            io::Error::new(
                io::ErrorKind::InvalidInput,
                "rollback counter filename must be valid UTF-8",
            )
        })?;
    let temp = parent.join(format!(".{file_name}.{}.tmp", std::process::id()));
    let mut file = OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .custom_flags(libc::O_CLOEXEC | libc::O_NOFOLLOW)
        .open(&temp)?;
    writeln!(file, "{version}")?;
    file.sync_all()?;
    drop(file);
    fs::rename(&temp, path)?;
    File::open(parent)?.sync_all()?;
    Ok(())
}

pub fn path_exists_regular(path: &Path) -> io::Result<bool> {
    match fs::symlink_metadata(path) {
        Ok(metadata) => Ok(metadata.file_type().is_file()),
        Err(error) if error.kind() == io::ErrorKind::NotFound => Ok(false),
        Err(error) => Err(error),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn openat2_file_verification_allows_regular_file_and_rejects_symlinks() {
        use std::os::unix::fs::symlink;

        let dir = std::env::temp_dir().join(format!("luna-openat2-{}", std::process::id()));
        let outside =
            std::env::temp_dir().join(format!("luna-openat2-outside-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        let _ = fs::remove_file(&outside);
        fs::create_dir_all(&dir).unwrap();
        fs::write(&outside, b"outside").unwrap();
        let regular = dir.join("regular");
        fs::write(&regular, b"inside").unwrap();
        let link = dir.join("escape");
        symlink(&outside, &link).unwrap();

        let mut opened = open_file_readonly_beneath(&regular).unwrap();
        let mut contents = Vec::new();
        opened.read_to_end(&mut contents).unwrap();
        assert_eq!(contents, b"inside");
        assert!(open_file_readonly_beneath(&link).is_err());

        let _ = fs::remove_dir_all(&dir);
        let _ = fs::remove_file(&outside);
    }

    #[test]
    fn peer_process_uses_kernel_pinned_pidfd_and_cloexec() {
        use std::os::unix::net::UnixStream;

        let (_server, client) = UnixStream::pair().unwrap();
        let peer = peer_process(client.as_raw_fd()).expect("SO_PEERPIDFD must be available");
        assert_eq!(peer.credentials.pid, std::process::id() as libc::pid_t);
        assert!(descriptor_is_open(peer.pidfd()).unwrap());
        // SAFETY: F_GETFD reads descriptor flags for the owned pidfd.
        let flags = unsafe { libc::fcntl(peer.pidfd(), libc::F_GETFD) };
        assert_ne!(flags & libc::FD_CLOEXEC, 0);
    }

    #[test]
    fn clone3_probe_never_creates_a_child() {
        let _ = clone3_supported();
    }

    #[test]
    fn malformed_multi_fd_scm_rights_message_does_not_leak_descriptors() {
        use std::os::unix::net::UnixStream;

        let (sender, receiver) = UnixStream::pair().unwrap();
        let first = File::open("/dev/null").unwrap();
        let second = File::open("/dev/null").unwrap();
        let before = fs::read_dir("/proc/self/fd").unwrap().count();

        let mut payload = *b"x";
        let mut iov = libc::iovec {
            iov_base: payload.as_mut_ptr() as *mut libc::c_void,
            iov_len: payload.len(),
        };
        let mut control = ControlBuffer([0; 64]);
        let header_len = std::mem::size_of::<libc::cmsghdr>();
        let cmsg_len = header_len + 2 * std::mem::size_of::<RawFd>();
        let cmsg_space = cmsg_align(cmsg_len);
        // SAFETY: control is aligned and large enough for one cmsghdr and two RawFd values.
        unsafe {
            let header = control.0.as_mut_ptr().cast::<libc::cmsghdr>();
            (*header).cmsg_len = cmsg_len;
            (*header).cmsg_level = libc::SOL_SOCKET;
            (*header).cmsg_type = libc::SCM_RIGHTS;
            let data = control
                .0
                .as_mut_ptr()
                .add(cmsg_align(header_len))
                .cast::<RawFd>();
            std::ptr::write(data, first.as_raw_fd());
            std::ptr::write(data.add(1), second.as_raw_fd());
        }
        // SAFETY: the message points to live payload/control buffers and both source FDs are open.
        let mut message: libc::msghdr = unsafe { std::mem::zeroed() };
        message.msg_iov = &mut iov;
        message.msg_iovlen = 1;
        message.msg_control = control.0.as_mut_ptr().cast::<libc::c_void>();
        message.msg_controllen = cmsg_space;
        // SAFETY: sendmsg reads the valid msghdr, iovec and ancillary buffers for this call.
        let sent = unsafe { libc::sendmsg(sender.as_raw_fd(), &message, libc::MSG_NOSIGNAL) };
        assert_eq!(sent, 1);

        assert!(receive_one_fd(receiver.as_raw_fd()).is_err());
        let after = fs::read_dir("/proc/self/fd").unwrap().count();
        assert_eq!(after, before, "malformed SCM_RIGHTS descriptors leaked");
    }

    #[test]
    fn version_file_round_trip_uses_atomic_replace() {
        let dir = std::env::temp_dir().join(format!("luna-version-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        let path = dir.join("version");
        assert_eq!(read_version_file(&path).unwrap(), None);
        atomic_write_version(&path, 7).unwrap();
        assert_eq!(read_version_file(&path).unwrap(), Some(7));
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn cgroup_v2_writes_all_limits_including_io_weight() {
        let dir = std::env::temp_dir().join(format!("luna-cgroup-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        fs::write(dir.join("cgroup.controllers"), "cpu memory pids io\n").unwrap();
        let profile = luna_policyc::compile_cgroup_profile(64, 64 * 1024 * 1024, 50, 250).unwrap();
        let cgroup = CgroupV2::create(&dir, "app-test", &profile).unwrap();
        assert_eq!(
            fs::read_to_string(cgroup.path().join("memory.max")).unwrap(),
            (64 * 1024 * 1024).to_string()
        );
        assert_eq!(
            fs::read_to_string(cgroup.path().join("memory.swap.max")).unwrap(),
            "0"
        );
        assert_eq!(
            fs::read_to_string(cgroup.path().join("pids.max")).unwrap(),
            "64"
        );
        assert_eq!(
            fs::read_to_string(cgroup.path().join("cpu.max")).unwrap(),
            "50000 100000"
        );
        assert_eq!(
            fs::read_to_string(cgroup.path().join("io.weight")).unwrap(),
            "default 250"
        );
        // Real cgroupfs directories hold virtual files and are removed with rmdir,
        // while this unit test uses a regular temp directory containing mock files.
        fs::remove_dir_all(cgroup.path()).unwrap();

        fs::write(dir.join("cgroup.controllers"), "cpu memory pids\n").unwrap();
        assert!(CgroupV2::create(&dir, "app-missing-io", &profile).is_err());
        fs::remove_dir_all(dir).unwrap();
    }
}
