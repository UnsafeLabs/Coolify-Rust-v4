#!/usr/bin/env python3
"""Generate binary libFuzzer corpus entries from canonical CWP fixtures."""

from __future__ import annotations

import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FIXTURE_DIR = ROOT / "tests" / "hex_fixtures"
CORPUS_DIR = ROOT / "tests" / "fuzz" / "corpus"


def read_hex_fixture(path: Path) -> bytes:
    tokens = []
    for line in path.read_text().splitlines():
        tokens.extend(part for part in line.split() if len(part) == 2)
    return bytes(int(token, 16) for token in tokens)


def write_case(name: str, data: bytes) -> None:
    (CORPUS_DIR / name).write_bytes(data)


def with_bad_header_crc(data: bytes) -> bytes:
    mutated = bytearray(data)
    if len(mutated) > 24:
        mutated[24] ^= 0x01
    return bytes(mutated)


def with_bad_payload_crc(data: bytes) -> bytes:
    mutated = bytearray(data)
    if len(mutated) > 32:
        mutated[-1] ^= 0x01
    return bytes(mutated)


def with_bad_magic(data: bytes) -> bytes:
    mutated = bytearray(data)
    if mutated:
        mutated[0] = 0x00
    return bytes(mutated)


def with_oversized_payload_len(data: bytes) -> bytes:
    mutated = bytearray(data)
    if len(mutated) >= 12:
        mutated[8:12] = (0x01000000).to_bytes(4, "big")
    return bytes(mutated)


def main() -> int:
    if CORPUS_DIR.exists():
        shutil.rmtree(CORPUS_DIR)
    CORPUS_DIR.mkdir(parents=True, exist_ok=True)

    for fixture_path in sorted(FIXTURE_DIR.glob("*.hex")):
        stem = fixture_path.stem
        data = read_hex_fixture(fixture_path)
        write_case(f"{stem}.bin", data)
        write_case(f"{stem}.truncated.bin", data[: max(0, len(data) // 2)])
        write_case(f"{stem}.bad-magic.bin", with_bad_magic(data))
        write_case(f"{stem}.bad-header-crc.bin", with_bad_header_crc(data))
        write_case(f"{stem}.bad-payload-crc.bin", with_bad_payload_crc(data))
        write_case(f"{stem}.oversized-payload.bin", with_oversized_payload_len(data))

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
