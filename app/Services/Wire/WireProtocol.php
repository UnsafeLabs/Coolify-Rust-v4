<?php

namespace App\Services\Wire;

/**
 * Coolify Wire Protocol (CWP) v1 — byte-level codec.
 *
 * CWP is a compact, length-prefixed binary framing used for control-plane to
 * agent (server) communication. It is the transport that replaces shelling out
 * to `ssh` for executing commands on a managed server: the control plane opens
 * a single connection to the agent daemon and exchanges CWP frames instead of
 * spawning an SSH process per command.
 *
 * Every frame is a fixed 24-byte header followed by an opcode-specific payload.
 * All multi-byte integers are big-endian (network byte order):
 *
 *   Offset  Size  Field      Description
 *   ------  ----  ---------  ------------------------------------------------
 *   0       4     MAGIC      ASCII "CWP1"
 *   4       1     VERSION    Protocol major version (currently 1)
 *   5       1     TYPE       Opcode (see *_TYPE constants below)
 *   6       2     FLAGS      Reserved bit-flags (uint16)
 *   8       8     STREAM_ID  Correlates request/response/stream (uint64)
 *   16      4     LENGTH     Payload length in bytes (uint32)
 *   20      4     CRC32      CRC32 (crc32b) of the payload (uint32)
 *   24      N     PAYLOAD    N = LENGTH bytes
 *
 * The codec is pure and side-effect free: it does no I/O and keeps no state.
 * Callers feed it bytes from a socket and hand the encoded bytes back to one.
 */
class WireProtocol
{
    /** Magic prefix identifying a CWP v1 frame. */
    public const MAGIC = 'CWP1';

    /** Protocol major version implemented by this codec. */
    public const VERSION = 1;

    /** Fixed header size in bytes. */
    public const HEADER_SIZE = 24;

    /**
     * Hard upper bound on a single payload (16 MiB). Guards against corrupt or
     * hostile LENGTH fields forcing an unbounded allocation. Stream chunks are
     * expected to be far smaller; large outputs arrive as many frames.
     */
    public const MAX_PAYLOAD = 16 * 1024 * 1024;

    // --- Opcodes ---------------------------------------------------------

    /** Control plane -> agent: handshake offer. JSON {version, token, features}. */
    public const HELLO_TYPE = 0x01;

    /** Agent -> control plane: handshake accept. JSON {version, agent, os, features}. */
    public const WELCOME_TYPE = 0x02;

    /** Control plane -> agent: run a command. JSON {command, timeout}. */
    public const EXEC_TYPE = 0x10;

    /** Agent -> control plane: a chunk of stdout. Raw bytes. */
    public const STDOUT_TYPE = 0x11;

    /** Agent -> control plane: a chunk of stderr. Raw bytes. */
    public const STDERR_TYPE = 0x12;

    /** Agent -> control plane: command finished. JSON {code}. */
    public const EXIT_TYPE = 0x13;

    /** Either direction: keepalive probe. Empty payload. */
    public const PING_TYPE = 0x20;

    /** Either direction: keepalive response. Empty payload. */
    public const PONG_TYPE = 0x21;

    /** Either direction: protocol or execution error. JSON {code, message}. */
    public const ERROR_TYPE = 0x7F;

    /**
     * Encode a frame to its on-the-wire byte string.
     *
     * @throws WireProtocolException on out-of-range header fields or oversized payload
     */
    public static function encode(int $type, int $streamId, string $payload = '', int $flags = 0): string
    {
        if ($type < 0 || $type > 0xFF) {
            throw new WireProtocolException("Frame type out of range: {$type}.");
        }

        if ($flags < 0 || $flags > 0xFFFF) {
            throw new WireProtocolException("Frame flags out of range: {$flags}.");
        }

        if ($streamId < 0) {
            throw new WireProtocolException("Stream id must not be negative: {$streamId}.");
        }

        $length = strlen($payload);

        if ($length > self::MAX_PAYLOAD) {
            throw new WireProtocolException("Payload of {$length} bytes exceeds the ".self::MAX_PAYLOAD.' byte limit.');
        }

        $header = self::MAGIC
            .pack('C', self::VERSION)
            .pack('C', $type)
            .pack('n', $flags)
            .pack('J', $streamId)
            .pack('N', $length)
            .pack('N', self::checksum($payload));

        return $header.$payload;
    }

    /**
     * Encode a frame whose payload is a JSON-encoded object.
     *
     * @param  array<string, mixed>  $payload
     */
    public static function encodeJson(int $type, int $streamId, array $payload = [], int $flags = 0): string
    {
        return self::encode($type, $streamId, json_encode($payload, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE), $flags);
    }

    /**
     * Try to decode a single frame from the head of a byte buffer.
     *
     * Returns null when the buffer does not yet contain a complete frame (the
     * caller should read more bytes and retry). Returns an array shaped as
     * ['frame' => WireFrame, 'length' => int] on success, where 'length' is the
     * number of bytes the frame consumed — slice them off before decoding next.
     *
     * @return array{frame: WireFrame, length: int}|null
     *
     * @throws WireProtocolException on a corrupt frame (bad magic, version, size or CRC)
     */
    public static function tryDecode(string $buffer): ?array
    {
        if (strlen($buffer) < self::HEADER_SIZE) {
            return null;
        }

        if (substr($buffer, 0, 4) !== self::MAGIC) {
            throw new WireProtocolException('Invalid frame magic; not a CWP frame.');
        }

        $header = unpack('Cversion/Ctype/nflags/Jstream/Nlength/Ncrc', substr($buffer, 4, self::HEADER_SIZE - 4));

        if ($header['version'] !== self::VERSION) {
            throw new WireProtocolException("Unsupported CWP version: {$header['version']}.");
        }

        $length = $header['length'];

        if ($length > self::MAX_PAYLOAD) {
            throw new WireProtocolException("Declared payload of {$length} bytes exceeds the ".self::MAX_PAYLOAD.' byte limit.');
        }

        $total = self::HEADER_SIZE + $length;

        if (strlen($buffer) < $total) {
            return null;
        }

        $payload = substr($buffer, self::HEADER_SIZE, $length);

        if (self::checksum($payload) !== $header['crc']) {
            throw new WireProtocolException('Frame CRC32 mismatch; payload is corrupt.');
        }

        return [
            'frame' => new WireFrame($header['type'], $header['stream'], $payload, $header['flags']),
            'length' => $total,
        ];
    }

    /**
     * CRC32 (crc32b) of the payload as an unsigned 32-bit integer.
     *
     * Masked to 32 bits so the value matches zlib's crc32() on the agent side
     * regardless of PHP's integer width.
     */
    private static function checksum(string $payload): int
    {
        return crc32($payload) & 0xFFFFFFFF;
    }
}
