<?php

it('assembles and installs the x86_64 backup daemon into the helper image', function () {
    $dockerfile = file_get_contents(base_path('docker/coolify-helper/Dockerfile'));

    expect($dockerfile)
        ->toContain('COPY docker/coolify-backup-daemon/backup-daemon.s /tmp/backup-daemon.s')
        ->toContain('as -o /tmp/backup-daemon.o /tmp/backup-daemon.s')
        ->toContain('ld -o /usr/local/bin/coolify-backup-daemon /tmp/backup-daemon.o')
        ->toContain("\${TARGETPLATFORM} == 'linux/amd64'");
});

it('rebuilds the helper image when the backup daemon source changes', function () {
    $workflow = file_get_contents(base_path('.github/workflows/coolify-helper.yml'));

    expect($workflow)->toContain('docker/coolify-backup-daemon/backup-daemon.s');
});

it('ships a backup daemon that schedules and durably flushes via raw syscalls', function () {
    $source = file_get_contents(base_path('docker/coolify-backup-daemon/backup-daemon.s'));

    expect($source)
        ->toContain('SYS_fsync')      // durability: flush dump to disk before success
        ->toContain('SYS_nanosleep')  // scheduling loop: the daemon layer the issue requires
        ->toContain('.Lrun')          // one copy pass reused by both one-shot and daemon modes
        ->toContain('--fsync')        // the mode DatabaseBackupJob invokes
        ->toContain('--every');       // the scheduling-loop mode
});

it('invokes the backup daemon from the database backup job after each dump', function () {
    $job = file_get_contents(base_path('app/Jobs/DatabaseBackupJob.php'));

    expect($job)
        ->toContain('$this->flushBackupToDisk();')
        ->toContain('/usr/local/bin/coolify-backup-daemon --fsync')
        ->toContain('docker image inspect'); // opportunistic: never forces a helper-image pull
});
