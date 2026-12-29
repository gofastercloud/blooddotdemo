---
name: bloodcap-capture
description: Drive native macOS screen captures with ahmedh01/bloodcap over MCP stdio (pkg/jsonrpc) to produce AVFoundation MP4/MOV exports and 1920x1080 PNG keyframes for the cutaway film pipeline (SPEC.md §7.1). Use when a task touches film/captures.blood, src/media/bloodcap_client.blood, src/media/capture_ingest.blood, or a BloodCap recording and export workflow.
---

# bloodcap capture (MCP stdio)

`cutaway` records live demos through **`ahmedh01/bloodcap`** over MCP JSON-RPC 2.0 stdio. You control the recorder with the `bloodcap mcp` tool surface and ingest native AVFoundation `.mp4` / `.mov` exports plus `1920x1080` PNG keyframes into `.cutaway/cas/`.

## Binary resolution and permissions

- Default binary: `/Applications/BloodCap.app/Contents/MacOS/bloodcap`
- Override environment variable: `BLOODCAP_BIN` (must be a safe absolute path with no control bytes, backslashes, or `..` segments)
- Launch command: `<bloodcap_bin> mcp` in its own managed process group (`own_group: true`, piped stdio, explicit timeouts).
- macOS TCC: BloodCap requires **Screen Recording** and **Accessibility** permission on macOS 15+ Apple Silicon. Run `cutaway doctor` to verify the binary is present.

## MCP session lifecycle (`pkg/jsonrpc` stdio)

1. Send `initialize` with `protocolVersion: "2025-11-25"` and `clientInfo: { name: "cutaway", version: "0.1.0" }`.
2. Send notification `notifications/initialized` (no `id` field).
3. Invoke tools via `tools/call` using `bdd.media.exchange_action` (`src/media/bloodcap_client.blood`). Every frame is UTF-8 single-line JSON-RPC 2.0 delimited by `\n`, capped at `BLOODCAP_MAX_LINE_BYTES` (1 MiB).
4. Close and reap the child process group with `stop_bloodcap` on completion, error, or timeout.

## Tool surface

| Tool | Required arguments | Purpose |
|---|---|---|
| `list_screens` | `{}` | Discover available macOS displays (`id`, `name`, `width`, `height`). |
| `record_start` | `screen_id`, `output_path`, `fps`, `lead_mouse` | Begin recording. Always pass `lead_mouse: true` (via `record_start_action`) so cursor motion leads smoothly for demo framing. |
| `mouse_to` | `x`, `y`, `duration_ms` | Smoothly glide the cursor to target display coordinates before clicking or hovering. |
| `record_pause` | `{}` | Pause capture between scene setups without splitting the recording. |
| `record_resume` | `{}` | Resume a paused recording. |
| `record_stop` | `{}` | Finalise the active recording bundle. |
| `record_status` | `{}` | Poll current recorder state (`state`, `recording_path`, `elapsed_ms`). |
| `export_video` | `recording_path`, `output_path`, `format` | Export via native AVFoundation (`format: "mp4"` or `"mov"`, matching `.mp4`/`.mov` extension). |
| `export_status` | `job_id` | Poll export completion (`job_id`, `state`, `output_path`, `progress`). |

## Media ingest contract

- **Native AVFoundation MP4/MOV exports:** Verified with `ffprobe` via `verify_capture_info` (`h264`, `hevc`, or `prores` at `1920x1080` and exactly `60 fps`). Cached at `.cutaway/cas/<sha256>.mp4` or `.cutaway/cas/<sha256>.mov` via `capture_cache_path`.
- **ProRes normalisation (optional):** Raw captures needing all-intra seekability are transcoded through `ingest_mov` (`prores_ks`, profile 3, `yuv422p10le`, 60 fps) via staged `.partial.mov` + `ffprobe` check + atomic rename.
- **Hero PNG keyframes:** Must be exact `1920x1080` (`verify_png_1080p`) for upload into Bloodshot `Geometry3D`.
- **Interaction timeline:** Record scripted cursor/click events next to the export as `{ action, label, t_offset_ns, x_px, y_px }` aligned to `BeatGrid` contact frames.

## Failure handling

- Reject non-absolute paths, `..` traversal, control bytes, non-positive `fps`, negative cursor coordinates, and non-`mp4`/`mov` export formats before sending any RPC.
- Treat `isError: true` in MCP tool results and mismatched JSON-RPC `id` values as hard failures.
- Never print secrets or raw cookies/tokens into logs, receipts, or error messages.
- Run deterministic tests via `src/media/bloodcap_client_tests.blood` and `src/media/capture_ingest_tests.blood` (no live screen capture, no sleeps).

## Reference

- `src/media/bloodcap_client.blood` — pure `pkg/jsonrpc` stdio client and validators
- `src/media/capture_ingest.blood` — readiness probe, AVFoundation MP4/MOV + ProRes verification, PNG dimension check
- `SPEC.md` §7.1 (capture pipeline) and §6 (`film/captures.blood` contract)
