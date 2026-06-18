# Coolify Wire Protocol (CWP) & Agent

CWP is a compact binary protocol for **control-plane → agent (server-to-server)**
communication. It replaces spawning an `ssh` process per command: the control
plane keeps a connection to the agent daemon and exchanges binary frames to run
commands and stream their output.

This directory contains the reference **C agent daemon** (`coolify-agent.c`).
The control-plane side lives in PHP under `app/Services/Wire/`
(`WireProtocol`, the codec; `CoolifyAgentClient`, the transport).

## Frame format

Every frame is a fixed **24-byte header** followed by an opcode-specific payload.
All multi-byte integers are **big-endian** (network byte order).

| Offset | Size | Field       | Description                                   |
| ------ | ---- | ----------- | --------------------------------------------- |
| 0      | 4    | `MAGIC`     | ASCII `CWP1`                                  |
| 4      | 1    | `VERSION`   | Protocol major version (currently `1`)        |
| 5      | 1    | `TYPE`      | Opcode (see below)                            |
| 6      | 2    | `FLAGS`     | Reserved bit-flags                            |
| 8      | 8    | `STREAM_ID` | Correlates request / response / stream frames |
| 16     | 4    | `LENGTH`    | Payload length in bytes                       |
| 20     | 4    | `CRC32`     | CRC32 (`crc32b`/zlib) of the payload          |
| 24     | N    | `PAYLOAD`   | `N = LENGTH` bytes                            |

Payloads of structured frames (`HELLO`, `WELCOME`, `EXEC`, `EXIT`, `ERROR`) are
UTF-8 JSON objects. Stream frames (`STDOUT`, `STDERR`) carry **raw bytes** so
binary command output is forwarded without base64 inflation. A single payload is
capped at 16 MiB; larger output is delivered across multiple stream frames.

## Opcodes

| Type   | Name      | Direction       | Payload                              |
| ------ | --------- | --------------- | ------------------------------------ |
| `0x01` | `HELLO`   | control → agent | `{"version","token","features"}`     |
| `0x02` | `WELCOME` | agent → control | `{"version","agent","features"}`     |
| `0x10` | `EXEC`    | control → agent | `{"command","timeout"}`              |
| `0x11` | `STDOUT`  | agent → control | raw bytes                            |
| `0x12` | `STDERR`  | agent → control | raw bytes                            |
| `0x13` | `EXIT`    | agent → control | `{"code"}`                           |
| `0x20` | `PING`    | either          | empty                                |
| `0x21` | `PONG`    | either          | empty                                |
| `0x7F` | `ERROR`   | either          | `{"code","message"}`                 |

## Exchange

1. Control plane connects and sends `HELLO` with its shared `token`.
2. Agent validates the token and replies `WELCOME` (or `ERROR` and closes).
3. Control plane sends `EXEC` with the command.
4. Agent streams `STDOUT` / `STDERR` frames, then a final `EXIT` with the code.
5. `PING` / `PONG` may be sent at any time to keep the connection alive.

## Build & run

```bash
make                                    # produces ./coolify-agent (needs zlib)
COOLIFY_AGENT_TOKEN=secret ./coolify-agent --port 9000
```

## Enabling the transport in Coolify

The transport is **opt-in**; the SSH transport stays the default. Configure via
`config/constants.php` (`agent.*`) / environment:

```dotenv
COOLIFY_AGENT_ENABLED=true
COOLIFY_AGENT_PORT=9000
COOLIFY_AGENT_TOKEN=secret
```

and set `use_agent` (and optionally `agent_token`) on the server's settings.
When enabled, `instant_remote_process()` and
`instant_remote_process_with_timeout()` route commands over CWP instead of SSH.
