; coolify-backup-asm entry point
; CLI: coolify-backup-asm <command> [options]
;
; Commands:
;   backup      Run a database backup
;   restore     Restore from backup
;   verify      Verify backup integrity
;   version     Print version and CPU features

global _start

section .data
    version_str: db "coolify-backup-asm 0.1.0", 10, 0
    usage_str: db "Usage: coolify-backup-asm <backup|restore|verify|version> [options]", 10, 0
    unknown_cmd: db "Unknown command", 10, 0
    cmd_backup: db "backup", 0
    cmd_restore: db "restore", 0
    cmd_verify: db "verify", 0
    cmd_version: db "version", 0
    opt_db_type: db "--db-type", 0
    opt_connection: db "--connection", 0
    opt_storage: db "--storage", 0
    opt_s3_endpoint: db "--s3-endpoint", 0
    opt_s3_bucket: db "--s3-bucket", 0
    opt_s3_key: db "--s3-key", 0
    opt_s3_secret: db "--s3-secret", 0
    opt_s3_region: db "--s3-region", 0
    opt_compress: db "--compress", 0
    opt_encrypt: db "--encrypt", 0
    opt_passphrase: db "--passphrase", 0
    opt_chunk_size: db "--chunk-size", 0
    opt_timeout: db "--timeout", 0
    opt_config: db "--config", 0
    opt_verbose: db "--verbose", 0

section .bss
    cmd_buf: resb 64
    config_path: resb 4096
    conn_str: resb 1024

section .text
    extern strlen, strcmp, memcpy, memset, rb_init
    extern sys_write, sys_exit

_start:
    ; Initialize ring buffer
    call rb_init

    ; Save argc and argv
    mov r12, rdi               ; argc
    mov r13, rsi               ; argv

    ; Check we have at least a command
    cmp r12, 1
    jg .parse_command

    ; No args - print usage
    mov rdi, usage_str
    call strlen
    mov rdx, rax
    mov rsi, usage_str
    mov rdi, 2
    call sys_write
    mov rdi, 3
    call sys_exit

.parse_command:
    ; argv[1] = command
    mov rsi, [r13 + 8]
    lea rdi, [rel cmd_version]
    call strcmp
    test eax, eax
    jz .print_version

    lea rdi, [rel cmd_backup]
    call strcmp
    test eax, eax
    jz .do_backup

    lea rdi, [rel cmd_restore]
    call strcmp
    test eax, eax
    jz .not_impl

    lea rdi, [rel cmd_verify]
    call strcmp
    test eax, eax
    jz .not_impl

    ; Unknown command
    mov rdi, unknown_cmd
    call strlen
    mov rdx, rax
    mov rsi, unknown_cmd
    mov rdi, 2
    call sys_write
    mov rdi, 3
    call sys_exit

.print_version:
    mov rdi, version_str
    call strlen
    mov rdx, rax
    mov rsi, version_str
    mov rdi, 1
    call sys_write
    xor edi, edi
    call sys_exit

.do_backup:
    ; Parse backup-specific options from argv[2..]
    ; For now, just print that backup mode is entered
    mov r14, 2                 ; current arg index
    mov rdi, 1
    mov rsi, msg_backup_start
    call print_msg

    ; Parse options loop
.parse_loop:
    cmp r14, r12
    jge .parse_done

    mov rsi, [r13 + r14*8]     ; current arg

    ; --verbose
    lea rdi, [rel opt_verbose]
    push rsi
    call strcmp
    pop rsi
    test eax, eax
    jz .set_verbose

    ; --db-type
    lea rdi, [rel opt_db_type]
    push rsi
    call strcmp
    pop rsi
    test eax, eax
    jnz .check_connection
    inc r14
    cmp r14, r12
    jl .next_arg

.check_connection:
    ; --connection
    lea rdi, [rel opt_connection]
    push rsi
    call strcmp
    pop rsi
    test eax, eax
    jnz .check_config
    inc r14
    cmp r14, r12
    jl .save_conn_str

.save_conn_str:
    mov rsi, [r13 + r14*8]
    lea rdi, [rel conn_str]
    call strcpy
    jmp .next_arg

.check_config:
    ; --config
    lea rdi, [rel opt_config]
    push rsi
    call strcmp
    pop rsi
    test eax, eax
    jnz .skip_arg
    inc r14
    cmp r14, r12
    jl .save_config

.save_config:
    mov rsi, [r13 + r14*8]
    lea rdi, [rel config_path]
    call strcpy
    jmp .next_arg

.skip_arg:
    ; Unknown option - skip for now
    ; In full implementation, would print warning

.next_arg:
    inc r14
    jmp .parse_loop

.set_verbose:
    ; Set verbose flag (placeholder)
    jmp .next_arg

.parse_done:
    mov rdi, 0
    call sys_exit

.not_impl:
    mov rdi, msg_not_impl
    call print_msg
    mov rdi, 1
    call sys_exit

; Helper: strlen + sys_write wrapper
print_msg:
    push rdi
    call strlen
    pop rdi
    mov rsi, rdi
    mov rdx, rax
    mov rdi, 1
    call sys_write
    ret

; strcpy(dst: rdi, src: rsi) -> rax (dst)
strcpy:
    push rcx
    mov rax, rdi
.loop:
    mov cl, [rsi]
    mov [rdi], cl
    test cl, cl
    jz .done
    inc rdi
    inc rsi
    jmp .loop
.done:
    pop rcx
    ret

section .data
    msg_backup_start: db "Backup mode (initial skeleton)", 10, 0
    msg_not_impl: db "Command not yet implemented in this skeleton", 10, 0
