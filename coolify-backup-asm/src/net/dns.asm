; Minimal DNS resolver (UDP, A/AAAA records only)

section .data
    dns_server: dd 0x08080808     ; 8.8.8.8 default
    dns_port: dw 0x3500           ; 53 big-endian
    dns_tid: dw 0x1234
    dns_buf: times 512 db 0
    dns_query_template: db 0x01,0x00,0x00,0x01,0x00,0x00,0x00,0x00,0x00,0x00

section .text
    global dns_init, dns_resolve, dns_set_server, dns_get_ip
    global dns_build_query, dns_parse_response
    extern socket_create, socket_send, socket_recv, socket_close
    extern sock_fd, strlen, memcpy, memset

; dns_set_server(ip:rdi) - set DNS server IP (network byte order)
dns_set_server:
    mov [dns_server],edi
    ret

; dns_init() - initialize DNS resolver
dns_init:
    ret

; dns_build_query(hostname:rdi,buf:rsi) -> rax (query length)
dns_build_query:
    push rbp
    mov rbp,rsp
    sub rsp,512
    push r12
    push r13
    mov r12,rdi
    mov r13,rsi
    ; Build query in buffer
    mov rdi,r13
    mov rsi,rel dns_query_template
    mov rdx,12
    call memcpy
    ; Set transaction ID
    mov ax,[dns_tid]
    xchg al,ah
    mov [r13],ax
    inc word [dns_tid]
    ; Encode hostname as length-prefixed labels
    mov rcx,12
    mov rsi,r12
.encode:
    mov rdi,rsi
    xor edx,edx
.label_len:
    cmp byte [rdi],"."
    je .write_label
    cmp byte [rdi],0
    je .write_label
    inc edx
    inc rdi
    jmp .label_len
.write_label:
    mov byte [r13+rcx],dl
    inc rcx
    push rcx
    mov rcx,rdx
    rep movsb
    pop rcx
    inc rsi
    cmp byte [rsi-1],0
    jnz .encode
    ; Terminate with 0 length
    mov byte [r13+rcx],0
    inc rcx
    ; Add query type (A record: 0x0001) and class (IN: 0x0001)
    mov word [r13+rcx],0x0100
    xchg byte [r13+rcx],byte [r13+rcx+1]
    mov word [r13+rcx+2],0x0100
    xchg byte [r13+rcx+2],byte [r13+rcx+3]
    add rcx,4
    mov rax,rcx
    sub rax,12
    pop r13
    pop r12
    add rsp,512
    pop rbp
    ret

; dns_send_query(query:rdi,len:rsi) -> rax (0 success)
dns_send_query:
    push rdi
    push rsi
    call socket_create
    pop rsi
    pop rdi
    test eax,eax
    js .fail
    ; Connect to DNS server
    push rdi
    push rsi
    mov rdi,[dns_server]
    movzx rsi,word [dns_port]
    call socket_connect
    pop rsi
    pop rdi
    test eax,eax
    js .fail
    ; Send query
    mov rdi,rsi
    call socket_send
    test eax,eax
    js .fail
    ; Receive response
    lea rdi,[rel dns_buf]
    mov rsi,512
    call socket_recv
    test eax,eax
    js .fail
    call socket_close
    xor eax,eax
    ret
.fail:
    call socket_close
    or eax,-1
    ret

; dns_resolve(hostname:rdi) -> rax (IP in network byte order, 0 on failure)
dns_resolve:
    push rbp
    mov rbp,rsp
    sub rsp,512
    lea rsi,[rsp]
    call dns_build_query
    lea rdi,[rsp]
    mov rsi,rax
    call dns_send_query
    test eax,eax
    jnz .fail
    lea rdi,[rel dns_buf]
    call dns_parse_response
    jmp .done
.fail:
    xor eax,eax
.done:
    add rsp,512
    pop rbp
    ret

; dns_parse_response(buf:rdi) -> rax (first A record IP, 0 if none)
dns_parse_response:
    push rbp
    mov rbp,rsp
    ; Skip header: check QR flag, rcode
    cmp word [rdi+2],0x8180
    jnz .fail
    ; Read question count, answer count
    movzx ecx,word [rdi+4]
    movzx eax,word [rdi+6]
    test eax,eax
    jz .fail
    ; Skip question section
    add rdi,12
    xor edx,edx
.skip_question:
    cmp byte [rdi],0
    jz .end_question
    inc rdi
    jmp .skip_question
.end_question:
    add rdi,5
    ; Parse answer records
    mov ecx,eax
.answer_loop:
    ; Skip name pointer (2 bytes) or name
    cmp byte [rdi],0xc0
    jne .skip_name
    add rdi,2
    jmp .check_type
.skip_name:
    inc rdi
    jmp .skip_name
.check_type:
    ; Check type = A (1)
    cmp word [rdi],0x0100
    xchg byte [rdi],byte [rdi+1]
    cmp word [rdi],1
    jne .next_answer
    ; Skip class, TTL
    add rdi,6
    ; Check data length = 4
    movzx eax,word [rdi]
    xchg byte [rdi],byte [rdi+1]
    cmp eax,4
    je .got_ip
.next_answer:
    ; Skip to next answer
    add rdi,8
    cmp byte [rdi],0xc0
    jne .loop_skip
    add rdi,12
    jmp .check_done
.loop_skip:
    inc rdi
    jmp .loop_skip
.check_done:
    loop .answer_loop
.fail:
    xor eax,eax
    pop rbp
    ret
.got_ip:
    add rdi,2
    mov eax,[rdi]
    pop rbp
    ret

; dns_get_ip() -> rax (last resolved IP)
dns_get_ip:
    lea rax,[rel dns_buf]
    ret
