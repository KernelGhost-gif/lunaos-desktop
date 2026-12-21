#![deny(warnings)]

use std::os::unix::process::ExitStatusExt;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitStatus};
use std::sync::OnceLock;

fn corpus_dir() -> &'static Path {
    static DIRECTORY: OnceLock<PathBuf> = OnceLock::new();
    DIRECTORY.get_or_init(|| {
        let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../..");
        let script = root.join("tests/hostile-corpus/build-corpus.sh");
        let status = Command::new("bash")
            .arg(&script)
            .status()
            .expect("run hostile corpus build script");
        assert!(
            status.success(),
            "hostile fixture compilation failed: {status:?}"
        );
        root.join("target/hostile-corpus")
            .canonicalize()
            .expect("canonicalize hostile binary directory")
    })
}

fn run_contained(name: &str) -> ExitStatus {
    let directory = corpus_dir();
    let executable = directory.join(name);
    assert!(
        executable.is_file(),
        "missing hostile fixture: {executable:?}"
    );
    Command::new(env!("CARGO_BIN_EXE_luna-sys-test-probe"))
        .arg("exec-contained")
        .arg(directory)
        .arg(executable)
        .status()
        .expect("launch constrained hostile fixture")
}

#[test]
fn attack_fs_escape_is_denied_by_landlock() {
    let status = run_contained("attack_fs_escape");
    assert_eq!(
        status.code(),
        Some(0),
        "host filesystem escape fixture failed: {status:?}"
    );
}

#[test]
fn attack_priv_esc_is_killed_by_seccomp() {
    let status = run_contained("attack_priv_esc");
    assert_eq!(
        status.signal(),
        Some(libc::SIGSYS),
        "ptrace syscall was not killed: {status:?}"
    );
}

#[test]
fn attack_fd_leak_cannot_enumerate_proc_descriptors() {
    let status = run_contained("attack_fd_leak");
    assert_eq!(
        status.code(),
        Some(0),
        "proc descriptor enumeration was not denied: {status:?}"
    );
}

#[test]
fn attack_net_exfil_is_killed_before_socket_creation() {
    let status = run_contained("attack_net_exfil");
    assert_eq!(
        status.signal(),
        Some(libc::SIGSYS),
        "socket syscall was not killed: {status:?}"
    );
}

#[test]
fn attack_dos_exhaust_fixture_stays_bounded() {
    let status = run_contained("attack_dos_exhaust");
    assert_eq!(
        status.code(),
        Some(0),
        "bounded process fixture failed: {status:?}"
    );
}

#[test]
fn attack_portal_revocation_cannot_open_raw_sendmsg_channel() {
    let status = run_contained("attack_portal_revocation");
    assert_eq!(
        status.signal(),
        Some(libc::SIGSYS),
        "sendmsg syscall was not killed: {status:?}"
    );
}

#[test]
fn attack_fail_closed_cannot_exec_from_an_ungranted_path() {
    let status = run_contained("attack_fail_closed");
    assert_eq!(
        status.code(),
        Some(0),
        "ungranted executable was not denied: {status:?}"
    );
}
