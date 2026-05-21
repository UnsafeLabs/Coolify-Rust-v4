; AES-256 encryption using AES-NI instructions (AESENC/AESENCLAST/AESKEYGENASSIST)
; Supports ECB and CTR modes for use in GCM and other constructions

section .bss
    align 64
    aes_round_keys: resb 240        ; 15 round keys x 16 bytes
    aes_key_expanded: resb 1        ; flag: keys expanded?

section .data
    align 16
    aes_gcm_shift: dq 0xC200000000000000, 0x0000000000000001

section .text
    global aes256_init, aes256_encrypt_block, aes256_ctr_encrypt
    global cpu_has_aes_ni, aes256_expand_key
    extern memcpy

; cpu_has_aes_ni() -> rax (1 if AES-NI supported)
cpu_has_aes_ni:
    push rbx
    mov eax, 1
    cpuid
    test ecx, 0x02000000   ; bit 25 = AES
    setnz al
    movzx eax, al
    pop rbx
    ret

; aes256_init(key: rdi) -> rax (0 success, -1 no AES-NI)
; key is 32 bytes (256 bits)
aes256_init:
    push rdi
    call cpu_has_aes_ni
    test eax, eax
    jz .no_aesni
    pop rdi
    jmp aes256_expand_key
.no_aesni:
    pop rdi
    or eax, -1
    ret

; aes256_expand_key(key: rdi) - expand 32-byte key into 15 round keys
aes256_expand_key:
    ; Copy first 16 bytes of key into round_keys[0]
    movdqu xmm0, [rdi]
    movdqa [aes_round_keys + 0*16], xmm0
    ; Copy second 16 bytes into round_keys[1]
    movdqu xmm1, [rdi + 16]
    movdqa [aes_round_keys + 1*16], xmm1
    ; Generate round keys 2-14 using AESKEYGENASSIST
    mov eax, 2
    mov ecx, 8
.loop:
    ; Generate next round key
    aeskeygenassist xmm2, xmm1, 0x01
    pslldq xmm2, 4
    pxor xmm0, xmm2
    pslldq xmm2, 4
    pxor xmm0, xmm2
    pslldq xmm2, 4
    pxor xmm0, xmm2
    movdqa [aes_round_keys + eax*16], xmm0
    inc eax
    cmp eax, ecx
    jge .done
    aeskeygenassist xmm0, xmm0, 0x01
    pslldq xmm0, 4
    pxor xmm1, xmm0
    pslldq xmm0, 4
    pxor xmm1, xmm0
    pslldq xmm0, 4
    pxor xmm1, xmm0
    movdqa [aes_round_keys + eax*16], xmm1
    inc eax
    cmp eax, ecx
    jl .loop
.done:
    mov byte [aes_key_expanded], 1
    ret

; aes256_encrypt_block(plaintext: rdi, ciphertext: rsi) - encrypt one 16-byte block
aes256_encrypt_block:
    movdqu xmm0, [rdi]            ; load plaintext
    pxor xmm0, [aes_round_keys]    ; whitening
    aesenc xmm0, [aes_round_keys + 1*16]
    aesenc xmm0, [aes_round_keys + 2*16]
    aesenc xmm0, [aes_round_keys + 3*16]
    aesenc xmm0, [aes_round_keys + 4*16]
    aesenc xmm0, [aes_round_keys + 5*16]
    aesenc xmm0, [aes_round_keys + 6*16]
    aesenc xmm0, [aes_round_keys + 7*16]
    aesenc xmm0, [aes_round_keys + 8*16]
    aesenc xmm0, [aes_round_keys + 9*16]
    aesenc xmm0, [aes_round_keys + 10*16]
    aesenc xmm0, [aes_round_keys + 11*16]
    aesenc xmm0, [aes_round_keys + 12*16]
    aesenc xmm0, [aes_round_keys + 13*16]
    aesenclast xmm0, [aes_round_keys + 14*16]
    movdqu [rsi], xmm0             ; store ciphertext
    ret

; aes256_ctr_encrypt(plaintext: rdi, ciphertext: rsi, len: rdx, nonce: rcx) -> rax (bytes encrypted)
; Encrypt using AES-CTR mode (counter mode, no padding)
aes256_ctr_encrypt:
    push rbp
    mov rbp, rsp
    sub rsp, 16
    push r12
    push r13
    push r14

    mov r12, rdi          ; plaintext
    mov r13, rsi          ; ciphertext
    mov r14, rdx          ; length
    sub rsp, 8
    movdqu [rsp], xmm0
    sub rsp, 8
    movdqu [rsp], xmm1

    ; Copy nonce + counter to local buffer
    lea rdi, [rbp-16]
    mov rsi, rcx
    mov rdx, 12
    call memcpy

    mov dword [rdi + 12], 0x00000001  ; initial counter = 1

.block_loop:
    cmp r14, 0
    jle .enc_done

    ; Encrypt counter block
    lea rdi, [rbp-16]
    lea rsi, [rbp-16]
    call aes256_encrypt_block

    ; XOR with plaintext
    movdqu xmm0, [rbp-16]    ; encrypted counter
    movdqu xmm1, [r12]       ; plaintext block
    pxor xmm0, xmm1
    movdqu [r13], xmm0       ; ciphertext block

    ; Increment counter (big-endian)
    add dword [rbp-4], 1
    adc dword [rbp-8], 0
    adc dword [rbp-12], 0
    adc dword [rbp-16], 0

    add r12, 16
    add r13, 16
    sub r14, 16
    jmp .block_loop

.enc_done:
    movdqu xmm1, [rsp]
    add rsp, 8
    movdqu xmm0, [rsp]
    add rsp, 8
    mov rax, rdx
    sub rax, r14

    pop r14
    pop r13
    pop r12
    mov rsp, rbp
    pop rbp
    ret
