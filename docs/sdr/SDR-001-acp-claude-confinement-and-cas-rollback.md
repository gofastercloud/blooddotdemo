# SDR-001: ACP / Claude Agent Confinement and CAS Rollback

**Status:** Accepted (implemented on `main`, including `acp_driver.blood` and `acp_transport.blood`)
**Date:** 29 December 2026 (updated 30 December 2026)
**Related:** [SPEC.md §4.1, §5](../../SPEC.md) | [SECURITY.md](../../SECURITY.md) | [THREAT_MODEL.md](../THREAT_MODEL.md) (`TM-01`–`TM-06`) | [SDR Index](INDEX.md)

> [!NOTE]
> Blood source modules under `src/` and `tests/` still declare the pre-rename internal `bdd.*` namespace pending a dedicated source-wide rename (`package.blood` `entry: "bdd.main"`). Symbol names below omit that internal prefix for readability.

## Context

`cutaway` spawns external coding agents (`agy` via ACP v1 stdio and headless `claude -p`) inside project workspaces that may also point at untrusted target WebApp repositories. Prompt injection from WebApp content, hostile project-level agent configs (`.claude/settings.json`, `.mcp.json`), symlink swaps, or over-eager edits can corrupt other agents' modules, escape the project directory, or execute arbitrary hooks.

## Decision

1. **Unified Pre/Post `owned_files` Confinement & CAS Rollback (`src/harness/driver.blood`, `src/board/cas.blood`):**
   - `open_driver` accepts only a valid `slot_id` and either `""` (read-only Critic) or a single safe `film/`-prefixed relative path with an allowlisted extension (`.blood`, `.json`, `.toml`, `.md`), free of `\`, `.`, `..`, or empty segments.
   - `guard_begin` calls `snapshot(film_dir, cas_dir)` (`src/board/cas.blood`) **before** spawning the worker, hashing every regular file into `.cutaway/cas/` using `O_NOFOLLOW` bounded reads (`FILM_MAX_FILE_BYTES = 4 MiB`, `CAS_MAX_BLOB_BYTES = 256 MiB`) and failing closed (worker never starts) if `film/` already contains symlinks, non-regular entries, unsafe extensions, or unreadable paths.
   - `guard_end` always runs `confine(film_dir, snap, owned)` (`src/board/cas.blood`) **after** the worker exits, never aborting early:
     - Removes all bad entries (symlinks, FIFOs/devices, unreadable paths).
     - Removes out-of-scope files, unsafe extensions, and unapproved subdirectories post-order (`remove_tree`).
     - Restores every modified or replaced out-of-scope snapshot entry atomically from verified CAS blobs (`write_atomic`).
     - Returns `GuardVerdict.Bounced { slot_id }` on any violation or failure so the orchestrator re-queues the slot.

2. **Headless Claude (`claude -p`) Isolation (`src/harness/claude_driver.blood`):**
   - Always passes `--setting-sources user` so untrusted repository `.claude/settings.json` hooks or `.mcp.json` files never auto-execute.
   - Always passes explicit `--mcp-config .cutaway/mcp.json` and `--allowedTools` validated by `scoped_tools`, permitting only `Read`, `Edit`, `Write`, `Bash`, and `mcp__cutaway_whiteboard__*` (rejecting empty lists, `Bash(*)`, or foreign MCP servers).
   - Stages `.claude/skills` strictly as a relative symlink to `../.agents/skills`, inspecting with `lstat` + `read_link` and refusing to replace any real file, directory, or foreign symlink (`LinkState.Foreign`).
   - Bounds prompt size to `65536` bytes (`CLAUDE_PROMPT_MAX_BYTES`) and passes `prompt` as a single argv element (no shell).
   - Fails closed if no stream-json `result` event arrives, if `is_error` is true, if `subtype != "success"`, or if `claude` exits non-zero / by signal.

3. **Google Antigravity (`agy`) ACP v1 Cooperative Permission Gate (`src/harness/acp_driver.blood`, `src/harness/acp_transport.blood`):**
   - Communicates via newline-delimited UTF-8 JSON-RPC 2.0 over `stdio` (`ACP_MAX_LINE_BYTES = 1 MiB`); captures `stderr` (`64 KiB` cap) and `stdout` (`256 KiB` cap) to `.cutaway/logs/<slot_id>.{stderr,stdout}.log`.
   - Enforces bounded timeouts (`ACP_READ_TIMEOUT_NS = 180 s`, `ACP_SESSION_TIMEOUT_NS = 900 s`, `ACP_EXIT_WAIT_NS = 5 s`) and calls `abort_live` (kill + reap) on every failure or wedged exit path.
   - Passes `project_dir` as `session/new` `cwd` and declares `mcpServers: [{ name: "cutaway_whiteboard", command: "<abs cutaway>", args: ["mcp-board", "--project", "<abs project_dir>"] }]`.
   - Handles `session/request_permission` fail-closed: unwraps `agy acp` `call_mcp_tool` envelopes (including `kind: "execute"`) strictly for the five `cutaway_whiteboard` `board_*` tools, validates path keys including `rawInput.Path` against symlink escapes, allows writes strictly matching the leased `owned_file` or `.cutaway/tmp/`, and denies foreign servers, extra keys, and arbitrary shell commands.

4. **MCP Asset & Commit Gate (`src/board/mcp_tools.blood`):**
   - `board_register_asset` resolves paths inside the project root (no `..`), `lstat`s every path component below root (refusing symlinks and non-regular files), reads via `O_NOFOLLOW` bounded read, writes atomically to `.cutaway/cas/<sha256>.<ext>`, and inserts a `cas_assets` row.
   - `board_commit_receipt` verifies `owned_file` starts with `film/`, `artifact_sha256` is registered in `cas_assets`, and the referenced `.cutaway/cas/` blob exists as a regular file on disk before calling the single-writer CAS actor.

## Invariants

- No worker starts when `film/` fails pre-flight `snapshot`.
- A planted symlink or directory can never block rollback of another tampered file (`confine` never aborts early).
- No foreign `.claude/settings.json` hook or foreign `.mcp.json` server may load in headless `claude -p`.
- `owned_file_of` in `src/harness/prompts.blood` emits `film/`-prefixed paths matching `mcp_tools.check_commit_preconditions` and `src/board/seed.blood`.

## Residual Risks

- `Bash` inside `claude -p` relies on host OS permissions rather than kernel sandboxing during MVP v0.1; post-exit `confine` protects `film/` integrity but cannot undo arbitrary side effects outside `film/`.
- Symlink checks on `register_asset` run `lstat` before `O_NOFOLLOW` open; the leaf read itself is immune to final-component TOCTOU via `O_NOFOLLOW`.

## Verification

- `tests/confinement_tests.blood` (out-of-scope rollback, planted symlinks/subdirs/unsafe extensions, clean pass-through).
- `src/harness/claude_driver_tests.blood` (`--setting-sources user`, `scoped_tools` rejection, `LinkState.Foreign` refusal, `read_outcome` fail-closed cases).
- `src/board/mcp_server_tests.blood` (planted symlink to out-of-project file rejected by `board_register_asset`).
- `tests/acp_protocol_tests.blood` (mock JSON-RPC `session/request_permission` allow/deny decisions, `call_mcp_tool` `kind: "execute"` envelope unwrapping, `rawInput.Path` symlink checks).
