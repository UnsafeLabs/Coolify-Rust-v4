; GHASH for AES-GCM mode using PCLMULQDQ (CLMUL)
; NIST SP 800-38D

section .data
    align 16
    ghash_H: times 16 db 0
    ghash_shift_table: dq 0xC200000000000000, 0x0000000000000001

section .bss
    align 16
    ghash_state: resb 16

section .text
    global ghash_init, ghash_update, ghash_final
    global cpu_has_pclmulqdq, ghash_mul
    extern memcpy

; cpu_has_pclmulqdq() -> rax
cpu_has_pclmulqdq:
    push rbx
    mov eax,1
    cpuid
    test ecx,0x00000002
    setnz al
    movzx eax,al
    pop rbx
    ret

; ghash_init(H:rdi) - initialize GHASH with hash key H
g hash_init:
    push rdi
    call cpu_has_pclmulqdq
    pop rsi
    test eax,eax
    jz .software
    ; Store H (reversed bit order for PCLMULQDQ)
    movdqu xmm0,[rsi]
    movdqa [rel ghash_H],xmm0
    jmp .clear_state
.software:
    ; Software fallback: byte-reverse H
    push rcx
    mov rdi,rel ghash_H
    mov rcx,16
.reverse_h:
    dec rcx
    mov al,[rsi+rcx]
    mov [rdi],al
    inc rdi
    test rcx,rcx
    jnz .reverse_h
    pop rcx
.clear_state:
    pxor xmm0,xmm0
    movdqa [rel ghash_state],xmm0
    ret

; ghash_update(data:rdi,len:rsi)
ghash_update:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    mov r12,rdi
    mov r13,rsi
.loop:
    cmp r13,16
    jb .partial
    ; XOR block with state
    movdqu xmm0,[rel ghash_state]
    movdqu xmm1,[r12]
    pxor xmm0,xmm1
    call ghash_mul
    movdqa [rel ghash_state],xmm0
    add r12,16
    sub r13,16
    jmp .loop
.partial:
    test r13,r13
    jz .done
    ; Pad partial block with zeros
    sub rsp,16
    lea rdi,[rsp]
    xor eax,eax
    mov rcx,16
    rep stosb
    mov rdi,rsp
    mov rsi,r12
    mov rdx,r13
    call memcpy
    movdqu xmm0,[rel ghash_state]
    movdqu xmm1,[rsp]
    pxor xmm0,xmm1
    call ghash_mul
    movdqa [rel ghash_state],xmm0
    add rsp,16
.done:
    pop r13
    pop r12
    pop rbp
    ret

; ghash_final(tag:rdi,aad_len:rsi,ciphertext_len:rdx)
ghash_final:
    push rbp
    mov rbp,rsp
    sub rsp,8
    ; GHASH finalization with length block
    shl rsi,3
    shl rdx,3
    mov [rsp],rsi
    mov [rsp+8],rdx
    movdqu xmm0,[rel ghash_state]
    movdqu xmm1,[rsp]
    pxor xmm0,xmm1
    call ghash_mul
    movdqa [rel ghash_state],xmm0
    movdqu [rdi],xmm0
    add rsp,8
    pop rbp
    ret

; ghash_mul(xmm0:current,xmm1:block) -> xmm0 (result)
ghash_mul:
    ; PCLMULQDQ-based multiplication in GF(2^128)
    push rcx
    movdqa xmm2,xmm0
    movdqa xmm3,[rel ghash_H]
    ; Carry-less multiply
    pclmulqdq xmm2,xmm3,0x00
    pclmulqdq xmm0,xmm3,0x11
    pclmulqdq xmm1,xmm3,0x10
    pclmulqdq xmm3,xmm3,0x01
    pxor xmm1,xmm3
    ; Reduce
    movdqa xmm3,xmm1
    pslldq xmm3,8
    pxor xmm2,xmm3
    psrldq xmm1,8
    pxor xmm0,xmm1
    ; Final reduction
    movdqa xmm1,xmm2
    psrldq xmm2,8
    pxor xmm0,xmm2
    movdqa xmm2,xmm1
    pslldq xmm1,8
    pxor xmm0,xmm1
    pop rcx
    ret
