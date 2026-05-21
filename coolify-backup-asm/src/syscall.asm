; Linux x86_64 syscall wrappers
; All functions follow custom calling convention:
;   rax - return value / syscall number
;   rbx - preserved (ring buffer base)
;   rcx - preserved
;   rdx - preserved
;   rsi - source pointer
;   rdi - destination pointer
;   r8  - byte count
;   r9  - flags
;   r13 - error code

section .text
    global sys_read, sys_write, sys_open, sys_close
    global sys_fork, sys_execve, sys_exit, sys_wait4
    global sys_pipe2, sys_nanosleep, sys_alarm, sys_kill
    global sys_clock_gettime, sys_getrandom, sys_lseek
    global dup_pipe_for_child
    global hex_to_str

; sys_read(fd: rdi, buf: rsi, count: rdx) -> rax
sys_read:
    mov eax, 0
    syscall
    ret

; sys_write(fd: rdi, buf: rsi, count: rdx) -> rax
sys_write:
    mov eax, 1
    syscall
    ret

; sys_open(path: rdi, flags: rsi, mode: rdx) -> rax
sys_open:
    mov eax, 2
    syscall
    ret

; sys_close(fd: rdi) -> rax
sys_close:
    mov eax, 3
    syscall
    ret

; sys_lseek(fd: rdi, offset: rsi, whence: rdx) -> rax
sys_lseek:
    mov eax, 8
    syscall
    ret

; sys_fork() -> rax (child pid or negative errno)
sys_fork:
    mov eax, 57
    syscall
    ret

; sys_execve(path: rdi, argv: rsi, envp: rdx) -> rax
sys_execve:
    mov eax, 59
    syscall
    ret

; sys_exit(code: rdi)
sys_exit:
    mov eax, 60
    syscall

; sys_wait4(pid: rdi, wstatus: rsi, options: rdx, rusage: rcx) -> rax
sys_wait4:
    mov eax, 61
    syscall
    ret

; sys_kill(pid: rdi, sig: rsi) -> rax
sys_kill:
    mov eax, 62
    syscall
    ret

; sys_alarm(seconds: rdi) -> rax (previous alarm)
sys_alarm:
    mov eax, 37
    syscall
    ret

; sys_pipe2(pipefd: rdi, flags: rsi) -> rax
sys_pipe2:
    mov eax, 293
    syscall
    ret

; sys_nanosleep(req: rdi, rem: rsi) -> rax
sys_nanosleep:
    mov eax, 35
    syscall
    ret

; sys_clock_gettime(clk_id: rdi, tp: rsi) -> rax
sys_clock_gettime:
    mov eax, 228
    syscall
    ret

; sys_getrandom(buf: rdi, count: rsi, flags: rdx) -> rax
sys_getrandom:
    mov eax, 318
    syscall
    ret

; dup_pipe_for_child(pipe_fds: rdi, write_fd: rsi)
; Child process: dup2 pipe write end to stdout, close read end
dup_pipe_for_child:
    push rdi
    push rsi
    ; dup2(write_fd, STDOUT_FILENO)
    mov rdi, rsi
    mov rsi, 1
    mov eax, 33
    syscall
    ; close(read_fd)
    pop rsi
    pop rdi
    mov edi, [rdi]
    mov eax, 3
    syscall
    ret

; hex_to_str(value: rdi, buffer: rsi) -> rsi (end of string)
; Convert 64-bit value to hex string at buffer
hex_to_str:
    push rbx
    push rcx
    push rdx
    mov rbx, rsi
    mov rcx, 16
    add rsi, 16
    mov byte [rsi], 0
.loop:
    dec rsi
    mov rdx, rdi
    and edx, 0xf
    cmp dl, 10
    sbb al, 0x69
    das
    mov [rsi], al
    shr rdi, 4
    dec rcx
    jnz .loop
    mov rax, rsi
    pop rdx
    pop rcx
    pop rbx
    ret
