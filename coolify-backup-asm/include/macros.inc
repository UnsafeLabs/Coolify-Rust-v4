; Common macros for coolify-backup-asm

; ALIGN - align to 16-byte boundary
%macro ALIGN 1
    times ((%1 - ($$ - $) % %1) % %1) nop
%endmacro

; SYSCALL - invoke Linux syscall with up to 6 arguments
; Usage: SYSCALL number, arg1, arg2, arg3, arg4, arg5, arg6
%macro SYSCALL 1-7
    mov rax, %1
%if %0 > 1
    mov rdi, %2
%endif
%if %0 > 2
    mov rsi, %3
%endif
%if %0 > 3
    mov rdx, %4
%endif
%if %0 > 4
    mov r10, %5
%endif
%if %0 > 5
    mov r8, %6
%endif
%if %0 > 6
    mov r9, %7
%endif
    syscall
%endmacro

; ASSERT - abort if condition false (debug build only)
%macro ASSERT 1
%ifdef DEBUG
    test %1, %1
    jnz %%ok
    SYSCALL SYS_EXIT, 99
%%ok:
%endif
%endmacro

; LOG - write string to stderr
%macro LOG 1
    jmp %%skip
%%str: db %1, 10
%%skip:
    push rcx
    push r11
    SYSCALL SYS_WRITE, 2, %%str, %%skip - %%str
    pop r11
    pop rcx
%endmacro

; LOGF - write formatted log (register value in hex)
%macro LOGF 2
    push rdi
    push rsi
    mov rdi, %2
    call hex_to_str
    lea rsi, [rbp - 32]
    sub rsp, 16
    mov qword [rsp], %1
    mov qword [rsp + 8], 32
    SYSCALL SYS_WRITE, 2, rsp, 16
    add rsp, 16
    pop rsi
    pop rdi
%endmacro

; PUSH_REGS - save caller-saved registers
%macro PUSH_REGS 0
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
%endmacro

; POP_REGS - restore caller-saved registers
%macro POP_REGS 0
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
%endmacro
