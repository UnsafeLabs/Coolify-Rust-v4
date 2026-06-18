<?php

use App\Services\Wire\WireProtocol;
use App\Services\Wire\WireProtocolException;

it('encodes a header with the documented byte layout', function () {
    $frame = WireProtocol::encode(WireProtocol::EXEC_TYPE, 0x0102030405060708, 'hello', 0);

    expect(substr($frame, 0, 4))->toBe('CWP1');

    $header = unpack('Cversion/Ctype/nflags/Jstream/Nlength/Ncrc', substr($frame, 4, WireProtocol::HEADER_SIZE - 4));

    expect($header['version'])->toBe(WireProtocol::VERSION)
        ->and($header['type'])->toBe(WireProtocol::EXEC_TYPE)
        ->and($header['flags'])->toBe(0)
        ->and($header['stream'])->toBe(0x0102030405060708)
        ->and($header['length'])->toBe(5)
        ->and($header['crc'])->toBe(crc32('hello'))
        ->and(substr($frame, WireProtocol::HEADER_SIZE))->toBe('hello');
});

it('round-trips a structured frame through encode and decode', function () {
    $frame = WireProtocol::encode(WireProtocol::STDOUT_TYPE, 7, 'output', 3);

    $decoded = WireProtocol::tryDecode($frame);

    expect($decoded['length'])->toBe(strlen($frame))
        ->and($decoded['frame']->type)->toBe(WireProtocol::STDOUT_TYPE)
        ->and($decoded['frame']->streamId)->toBe(7)
        ->and($decoded['frame']->flags)->toBe(3)
        ->and($decoded['frame']->payload)->toBe('output');
});

it('round-trips an empty payload', function () {
    $frame = WireProtocol::encode(WireProtocol::PING_TYPE, 42);

    $decoded = WireProtocol::tryDecode($frame);

    expect($decoded['frame']->type)->toBe(WireProtocol::PING_TYPE)
        ->and($decoded['frame']->payload)->toBe('')
        ->and($decoded['frame']->streamId)->toBe(42);
});

it('preserves raw binary stream payloads byte for byte', function () {
    $binary = random_bytes(512)."\x00\xff\x10\n";
    $frame = WireProtocol::encode(WireProtocol::STDERR_TYPE, 1, $binary);

    $decoded = WireProtocol::tryDecode($frame);

    expect($decoded['frame']->payload)->toBe($binary);
});

it('encodes and decodes JSON payloads', function () {
    $frame = WireProtocol::encodeJson(WireProtocol::EXIT_TYPE, 9, ['code' => 137]);

    $decoded = WireProtocol::tryDecode($frame);

    expect($decoded['frame']->json())->toBe(['code' => 137]);
});

it('preserves a 64-bit stream id larger than 32 bits', function () {
    $streamId = 0x1_0000_0001;
    $frame = WireProtocol::encode(WireProtocol::EXEC_TYPE, $streamId);

    $decoded = WireProtocol::tryDecode($frame);

    expect($decoded['frame']->streamId)->toBe($streamId);
});

it('returns null when the buffer is shorter than a header', function () {
    $frame = WireProtocol::encode(WireProtocol::EXEC_TYPE, 1, 'data');

    expect(WireProtocol::tryDecode(substr($frame, 0, WireProtocol::HEADER_SIZE - 1)))->toBeNull();
});

it('returns null when the payload has not fully arrived', function () {
    $frame = WireProtocol::encode(WireProtocol::EXEC_TYPE, 1, 'partial-payload');

    expect(WireProtocol::tryDecode(substr($frame, 0, WireProtocol::HEADER_SIZE + 4)))->toBeNull();
});

it('consumes exactly one frame from a buffer holding two', function () {
    $first = WireProtocol::encode(WireProtocol::STDOUT_TYPE, 1, 'first');
    $second = WireProtocol::encode(WireProtocol::STDERR_TYPE, 1, 'second');

    $decoded = WireProtocol::tryDecode($first.$second);

    expect($decoded['length'])->toBe(strlen($first))
        ->and($decoded['frame']->payload)->toBe('first');

    $rest = substr($first.$second, $decoded['length']);
    $next = WireProtocol::tryDecode($rest);

    expect($next['frame']->payload)->toBe('second');
});

it('throws when the magic prefix is wrong', function () {
    $frame = 'XXXX'.substr(WireProtocol::encode(WireProtocol::EXEC_TYPE, 1, 'x'), 4);

    expect(fn () => WireProtocol::tryDecode($frame))->toThrow(WireProtocolException::class);
});

it('throws on an unsupported protocol version', function () {
    $frame = WireProtocol::encode(WireProtocol::EXEC_TYPE, 1, 'x');
    $frame[4] = chr(2);

    expect(fn () => WireProtocol::tryDecode($frame))->toThrow(WireProtocolException::class);
});

it('throws when the payload CRC does not match', function () {
    $frame = WireProtocol::encode(WireProtocol::STDOUT_TYPE, 1, 'corruptme');
    $frame[WireProtocol::HEADER_SIZE] = chr(ord($frame[WireProtocol::HEADER_SIZE]) ^ 0xFF);

    expect(fn () => WireProtocol::tryDecode($frame))->toThrow(WireProtocolException::class);
});

it('throws when a declared payload length exceeds the limit', function () {
    $header = 'CWP1'
        .pack('C', WireProtocol::VERSION)
        .pack('C', WireProtocol::EXEC_TYPE)
        .pack('n', 0)
        .pack('J', 1)
        .pack('N', WireProtocol::MAX_PAYLOAD + 1)
        .pack('N', 0);

    expect(fn () => WireProtocol::tryDecode($header))->toThrow(WireProtocolException::class);
});

it('rejects an out-of-range frame type', function () {
    expect(fn () => WireProtocol::encode(0x100, 1, ''))->toThrow(WireProtocolException::class);
});

it('rejects a negative stream id', function () {
    expect(fn () => WireProtocol::encode(WireProtocol::EXEC_TYPE, -1, ''))->toThrow(WireProtocolException::class);
});
