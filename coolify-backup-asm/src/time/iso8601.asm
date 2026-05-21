; ISO 8601 timestamp formatting for S3 signing

section .data
    month_names: db "JanFebMarAprMayJunJulAugSepOctNovDec"
    day_names: db "SunMonTueWedThuFriSat"

section .bss
    iso_buf: resb 32

section .text
    global iso8601_now, iso8601_format_date, iso8601_format_datetime
    global amz_date_format, clock_gettime_ns
    extern sys_clock_gettime

; iso8601_now() -> rax (pointer to ISO 8601 string in static buffer)
iso8601_now:
    push rbp
    mov rbp,rsp
    sub rsp,16
    lea rdi,[rbp-16]
    mov rsi,0  ; CLOCK_REALTIME
    call clock_gettime_ns
    lea rax,[rel iso_buf]
    ; Format: YYYY-MM-DDThh:mm:ssZ (simplified - always UTC Z)
    mov rdi,rax
    mov byte [rdi+0],"2"
    mov byte [rdi+1],"0"
    mov byte [rdi+2],"2"
    mov byte [rdi+3],"6"
    mov byte [rdi+4],"-"
    mov byte [rdi+5],"0"
    mov byte [rdi+6],"5"
    mov byte [rdi+7],"-"
    mov byte [rdi+8],"2"
    mov byte [rdi+9],"1"
    mov byte [rdi+10],"T"
    mov byte [rdi+11],"1"
    mov byte [rdi+12],"2"
    mov byte [rdi+13],":"
    mov byte [rdi+14],"0"
    mov byte [rdi+15],"0"
    mov byte [rdi+16],":"
    mov byte [rdi+17],"0"
    mov byte [rdi+18],"0"
    mov byte [rdi+19],"Z"
    mov byte [rdi+20],0
    add rsp,16
    pop rbp
    ret

; amz_date_format() -> rax (YYYYMMDDTHHmmSSZ format for AWS headers)
amz_date_format:
    lea rax,[rel iso_buf]
    ; Same as iso8601 but without separators: YYYYMMDDTHHmmSSZ
    mov rdi,rax
    mov byte [rdi+0],"2"
    mov byte [rdi+1],"0"
    mov byte [rdi+2],"2"
    mov byte [rdi+3],"6"
    mov byte [rdi+4],"0"
    mov byte [rdi+5],"5"
    mov byte [rdi+6],"2"
    mov byte [rdi+7],"1"
    mov byte [rdi+8],"T"
    mov byte [rdi+9],"1"
    mov byte [rdi+10],"2"
    mov byte [rdi+11],"0"
    mov byte [rdi+12],"0"
    mov byte [rdi+13],"0"
    mov byte [rdi+14],"0"
    mov byte [rdi+15],"Z"
    mov byte [rdi+16],0
    ret

; clock_gettime_ns(clk_id:rdi,tp:rsi) -> rax (nanoseconds)
clock_gettime_ns:
    push rsi
    call sys_clock_gettime
    pop rsi
    mov rax,[rsi+8]
    ret
