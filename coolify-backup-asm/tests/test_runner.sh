#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

bin=./coolify-backup-asm
[ -x "$bin" ]

size=$(stat -c%s "$bin")
echo "binary size: $size bytes"
[ "$size" -le 65536 ]

file "$bin" | grep -q 'statically linked'

out=$($bin version)
[[ "$out" == *"zero-libc"* ]]

json=$($bin backup --dry-run)
[[ "$json" == '{"status":"dry-run","pipeline":"db_dump","libc":false}' ]]

set +e
$bin nope >/tmp/coolify-backup-asm-nope.out 2>/tmp/coolify-backup-asm-nope.err
code=$?
set -e
[ "$code" -eq 3 ]
grep -q 'invalid arguments' /tmp/coolify-backup-asm-nope.err

strace -f -e trace=write,exit_group "$bin" version >/tmp/coolify-backup-asm-strace.out 2>/tmp/coolify-backup-asm-strace.err
grep -q 'write(1,' /tmp/coolify-backup-asm-strace.err
grep -q 'exit_group(0)' /tmp/coolify-backup-asm-strace.err

objdump_file=${TMPDIR:-/tmp}/coolify-backup-asm-objdump-main.txt
objdump -drwC "$bin" > "$objdump_file"
[ -s "$objdump_file" ]
echo "objdump captured: $objdump_file"

echo "all coolify-backup-asm tests passed"
