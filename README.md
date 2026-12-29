# Cutaway (`cutaway`)

Standalone, pure-Blood multi-agent Product Demo studio CLI built around a **Shared Whiteboard** architecture (`.cutaway/whiteboard.db`) for Apple Silicon macOS (`arm64`, MetalRT + AVFoundation), using **`ahmedh01/bloodcap`** over MCP stdio for native macOS AVFoundation MP4/MOV capture and PNG keyframes.

- **Website:** https://cutaway.bordersquirrel.io
- **Repository:** https://github.com/gofastercloud/cutaway
- **Licence:** MIT Open Source ([LICENSE](LICENSE))

- **Locked MVP v0.1 Specification:** [SPEC.md](SPEC.md)
- **Architecture & Security:** [ARCHITECTURE.md](ARCHITECTURE.md) | [SECURITY.md](SECURITY.md) | [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md)
- **Decision Records:** [docs/adr/INDEX.md](docs/adr/INDEX.md) | [docs/sdr/INDEX.md](docs/sdr/INDEX.md)
- **Benchmarks & Pipeline Budgets:** [benchmarks/RESULTS.md](benchmarks/RESULTS.md)
- **Example Config:** [demo.example.toml](demo.example.toml)
- **Legacy v0 Archive:** git tag `archive/v0-legacy`

## Dual-Toolchain Design

`cutaway` compiles on **Blood `0.0.26`**. Generated Bloodshot film packages (`film/*.blood`) and `bloodwright` capture scripts execute strictly inside the isolated **Blood `0.0.23`** Bloodshot workspace (`~/.cache/cutaway/bloodshot/.toolchain/blood-0.0.23-f3fc22cb0`).

## Quick Commands (Target MVP v0.1)

```sh
cutaway doctor
cutaway build --prompt "..." --url "http://127.0.0.1:4173" --harness claude
cutaway preview --mode interactive
cutaway render dist/demo.mp4 --preset print --spp 64 --denoise oidn
```
