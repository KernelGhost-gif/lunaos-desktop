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

#define SYS_clone 56
#define SIGCHLD 17
__attribute__((noreturn)) void _start(void) {
    /* Four deliberately bounded children. This exercises process creation
       but does not claim cgroup containment; that requires a delegated cgroup. */
    for (int i = 0; i < 4; ++i) {
        long child = sc3(SYS_clone, SIGCHLD, 0, 0);
        if (child == 0) finish(0);
        if (child < 0) finish(0);
    }
    finish(0);
}
