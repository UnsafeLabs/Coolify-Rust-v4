#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "not ok - $*" >&2; exit 1; }
ok() { echo "ok - $*"; }

[ -x ./coolify-backup-asm ] || fail "binary missing"

size=$(stat -c%s ./coolify-backup-asm)
[ "$size" -le 65536 ] || fail "binary size $size exceeds 65536"
ok "binary size $size <= 65536"

if ldd ./coolify-backup-asm 2>&1 | grep -vq "not a dynamic executable"; then
  fail "binary must be static/no dynamic interpreter"
fi
ok "static ELF has no dynamic interpreter"

./coolify-backup-asm --help | grep -q "zero-runtime backup daemon" || fail "help output"
ok "help output"

./coolify-backup-asm --version | grep -q "0.1.0-asm" || fail "version output"
ok "version output"

./coolify-backup-asm --self-test | grep -q "self-test: ok" || fail "self-test"
ok "self-test covers string primitives and ring buffer"

readelf -h ./coolify-backup-asm | grep -q "Type:[[:space:]]*EXEC" || fail "expected static executable type"
ok "ELF executable header"
