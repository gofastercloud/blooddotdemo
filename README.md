# Cutaway (`cutaway`)

Standalone, pure-Blood multi-agent Product Demo studio CLI built around a **Shared Whiteboard** architecture (`.cutaway/whiteboard.db`) for Apple Silicon macOS (`arm64`, MetalRT + AVFoundation), using **`ahmedh01/bloodcap`** over MCP stdio for native macOS AVFoundation MP4/MOV capture and PNG keyframes.

- **Website:** https://cutaway.bordersquirrel.io
- **Repository:** https://github.com/gofastercloud/cutaway
- **Licence:** MIT Open Source ([LICENSE](LICENSE))

- **Locked MVP v0.1 Specification:** [SPEC.md](SPEC.md)
- **Example Config:** [demo.example.toml](demo.example.toml)
- **Legacy v0 Archive:** git tag `archive/v0-legacy`

## Quick Commands (Target MVP v0.1)

```sh
cutaway doctor
cutaway build --prompt "..." --url "http://127.0.0.1:4173" --harness claude
cutaway preview --mode interactive
cutaway render dist/demo.mp4 --preset print --spp 64 --denoise oidn
```
