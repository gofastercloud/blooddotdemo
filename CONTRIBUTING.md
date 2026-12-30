# Contributing to `cutaway`

Thank you for your interest in contributing to Cutaway!

## Development Setup

1. Install **Blood `0.0.28`** (matching `package.blood`: `toolchain: "0.0.28"`) and Xcode Command Line Tools (`clang` 16+ supporting `-std=c23`).
   - Full local media/render runs additionally target **Apple Silicon macOS 15+ (`arm64`, MetalRT + AVFoundation)** with the isolated **Blood `0.0.23`** Bloodshot workspace (`~/.cache/cutaway/bloodshot/.toolchain/blood-0.0.23-f3fc22cb0` or `$CUTAWAY_BLOODSHOT_DIR`), **OIDN 2.5.1** (`~/.local/opt/oidn`), **BloodCap**, **Bloodsynth** (`~/.local/bin/bloodsynth` or `$BLOODSYNTH_BIN`), `ffmpeg`, and `/usr/bin/afconvert`.
   - Unit tests run deterministically without spawning live GPU renders, browsers, or network requests.
2. Clone the repository and activate the universal pre-push hook:
   ```sh
   git config core.hooksPath .githooks
   ```
3. Run the verification suite:
   ```sh
   blood check
   blood lint
   blood test
   bandage audit
   ```

## Guidelines

- Read [AGENTS.md](AGENTS.md), [SPEC.md](SPEC.md), and [ARCHITECTURE.md](ARCHITECTURE.md) before making architectural changes.
- Use **Australian English** in prose, comments, and documentation.
- Label security, media, and autonomy controls honestly as **Shipped (wired)** vs **Staged (unwired)** when editing docs or module headers.
- Keep PRs small, focused, and deterministic — every new engine capability needs unit tests in sibling `*_tests.blood` files (zero wall-clock sleeps or elapsed-duration assertions; zero `pub` items in test files).
- Ensure `blood lint` passes with zero warnings (`blood-lint.json` enforces lexicon hygiene) and `bandage audit` passes with zero errors or warnings (`bandage.toml` caps cognitive complexity at `25`).
- Target `<= 450` non-blank LOC per `.blood` module (hard production ceiling `<= 600` non-blank LOC; test files `<= 800`).
- Follow our [Code of Conduct](CODE_OF_CONDUCT.md) and [Security Policy](SECURITY.md).
