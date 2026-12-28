# Blood.Demo (`bdd`)

Standalone, pure-Blood multi-agent Product Demo studio CLI built around a **Shared Whiteboard** architecture (`.bdd/whiteboard.db`) for Apple Silicon macOS (`arm64`, MetalRT + AVFoundation).

- **Locked MVP v0.1 Specification:** [SPEC.md](SPEC.md)
- **Example Config:** [demo.example.toml](demo.example.toml)
- **Legacy v0 Archive:** git tag `archive/v0-legacy`

## Quick Commands (Target MVP v0.1)

```sh
bdd doctor
bdd build --prompt "..." --url "http://127.0.0.1:4173" --harness claude
bdd preview --mode interactive
bdd render dist/demo.mp4 --preset print --spp 64 --denoise oidn
```
