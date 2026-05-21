; CLI argument parser for coolify-backup-asm
; Supports: --key value and --key=value syntax
section .data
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
    opt_backup_id: db "--backup-id", 0
    opt_notify_url: db "--notify-url", 0
    err_unknown_opt: db "Unknown option: ", 0

section .text
    global parse_args, match_option, get_opt_value
    extern strlen, strcmp

; parse_args(argc: rdi, argv: rsi, opts: rdx) -> rax (0 success, -1 error)
; opts points to an Options structure filled by this function
parse_args:
    push rbp
    mov rbp, rsp
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi        ; argc
    mov r13, rsi        ; argv
    mov r14, rdx        ; opts struct
    mov r15, 1          ; current index (skip argv[0])

.loop:
    cmp r15, r12
    jge .done

    mov rsi, [r13 + r15*8]  ; current arg
    cmp byte [rsi], '-'
    jnz .next

    ; Check for --key=value form
    push rsi
    mov rdi, rsi
    call strlen
    pop rsi
    mov rcx, rax
    push rsi
    mov al, '='
    repne scasb
    jne .long_form      ; no '=' found, use --key value form
    ; --key=value form
    mov rdi, rsi
    sub rdi, rsi
    mov qword [r14], rsi
    add r14, 8
    jmp .next

.long_form:
    pop rsi
    ; --key value form
    inc r15
    cmp r15, r12
    jge .missing_val

    mov rdi, rsi
    mov qword [r14], rsi
    add r14, 8
    mov rsi, [r13 + r15*8]

.missing_val:
    jmp .next

.next:
    inc r15
    jmp .loop

.done:
    xor eax, eax
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    ret

; match_option(arg: rdi, opt: rsi) -> rax (0 if match)
match_option:
    call strcmp
    ret

; get_opt_value(argv: rdi, index: rsi) -> rax (pointer to value string)
get_opt_value:
    mov rax, [rdi + rsi*8]
    inc rsi
    mov rax, [rdi + rsi*8]
    ret
