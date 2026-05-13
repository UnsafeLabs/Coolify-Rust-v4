#!/usr/bin/env python3
"""Generate canonical CWP hex fixtures used by C and Python tests."""

from __future__ import annotations

from pathlib import Path

from cwp_dump import frame_wire

ROOT = Path(__file__).resolve().parents[1]
FIXTURE_DIR = ROOT / "tests" / "hex_fixtures"
TIMESTAMP_US = 0x00062B5E8F3CA000


def lp_string(value: str) -> bytes:
    raw = value.encode()
    return len(raw).to_bytes(2, "big") + raw


def handshake_init_payload() -> bytes:
    return b"".join(
        [
            (1).to_bytes(2, "big"),
            b"clxxxxxxxxxx0001",
            b"clxxxxxxxxxx0002",
            (0xDEADBEEFCAFE0001).to_bytes(8, "big"),
            lp_string("1.0.0"),
        ]
    )


def cmd_exec_request_payload() -> bytes:
    return b"".join(
        [
            lp_string("docker ps"),
            lp_string("/srv/app"),
            (30).to_bytes(4, "big"),
            (0).to_bytes(2, "big"),
        ]
    )


def container_list_response_payload() -> bytes:
    return b"".join(
        [
            (1).to_bytes(4, "big"),
            lp_string("abc123def456"),
            lp_string("web"),
            (1).to_bytes(1, "big"),
            (0).to_bytes(4, "big", signed=True),
            (1_765_600_000_000_000).to_bytes(8, "big"),
            (1234).to_bytes(8, "big"),
            (268_435_456).to_bytes(8, "big"),
            (536_870_912).to_bytes(8, "big"),
            (1024).to_bytes(8, "big"),
            (2048).to_bytes(8, "big"),
            lp_string("nginx:alpine"),
        ]
    )


def server_stats_payload() -> bytes:
    return b"".join(
        [
            (1_765_600_000_000_001).to_bytes(8, "big"),
            (8).to_bytes(2, "big"),
            (2534).to_bytes(8, "big"),
            (16_000_000_000).to_bytes(8, "big"),
            (6_000_000_000).to_bytes(8, "big"),
            (10_000_000_000).to_bytes(8, "big"),
            (2_000_000_000).to_bytes(8, "big"),
            (100_000_000).to_bytes(8, "big"),
            (1).to_bytes(4, "big"),
            lp_string("/"),
            (512_000_000_000).to_bytes(8, "big"),
            (200_000_000_000).to_bytes(8, "big"),
            (312_000_000_000).to_bytes(8, "big"),
            (1).to_bytes(4, "big"),
            lp_string("eth0"),
            (1000).to_bytes(8, "big"),
            (2000).to_bytes(8, "big"),
            (10).to_bytes(8, "big"),
            (20).to_bytes(8, "big"),
            (0).to_bytes(8, "big"),
            (0).to_bytes(8, "big"),
        ]
    )


def error_payload() -> bytes:
    return b"".join(
        [
            (0x00000002).to_bytes(4, "big"),
            lp_string("bad magic"),
            (1).to_bytes(4, "big"),
            (7).to_bytes(4, "big"),
        ]
    )


FIXTURES = {
    "handshake_init.hex": (0x0001, 0, handshake_init_payload(), 1),
    "cmd_exec_request.hex": (0x0100, 1, cmd_exec_request_payload(), 1),
    "container_list_response.hex": (0x0301, 2, container_list_response_payload(), 1),
    "server_stats.hex": (0x0500, 0, server_stats_payload(), 2),
    "error_frame.hex": (0x0007, 1, error_payload(), 8),
}


def format_hex(data: bytes) -> str:
    rows = []
    for index in range(0, len(data), 16):
        chunk = data[index : index + 16]
        rows.append(" ".join(f"{byte:02x}" for byte in chunk))
    return "\n".join(rows) + "\n"


def main() -> int:
    FIXTURE_DIR.mkdir(parents=True, exist_ok=True)

    for name, (frame_type, stream_id, payload, sequence) in FIXTURES.items():
        wire = frame_wire(frame_type, stream_id, payload, sequence, TIMESTAMP_US)
        (FIXTURE_DIR / name).write_text(format_hex(wire))

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
