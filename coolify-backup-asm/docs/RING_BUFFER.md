# Ring buffer protocol

The initial implementation reserves the full 64KB data buffer plus a 64-byte control block in `.bss`:

| Offset | Field |
| --- | --- |
| `0x00000..0x0ffff` | data buffer |
| `0x10000` | write position |
| `0x10008` | read position |
| `0x10010` | watermark |
| `0x10018` | flags |
| `0x10020` | total bytes written |
| `0x10028` | stage id |

This PR provides single-producer/single-consumer `ring_write` and `ring_read` primitives with 16-bit masking for wraparound. Later pipeline PRs can replace the simple position stores with the issue's `lock xadd` synchronization when multiple concurrent stages are introduced.
