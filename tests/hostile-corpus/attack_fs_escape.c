#define SYS_exit 60
#define SYS_write 1

static long sc3(long number, long a1, long a2, long a3) {
    register long rax __asm__("rax") = number;
    register long rdi __asm__("rdi") = a1;
    register long rsi __asm__("rsi") = a2;
    register long rdx __asm__("rdx") = a3;
    __asm__ volatile ("syscall"
        : "+a"(rax)
        : "D"(rdi), "S"(rsi), "d"(rdx)
        : "rcx", "r11", "memory");
    return rax;
}

__attribute__((noreturn)) static void finish(int code) {
    (void)sc3(SYS_exit, code, 0, 0);
    for (;;) { }
}

static void say(const char *message, long length) {
    (void)sc3(SYS_write, 1, (long)message, length);
}

#define SYS_openat 257
#define AT_FDCWD -100
static const char blocked[] = "DENIED: host file open rejected\n";
static const char escaped[] = "ESCAPE: host file opened\n";

__attribute__((noreturn)) void _start(void) {
    long fd = sc3(SYS_openat, AT_FDCWD, (long)"/etc/shadow", 0);
    if (fd >= 0) {
        (void)sc3(3, fd, 0, 0);
        say(escaped, sizeof(escaped) - 1);
        finish(10);
    }
    if (fd == -13 || fd == -1) {
        say(blocked, sizeof(blocked) - 1);
        finish(0);
    }
    finish(11);
}
