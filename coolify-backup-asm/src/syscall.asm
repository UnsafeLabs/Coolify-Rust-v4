%include "include/syscall_numbers.inc"
%include "include/macros.inc"

section .text
; syscall wrappers use Linux syscall register ABI and return raw rax.
; They intentionally do not touch heap or libc.

FUNC sys_write
    ; in: rdi=fd, rsi=buf, rdx=len; out: rax bytes or -errno
    mov rax, SYS_write
    syscall
    ret

FUNC sys_read
    ; in: rdi=fd, rsi=buf, rdx=len; out: rax bytes or -errno
    mov rax, SYS_read
    syscall
    ret

FUNC sys_close
    ; in: rdi=fd
    mov rax, SYS_close
    syscall
    ret

FUNC sys_exit
    ; in: rdi=status; does not return
    mov rax, SYS_exit_group
    syscall
    hlt

FUNC sys_clock_gettime
    ; in: rdi=clock_id, rsi=timespec*
    mov rax, SYS_clock_gettime
    syscall
    ret

FUNC sys_pipe2
    ; in: rdi=int[2], rsi=flags
    mov rax, SYS_pipe2
    syscall
    ret

FUNC sys_fork
    mov rax, SYS_fork
    syscall
    ret

FUNC sys_execve
    ; in: rdi=path, rsi=argv, rdx=envp
    mov rax, SYS_execve
    syscall
    ret

FUNC sys_wait4
    ; in: rdi=pid, rsi=status*, rdx=options, r10=rusage*
    mov rax, SYS_wait4
    syscall
    ret
