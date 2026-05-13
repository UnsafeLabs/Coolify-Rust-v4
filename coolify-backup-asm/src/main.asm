BITS 64
default rel

global _start

section .text
%include "src/syscall.asm"
%include "src/string.asm"
%include "src/memory.asm"
%include "src/args.asm"
%include "src/pipeline/db_dump.asm"

_start:
    mov rdi, [rsp]          ; argc
    mov [rsp_argc_shadow], rdi
    lea rsi, [rsp + 8]      ; argv
    call parse_args
    cmp rax, 1
    je .version
    cmp rax, 2
    je .backup_dry_run
    cmp rax, 0
    je .usage
    jmp .bad_args

.version:
    lea rsi, [rel version_msg]
    mov edx, version_msg_len
    mov edi, STDOUT
    call write_all
    xor edi, edi
    call exit_process

.backup_dry_run:
    lea rdi, [rel ring_meta]
    call ring_init
    call db_dump_dry_run
    xor edi, edi
    call exit_process

.usage:
    lea rsi, [rel usage_msg]
    mov edx, usage_msg_len
    mov edi, STDERR
    call write_all
    mov edi, 3
    call exit_process

.bad_args:
    lea rsi, [rel error_msg]
    mov edx, error_msg_len
    mov edi, STDERR
    call write_all
    mov edi, 3
    call exit_process

section .data
cmd_version: db "version", 0
cmd_backup: db "backup", 0
opt_dry_run: db "--dry-run", 0

version_msg: db "coolify-backup-asm 0.1.0 asm-skeleton x86_64 zero-libc", 10
version_msg_len equ $ - version_msg
usage_msg: db "Usage: coolify-backup-asm <version|backup --dry-run>", 10
usage_msg_len equ $ - usage_msg
error_msg: db "coolify-backup-asm: invalid arguments", 10, "Usage: coolify-backup-asm <version|backup --dry-run>", 10
error_msg_len equ $ - error_msg
json_dry_run: db "{", 34, "status", 34, ":", 34, "dry-run", 34, ",", 34, "pipeline", 34, ":", 34, "db_dump", 34, ",", 34, "libc", 34, ":false}", 10
json_dry_run_len equ $ - json_dry_run

section .bss align=16
rsp_argc_shadow: resq 1
ring_meta: resq 3
ring_buffer: resb 65536
