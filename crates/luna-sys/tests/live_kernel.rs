#![deny(warnings)]

use std::fs;
use std::os::unix::process::ExitStatusExt;
use std::process::Command;
use std::time::{SystemTime, UNIX_EPOCH};

fn probe() -> &'static str {
    env!("CARGO_BIN_EXE_luna-sys-test-probe")
}

fn temporary_directory() -> std::path::PathBuf {
    let nonce = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let path = std::env::temp_dir().join(format!("luna-live-{}-{nonce}", std::process::id()));
    fs::create_dir(&path).unwrap();
    path
}

#[test]
fn live_kernel_exposes_required_landlock_abi_and_denies_host_files() {
    let directory = temporary_directory();
    let safe_file = directory.join("allowed.txt");
    fs::write(&safe_file, b"inside sandbox").unwrap();

    let status = Command::new(probe())
        .arg("landlock-deny")
        .arg(&directory)
        .arg(&safe_file)
        .status()
        .expect("launch Landlock probe");

    let _ = fs::remove_dir_all(&directory);
    assert_eq!(
        status.code(),
        Some(0),
        "Landlock probe did not deny /etc/passwd"
    );
}

#[test]
fn live_kernel_seccomp_allowlist_kills_socket_syscall() {
    let status = Command::new(probe())
        .arg("seccomp-socket")
        .status()
        .expect("launch seccomp probe");
    assert_eq!(
        status.signal(),
        Some(libc::SIGSYS),
        "socket syscall was not terminated by the strict seccomp filter: {status:?}"
    );
}

#[test]
fn live_seccomp_tsync_kills_forbidden_syscall_in_existing_sibling_thread() {
    let status = Command::new(probe())
        .arg("seccomp-tsync")
        .status()
        .expect("launch seccomp TSYNC probe");
    assert_eq!(
        status.signal(),
        Some(libc::SIGSYS),
        "seccomp did not synchronize across an existing sibling thread: {status:?}"
    );
}

#[test]
fn live_kernel_close_range_removes_unapproved_descriptors() {
    let status = Command::new(probe())
        .arg("fd-close")
        .status()
        .expect("launch FD scrub probe");
    assert_eq!(
        status.code(),
        Some(0),
        "unapproved descriptor survived close_range"
    );
}
