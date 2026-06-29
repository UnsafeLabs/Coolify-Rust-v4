import test from 'node:test';
import assert from 'node:assert/strict';
import {
    extractSshArgs,
    extractTargetHost,
    isAuthorizedTargetHost,
    normalizeHostForAuthorization,
} from './terminal-utils.js';

test('extractTargetHost normalizes quoted IPv4 hosts from generated ssh commands', () => {
    const sshArgs = extractSshArgs(
        "timeout 3600 ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ServerAliveInterval=20 -o ConnectTimeout=10 'root'@'10.0.0.5' 'bash -se' << \\\\$abc\necho hi\nabc"
    );

    assert.equal(extractTargetHost(sshArgs), '10.0.0.5');
});

test('extractSshArgs strips shell quotes from port and user host arguments before spawning ssh', () => {
    const sshArgs = extractSshArgs(
        "timeout 3600 ssh -p '22' -o StrictHostKeyChecking=no 'root'@'10.0.0.5' 'bash -se' << \\\\$abc\necho hi\nabc"
    );

    assert.deepEqual(sshArgs.slice(0, 5), ['-p', '22', '-o', 'StrictHostKeyChecking=no', 'root@10.0.0.5']);
});

test('extractSshArgs preserves proxy command as a single normalized ssh option value', () => {
    const sshArgs = extractSshArgs(
        "timeout 3600 ssh -o ProxyCommand='cloudflared access ssh --hostname %h' -o StrictHostKeyChecking=no 'root'@'example.com' 'bash -se' << \\\\$abc\necho hi\nabc"
    );

    assert.equal(sshArgs[1], 'ProxyCommand=cloudflared access ssh --hostname %h');
    assert.equal(sshArgs[4], 'root@example.com');
});

test('isAuthorizedTargetHost matches normalized hosts against plain allowlist values', () => {
    assert.equal(isAuthorizedTargetHost("'10.0.0.5'", ['10.0.0.5']), true);
    assert.equal(isAuthorizedTargetHost('"host.docker.internal"', ['host.docker.internal']), true);
});

test('normalizeHostForAuthorization unwraps bracketed IPv6 hosts', () => {
    assert.equal(normalizeHostForAuthorization("'[2001:db8::10]'"), '2001:db8::10');
    assert.equal(isAuthorizedTargetHost("'[2001:db8::10]'", ['2001:db8::10']), true);
});

test('isAuthorizedTargetHost rejects hosts that are not in the allowlist', () => {
    assert.equal(isAuthorizedTargetHost("'10.0.0.9'", ['10.0.0.5']), false);
});

test('extractTargetHost ignores an authorized host smuggled into a ProxyJump option value', () => {
    const sshArgs = extractSshArgs(
        "timeout 3600 ssh -o ProxyJump='root@10.0.0.5' -o StrictHostKeyChecking=no 'root'@'192.168.0.99' 'bash -se' << \\\\$abc\necho hi\nabc"
    );

    // The real connection target is the positional host, not the option value.
    assert.equal(extractTargetHost(sshArgs), '192.168.0.99');
    // Authorizing the smuggled ProxyJump host would bypass the allowlist.
    assert.equal(isAuthorizedTargetHost(extractTargetHost(sshArgs), ['10.0.0.5']), false);
});

test('extractTargetHost ignores ProxyJump passed via the -J value flag', () => {
    const sshArgs = extractSshArgs(
        "timeout 3600 ssh -J 'root@10.0.0.5' -o StrictHostKeyChecking=no 'root'@'192.168.0.99' 'bash -se' << \\\\$abc\necho hi\nabc"
    );

    assert.equal(extractTargetHost(sshArgs), '192.168.0.99');
});

test('extractTargetHost still resolves the destination after a port and identity file', () => {
    const sshArgs = extractSshArgs(
        "timeout 3600 ssh -p '22' -i storage/app/ssh/keys/id@host -o StrictHostKeyChecking=no 'root'@'10.0.0.5' 'bash -se' << \\\\$abc\necho hi\nabc"
    );

    assert.equal(extractTargetHost(sshArgs), '10.0.0.5');
});

test('extractTargetHost returns null when no positional host is present', () => {
    assert.equal(extractTargetHost(['-o', 'StrictHostKeyChecking=no']), null);
    assert.equal(extractTargetHost([]), null);
});

test('extractTargetHost throws a TypeError on non-array input', () => {
    assert.throws(() => extractTargetHost('root@10.0.0.5'), TypeError);
});
