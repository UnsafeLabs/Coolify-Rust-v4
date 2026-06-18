<?php

namespace App\Services\Wire;

/**
 * A single decoded Coolify Wire Protocol (CWP) frame.
 *
 * Frames are immutable value objects. Structured frames (HELLO, WELCOME, EXEC,
 * EXIT, ERROR) carry a UTF-8 JSON payload; stream frames (STDOUT, STDERR) carry
 * raw bytes so binary output is forwarded without base64 inflation.
 */
final class WireFrame
{
    public function __construct(
        public readonly int $type,
        public readonly int $streamId,
        public readonly string $payload = '',
        public readonly int $flags = 0,
    ) {}

    public function isType(int $type): bool
    {
        return $this->type === $type;
    }

    /**
     * Decode the payload as JSON.
     *
     * @return array<string, mixed>
     *
     * @throws WireProtocolException when the payload is not a valid JSON object
     */
    public function json(): array
    {
        $decoded = json_decode($this->payload, true);

        if (! is_array($decoded)) {
            throw new WireProtocolException('Frame payload is not a JSON object.');
        }

        return $decoded;
    }
}
