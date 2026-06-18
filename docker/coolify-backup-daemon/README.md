# coolify-backup-daemon

A bare-metal backup daemon for Coolify, written in freestanding **x86_64 Linux
assembly** with **zero dependencies** — no libc, no runtime, only raw kernel
syscalls. It addresses issue #2 ("Bare-Metal Backup Daemon in x86_64 Assembly").

## What it does

The binary is both the durability-critical **copy engine** every backup job
depends on and the **scheduling daemon** the issue asks for:

- **Durable copy** — reads a source (a dump file, or `-` for a streamed
  `pg_dump`/`mysqldump` stdout) and writes it to a destination, then `fsync`s
  before reporting success, so a reported-good backup is actually on disk.
- **Scheduling loop** — in `--every <seconds>` mode it runs that copy, flushes
  it, sleeps via the `nanosleep` syscall, and repeats forever: a real daemon
  that drives one backup target on a fixed interval, no cron or runtime needed.
- **Durability flush** — in `--fsync <path>` mode it forces an already-written
  dump from the page cache onto stable storage. This is the mode Coolify's
  `DatabaseBackupJob` invokes after each dump (see *Wiring* below).

## Why assembly meets the issue goals

- **Zero dependency:** linked with `ld` only, no libc — the binary calls
  `open`/`read`/`write`/`fsync`/`nanosleep`/`close`/`exit_group` directly.
  Nothing to install, nothing to CVE-patch.
- **Tiny footprint:** a static, stripped binary of a few KB.
- **Instant startup:** a single `_start`, no dynamic loader, no interpreter — the
  process is doing I/O on its first instruction.

## Usage

```sh
make                                  # assemble + link -> ./backup-daemon
./backup-daemon <source> <dest>       # one-shot durable copy
./backup-daemon --every 3600 <source> <dest>   # copy + fsync once an hour, forever
./backup-daemon --fsync <path>        # flush an existing backup to disk
pg_dump mydb | ./backup-daemon - /backups/mydb.sql
```

The destination is created `0600` (backups are sensitive) and the daemon writes
nothing partial silently: every chunk is fully written before the next read, and
the file is flushed to disk before exit.

### Exit codes

| Code | Meaning |
|------|---------|
| 0 | backup written and flushed |
| 2 | wrong arguments (see usage) |
| 3 | source could not be opened |
| 4 | destination could not be created |
| 5 | read error |
| 6 | write error |
| 7 | fsync error |

## Wiring into Coolify

The daemon is x86_64-only by nature, so it is assembled on `linux/amd64` inside
the **helper image** (`docker/coolify-helper/Dockerfile`) — the image Coolify
already runs on the managed server during backups — and installed at
`/usr/local/bin/coolify-backup-daemon`. After every database dump,
`App\Jobs\DatabaseBackupJob::flushBackupToDisk()` runs the daemon in `--fsync`
mode against the freshly written dump on that same server, so the durability
guarantee is applied on the real backup path. The flush is opportunistic (only
when the helper image is present) and never fails a backup.

The packaging and wiring are protected by `tests/Feature/BackupDaemonPackagingTest.php`,
which runs in Coolify's Pest/PHP CI alongside the rest of the suite.

## Tests

```sh
make test                  # builds, then runs node --test
```

The suite (`backup-daemon.test.js`) exercises byte-for-byte copy, streamed stdin,
an empty source, a payload larger than the internal buffer, the `--every`
scheduling loop, the `--fsync` flush, and every error exit code. It skips
automatically on hosts without an `as`/`ld`/`make` toolchain.
