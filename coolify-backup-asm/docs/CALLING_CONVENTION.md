# Calling Convention

coolify-backup-asm uses a custom register convention (NOT System V AMD64 ABI).

## Register Allocation

| Register | Purpose | Preserved? |
|----------|---------|------------|
| rax      | Return value / syscall number | No |
| rbx      | Ring buffer base pointer | Yes |
| rcx      | Ring buffer write position | Yes |
| rdx      | Ring buffer read position  | Yes |
| rsi      | Source pointer (input)     | No |
| rdi      | Destination pointer (output) | No |
| r8       | Byte count / length        | No |
| r9       | Flags / options            | No |
| r10      | Scratch register 1         | No |
| r11      | Scratch register 2         | No |
| r12      | Pipeline stage context ptr  | Yes |
| r13      | Error code accumulator     | Yes |
| r14      | File descriptor for I/O    | Yes |
| r15      | Timestamp / counter        | Yes |
| rbp      | Frame pointer              | Yes |
| rsp      | Stack pointer (16-byte aligned) | Yes |

## Function Requirements

1. Every function must preserve rbx, r12-r15, rbp (callee-saved)
2. Return error code in r13 (0 = success, negative = errno)
3. Document register inputs/outputs in comment header block
4. Use ALIGN 16 before every function entry point

## Stack Frame

- rbp points to base of stack frame
- Allocate 32-byte shadow space at function entry
- Restore rbp and rsp on return
