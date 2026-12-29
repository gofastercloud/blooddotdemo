# Cutaway (`cutaway`) — Agent Rules

- **Source of truth:** Read `SPEC.md` before modifying any module. Every architectural decision in `SPEC.md` is locked for MVP v0.1.
- **100% Pure Blood `0.0.25` orchestrator:** Zero Python or Node runtime dependencies. Add Blood first-party packages (`bsqlite`, `http`, `jsonrpc`, `mcp`, `toml`, `tui`, `diff`) via `Dep { name: "...", source: .Blood }` in `package.blood` + `blood pkg lock` when listed in `owned_files`. NEVER run `find /` or `find ~`.
- **Toolchain isolation (`0.0.25` vs `0.0.23`):** `cutaway` compiles on Blood `0.0.25`. Generated Bloodshot film packages (`film/*.blood`) and `bloodwright` capture scripts execute strictly via the isolated Blood `0.0.23` Bloodshot workspace (`~/.cache/cutaway/bloodshot/` / `~/.local/share/bloodshot-repo`).
- **Strict module budget:** `<= 450` non-blank LOC per `.blood` file, `<= 25` cognitive complexity, explicit `needs { ... }` capabilities, and deterministic unit tests (zero wall-clock sleeps, use `Clock.Fixed` / `MemFs` / mock transports).
- **Mechanical gates:** `blood check`, `blood test`, and `bandage audit` must pass with 0 errors and 0 warnings.
- **Australian English** in prose, comments, and documentation.
