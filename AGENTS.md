# AGENTS.md — blood.demo (`blooddotdemo`)

Engineering contract for autonomous BorderSquirrel agents (CTO, Builders, Critics) and human contributors working on `blooddotdemo`.

## Language & Toolchain

- **Blood `0.0.23`** pinned in `package.blood`. Always consult `.agents/skills/blood/SKILL.md` (and `blood guide <topic>`) before writing Blood code.
- **Strictly native Blood:** Every engine module, schema parser, timeline solver, compositor, DSP synth, verifier, CLI, MCP server, and test is written in Blood.
  - Platform-native C23 / Objective-C / Metal (`.c`, `.m`, `.h`, `.metal`) is permitted **only** inside dedicated platform host modules (`src/host/mac/`, `src/host/linux/`) for OS/GPU/VideoToolbox/ScreenCaptureKit integration, exporting only `blooddemo_*` symbols under `-Wall -Wextra -Werror`.
  - **Zero Python, Node.js, or Playwright runtime dependencies.** Do not add `.py` scripts, `uv` calls, or `vhs` subprocesses.
- **Use Blood's official `pkg/*` packages** (`blood pkg add <name>`) before reinventing primitives — e.g. `pkg/mcp`, `pkg/jsonrpc`, `pkg/audio`, `pkg/color`, `pkg/timeline`, `pkg/motion`, `pkg/noise`, `pkg/math`, `pkg/image`, `pkg/svg`, `pkg/vt`, `pkg/pty`, `pkg/terminal`, `pkg/ansi`, `pkg/http`, `pkg/gpu`, `pkg/flac`, `pkg/ffv1`.

## Verification Gate

Before any commit or PR is considered complete:

```sh
blood check
blood lint
blood test
```

For changes touching CLI entry points or binary packaging, also verify:

```sh
blood build blooddotdemo.main -o target/blood-demo
```

- `blood-lint.json` enforces `{"lexicon": true, "allow": []}` — **zero warnings, zero lint advice**.
- Every test file ends in plural `*_tests.blood` and exports zero `pub` items.
- Keep source files crisp and focused (`<= 600` LOC outside tests; split cleanly by capability rather than creating monolithic files or `util/`/`helpers/` dumping grounds).

## Core Architectural Invariants

1. **Pure-function rendering (`t_ns -> Frame`):** No wall-clock reads, no unseeded RNG, and no mutable cross-frame state inside frame evaluation. Any frame `fN` must render bit-identically in any order.
2. **Fail-closed MCP & filesystem confinement:**
   - The MCP server (`blood-demo mcp`) must confine all writes to `--output-dir` (using canonical path checks; reject `..` traversal and symlink escapes).
   - Output file writes are atomic and non-destructive by default (never silently overwrite an existing movie unless explicitly requested).
   - Native window capture (`ScreenCaptureKit`) must remain strictly scoped to operator-approved windows/apps — never expose an unscoped full desktop inventory to untrusted MCP clients.
   - Privacy blur regions are applied to source plates **before** camera pan/zoom transforms so sensitive pixels stay masked across every camera move.
3. **Zero-render verification first:** Every visual/audio primitive exposes layout/bounds/luminance metadata to `src/verify/` so `blood-demo verify --json` detects clipping, overlaps, and WCAG 2.3.1 flash violations in milliseconds.
4. **Backward compatibility with `demo-builder` v1 storyboards:** Existing v1 JSON storyboards (`browser`, `terminal`, `card`, `frame`, `zoom`, `highlight`, `scenes`, `narration`, `music`, `captions`) must parse cleanly into the `blood.demo/v2` IR.
5. **Australian English** in prose, comments, and docs (`colour`, `normalise`, `optimise`, `visualiser`, `analyser`, `synthesise`, `centre`).

## BorderSquirrel Governance

- Every dispatchable issue requires an Ed25519-attested `cto-spec-receipt:v2` (verified by `.github/workflows/bsq-issue-guard.yml` against `.bsq/attestation-keys.pub`).
- Keep PRs tightly scoped (`< 500` LOC where feasible), with explicit owned files, clean DAG boundaries (see [ARCHITECTURE.md](ARCHITECTURE.md)), and zero dead code.
