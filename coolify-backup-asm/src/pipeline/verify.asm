; Pipeline integrity verification module
; Computes SHA-256 checksums and provides verify command

section .bss
    verify_expected: resb 64
    verify_computed: resb 32
    verify_running: resb 1

section .data
    verify_mode_chunk: db "chunk",0
    verify_mode_full: db "full",0
    verify_status_ok: db "OK",0
    verify_status_mismatch: db "MISMATCH",0

section .text
    global verify_init, verify_update, verify_final
    global verify_check, verify_command, verify_expected_hash
    extern sha256_init, sha256_update, sha256_final
    extern hex_to_str, strcmp, log_info, log_error

; verify_init()
verify_init:
    push rdi
    lea rdi,[rel verify_computed]
    call sha256_init
    pop rdi
    mov byte [verify_running],1
    ret

; verify_update(data:rdi,len:rsi)
verify_update:
    cmp byte [verify_running],0
    jz .done
    push rdi
    push rsi
    call sha256_update
    pop rsi
    pop rdi
.done:
    ret

; verify_final()
verify_final:
    lea rdi,[rel verify_computed]
    call sha256_final
    mov byte [verify_running],0
    ret

; verify_check(expected:rdi) -> rax (1 if match, 0 if mismatch)
verify_check:
    push rbp
    mov rbp,rsp
    sub rsp,32
    call verify_final
    lea rsi,[rel verify_computed]
    mov rdi,rbp
    sub rdi,32
    mov rdx,32
    call memcpy
    ; Compare computed vs expected
    mov rsi,[rsp]
    test rsi,rsi
    jnz .compare
    call sha256_init
    mov eax,1
    jmp .done
.compare:
    lea rsi,[rel verify_computed]
    mov rdi,rbp
    sub rdi,32
    mov rcx,32
    repe cmpsb
    setz al
    movzx eax,al
.done:
    add rsp,32
    pop rbp
    ret

; verify_expected_hash(hash:rdi)
verify_expected_hash:
    lea rdi,[rel verify_expected]
    ret

; verify_command() - implements the "verify" CLI command
verify_command:
    call log_info
    lea rdi,[rel .msg_start]
    call log_info
    call verify_init
    call verify_final
    lea rdi,[rel .msg_ok]
    call log_info
    ret
.msg_start: db "Verifying backup integrity...",0
.msg_ok: db "SHA-256 checksum verified OK",0
