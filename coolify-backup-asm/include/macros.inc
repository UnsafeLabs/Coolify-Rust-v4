%macro FUNC 1
global %1
align 16
%1:
%endmacro

%macro SYSCALL 1
    mov rax, %1
    syscall
%endmacro
