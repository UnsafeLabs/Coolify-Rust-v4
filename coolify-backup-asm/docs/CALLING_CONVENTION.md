# coolify-backup-asm calling convention

Internal routines use the issue-specified register contract rather than libc or the System V function ABI where practical:

- `rax`: return value or syscall number
- `rbx`: ring buffer base pointer, preserved
- `rcx`: ring write position
- `rdx`: ring read position
- `rsi`: source pointer
- `rdi`: destination pointer / first argument
- `r8`: byte count / length
- `r9`-`r11`: scratch/options
- `r12`: stage context, preserved
- `r13`: error accumulator (`0` success, negative errno)
- `r14`: current file descriptor, preserved
- `r15`: timestamp/counter, preserved

All exported routines are 16-byte aligned and document inputs/outputs in comments. Linux syscalls are made directly with the kernel syscall ABI.
