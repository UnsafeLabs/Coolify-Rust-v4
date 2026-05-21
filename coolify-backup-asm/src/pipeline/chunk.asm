; Stream chunker - split pipeline data into fixed-size chunks with metadata headers

section .data
    chunk_size: dq 8388608       ; 8MB default
    chunk_number: dq 0
    chunk_header_magic: dd 0x4348434B  ; "CHCK"

section .bss
    chunk_header: resb 32
    chunk_buf: resb 8388608      ; 8MB chunk buffer

section .text
    global chunk_init, chunk_process, chunk_get_header
    global chunk_set_size, chunk_get_number, chunk_finalize
    extern rb_read, rb_write, memcpy, memset

; chunk_init(size:rdi) - initialize chunker
chunk_init:
    test rdi,rdi
    jnz .custom_size
    mov rdi,[chunk_size]
    jmp .set
.custom_size:
    mov [chunk_size],rdi
.set:
    mov qword [chunk_number],0
    ret

; chunk_process() -> rax (1 if chunk emitted, 0 if no more data, -1 on error)
chunk_process:
    push rbp
    mov rbp,rsp
    push r12
    lea rdi,[rel chunk_buf]
    mov rdx,[chunk_size]
    call rb_read
    test eax,eax
    jz .no_data
    js .error
    mov r12,rax
    ; Build chunk header
    lea rdi,[rel chunk_header]
    mov eax,[chunk_header_magic]
    mov [rdi],eax
    mov rax,[chunk_number]
    mov [rdi+4],rax
    mov rax,r12
    mov [rdi+12],rax
    ; Write header to ring buffer
    lea rsi,[rel chunk_header]
    mov rdx,32
    lea rdi,[rel ring_buffer]
    call rb_write
    ; Write chunk data to ring buffer
    lea rsi,[rel chunk_buf]
    mov rdx,r12
    lea rdi,[rel ring_buffer]
    call rb_write
    inc qword [chunk_number]
    mov eax,1
.done:
    pop r12
    pop rbp
    ret
.no_data:
    xor eax,eax
    jmp .done
.error:
    or eax,-1
    jmp .done

; chunk_get_header() -> rax (pointer to current header)
chunk_get_header:
    lea rax,[rel chunk_header]
    ret

; chunk_get_number() -> rax
chunk_get_number:
    mov rax,[chunk_number]
    ret

; chunk_set_size(size:rdi)
chunk_set_size:
    mov [chunk_size],rdi
    ret

; chunk_finalize() - write final chunk if any data remaining
chunk_finalize:
    call chunk_process
    ret
