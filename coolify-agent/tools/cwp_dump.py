#!/usr/bin/env python3
"""Decode Coolify Wire Protocol frames from hex or binary input."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
from pathlib import Path
import sys

CWP_MAGIC = 0xC0
CWP_VERSION = 0x01
CWP_HEADER_LEN = 28
CWP_PAYLOAD_CRC_LEN = 4
CWP_MAX_PAYLOAD_LEN = 16_777_215
CWP_CRC32C_POLY_REFLECTED = 0x82F63B78

FRAME_TYPES = {
    0x0001: "HANDSHAKE_INIT",
    0x0002: "HANDSHAKE_RESPONSE",
    0x0003: "HANDSHAKE_COMPLETE",
    0x0004: "PING",
    0x0005: "PONG",
    0x0006: "ACK",
    0x0007: "ERROR",
    0x0008: "STREAM_OPEN",
    0x0009: "STREAM_CLOSE",
    0x000A: "STREAM_RESET",
    0x0100: "CMD_EXEC_REQUEST",
    0x0101: "CMD_EXEC_STDOUT",
    0x0102: "CMD_EXEC_STDERR",
    0x0103: "CMD_EXEC_EXIT",
    0x0301: "CONTAINER_LIST_RESPONSE",
    0x030A: "CONTAINER_EVENT",
    0x0500: "SERVER_STATS",
}


@dataclass(frozen=True)
class Frame:
    frame_type: int
    stream_id: int
    payload_length: int
    sequence_number: int
    timestamp_us: int
    payload: bytes

    @property
    def frame_name(self) -> str:
        return FRAME_TYPES.get(self.frame_type, f"UNKNOWN_0x{self.frame_type:04X}")


def crc32c(data: bytes, crc: int = 0) -> int:
    crc ^= 0xFFFFFFFF
    for byte in data:
        crc ^= byte
        for _ in range(8):
            mask = -(crc & 1) & 0xFFFFFFFF
            crc = ((crc >> 1) ^ (CWP_CRC32C_POLY_REFLECTED & mask)) & 0xFFFFFFFF
    return crc ^ 0xFFFFFFFF


def frame_wire(
    frame_type: int,
    stream_id: int,
    payload: bytes,
    sequence_number: int,
    timestamp_us: int,
) -> bytes:
    if len(payload) > CWP_MAX_PAYLOAD_LEN:
        raise ValueError("payload exceeds CWP maximum length")

    header = bytearray(CWP_HEADER_LEN)
    header[0] = CWP_MAGIC
    header[1] = CWP_VERSION
    header[2:4] = frame_type.to_bytes(2, "big")
    header[4:8] = stream_id.to_bytes(4, "big")
    header[8:12] = len(payload).to_bytes(4, "big")
    header[12:16] = sequence_number.to_bytes(4, "big")
    header[16:24] = timestamp_us.to_bytes(8, "big")
    header[24:28] = crc32c(bytes(header[:24])).to_bytes(4, "big")

    if payload:
        return bytes(header) + payload + crc32c(payload).to_bytes(4, "big")

    return bytes(header)


def parse_frame(data: bytes) -> Frame:
    if len(data) < CWP_HEADER_LEN:
        raise ValueError("input shorter than CWP header")
    if data[0] != CWP_MAGIC:
        raise ValueError(f"bad magic 0x{data[0]:02X}")
    if data[1] != CWP_VERSION:
        raise ValueError(f"unsupported version 0x{data[1]:02X}")

    payload_length = int.from_bytes(data[8:12], "big")
    if payload_length > CWP_MAX_PAYLOAD_LEN:
        raise ValueError("payload exceeds CWP maximum length")

    expected_header_crc = int.from_bytes(data[24:28], "big")
    actual_header_crc = crc32c(data[:24])
    if expected_header_crc != actual_header_crc:
        raise ValueError(
            f"header crc mismatch expected=0x{expected_header_crc:08X} actual=0x{actual_header_crc:08X}"
        )

    total_len = CWP_HEADER_LEN + payload_length + (CWP_PAYLOAD_CRC_LEN if payload_length else 0)
    if len(data) < total_len:
        raise ValueError("input shorter than declared frame length")

    payload = data[CWP_HEADER_LEN : CWP_HEADER_LEN + payload_length]
    if payload:
        expected_payload_crc = int.from_bytes(data[CWP_HEADER_LEN + payload_length : total_len], "big")
        actual_payload_crc = crc32c(payload)
        if expected_payload_crc != actual_payload_crc:
            raise ValueError(
                f"payload crc mismatch expected=0x{expected_payload_crc:08X} actual=0x{actual_payload_crc:08X}"
            )

    return Frame(
        frame_type=int.from_bytes(data[2:4], "big"),
        stream_id=int.from_bytes(data[4:8], "big"),
        payload_length=payload_length,
        sequence_number=int.from_bytes(data[12:16], "big"),
        timestamp_us=int.from_bytes(data[16:24], "big"),
        payload=payload,
    )


def read_input(path: str, input_format: str) -> bytes:
    raw = sys.stdin.buffer.read() if path == "-" else Path(path).read_bytes()
    if input_format == "bin":
        return raw

    text = raw.decode()
    hex_tokens = []
    for line in text.splitlines():
        line = line.split("#", 1)[0]
        hex_tokens.extend(part for part in line.split() if part)
    return bytes.fromhex("".join(hex_tokens))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("path", help="Frame file path or - for stdin")
    parser.add_argument("--format", choices=["hex", "bin"], default="hex")
    args = parser.parse_args()

    frame = parse_frame(read_input(args.path, args.format))
    print(f"type=0x{frame.frame_type:04X} {frame.frame_name}")
    print(f"stream_id={frame.stream_id}")
    print(f"payload_length={frame.payload_length}")
    print(f"sequence_number={frame.sequence_number}")
    print(f"timestamp_us={frame.timestamp_us}")
    if frame.payload:
        print(f"payload_hex={frame.payload.hex()}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
