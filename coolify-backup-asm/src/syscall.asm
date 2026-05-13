; Linux x86_64 syscall wrappers. No libc, no PLT.
%ifndef COOLIFY_SYSCALL_ASM
%define COOLIFY_SYSCALL_ASM

%define SYS_READ   0
%define SYS_WRITE  1
%define SYS_EXIT   60
%define SYS_GETPID 39
%define SYS_ARCH_PRCTL 158
%define SYS_EXIT_GROUP 231

%define STDOUT 1
%define STDERR 2

write_all:
    ; rdi=fd, rsi=buf, rdx=len. Returns bytes/negative errno in rax.
    mov rax, SYS_WRITE
    syscall
    ret

exit_process:
    ; rdi=exit code
    mov rax, SYS_EXIT_GROUP
    syscall
    mov rax, SYS_EXIT
    syscall
.hang:
    jmp .hang

%endif
