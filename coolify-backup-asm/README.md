# coolify-backup-asm

Initial NASM/x86_64 foundation for issue #2, the bare-metal Coolify backup daemon.

This subtree intentionally has no libc, Rust, PHP, or OpenSSL dependency. It builds a static ELF via `nasm` + `ld`, performs direct Linux syscalls, and enforces the requested 64KB binary limit at link time.

Implemented in this PR:

- `main.asm` entry point with `--help`, `--version`, and `--self-test`
- `syscall.asm` wrappers for core Linux syscalls needed by upcoming pipeline modules
- `string.asm` primitives: `strlen`, `strcmp`, `memcpy`, `memset`, `atoi`, `itoa`
- `memory.asm` 64KB ring buffer and control block primitives
- Makefile size guard and shell test harness
- Documentation for calling convention and ring buffer layout

Build and test:

```bash
cd coolify-backup-asm
make clean test
```
