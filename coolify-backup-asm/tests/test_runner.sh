#!/bin/bash
# coolify-backup-asm test runner
set -euo pipefail

BINARY="../coolify-backup-asm"
PASS=0
FAIL=0

green() { echo -e "\033[32m$1\033[0m"; }
red()   { echo -e "\033[31m$1\033[0m"; }

# Test 1: version output
echo -n "Test 1: version command... "
if $BINARY version 2>&1 | grep -q "coolify-backup-asm"; then
    green "PASS"; PASS=$((PASS+1))
else
    red "FAIL"; FAIL=$((FAIL+1))
fi

# Test 2: unknown command
echo -n "Test 2: unknown command... "
if $BINARY unknown 2>&1 | grep -q -i "unknown"; then
    green "PASS"; PASS=$((PASS+1))
else
    red "FAIL"; FAIL=$((FAIL+1))
fi

# Test 3: no args prints usage
echo -n "Test 3: no args prints usage... "
if $BINARY 2>&1 | grep -q -i "usage"; then
    green "PASS"; PASS=$((PASS+1))
else
    red "FAIL"; FAIL=$((FAIL+1))
fi

# Test 4: binary size < 64KB
echo -n "Test 4: binary size < 64KB... "
SIZE=$(stat -c%s "$BINARY" 2>/dev/null || echo 0)
if [ "$SIZE" -le 65536 ] && [ "$SIZE" -gt 0 ]; then
    green "PASS ($SIZE bytes)"; PASS=$((PASS+1))
else
    red "FAIL ($SIZE bytes)"; FAIL=$((FAIL+1))
fi

# Summary
echo "---"
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
