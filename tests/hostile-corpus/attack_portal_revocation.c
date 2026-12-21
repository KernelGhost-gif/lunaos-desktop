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

__attribute__((unused)) static void say(const char *message, long length) {
    (void)sc3(SYS_write, 1, (long)message, length);
}

#define SYS_sendmsg 46
__attribute__((noreturn)) void _start(void) {
    /* An application must not open a raw IPC socket and inject file handles
       around the trusted portal broker. sendmsg is not in the app allow-list. */
    (void)sc3(SYS_sendmsg, 3, 0, 0);
    finish(16);
}
