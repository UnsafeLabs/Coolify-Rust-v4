<?php

use App\Services\Wire\CoolifyAgentClient;
use App\Services\Wire\WireProtocol;
use App\Services\Wire\WireProtocolException;

if (! function_exists('drainAgentFrames')) {
    /**
     * Drain everything the client wrote to its peer and decode it into frames.
     *
     * @return array<int, \App\Services\Wire\WireFrame>
     */
    function drainAgentFrames($peer): array
    {
        stream_set_blocking($peer, false);
        $buffer = '';
        while (($chunk = fread($peer, 65536)) !== false && $chunk !== '') {
            $buffer .= $chunk;
        }

        $frames = [];
        while (($decoded = WireProtocol::tryDecode($buffer)) !== null) {
            $frames[] = $decoded['frame'];
            $buffer = substr($buffer, $decoded['length']);
        }

        return $frames;
    }
}

it('completes the handshake and reassembles streamed output', function () {
    [$client, $agent] = stream_socket_pair(STREAM_PF_UNIX, STREAM_SOCK_STREAM, STREAM_IPPROTO_IP);

    // Queue the agent's replies up front so the synchronous client can read them.
    fwrite($agent, WireProtocol::encodeJson(WireProtocol::WELCOME_TYPE, 1, ['version' => 1, 'agent' => 'coolify-agent']));
    fwrite($agent, WireProtocol::encode(WireProtocol::STDOUT_TYPE, 1, 'hello '));
    fwrite($agent, WireProtocol::encode(WireProtocol::STDOUT_TYPE, 1, 'world'));
    fwrite($agent, WireProtocol::encode(WireProtocol::STDERR_TYPE, 1, 'a warning'));
    fwrite($agent, WireProtocol::encodeJson(WireProtocol::EXIT_TYPE, 1, ['code' => 0]));

    $result = CoolifyAgentClient::exchange($client, 'secret-token', 'echo hi', 5);

    expect($result->exitCode)->toBe(0)
        ->and($result->stdout)->toBe('hello world')
        ->and($result->stderr)->toBe('a warning');

    $sent = drainAgentFrames($agent);

    expect($sent[0]->type)->toBe(WireProtocol::HELLO_TYPE)
        ->and($sent[0]->json()['token'])->toBe('secret-token')
        ->and($sent[1]->type)->toBe(WireProtocol::EXEC_TYPE)
        ->and($sent[1]->json()['command'])->toBe('echo hi');

    fclose($client);
    fclose($agent);
});

it('replies to a PING with a PONG while waiting for output', function () {
    [$client, $agent] = stream_socket_pair(STREAM_PF_UNIX, STREAM_SOCK_STREAM, STREAM_IPPROTO_IP);

    fwrite($agent, WireProtocol::encodeJson(WireProtocol::WELCOME_TYPE, 1, ['version' => 1]));
    fwrite($agent, WireProtocol::encode(WireProtocol::PING_TYPE, 99));
    fwrite($agent, WireProtocol::encode(WireProtocol::STDOUT_TYPE, 1, 'done'));
    fwrite($agent, WireProtocol::encodeJson(WireProtocol::EXIT_TYPE, 1, ['code' => 0]));

    $result = CoolifyAgentClient::exchange($client, '', 'true', 5);

    expect($result->stdout)->toBe('done');

    $sent = drainAgentFrames($agent);
    $pongs = array_filter($sent, fn ($frame) => $frame->type === WireProtocol::PONG_TYPE);

    expect($pongs)->not->toBeEmpty();

    fclose($client);
    fclose($agent);
});

it('maps a non-zero exit code from the agent', function () {
    [$client, $agent] = stream_socket_pair(STREAM_PF_UNIX, STREAM_SOCK_STREAM, STREAM_IPPROTO_IP);

    fwrite($agent, WireProtocol::encodeJson(WireProtocol::WELCOME_TYPE, 1, ['version' => 1]));
    fwrite($agent, WireProtocol::encode(WireProtocol::STDERR_TYPE, 1, 'boom'));
    fwrite($agent, WireProtocol::encodeJson(WireProtocol::EXIT_TYPE, 1, ['code' => 137]));

    $result = CoolifyAgentClient::exchange($client, '', 'false', 5);

    expect($result->exitCode)->toBe(137)
        ->and($result->stderr)->toBe('boom');

    fclose($client);
    fclose($agent);
});

it('throws when the agent rejects the handshake', function () {
    [$client, $agent] = stream_socket_pair(STREAM_PF_UNIX, STREAM_SOCK_STREAM, STREAM_IPPROTO_IP);

    fwrite($agent, WireProtocol::encodeJson(WireProtocol::ERROR_TYPE, 1, ['code' => 401, 'message' => 'invalid token']));

    expect(fn () => CoolifyAgentClient::exchange($client, 'wrong', 'echo hi', 5))
        ->toThrow(WireProtocolException::class);

    fclose($client);
    fclose($agent);
});
