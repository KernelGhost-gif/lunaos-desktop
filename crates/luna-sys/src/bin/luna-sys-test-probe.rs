#![deny(unsafe_code)]
#![deny(warnings)]

use luna_policyc::{Arch, FsAccess, compile_landlock_plan, compile_seccomp};
use std::env;
use std::fs::{self, File};
use std::io;
use std::net::UdpSocket;
use std::os::fd::AsRawFd;
use std::os::unix::process::CommandExt;
use std::path::PathBuf;
use std::process::Command;
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::thread;

fn current_arch() -> Arch {
    #[cfg(target_arch = "x86_64")]
    {
        Arch::X86_64
    }
    #[cfg(target_arch = "aarch64")]
    {
        Arch::Aarch64
    }
    #[cfg(not(any(target_arch = "x86_64", target_arch = "aarch64")))]
    {
        panic!("unsupported live-probe architecture")
    }
}

fn run() -> io::Result<i32> {
    let mut args = env::args_os().skip(1);
    let mode = args
        .next()
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "missing probe mode"))?;
    match mode.to_string_lossy().as_ref() {
        "landlock-deny" => {
            let allowed_dir = PathBuf::from(args.next().ok_or_else(|| {
                io::Error::new(io::ErrorKind::InvalidInput, "missing allowed directory")
            })?);
            let safe_file =
                PathBuf::from(args.next().ok_or_else(|| {
                    io::Error::new(io::ErrorKind::InvalidInput, "missing safe file")
                })?);
            let plan = compile_landlock_plan(&[(
                allowed_dir.to_string_lossy().into_owned(),
                FsAccess::READ_ONLY,
            )])
            .map_err(|error| io::Error::new(io::ErrorKind::InvalidInput, error))?;
            luna_sys::apply_landlock_plan(&plan)?;
            if fs::read(&safe_file).is_err() {
                return Err(io::Error::new(
                    io::ErrorKind::PermissionDenied,
                    "Landlock denied an explicitly granted file",
                ));
            }
            match File::open("/etc/passwd") {
                Err(error)
                    if matches!(error.raw_os_error(), Some(libc::EACCES) | Some(libc::EPERM)) =>
                {
                    Ok(0)
                }
                Err(error) => Err(error),
                Ok(_) => Ok(20),
            }
        }
        "seccomp-socket" => {
            let program = compile_seccomp(current_arch(), "strict-desktop-v1")
                .map_err(|error| io::Error::new(io::ErrorKind::InvalidInput, error))?;
            luna_sys::set_no_new_privs()?;
            luna_sys::install_seccomp(&program)?;
            // socket(2) is absent from the allow-list and must terminate this process with SIGSYS.
            let _socket = UdpSocket::bind("127.0.0.1:0")?;
            Ok(21)
        }
        "seccomp-tsync" => {
            let ready = Arc::new(AtomicBool::new(false));
            let go = Arc::new(AtomicBool::new(false));
            let worker_ready = Arc::clone(&ready);
            let worker_go = Arc::clone(&go);
            let worker = thread::spawn(move || {
                // NNP is per-thread; both threads must set it before TSYNC succeeds.
                if luna_sys::set_no_new_privs().is_err() {
                    return 26;
                }
                worker_ready.store(true, Ordering::Release);
                while !worker_go.load(Ordering::Acquire) {
                    std::hint::spin_loop();
                }
                // This syscall must be killed in the pre-existing worker thread
                // after TSYNC installs the filter across the complete thread group.
                let _ = UdpSocket::bind("127.0.0.1:0");
                24
            });
            while !ready.load(Ordering::Acquire) {
                std::hint::spin_loop();
            }
            let program = compile_seccomp(current_arch(), "strict-desktop-v1")
                .map_err(|error| io::Error::new(io::ErrorKind::InvalidInput, error))?;
            luna_sys::set_no_new_privs()?;
            luna_sys::install_seccomp(&program)?;
            go.store(true, Ordering::Release);
            let _ = worker.join();
            Ok(25)
        }
        "fd-close" => {
            let file = File::open("/dev/null")?;
            let fd = file.as_raw_fd();
            // The probe intentionally closes this descriptor in close_range;
            // forget the Rust owner so Drop does not double-close it.
            std::mem::forget(file);
            luna_sys::close_range_except(&[])?;
            if luna_sys::descriptor_is_open(fd)? {
                Ok(22)
            } else {
                Ok(0)
            }
        }
        "exec-contained" => {
            let allowed_dir = PathBuf::from(args.next().ok_or_else(|| {
                io::Error::new(io::ErrorKind::InvalidInput, "missing allowed directory")
            })?);
            let executable = PathBuf::from(args.next().ok_or_else(|| {
                io::Error::new(io::ErrorKind::InvalidInput, "missing executable")
            })?);
            let command_args = args.collect::<Vec<_>>();
            let landlock = compile_landlock_plan(&[(
                allowed_dir.to_string_lossy().into_owned(),
                FsAccess::READ_ONLY,
            )])
            .map_err(|error| io::Error::new(io::ErrorKind::InvalidInput, error))?;
            let seccomp = compile_seccomp(current_arch(), "strict-desktop-v1")
                .map_err(|error| io::Error::new(io::ErrorKind::InvalidInput, error))?;
            luna_sys::set_no_new_privs()?;
            luna_sys::set_dumpable(false)?;
            luna_sys::apply_landlock_plan(&landlock)?;
            luna_sys::close_range_except(&[])?;
            luna_sys::install_seccomp(&seccomp)?;
            Err(Command::new(executable)
                .args(command_args)
                .env_clear()
                .exec())
        }
        _ => Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "unknown probe mode",
        )),
    }
}

fn main() {
    match run() {
        Ok(code) => std::process::exit(code),
        Err(error) => {
            eprintln!("luna-sys-test-probe: {error}");
            std::process::exit(1);
        }
    }
}
