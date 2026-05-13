#!/usr/bin/env python3
"""Send one binary CWP frame to a TCP endpoint for agent smoke testing."""

from __future__ import annotations

import argparse
import socket
from pathlib import Path


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", required=True)
    parser.add_argument("--port", type=int, default=4200)
    parser.add_argument("--frame", required=True, help="Binary frame path")
    args = parser.parse_args()

    payload = Path(args.frame).read_bytes()
    with socket.create_connection((args.host, args.port), timeout=5) as sock:
        sock.sendall(payload)
        sock.shutdown(socket.SHUT_WR)
        response = sock.recv(65536)

    if response:
        print(response.hex())

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
