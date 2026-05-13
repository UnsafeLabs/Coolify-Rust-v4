#ifndef CWP_SYSCALL_H
#define CWP_SYSCALL_H

#include "types.h"

#if defined(__linux__) && defined(__x86_64__)
#define CWP_SYS_WRITE 1
#define CWP_SYS_EXIT 60

static inline long cwp_syscall1(long nr, long a1)
{
    long ret;

    __asm__ volatile(
        "syscall"
        : "=a"(ret)
        : "a"(nr), "D"(a1)
        : "rcx", "r11", "memory");

    return ret;
}

static inline long cwp_syscall3(long nr, long a1, long a2, long a3)
{
    long ret;

    __asm__ volatile(
        "syscall"
        : "=a"(ret)
        : "a"(nr), "D"(a1), "S"(a2), "d"(a3)
        : "rcx", "r11", "memory");

    return ret;
}
#endif

#endif
