# Security Policy — blood.demo (`blooddotdemo`)

## Security Architecture & Boundaries

`blood.demo` runs 100% locally by default with zero telemetry, zero required cloud accounts, and zero third-party script runtimes.

- **MCP Output Confinement:** When running `blood-demo mcp --output-dir <dir>`, all generated videos, stills, manifests, and captions are strictly confined within `<dir>`. Path traversal (`..`), absolute paths outside `<dir>`, and symlink escapes are rejected fail-closed.
- **Non-Destructive Atomic Writes:** Output files are written to staging paths and atomically published without silently overwriting existing files unless explicitly instructed.
- **Scoped Screen & Window Capture:** Any macOS ScreenCaptureKit window capture requires explicit operator scope (`--allow-window` or `--allow-app`) and never exposes an unscoped full desktop inventory over MCP.
- **Privacy Blur Ordering:** Configured `--blur` / storyboard privacy masks are applied directly to source plates **before** camera zooms, pans, or 2.5D projection so masked regions stay covered throughout motion. Note that visual blur is defence-in-depth — always redact true secrets at the source before recording.
- **Subprocess & Shell Safety:** Native PTY terminal worlds execute explicit storyboard commands inside controlled working directories and environment maps; CDP browser capture connects only to loopback (`127.0.0.1` / `[::1]`) debugging endpoints.
- **Untrusted Storyboard Input:** Storyboard JSON parsers bound recursion depth, array sizes, frame counts, canvas dimensions, and audio durations fail-closed to prevent OOM or CPU-exhaustion DoS.

## Reporting a Vulnerability

Please report security vulnerabilities privately via [GitHub Private Vulnerability Reporting](https://github.com/gofastercloud/blooddotdemo/security/advisories/new). Do not open public issues for undisclosed security defects.
