<?php

namespace App\Services\Wire;

/**
 * Outcome of running a single command on an agent over the Coolify Wire
 * Protocol: the captured stdout/stderr streams and the remote exit code.
 */
final class AgentResult
{
    public function __construct(
        public readonly int $exitCode,
        public readonly string $stdout,
        public readonly string $stderr,
    ) {}
}
