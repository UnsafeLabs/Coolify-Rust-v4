# Benchmark Notes

Run from this directory:

```bash
cargo run -p coolify-benchmarks --release
```

This first slice benchmarks Docker manifest parsing because large Docker Engine responses are a known migration pressure point. The parser uses `serde_json::from_slice` with borrowed string fields, so digest and media-type payloads are not copied into owned strings.

Current PHP baseline from the bounty specification:

- Docker API calls add roughly 35 ms overhead above the raw socket path.
- Target Rust overhead is under 10 ms above raw socket.

The benchmark reports per-manifest parse latency so future PRs can compare parser overhead before wiring the full Unix socket client.

Local validation on Apple Silicon with Rust 1.91.1:

```text
docker_manifest_iterations=25000
docker_manifest_total_ms=22
docker_manifest_ns_per_parse=882
```
