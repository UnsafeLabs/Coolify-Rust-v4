# coolify-backup-daemon: freestanding x86_64 Linux backup daemon (no libc).
# Modes (raw syscalls only, durable fsync, exit codes 0-7):
#   backup-daemon <source|-> <dest>              one-shot durable copy
#   backup-daemon --every <seconds> <src> <dst>  scheduling loop: copy, fsync, sleep, repeat
#   backup-daemon --fsync <path>                 flush an already-written backup to stable storage

    .equ    SYS_read,      0
    .equ    SYS_write,     1
    .equ    SYS_open,      2
    .equ    SYS_close,     3
    .equ    SYS_nanosleep, 35
    .equ    SYS_fsync,     74
    .equ    SYS_exit,      231

    .equ    O_RDONLY,   0
    .equ    O_DST,      0x241      # O_WRONLY|O_CREAT|O_TRUNC
    .equ    MODE_DST,   0x180      # 0600, backups are sensitive
    .equ    EINTR,      -4
    .equ    BUFSIZE,    65536

    .equ    MODE_ONESHOT, 0
    .equ    MODE_DAEMON,  1

    .section .rodata
usage:
    .ascii  "usage: backup-daemon [--every <seconds>] <source|-> <dest>\n"
    .ascii  "       backup-daemon --fsync <path>\n"
    .equ    usage_len, . - usage

    .bss
    .lcomm  buf,  BUFSIZE
    .lcomm  ts,   16              # struct timespec for nanosleep
    .lcomm  mode, 8               # MODE_ONESHOT / MODE_DAEMON

    .text
    .globl  _start

_start:
    movq    (%rsp), %rax         # argc
    cmpq    $3, %rax
    je      .Largc3
    cmpq    $5, %rax
    je      .Largc5
    jmp     .Lusage

# --- argc == 3: either "--fsync <path>" or one-shot "<source> <dest>" -------
.Largc3:
    movq    16(%rsp), %rsi       # argv[1]
    movabsq $0x00636e7973662d2d, %rax  # "--fsync\0" little-endian
    cmpq    %rax, (%rsi)
    je      .Lfsync
    movq    16(%rsp), %r15       # source
    movq    24(%rsp), %r14       # dest
    movq    $MODE_ONESHOT, mode(%rip)
    jmp     .Lrun

# --- argc == 5: "--every <seconds> <source> <dest>" ------------------------
.Largc5:
    movq    16(%rsp), %rsi       # argv[1]
    movabsq $0x0079726576652d2d, %rax  # "--every\0" little-endian
    cmpq    %rax, (%rsi)
    jne     .Lusage

    movq    24(%rsp), %rsi       # argv[2] = interval seconds (ascii)
    xorq    %rax, %rax           # accumulator
    movzbq  (%rsi), %rcx
    testb   %cl, %cl
    je      .Lusage              # empty interval
.Latoi:
    movzbq  (%rsi), %rcx
    testb   %cl, %cl
    je      .Latoi_done
    subb    $48, %cl             # '0'
    cmpb    $9, %cl
    ja      .Lusage              # non-digit
    leaq    (%rax,%rax,4), %rax  # rax *= 5
    addq    %rax, %rax           # rax *= 2  -> rax *= 10
    movzbq  %cl, %rcx
    addq    %rcx, %rax
    incq    %rsi
    jmp     .Latoi
.Latoi_done:
    testq   %rax, %rax
    jz      .Lusage              # a 0s interval would busy-loop
    leaq    ts(%rip), %rdx
    movq    %rax, (%rdx)         # ts.tv_sec = interval
    movq    $0, 8(%rdx)          # ts.tv_nsec = 0
    movq    32(%rsp), %r15       # source
    movq    40(%rsp), %r14       # dest
    movq    $MODE_DAEMON, mode(%rip)
    jmp     .Lrun

# --- one copy pass: r15 = source path, r14 = dest path --------------------
.Lrun:
    cmpb    $0x2d, (%r15)        # a source of "-" reads from stdin
    jne     .Lopen_src
    cmpb    $0, 1(%r15)
    jne     .Lopen_src
    xorq    %r12, %r12
    jmp     .Lopen_dst

.Lopen_src:
    movq    $SYS_open, %rax
    movq    %r15, %rdi
    movq    $O_RDONLY, %rsi
    xorq    %rdx, %rdx
    syscall
    testq   %rax, %rax
    js      .Lerr_src
    movq    %rax, %r12

.Lopen_dst:
    movq    $SYS_open, %rax
    movq    %r14, %rdi
    movq    $O_DST, %rsi
    movq    $MODE_DST, %rdx
    syscall
    testq   %rax, %rax
    js      .Lerr_dst
    movq    %rax, %r13

.Lread:
    movq    $SYS_read, %rax
    movq    %r12, %rdi
    leaq    buf(%rip), %rsi
    movq    $BUFSIZE, %rdx
    syscall
    cmpq    $EINTR, %rax
    je      .Lread
    testq   %rax, %rax
    js      .Lerr_read
    jz      .Ldone
    movq    %rax, %rbx           # rbx = chunk size, rbp = bytes written so far
    xorq    %rbp, %rbp

.Lwrite:
    movq    $SYS_write, %rax
    movq    %r13, %rdi
    leaq    buf(%rip), %rsi
    addq    %rbp, %rsi
    movq    %rbx, %rdx
    subq    %rbp, %rdx
    syscall
    cmpq    $EINTR, %rax
    je      .Lwrite
    testq   %rax, %rax
    js      .Lerr_write
    addq    %rax, %rbp
    cmpq    %rbx, %rbp           # loop until the whole chunk lands
    jl      .Lwrite
    jmp     .Lread

.Ldone:
    movq    $SYS_fsync, %rax     # flush dest to disk before reporting success
    movq    %r13, %rdi
    syscall
    testq   %rax, %rax
    js      .Lerr_fsync
    movq    $SYS_close, %rax
    movq    %r13, %rdi
    syscall
    testq   %r12, %r12
    jz      .Lpass_done
    movq    $SYS_close, %rax
    movq    %r12, %rdi
    syscall

.Lpass_done:
    movq    mode(%rip), %rax     # one-shot exits, the daemon sleeps and loops
    testq   %rax, %rax
    jz      .Lok
.Lsleep:
    movq    $SYS_nanosleep, %rax
    leaq    ts(%rip), %rdi
    xorq    %rsi, %rsi
    syscall
    cmpq    $EINTR, %rax
    je      .Lsleep
    jmp     .Lrun

# --- --fsync <path>: flush an existing file to stable storage ------------
.Lfsync:
    movq    24(%rsp), %rdi       # argv[2] = path
    movq    $SYS_open, %rax
    movq    $O_RDONLY, %rsi
    xorq    %rdx, %rdx
    syscall
    testq   %rax, %rax
    js      .Lerr_src
    movq    %rax, %r13
    movq    $SYS_fsync, %rax
    movq    %r13, %rdi
    syscall
    testq   %rax, %rax
    js      .Lerr_fsync
    movq    $SYS_close, %rax
    movq    %r13, %rdi
    syscall

.Lok:
    movq    $SYS_exit, %rax
    xorq    %rdi, %rdi
    syscall

.Lusage:
    movq    $SYS_write, %rax
    movq    $2, %rdi
    leaq    usage(%rip), %rsi
    movq    $usage_len, %rdx
    syscall
    movq    $SYS_exit, %rax
    movq    $2, %rdi
    syscall

.Lerr_src:
    movq    $SYS_exit, %rax
    movq    $3, %rdi
    syscall

.Lerr_dst:
    movq    $SYS_exit, %rax
    movq    $4, %rdi
    syscall

.Lerr_read:
    movq    $SYS_exit, %rax
    movq    $5, %rdi
    syscall

.Lerr_write:
    movq    $SYS_exit, %rax
    movq    $6, %rdi
    syscall

.Lerr_fsync:
    movq    $SYS_exit, %rax
    movq    $7, %rdi
    syscall

    .section .note.GNU-stack,"",@progbits
