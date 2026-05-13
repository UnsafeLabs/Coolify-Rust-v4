; Minimal argv parser for the first milestone.
%ifndef COOLIFY_ARGS_ASM
%define COOLIFY_ARGS_ASM

parse_args:
    ; rdi=argc, rsi=argv. rax command: 1 version, 2 backup dry-run, 0 usage, -1 error
    cmp rdi, 2
    jl .usage
    mov rbx, rsi
    mov rdi, [rbx + 8]
    lea rsi, [rel cmd_version]
    call streq_z
    cmp rax, 1
    je .version
    mov rdi, [rbx + 8]
    lea rsi, [rel cmd_backup]
    call streq_z
    cmp rax, 1
    je .backup
    jmp .error
.version:
    mov eax, 1
    ret
.backup:
    cmp qword [rsp_argc_shadow], 3
    jl .error
    mov rdi, [rbx + 16]
    lea rsi, [rel opt_dry_run]
    call streq_z
    cmp rax, 1
    jne .error
    mov eax, 2
    ret
.usage:
    xor eax, eax
    ret
.error:
    mov rax, -1
    ret

%endif
