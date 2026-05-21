; TCP socket operations via Linux syscalls

section .data
    sock_fd: dd -1

section .text
    global socket_create, socket_connect, socket_send, socket_recv
    global socket_close, socket_set_timeout
    extern sys_write, sys_read

; socket_create() -> rax (socket fd, or negative errno)
socket_create:
    mov rdi, 2            ; AF_INET
    mov rsi, 1            ; SOCK_STREAM
    mov rdx, 0            ; protocol
    mov eax, 41           ; sys_socket
    syscall
    test eax, eax
    js .fail
    mov [sock_fd], eax
.fail:
    ret

; socket_connect(addr: rdi, port: rsi) -> rax (0 success, negative errno)
; addr is a null-terminated IP string (future: DNS resolve)
; For now, takes a pre-built sockaddr_in structure
socket_connect:
    ; sockaddr_in: 2 bytes family + 2 bytes port + 4 bytes addr + 8 bytes zero
    push rdi
    push rsi
    sub rsp, 16
    mov word [rsp], 2        ; AF_INET
    mov [rsp+2], si          ; port (network byte order)
    mov dword [rsp+4], edi   ; IP address
    mov qword [rsp+8], 0     ; zero padding
    mov rdi, [sock_fd]
    mov rsi, rsp
    mov rdx, 16
    mov eax, 42              ; sys_connect
    syscall
    add rsp, 16
    pop rsi
    pop rdi
    ret

; socket_send(buf: rdi, len: rsi) -> rax (bytes sent, negative errno)
socket_send:
    mov rdx, rsi
    mov rsi, rdi
    mov rdi, [sock_fd]
    mov r10, 0               ; flags
    mov eax, 44              ; sys_sendto
    syscall
    ret

; socket_recv(buf: rdi, len: rsi) -> rax (bytes received, negative errno)
socket_recv:
    mov rdx, rsi
    mov rsi, rdi
    mov rdi, [sock_fd]
    xor r10d, r10d           ; flags
    xor r8d, r8d
    xor r9d, r9d
    mov eax, 45              ; sys_recvfrom
    syscall
    ret

; socket_close() -> rax
socket_close:
    mov rdi, [sock_fd]
    mov eax, 3               ; sys_close
    syscall
    mov dword [sock_fd], -1
    ret

; socket_set_timeout(seconds: rdi) -> rax
socket_set_timeout:
    ; Use setsockopt with SO_RCVTIMEO / SO_SNDTIMEO
    sub rsp, 16
    mov [rsp], edi
    mov dword [rsp+4], 0     ; microseconds
    mov rdi, [sock_fd]
    mov rsi, 1               ; SOL_SOCKET
    mov rdx, 20              ; SO_RCVTIMEO (20)
    mov r10, rsp
    mov r8, 8                ; option length
    mov eax, 54              ; sys_setsockopt
    syscall
    ; Also set SO_SNDTIMEO
    mov rdi, [sock_fd]
    mov rsi, 1
    mov rdx, 21              ; SO_SNDTIMEO
    mov r10, rsp
    mov r8, 8
    mov eax, 54
    syscall
    add rsp, 16
    ret
