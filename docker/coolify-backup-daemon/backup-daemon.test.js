import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync, spawn } from 'node:child_process';
import { mkdtempSync, writeFileSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { setTimeout as sleep } from 'node:timers/promises';

const here = dirname(fileURLToPath(import.meta.url));
const binary = join(here, 'backup-daemon');

function hasToolchain() {
    return ['as', 'ld', 'make'].every(
        tool => spawnSync(tool, ['--version']).status === 0
    );
}

const ready = hasToolchain();
if (ready) {
    const build = spawnSync('make', ['-C', here], { encoding: 'utf8' });
    assert.equal(build.status, 0, `build failed: ${build.stderr}`);
}

const skip = ready ? false : 'as/ld/make toolchain not available';

function withTempDir(fn) {
    const dir = mkdtempSync(join(tmpdir(), 'backup-daemon-'));
    try {
        return fn(dir);
    } finally {
        rmSync(dir, { recursive: true, force: true });
    }
}

async function withTempDirAsync(fn) {
    const dir = mkdtempSync(join(tmpdir(), 'backup-daemon-'));
    try {
        return await fn(dir);
    } finally {
        rmSync(dir, { recursive: true, force: true });
    }
}

function runBackup(args, input) {
    return spawnSync(binary, args, { input });
}

test('backup-daemon copies a source file byte-for-byte to the destination', { skip }, () => {
    withTempDir(dir => {
        const source = join(dir, 'dump.sql');
        const dest = join(dir, 'dump.sql.bak');
        const payload = Buffer.from('CREATE TABLE t (id int);\n\x00\xff binary tail', 'binary');
        writeFileSync(source, payload);

        const result = runBackup([source, dest]);

        assert.equal(result.status, 0);
        assert.deepEqual(readFileSync(dest), payload);
    });
});

test('backup-daemon streams stdin to the destination when source is a dash', { skip }, () => {
    withTempDir(dir => {
        const dest = join(dir, 'stream.bak');
        const payload = Buffer.from('piped backup stream\n');

        const result = runBackup(['-', dest], payload);

        assert.equal(result.status, 0);
        assert.deepEqual(readFileSync(dest), payload);
    });
});

test('backup-daemon writes an empty destination for an empty source', { skip }, () => {
    withTempDir(dir => {
        const source = join(dir, 'empty');
        const dest = join(dir, 'empty.bak');
        writeFileSync(source, '');

        const result = runBackup([source, dest]);

        assert.equal(result.status, 0);
        assert.equal(readFileSync(dest).length, 0);
    });
});

test('backup-daemon copies a payload larger than its internal buffer without truncation', { skip }, () => {
    withTempDir(dir => {
        const source = join(dir, 'large.bin');
        const dest = join(dir, 'large.bin.bak');
        const payload = Buffer.alloc(200000);
        for (let i = 0; i < payload.length; i++) {
            payload[i] = i % 256;
        }
        writeFileSync(source, payload);

        const result = runBackup([source, dest]);

        assert.equal(result.status, 0);
        assert.equal(readFileSync(dest).length, payload.length);
        assert.deepEqual(readFileSync(dest), payload);
    });
});

test('backup-daemon exits with code 2 when not given exactly two paths', { skip }, () => {
    withTempDir(dir => {
        assert.equal(runBackup([]).status, 2);
        assert.equal(runBackup([join(dir, 'only-one')]).status, 2);
    });
});

test('backup-daemon exits with code 3 when the source cannot be opened', { skip }, () => {
    withTempDir(dir => {
        const result = runBackup([join(dir, 'missing'), join(dir, 'out.bak')]);
        assert.equal(result.status, 3);
    });
});

test('backup-daemon exits with code 4 when the destination cannot be created', { skip }, () => {
    withTempDir(dir => {
        const source = join(dir, 'dump.sql');
        writeFileSync(source, 'data');
        const result = runBackup([source, join(dir, 'no-such-dir', 'out.bak')]);
        assert.equal(result.status, 4);
    });
});

test('backup-daemon --fsync flushes an existing backup without altering it', { skip }, () => {
    withTempDir(dir => {
        const file = join(dir, 'dump.sql');
        const payload = 'already written dump\n';
        writeFileSync(file, payload);

        const result = runBackup(['--fsync', file]);

        assert.equal(result.status, 0);
        assert.equal(readFileSync(file, 'utf8'), payload);
    });
});

test('backup-daemon --fsync exits with code 3 when the path does not exist', { skip }, () => {
    withTempDir(dir => {
        const result = runBackup(['--fsync', join(dir, 'missing')]);
        assert.equal(result.status, 3);
    });
});

test('backup-daemon --every rejects a non-numeric interval', { skip }, () => {
    withTempDir(dir => {
        const result = runBackup(['--every', 'abc', join(dir, 's'), join(dir, 'd')]);
        assert.equal(result.status, 2);
    });
});

test('backup-daemon --every rejects a zero interval to avoid a busy loop', { skip }, () => {
    withTempDir(dir => {
        const result = runBackup(['--every', '0', join(dir, 's'), join(dir, 'd')]);
        assert.equal(result.status, 2);
    });
});

test('backup-daemon --every performs the first copy then stays running between intervals', { skip }, async () => {
    await withTempDirAsync(async dir => {
        const source = join(dir, 'dump.sql');
        const dest = join(dir, 'dump.sql.bak');
        const payload = Buffer.from('scheduled backup payload\n');
        writeFileSync(source, payload);

        const child = spawn(binary, ['--every', '3600', source, dest]);
        try {
            let copied = false;
            for (let i = 0; i < 100; i++) {
                try {
                    if (readFileSync(dest).equals(payload)) {
                        copied = true;
                        break;
                    }
                } catch {
                    // destination not written yet
                }
                await sleep(20);
            }

            assert.equal(copied, true, 'daemon did not produce the first scheduled backup');
            assert.equal(child.exitCode, null, 'daemon should still be running between intervals');
        } finally {
            child.kill('SIGKILL');
        }
    });
});
