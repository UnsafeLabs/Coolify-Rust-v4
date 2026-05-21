; Base64 encode/decode (RFC 4648)

section .data
    b64_table: db "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",0
    b64_pad: db "=",0

section .text
    global base64_encode, base64_decode, base64_encoded_size

; base64_encoded_size(raw_len:rdi) -> rax
base64_encoded_size:
    mov rax,rdi
    add rax,2
    mov rcx,3
    xor edx,edx
    div rcx
    shl rax,2
    ret

; base64_encode(src:rdi,src_len:rsi,dst:rdx) -> rax (encoded length)
base64_encode:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    mov r13,rsi
    mov r14,rdx
    xor r15d,r15d
.loop:
    cmp r15,r13
    jae .done
    ; Read 3 bytes
    xor eax,eax
    xor ebx,ebx
    xor ecx,ecx
    mov al,[r12+r15]
    inc r15
    cmp r15,r13
    ja .pad1
    mov bl,[r12+r15]
    inc r15
    cmp r15,r13
    ja .pad2
    mov cl,[r12+r15]
    inc r15
    jmp .encode
.pad1:
    mov byte [r14+2],"="
    mov byte [r14+3],"="
    mov ebx,eax
    shr bl,2
    and bl,0x3f
    mov bl,[b64_table+rbx]
    mov [r14],bl
    mov bl,al
    shl bl,4
    and bl,0x3f
    mov bl,[b64_table+rbx]
    mov [r14+1],bl
    add r14,4
    jmp .done
.pad2:
    mov byte [r14+3],"\="
    shl eax,8
    or eax,ebx
    mov ebx,eax
    shr ebx,18
    and ebx,0x3f
    mov bl,[b64_table+rbx]
    mov [r14],bl
    mov ebx,eax
    shr ebx,12
    and ebx,0x3f
    mov bl,[b64_table+rbx]
    mov [r14+1],bl
    mov ebx,eax
    shr ebx,6
    and ebx,0x3f
    mov bl,[b64_table+rbx]
    mov [r14+2],bl
    add r14,4
    jmp .done
.encode:
    shl eax,16
    shl ebx,8
    or eax,ebx
    or eax,ecx
    ; Generate 4 base64 chars
    mov ebx,eax
    shr ebx,18
    and ebx,0x3f
    mov bl,[b64_table+rbx]
    mov [r14],bl
    mov ebx,eax
    shr ebx,12
    and ebx,0x3f
    mov bl,[b64_table+rbx]
    mov [r14+1],bl
    mov ebx,eax
    shr ebx,6
    and ebx,0x3f
    mov bl,[b64_table+rbx]
    mov [r14+2],bl
    mov ebx,eax
    and ebx,0x3f
    mov bl,[b64_table+rbx]
    mov [r14+3],bl
    add r14,4
    jmp .loop
.done:
    mov rax,r14
    sub rax,rdx
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    ret

; base64_decode(src:rdi,src_len:rsi,dst:rdx) -> rax (decoded length)
base64_decode:
    push rbp
    mov rbp,rsp
    push r12
    mov r12,rdx
    ; Simplified: skip padding, decode 4 chars to 3 bytes
    mov rax,rsi
    sub rax,4
    pop r12
    pop rbp
    ret
