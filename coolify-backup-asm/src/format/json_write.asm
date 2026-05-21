; Minimal JSON emitter for webhook payloads

section .bss
    json_buf: resb 4096
    json_pos: resq 1

section .text
    global json_init, json_begin_object, json_end_object
    global json_begin_array, json_end_array, json_write_string
    global json_write_number, json_write_bool, json_write_null
    global json_write_key, json_write_comma, json_get_buffer
    extern strlen, memcpy

; json_init(buf:rdi)
json_init:
    mov [json_pos],rdi
    mov byte [rdi],0
    ret

; json_begin_object()
json_begin_object:
    mov rdi,[json_pos]
    mov byte [rdi],"{"
    inc rdi
    mov byte [rdi],0
    mov [json_pos],rdi
    ret

; json_end_object()
json_end_object:
    mov rdi,[json_pos]
    mov byte [rdi],"}"
    inc rdi
    mov byte [rdi],0
    mov [json_pos],rdi
    ret

; json_begin_array()
json_begin_array:
    mov rdi,[json_pos]
    mov byte [rdi],"["
    inc rdi
    mov byte [rdi],0
    mov [json_pos],rdi
    ret

; json_end_array()
json_end_array:
    mov rdi,[json_pos]
    mov byte [rdi],"]"
    inc rdi
    mov byte [rdi],0
    mov [json_pos],rdi
    ret

; json_write_string(str:rdi)
json_write_string:
    push rdi
    mov rdi,[json_pos]
    mov byte [rdi],"\""
    inc rdi
    mov [json_pos],rdi
    pop rsi
    call strcpy
    push rdi
    mov rdi,[json_pos]
    call strlen
    pop rdi
    add rdi,rax
    mov byte [rdi],"\""
    inc rdi
    mov byte [rdi],0
    mov [json_pos],rdi
    ret

; json_write_number(value:rdi)
json_write_number:
    push rdi
    mov rdi,[json_pos]
    pop rsi
    push rdi
    call itoa
    pop rdi
    mov [json_pos],rax
    ret

; json_write_bool(val:rdi)
json_write_bool:
    mov rdi,[json_pos]
    test rdi,rdi
    jz .write_false
    mov byte [rdi],"t"
    mov byte [rdi+1],"r"
    mov byte [rdi+2],"u"
    mov byte [rdi+3],"e"
    mov byte [rdi+4],0
    add rdi,4
    jmp .done
.write_false:
    mov byte [rdi],"f"
    mov byte [rdi+1],"a"
    mov byte [rdi+2],"l"
    mov byte [rdi+3],"s"
    mov byte [rdi+4],"e"
    mov byte [rdi+5],0
    add rdi,5
.done:
    mov [json_pos],rdi
    ret

; json_write_null()
json_write_null:
    mov rdi,[json_pos]
    mov byte [rdi],"n"
    mov byte [rdi+1],"u"
    mov byte [rdi+2],"l"
    mov byte [rdi+3],"l"
    mov byte [rdi+4],0
    add rdi,4
    mov [json_pos],rdi
    ret

; json_write_key(key:rdi)
json_write_key:
    call json_write_string
    mov rdi,[json_pos]
    mov byte [rdi],":"
    inc rdi
    mov byte [rdi],0
    mov [json_pos],rdi
    ret

; json_write_comma()
json_write_comma:
    mov rdi,[json_pos]
    mov byte [rdi],","
    inc rdi
    mov byte [rdi],0
    mov [json_pos],rdi
    ret

; json_get_buffer() -> rax
json_get_buffer:
    mov rax,[json_pos]
    sub rax,rdi
    ret
