# coolify-backup-asm

Initial x86_64 NASM, zero-libc skeleton for the Coolify bare-metal backup daemon.

This directory intentionally builds a single statically-linked ELF using only Linux syscalls. The first milestone keeps the binary small while establishing the project layout, syscall discipline, argument parsing, status JSON output, and reproducible tests requested in issue #2.

## Build

```sh
make -C coolify-backup-asm
```

The Makefile enforces the 64 KiB binary limit at link time.

## Test

```sh
make -C coolify-backup-asm test
```

The test runner verifies:

- static ELF output
- binary size <= 65536 bytes
- direct syscall-only behavior through `strace`
- `version`, `backup --dry-run`, and invalid command exit paths
- `objdump` disassembly capture for PR review

## Current CLI

```text
Usage: coolify-backup-asm <command> [options]
Commands: version, backup
Options: --dry-run, --backup-id <id>, --verbose
```

`backup --dry-run` emits JSON and exits without starting external tools. Later modules can replace the dry-run stub with the full pipeline while preserving the syscall and argument parsing boundary introduced here.
