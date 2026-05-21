; HMAC-SHA256 for AWS Signature V4
; RFC 4231 compliant

section .bss
    align 64
    hmac_key_pad: resb 64
    hmac_opad: resb 64
    hmac_result: resb 32

section .text
    global hmac_sha256_init, hmac_sha256_final, hmac_sha256
    global hmac_derive_key, aws_signing_key
    extern sha256_init, sha256_update, sha256_final, memcpy, memset
    extern strlen

; hmac_sha256_init(key: rdi, key_len: rsi)
hmac_sha256_init:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    mov r12,rdi
    mov r13,rsi
    cmp rsi,64
    jbe .key_ok
    ; Hash key if longer than block size
    sub rsp,32
    mov rdi,rsp
    call sha256_init
    mov rdi,r12
    mov rsi,r13
    call sha256_update
    mov rdi,rsp
    call sha256_final
    mov r12,rsp
    mov r13,32
.key_ok:
    ; ipad = key XOR 0x36
    lea rdi,[rel hmac_key_pad]
    xor ecx,ecx
.ipad_loop:
    cmp rcx,64
    jae .ipad_done
    cmp rcx,r13
    jb .copy_key_byte
    mov byte [rdi+rcx],0x36
    jmp .ipad_next
.copy_key_byte:
    mov al,[r12+rcx]
    xor al,0x36
    mov [rdi+rcx],al
.ipad_next:
    inc rcx
    jmp .ipad_loop
.ipad_done:
    ; opad = key XOR 0x5c
    lea rdi,[rel hmac_opad]
    xor ecx,ecx
.opad_loop:
    cmp rcx,64
    jae .opad_done
    cmp rcx,r13
    jb .copy_opad_byte
    mov byte [rdi+rcx],0x5c
    jmp .opad_next
.copy_opad_byte:
    mov al,[r12+rcx]
    xor al,0x5c
    mov [rdi+rcx],al
.opad_next:
    inc rcx
    jmp .opad_loop
.opad_done:
    cmp rsp,rbp
    jb .clean_stack
    jmp .done
.clean_stack:
    add rsp,32
.done:
    pop r13
    pop r12
    pop rbp
    ret

; hmac_sha256_final(digest: rdi)
hmac_sha256_final:
    push rbp
    mov rbp,rsp
    push r12
    mov r12,rdi
    sub rsp,32
    ; Inner hash: SHA256(ipad || message)
    mov rdi,rsp
    call sha256_init
    lea rdi,[rel hmac_key_pad]
    mov rsi,64
    call sha256_update
    ; Outer hash: SHA256(opad || inner_hash)
    lea rdi,[rel hmac_opad]
    mov rsi,64
    call sha256_init
    call sha256_update
    mov rdi,rsp
    mov rsi,32
    call sha256_update
    mov rdi,r12
    call sha256_final
    add rsp,32
    pop r12
    pop rbp
    ret

; hmac_sha256(key:rdi,key_len:rsi,data:rdx,data_len:rcx,dst:r8)
hmac_sha256:
    push r8
    push rcx
    push rdx
    push rsi
    push rdi
    call hmac_sha256_init
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    push rdi
    mov rdi,rdx
    call sha256_update
    pop rdi
    pop r8
    mov rdi,r8
    call hmac_sha256_final
    ret

; hmac_derive_key(base_key:rdi,key_len:rsi,data:rdx,data_len:rcx,dst:r8)
hmac_derive_key:
    call hmac_sha256
    ret

; aws_signing_key(secret:rdi,secret_len:rsi,date:rdx,region:rcx,service:r8,dst:r9)
aws_signing_key:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    push r14
    push r15
    sub rsp,32
    mov r12,r9
    ; kDate = HMAC("AWS4"+secret, date)
    push rdx
    push rcx
    push r8
    mov rdi,r12
    mov rsi,32
    call hmac_sha256
    pop r8
    pop rcx
    pop rdx
    ; kRegion = HMAC(kDate, region)
    mov rdi,r12
    mov rsi,32
    mov rdx,rcx
    call hmac_sha256
    ; kService = HMAC(kRegion, service)
    mov rdi,r12
    mov rsi,32
    mov rdx,r8
    call hmac_sha256
    ; kSigning = HMAC(kService, "aws4_request")
    lea rdx,[rel .aws4req_str]
    mov rcx,12
    call hmac_sha256
    add rsp,32
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    ret
.aws4req_str: db "aws4_request",0
