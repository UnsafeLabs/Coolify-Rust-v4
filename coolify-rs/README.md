# Coolify Rust Rewrite Slice

This workspace is an initial Rust rewrite slice for the v4 backend migration. It is intentionally small and buildable:

- `coolify-core`: domain models that mirror selected Laravel models.
- `coolify-ssh`: typed SSH pool configuration and command telemetry primitives.
- `coolify-docker`: zero-copy Docker manifest parsing for Engine API responses.
- `coolify-benchmarks`: reproducible parser benchmark harness for the Docker slice.

The slice establishes ownership, validation, structured errors, and benchmark boundaries before larger API or queue rewrites are added.
