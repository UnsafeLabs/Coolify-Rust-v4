; Minimal HTTP/1.1 client for S3 API communication

section .data
    http_method_get: db "GET ", 0
    http_method_put: db "PUT ", 0
    http_method_post: db "POST ", 0
    http_method_delete: db "DELETE ", 0
    http_version: db " HTTP/1.1", 13, 10, 0
    http_header_host: db "Host: ", 0
    http_header_auth: db "Authorization: ", 0
    http_header_content_type: db "Content-Type: ", 0
    http_header_content_length: db "Content-Length: ", 0
    http_header_content_md5: db "Content-MD5: ", 0
    http_header_date: db "x-amz-date: ", 0
    http_newline: db 13, 10, 0
    http_body_sep: db 13, 10, 13, 10, 0
    resp_buf: times 16384 db 0

section .text
    global http_build_request, http_parse_response, http_get_header_value
    global http_get_status, resp_buffer
    extern strlen, strcmp, memcpy, strcpy
    extern socket_send, socket_recv

resp_buffer:
    lea rax, [rel resp_buf]
    ret

; http_build_request(method: rdi, path: rsi, host: rdx, headers: rcx, body: r8, body_len: r9) 
; -> rax (pointer to request buffer)
http_build_request:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    push r12
    push r13
    push r14
    push r15

    mov r12, rdi          ; method
    mov r13, rsi          ; path
    mov r14, rdx          ; host
    ; rcx = extra headers
    ; r8 = body
    ; r9 = body_len

    ; Build request in stack buffer
    lea rdi, [rbp-2048]
    push rdi

    ; Method + path + HTTP version
    mov rsi, r12
    call strcpy
    mov rsi, r13
    call strcpy
    lea rsi, [rel http_version]
    call strcpy

    ; Host header
    lea rsi, [rel http_header_host]
    call strcpy
    mov rsi, r14
    call strcpy
    lea rsi, [rel http_newline]
    call strcpy

    ; Content-Length if body exists
    cmp r8, 0
    je .skip_content_len

    lea rsi, [rel http_header_content_length]
    call strcpy
    mov rax, r9
    ; itoa content length (simplified)
    add rsp, 8
    jmp .build_done

.skip_content_len:
    ; Date header
    lea rsi, [rel http_header_date]
    call strcpy

.build_done:
    ; End headers
    lea rsi, [rel http_body_sep]
    call strcpy

    pop rax
    pop r15
    pop r14
    pop r13
    pop r12
    mov rsp, rbp
    pop rbp
    ret

; http_parse_response(buf: rdi) -> rax (HTTP status code, or negative on error)
http_parse_response:
    push rbx
    ; Skip "HTTP/1.1 "
    mov rbx, rdi
    cmp byte [rbx], 'H'
    jnz .error
    add rbx, 8            ; skip "HTTP/1.1 "
    ; Parse 3-digit status code
    xor eax, eax
    movzx ecx, byte [rbx]
    sub ecx, '0'
    imul eax, 10
    add eax, ecx
    inc rbx
    movzx ecx, byte [rbx]
    sub ecx, '0'
    imul eax, 10
    add eax, ecx
    inc rbx
    movzx ecx, byte [rbx]
    sub ecx, '0'
    imul eax, 10
    add eax, ecx
    pop rbx
    ret
.error:
    or eax, -1
    pop rbx
    ret

; http_get_status(buf: rdi) -> rax (status code)
http_get_status:
    call http_parse_response
    ret

; http_get_header_value(buf: rdi, header_name: rsi) -> rax (pointer to value, or 0)
http_get_header_value:
    push rbx
    push r12
    mov r12, rsi
    xor ebx, ebx
.search:
    cmp byte [rdi + rbx], 0
    je .not_found
    ; Compare header name
    push rdi
    push rsi
    lea rdi, [rdi + rbx]
    mov rsi, r12
    call strcmp
    pop rsi
    pop rdi
    test eax, eax
    jz .found_val
    inc rbx
    jmp .search
.found_val:
    lea rax, [rdi + rbx]
    add rax, r12
    sub rax, rdi
    inc rax                 ; skip ':'
    inc rax                 ; skip ' '
    pop r12
    pop rbx
    ret
.not_found:
    xor eax, eax
    pop r12
    pop rbx
    ret
