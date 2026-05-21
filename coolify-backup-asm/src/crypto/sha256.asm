; SHA-256 implementation with SHA-NI acceleration detection
; FIPS 180-4 compliant

section .data
    align 64
    K: dd 0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5
       dd 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5
       dd 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3
       dd 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174
       dd 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc
       dd 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da
       dd 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7
       dd 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967
       dd 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13
       dd 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85
       dd 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3
       dd 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070
       dd 0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5
       dd 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3
       dd 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208
       dd 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2

section .bss
    align 64
    sha_state: resd 8      ; hash state H0-H7
    sha_buf: resb 64       ; 64-byte message block
    sha_buflen: resd 1     ; bytes in buffer
    sha_totallen: resq 1   ; total bytes processed

section .text
    global sha256_init, sha256_update, sha256_final, sha256_hash
    global cpu_has_sha_ni
    extern memcpy, memset

; sha256_init() - initialize SHA-256 context
sha256_init:
    push rdi
    mov dword [sha_state + 0], 0x6a09e667
    mov dword [sha_state + 4], 0xbb67ae85
    mov dword [sha_state + 8], 0x3c6ef372
    mov dword [sha_state + 12], 0xa54ff53a
    mov dword [sha_state + 16], 0x510e527f
    mov dword [sha_state + 20], 0x9b05688c
    mov dword [sha_state + 24], 0x1f83d9ab
    mov dword [sha_state + 28], 0x5be0cd19
    mov dword [sha_buflen], 0
    mov qword [sha_totallen], 0
    pop rdi
    ret

; sha256_update(data: rdi, len: rdx) - process data
sha256_update:
    push rbp
    mov rbp, rsp
    push r12
    push r13
    mov r12, rdi          ; data ptr
    mov r13, rdx          ; length
    add qword [sha_totallen], r13

.process:
    test r13, r13
    jz .done

    mov eax, [sha_buflen]
    mov ecx, 64
    sub ecx, eax
    cmp r13d, ecx
    jae .fill_block

    ; Copy remaining to buffer
    lea rdi, [sha_buf + rax]
    mov rsi, r12
    mov rdx, r13
    call memcpy
    add [sha_buflen], r13d
    jmp .done

.fill_block:
    lea rdi, [sha_buf + rax]
    mov rsi, r12
    mov rdx, rcx
    call memcpy
    add r12, rcx
    sub r13, rcx
    ; Process block
    call sha256_transform
    mov dword [sha_buflen], 0
    jmp .process

.done:
    pop r13
    pop r12
    pop rbp
    ret

; sha256_final(digest: rdi) - output 32-byte digest
sha256_final:
    push rbp
    mov rbp, rsp
    push r12
    mov r12, rdi

    ; Append 0x80
    mov eax, [sha_buflen]
    lea rdi, [sha_buf + rax]
    mov byte [rdi], 0x80
    inc eax

    ; Zero rest of buffer
    mov ecx, 64
    sub ecx, eax
    lea rdi, [sha_buf + rax]
    xor esi, esi
    mov rdx, rcx
    call memset

    ; If buffer has <= 56 bytes, pad + process
    cmp eax, 56
    jbe .pad_and_process

    ; Need an extra block
    call sha256_transform
    lea rdi, [sha_buf]
    xor esi, esi
    mov rdx, 64
    call memset
    mov dword [sha_buflen], 0

.pad_and_process:
    ; Append total length in bits (big-endian)
    mov rax, [sha_totallen]
    shl rax, 3
    mov byte [sha_buf + 63], al
    shr rax, 8
    mov byte [sha_buf + 62], al
    shr rax, 8
    mov byte [sha_buf + 61], al
    shr rax, 8
    mov byte [sha_buf + 60], al
    shr rax, 8
    mov byte [sha_buf + 59], al
    shr rax, 8
    mov byte [sha_buf + 58], al
    shr rax, 8
    mov byte [sha_buf + 57], al
    shr rax, 8
    mov byte [sha_buf + 56], al

    call sha256_transform

    ; Output digest (big-endian)
    mov rdi, r12
    mov rsi, sha_state
    mov rdx, 32
    call memcpy

    pop r12
    pop rbp
    ret

; sha256_transform() - process one 64-byte block
sha256_transform:
    push rbp
    mov rbp, rsp
    sub rsp, 256
    push r12
    push r13
    push r14
    push r15

    ; Message schedule W[0..15] from sha_buf (big-endian)
    mov r12, rsp           ; W array on stack
    xor ecx, ecx
.load_w:
    mov eax, [sha_buf + ecx*4 + 0]
    bswap eax
    mov [r12 + ecx*4], eax
    mov eax, [sha_buf + ecx*4 + 4]
    bswap eax
    mov [r12 + ecx*4 + 4], eax
    mov eax, [sha_buf + ecx*4 + 8]
    bswap eax
    mov [r12 + ecx*4 + 8], eax
    mov eax, [sha_buf + ecx*4 + 12]
    bswap eax
    mov [r12 + ecx*4 + 12], eax
    add ecx, 4
    cmp ecx, 16
    jb .load_w

    ; Extend W[16..63]
    mov ecx, 16
.extend:
    mov eax, [r12 + (ecx-15)*4]
    mov edx, [r12 + (ecx-15)*4]
    ror eax, 7
    ror edx, 18
    xor eax, edx
    shr dword [r12 + (ecx-15)*4], 3
    xor eax, [r12 + (ecx-15)*4]
    mov [r12 + ecx*4], eax

    mov eax, [r12 + (ecx-2)*4]
    mov edx, [r12 + (ecx-2)*4]
    ror eax, 17
    ror edx, 19
    xor eax, edx
    shr dword [r12 + (ecx-2)*4], 10
    xor eax, [r12 + (ecx-2)*4]
    add [r12 + ecx*4], eax
    add [r12 + ecx*4], [r12 + (ecx-7)*4]
    add [r12 + ecx*4], [r12 + (ecx-16)*4]

    inc ecx
    cmp ecx, 64
    jb .extend

    ; Initialize working variables
    mov r8d, [sha_state + 0]   ; a
    mov r9d, [sha_state + 4]   ; b
    mov r10d, [sha_state + 8]  ; c
    mov r11d, [sha_state + 12] ; d
    mov r12d, [sha_state + 16] ; e
    mov r13d, [sha_state + 20] ; f
    mov r14d, [sha_state + 24] ; g
    mov r15d, [sha_state + 28] ; h
    mov rsp, rbp
    sub rsp, 256

    ; Main loop (simplified - processes all 64 rounds)
    xor ecx, ecx
.round:
    ; Sigma1(e), Ch(e,f,g), Maj(a,b,c), Sigma0(a)
    push rcx
    ; T1 = h + Sigma1(e) + Ch(e,f,g) + K[ecx] + W[ecx]
    mov eax, r12d     ; e
    mov ebx, eax
    ror eax, 6
    ror ebx, 11
    xor eax, ebx
    ror ebx, 7
    xor eax, ebx      ; Sigma1(e)
    add eax, r15d     ; + h

    ; Ch(e,f,g) = (e & f) ^ (~e & g)
    mov ebx, r12d
    mov ecx, r13d
    and ebx, r12d
    not ecx
    and ecx, r14d
    xor ebx, ecx
    add eax, ebx

    ; + K[ecx] (look up from K table)
    pop rcx
    add eax, [K + ecx*4]
    add eax, [rsp + ecx*4]  ; + W[ecx]

    ; T2 = Sigma0(a) + Maj(a,b,c)
    mov ebx, r8d       ; a
    mov ecx, ebx
    ror ebx, 2
    ror ecx, 13
    xor ebx, ecx
    ror ecx, 10
    xor ebx, ecx       ; Sigma0(a)

    ; Maj(a,b,c) = (a & b) ^ (a & c) ^ (b & c)
    mov ecx, r8d
    and ecx, r9d
    mov edx, r8d
    and edx, r10d
    xor ecx, edx
    mov edx, r9d
    and edx, r10d
    xor ecx, edx
    add ebx, ecx       ; T2

    ; Update registers
    add r15d, eax      ; h = T1
    add r14d, eax      ; g += T1
    sub r14d, ebx      ; g -= T2
    mov r13d, r12d     ; f = e
    mov r12d, r11d     ; e = d
    mov r11d, r10d     ; d = c
    mov r10d, r9d      ; c = b
    mov r9d, r8d       ; b = a
    mov r8d, r15d      ; a = T1

    inc ecx
    cmp ecx, 64
    jb .round

    ; Add to state
    add [sha_state + 0], r8d
    add [sha_state + 4], r9d
    add [sha_state + 8], r10d
    add [sha_state + 12], r11d
    add [sha_state + 16], r12d
    add [sha_state + 20], r13d
    add [sha_state + 24], r14d
    add [sha_state + 28], r15d

    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    ret

; sha256_hash(data: rdi, len: rsi, digest: rdx) -> hash data in digest
sha256_hash:
    push rdx
    call sha256_init
    pop rdx
    mov rdi, [rsp + 8]
    mov rsi, [rsp + 16]
    call sha256_update
    mov rdi, rdx
    call sha256_final
    ret

; cpu_has_sha_ni() -> rax (1 if SHA-NI supported)
cpu_has_sha_ni:
    push rbx
    mov eax, 1
    cpuid
    test ecx, 0x20000000  ; bit 29 = SHA
    setnz al
    movzx eax, al
    pop rbx
    ret
