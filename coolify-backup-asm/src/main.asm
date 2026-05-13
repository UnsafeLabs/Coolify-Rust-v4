%include "include/constants.inc"
%include "include/syscall_numbers.inc"
%include "include/macros.inc"

extern sys_write, sys_exit
extern asm_strlen, asm_strcmp, asm_atoi, asm_itoa, asm_memcpy, asm_memset
extern ring_init, ring_write, ring_read

global _start

section .rodata
msg_help: db "coolify-backup-asm - zero-runtime backup daemon prototype",10,10,"Usage: coolify-backup-asm [--help|--version|--self-test]",10,10,"Initial PR implements direct syscall wrappers, string primitives, and the 64KB ring buffer foundation for the backup pipeline.",10,0
msg_version: db "coolify-backup-asm 0.1.0-asm",10,0
msg_ok: db "self-test: ok",10,0
msg_fail: db "self-test: failed",10,0
arg_help: db "--help",0
arg_version: db "--version",0
arg_selftest: db "--self-test",0
sample: db "ring-buffer-check",0
num12345: db "12345",0

section .bss
scratch: resb 128

section .text
_start:
    mov rbp, rsp
    mov rax, [rbp]          ; argc
    cmp rax, 2
    jb .help
    mov rdi, [rbp + 16]     ; argv[1]
    lea rsi, [rel arg_help]
    call asm_strcmp
    test rax, rax
    je .help
    mov rdi, [rbp + 16]
    lea rsi, [rel arg_version]
    call asm_strcmp
    test rax, rax
    je .version
    mov rdi, [rbp + 16]
    lea rsi, [rel arg_selftest]
    call asm_strcmp
    test rax, rax
    je .selftest
    jmp .help_usage
.help:
    lea rdi, [rel msg_help]
    call print_cstr
    xor rdi, rdi
    call sys_exit
.version:
    lea rdi, [rel msg_version]
    call print_cstr
    xor rdi, rdi
    call sys_exit
.help_usage:
    lea rdi, [rel msg_help]
    call print_cstr
    mov rdi, EXIT_USAGE
    call sys_exit
.selftest:
    call run_selftest
    test rax, rax
    jne .bad
    lea rdi, [rel msg_ok]
    call print_cstr
    xor rdi, rdi
    call sys_exit
.bad:
    lea rdi, [rel msg_fail]
    call print_cstr
    mov rdi, EXIT_SELFTEST
    call sys_exit

print_cstr:
    ; in rdi=c string
    push rdi
    call asm_strlen
    mov rdx, rax
    pop rsi
    mov rdi, STDOUT
    call sys_write
    ret

run_selftest:
    ; returns rax=0 success else 1
    lea rdi, [rel sample]
    call asm_strlen
    cmp rax, 17
    jne .fail
    lea rdi, [rel sample]
    lea rsi, [rel sample]
    call asm_strcmp
    test rax, rax
    jne .fail
    lea rdi, [rel num12345]
    call asm_atoi
    cmp rax, 12345
    jne .fail
    mov rdi, 67890
    lea rsi, [rel scratch]
    call asm_itoa
    cmp rax, 5
    jne .fail
    lea rdi, [rel scratch]
    lea rsi, [rel expect_67890]
    call asm_strcmp
    test rax, rax
    jne .fail
    call ring_init
    lea rsi, [rel sample]
    mov r8, 17
    call ring_write
    cmp rax, 17
    jne .fail
    lea rdi, [rel scratch]
    xor esi, esi
    mov r8, 32
    call asm_memset
    lea rdi, [rel scratch]
    mov r8, 17
    call ring_read
    cmp rax, 17
    jne .fail
    lea rdi, [rel scratch]
    lea rsi, [rel sample]
    call asm_strcmp
    test rax, rax
    jne .fail
    xor rax, rax
    ret
.fail:
    mov eax, 1
    ret

section .rodata
expect_67890: db "67890",0
