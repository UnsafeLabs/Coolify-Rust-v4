; Fixed ring-buffer metadata. Storage is .bss-backed; no heap allocation.
%ifndef COOLIFY_MEMORY_ASM
%define COOLIFY_MEMORY_ASM

%define RING_CAPACITY 65536

ring_init:
    ; rdi = metadata base: [0]=read_pos qword, [8]=write_pos qword, [16]=capacity qword
    mov qword [rdi], 0
    mov qword [rdi + 8], 0
    mov qword [rdi + 16], RING_CAPACITY
    ret

%endif
