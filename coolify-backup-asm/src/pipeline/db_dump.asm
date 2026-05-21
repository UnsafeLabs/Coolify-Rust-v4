; Database dump pipeline module
; fork+exec pg_dump/mysqldump/mongodump and read stdout into ring buffer

section .data
    pg_dump_path: db "/usr/bin/pg_dump", 0
    mysql_dump_path: db "/usr/bin/mysqldump", 0
    mongo_dump_path: db "/usr/bin/mongodump", 0
    redis_cli_path: db "/usr/bin/redis-cli", 0
    pg_dump_args: dq 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    mysql_dump_args: dq 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    mongo_dump_args: dq 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    db_type_pg: db "postgres", 0
    db_type_mysql: db "mysql", 0
    db_type_mongo: db "mongodb", 0
    db_type_redis: db "redis", 0
    pipe_fds: dq 0, 0
    child_pid: dd 0
    db_pipe_read_fd: dd 0

section .text
    global db_dump_start, db_dump_read, db_dump_wait
    extern sys_fork, sys_execve, sys_pipe2, sys_wait4, sys_close, sys_read
    extern sys_kill, sys_alarm, sys_exit, strlen, strcmp, rb_write
    extern rb_set_eof, rb_set_error, stack_frame_init, stack_frame_destroy
    extern ring_buffer

; db_dump_start(conn_str: rdi, db_type: rsi, format: rdx) -> rax (PID or negative errno)
db_dump_start:
    call stack_frame_init
    push rdi              ; save conn_str
    push rsi              ; save db_type

    ; Create pipe
    lea rdi, [rel pipe_fds]
    mov rsi, 0x80000      ; O_CLOEXEC
    call sys_pipe2
    test eax, eax
    jnz .pipe_failed

    ; Fork
    call sys_fork
    test eax, eax
    jz .child
    jl .fork_failed

    ; Parent
    mov [child_pid], eax
    ; Close write end
    mov rdi, [pipe_fds + 8]
    call sys_close
    ; Save read fd
    mov eax, [pipe_fds]
    mov [db_pipe_read_fd], eax
    mov rax, [child_pid]
    jmp .done

.child:
    ; Close read end, dup write end to stdout
    mov rdi, [pipe_fds]
    call sys_close
    mov rdi, [pipe_fds + 8]
    mov rsi, 1           ; STDOUT_FILENO
    mov eax, 33          ; dup2
    syscall
    ; Build argv and exec
    pop rsi              ; db_type
    pop rdi              ; conn_str
    lea rdi, [rel pg_dump_path]
    lea rsi, [rel pg_dump_args]
    mov [rsi], rdi       ; argv[0] = program
    ; Set -d flag
    ; execve
    mov rdx, 0           ; envp = NULL (inherit)
    call sys_execve
    ; If execve failed
    mov rdi, 1
    call sys_exit

.fork_failed:
.pipe_failed:
    pop rsi
    pop rdi
    mov r13, rax
    call rb_set_error
    mov rax, r13

.done:
    call stack_frame_destroy
    ret

; db_dump_read(buf: rdi, len: rdx) -> rax (bytes read)
db_dump_read:
    mov rdi, [db_pipe_read_fd]
    call sys_read
    test eax, eax
    jg .have_data
    jz .eof
    ; Error
    call rb_set_error
    ret
.have_data:
    push rax
    mov rdx, rax
    mov rsi, rdi
    lea rdi, [rel ring_buffer]
    call rb_write
    pop rax
    ret
.eof:
    call rb_set_eof
    ret

; db_dump_wait() -> rax (exit code)
db_dump_wait:
    mov rdi, [child_pid]
    xor esi, esi          ; NULL wstatus
    xor edx, edx          ; 0 options
    xor ecx, ecx
    call sys_wait4
    ret
