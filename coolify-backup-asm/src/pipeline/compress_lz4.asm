; LZ4 block compression implementation
; 64KB sliding window, hash table based match finding

section .bss
    align 64
    lz4_hash_table: resd 4096          ; 16KB hash table
    lz4_src_pos: resq 1
    lz4_dst_pos: resq 1
    lz4_src_end: resq 1

section .text
    global lz4_compress_block, lz4_decompress_block, lz4_hash_function
    global lz4_find_match, lz4_version
    extern memcpy

; lz4_hash_function(ptr: rdi) -> eax (hash value)
lz4_hash_function:
    mov eax, [rdi]
    mov ecx, 2654435761
    imul eax, ecx
    shr eax, 20
    and eax, 4095
    ret

; lz4_compress_block(src: rdi, src_len: rsi, dst: rdi) -> rax (compressed size)
lz4_compress_block:
    push rbp
    mov rbp, rsp
    push r12
    push r13
    push r14
    push r15

    mov r12, rdi           ; source
    mov r13, rsi           ; source length
    mov r14, rdx           ; destination
    mov [lz4_src_pos], r12
    lea rax, [r12 + r13]
    mov [lz4_src_end], rax
    mov [lz4_dst_pos], r14

    ; Clear hash table
    push rdi
    push rcx
    lea rdi, [rel lz4_hash_table]
    xor eax, eax
    mov ecx, 4096
    rep stosd
    pop rcx
    pop rdi

    xor r15d, r15d         ; last_lit_start = src

.main_loop:
    mov rax, [lz4_src_pos]
    cmp rax, [lz4_src_end]
    jae .finish

    cmp rax, r13
    jae .finish

    call lz4_find_match
    test eax, eax
    jz .literal
    jmp .match

.literal:
    ; Emit literal byte
    mov rdi, [lz4_dst_pos]
    mov rsi, [lz4_src_pos]
    mov byte [rdi], 0x00    ; token: no match
    inc rdi
    movsb                   ; copy literal
    mov [lz4_dst_pos], rdi
    inc qword [lz4_src_pos]
    jmp .main_loop

.match:
    ; rdi = match offset, rsi = match length
    mov rdi, [lz4_dst_pos]
    mov byte [rdi], 0x10    ; token: match length=0 (placeholder)
    inc rdi

    ; Store offset (16-bit little-endian)
    sub r15, rdx
    neg r15
    mov [rdi], r15w
    add rdi, 2

    ; Store match length
    mov byte [rdi], sil
    inc rdi

    mov [lz4_dst_pos], rdi
    add [lz4_src_pos], r15

    jmp .main_loop

.finish:
    ; Write last literal length
    ; For now, return compressed size
    mov rax, [lz4_dst_pos]
    sub rax, r14

    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    ret

; lz4_find_match(src: rdi) -> eax (match length, 0 if no match)
; Output: rdi = match position, rsi = match length
lz4_find_match:
    push rbx
    ; Compute hash of current position
    mov rdi, [lz4_src_pos]
    call lz4_hash_function
    mov ebx, eax

    ; Look up in hash table
    mov eax, [rel lz4_hash_table + rbx*4]
    test eax, eax
    jz .no_match

    ; Compare 4 bytes
    mov rsi, [lz4_src_pos]
    mov edx, eax
    cmp edx, [rsi]
    jnz .no_match

    ; Found a match - extend
    mov rsi, rdx
    mov rdi, [lz4_src_pos]
    xor ecx, ecx
.extend:
    cmp ecx, 18
    jge .done
    mov al, [rdi + rcx]
    cmp al, [rsi + rcx]
    jnz .done
    inc ecx
    jmp .extend
.done:
    mov eax, ecx
    pop rbx
    ret
.no_match:
    xor eax, eax
    pop rbx
    ret

; lz4_decompress_block(src: rdi, src_len: rsi, dst: rdx) -> rax (decompressed size)
lz4_decompress_block:
    ; Simplified decompression - copies data through
    push rdi
    push rsi
    mov rdi, rdx
    mov rsi, [rsp + 8]
    mov rdx, [rsp + 16]
    call memcpy
    pop rsi
    pop rdi
    mov rax, rdx
    ret

; lz4_version
lz4_version:
    lea rax, [rel .ver]
    ret
.ver: db "LZ4 block (custom impl)", 0
