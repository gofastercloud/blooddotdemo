# Security Decision Records — Index

**Project:** Cutaway (`cutaway`)
**Updated:** 30 December 2026
**Related:** [SPEC.md](../../SPEC.md) | [SECURITY.md](../../SECURITY.md) | [THREAT_MODEL.md](../THREAT_MODEL.md) | [ADR Index](../adr/INDEX.md) | [Benchmark Results](../../benchmarks/RESULTS.md)

| ID | Title | Status | Date | Threats Covered | Current Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| [SDR-001](SDR-001-acp-claude-confinement-and-cas-rollback.md) | ACP / Claude Agent Confinement and CAS Rollback | Accepted (Implemented) | 29 December 2026 (updated 30 December 2026) | `TM-01`–`TM-06` | `src/harness/acp_driver.blood`, `src/harness/acp_transport.blood`, and `tests/acp_protocol_tests.blood` are implemented on `main` (including `call_mcp_tool` `kind: "execute"` unwrapping, `rawInput.Path` symlink checks, and `abort_live` teardown). Prose updated to omit the pre-rename `bdd.board.*` prefix while noting internal source files still use `bdd.*`. |
| [SDR-002](SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) | Fal.ai HTTPS Host Allowlist and Managed `own_group` Capture Subprocesses | Accepted (Partially Implemented) | 29 December 2026 | `TM-09`–`TM-12` | `validate_download_url` (HTTPS-only, DNS/no-IP, `fal.media`/`fal.run` allowlist, no redirects/auth forwarding) in `src/media/fal_client.blood` and `own_group: true` / `detached: false` managed spawns + timeouts in `src/media/capture_ingest.blood` are implemented on `main`. Loopback-only `--cdp-url` enforcement in `src/cli/args.blood` (`TM-12`) remains tracked. |

## Residual Risk Summary

- `Bash` remains in the default `claude -p` worker `--allowedTools` allowlist during MVP v0.1 (`TM-02`).
- Loopback-only validation for `--cdp-url` is not yet enforced in `src/cli/args.blood` (`TM-12`).
- Internal Blood source files still retain the pre-rename `bdd.*` namespace pending a coordinated source-wide rename (see [ADR Index](../adr/INDEX.md#naming--legacy-reference-status)).
