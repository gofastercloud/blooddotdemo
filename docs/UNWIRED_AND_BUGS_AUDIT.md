# Cutaway Unwired Code, Bugs & Optional Telemetry Audit

**Commit:** `19049b9` (`tree_sha` `19049b992f0115f8df6c1b969d904a50810823b7`)  
**Toolchain:** `blood 0.0.28 (#43475fb3, store vintage #b6a0044a)`  
**Scope:** Read-only call-graph and defect audit across all **38** non-test `src/**/*.blood` files (`11,391` total lines). **Zero `.blood` edits** made in this task.

## Baseline Mechanical Output

- **`blood lint --dead`:** exit `0`; `25 dead (232 lines)`, `216 only tests use it (1,990 lines)`.
- **Non-test `blood lint` counts:**
  - `80` warning `silent_catch`
  - `48` warning `unwired_export`
  - `44` advice `banned_knob_name`
  - `27` advice `needless_clone`
  - `20` warning `empty_catch_swallow`
  - `15` advice `unmarked_copy`
  - `6` advice `swappable_str_params`
  - `3` advice `unused_needs`
  - `1` warning `lex_stutter_error` (`src/board/store.blood:61`)
  - `1` advice `lex_stutter_type` (`src/pipeline/orchestrator.blood:34`)
  - `1` advice `lex_banned_suffix` (`src/pipeline/orchestrator.blood:468`)
  - `1` advice `manual_for_else`, `1` advice `bool_param_flag`
- **Suppressions in non-test `src/`:** `87` `// bandage-ignore-next-line` directives (`49` `test-only-definition`, `30` `unused-function`, `8` `unused-const`).
- **`bandage audit`:** `1 new error, 0 new warnings in 67 files since 6f7583014e` — `package.blood:10` `error new-access` (`bsqlite` can now use `.Random`).

---

## 1. Unwired Modules, CLI Subcommands, Routes & Flags (Wire vs Delete)

### 1.1 Staged / Unwired Modules (`src/**/*.blood`)

Only `resolve_bloodcap_bin` (`src/media/bloodcap_client.blood:90`), `resolve_bloodsynth_bin` (`src/media/bloodsynth_client.blood:52`), and `bloodsynth_version_from` (`src/media/bloodsynth_client.blood:105`) are called on live paths (by `src/cli/doctor.blood:43-53`). All remaining media synthesis/capture execution and the spring-damped camera rig are **Staged (unwired)**.

| Module | LOC | Test-only defs | Dead defs | Status | Recommendation |
| :--- | ---: | ---: | ---: | :--- | :--- |
| `src/media/bloodcap_client.blood` | 395 | 36 | 6 | **Staged (unwired)** except `resolve_bloodcap_bin` | **Wire** in Wave 2 Capture execution, or **keep explicitly staged** until `bloodcap` MCP orchestration lands (delete unused `probe_bloodcap_bin` wrapper if `doctor.blood` stays on `resolve_bloodcap_bin`). |
| `src/media/bloodsynth_client.blood` | 279 | 16 | 7 | **Staged (unwired)** except `resolve_bloodsynth_bin` / `bloodsynth_version_from` | **Wire** in Wave 2 Audio execution when `--audio-backend auto\|bloodsynth` is active (after fixing unbounded `run_bloodsynth` stdout buffering). |
| `src/media/capture_ingest.blood` | 491 | 37 | 11 | **Staged (unwired)** | **Wire** `ensure_ready`/`stop_server`/`verify_capture_info`/`verify_png_1080p` into Capture stage (add loopback check per TM-12); **Delete** legacy ProRes WebM transcode chain (`ingest_mov`, `build_mov`, `encode_mov`, `mov_file_ok`, `run_ok`) if `bloodcap` exports native MP4/MOV directly. |
| `src/media/fal_client.blood` | 430 | 44 | 0 | **Staged (unwired)** | **Wire** for Fal voiceover TTS (`word_cues`) in Wave 2 Audio stage (after fixing `seconds_to_ms` `NaN`/`Inf` handling). |
| `src/media/wav_mux.blood` | 300 | 21 | 0 | **Staged (unwired)** | **Wire** `float32_wav_to_pcm16` / `wrap_pcm16` / `proportional_cues` alongside `bloodsynth_client` and `fal_client`. |
| `src/pipeline/camera_rig.blood` | 462 | 41 | 0 | **Staged (unwired)** | **Delete** (or move to `examples/`/separate crate) unless Wave 3 Lighting actively calls `render_lighting_rig_blood` — currently agents author `film/lighting.blood` directly via prompt cheatsheet. |

### 1.2 All 25 Dead Definitions (`blood lint --dead`, 232 lines)

| Symbol | File:Line | Lines | Action | Reason |
| :--- | :--- | ---: | :--- | :--- |
| `cutaway.harness.run_acp_worker` | `src/harness/acp_driver.blood:129` | 13 | **Wire** (replace `orchestrator.blood:448-460`) | Duplicated inline by `run_acp_slot` in `src/pipeline/orchestrator.blood:448`. |
| `cutaway.media.probe_bloodcap_bin` | `src/media/bloodcap_client.blood:99` | 5 | **Delete** | `src/cli/doctor.blood:43` calls `resolve_bloodcap_bin` directly. |
| `cutaway.media.spawn_client` | `src/media/bloodcap_client.blood:242` | 5 | **Wire** (Wave 2 Capture) | Live `bloodcap mcp` launcher. |
| `cutaway.media.spawn_bloodcap` | `src/media/bloodcap_client.blood:248` | 6 | **Wire** (via `spawn_client`) | 1 dead caller (`spawn_client`). |
| `cutaway.media.stop_bloodcap` | `src/media/bloodcap_client.blood:255` | 3 | **Wire** (Wave 2 Capture) | Live teardown for `bloodcap mcp`. |
| `cutaway.media.stdio_exchange` | `src/media/bloodcap_client.blood:259` | 7 | **Wire** (Wave 2 Capture) | Live stdio JSON-RPC exchange. |
| `cutaway.media.read_reply_line` | `src/media/bloodcap_client.blood:341` | 19 | **Wire** (via `stdio_exchange`) | 1 dead caller (`stdio_exchange`). |
| `cutaway.media.BLOODSYNTH_MAX_OUTPUT_BYTES` | `src/media/bloodsynth_client.blood:20` | 3 | **Wire** (via `run_bloodsynth`) | 1 dead caller. |
| `cutaway.media.BLOODSYNTH_MAX_ERR_BYTES` | `src/media/bloodsynth_client.blood:23` | 3 | **Wire** (via `run_bloodsynth`) | 1 dead caller. |
| `cutaway.media.run_bloodsynth` | `src/media/bloodsynth_client.blood:219` | 21 | **Wire** (after `run_bytes` cap fix) | 4 dead callers below. |
| `cutaway.media.sound_list` | `src/media/bloodsynth_client.blood:241` | 5 | **Wire** (Wave 2 Audio) | Live CLI wrapper. |
| `cutaway.media.sound_sheet` | `src/media/bloodsynth_client.blood:247` | 5 | **Wire** (Wave 2 Audio) | Live CLI wrapper. |
| `cutaway.media.sound_measure` | `src/media/bloodsynth_client.blood:253` | 5 | **Wire** (Wave 2 Audio) | Live CLI wrapper. |
| `cutaway.media.place_cue` | `src/media/bloodsynth_client.blood:259` | 5 | **Wire** (Wave 2 Audio) | Live CLI wrapper. |
| `cutaway.media.PROBE_MAX_OUTPUT_BYTES` | `src/media/capture_ingest.blood:48` | 3 | **Wire** (via `probe_csv`) | Needed for `verify_capture_info` on live captures. |
| `cutaway.media.stop_server` | `src/media/capture_ingest.blood:246` | 8 | **Wire** (if `[project].start_cmd` wired) | Managed dev-server teardown. |
| `cutaway.media.ensure_ready` | `src/media/capture_ingest.blood:255` | 22 | **Wire** (after loopback check) | Managed dev-server start + poll. |
| `cutaway.media.ingest_mov` | `src/media/capture_ingest.blood:314` | 17 | **Delete** (confirm MVP native MP4/MOV) | Legacy WebM→ProRes transcode; `bloodcap` exports MP4/MOV. |
| `cutaway.media.probe_csv` | `src/media/capture_ingest.blood:332` | 22 | **Wire** (for `verify_capture_info`) | Needed to probe AVFoundation exports. |
| `cutaway.media.mov_file_ok` | `src/media/capture_ingest.blood:371` | 8 | **Delete** (with `ingest_mov`) | Legacy ProRes check. |
| `cutaway.media.build_mov` | `src/media/capture_ingest.blood:398` | 16 | **Delete** (with `ingest_mov`) | Legacy ProRes builder; also leaks `partial` on rename error. |
| `cutaway.media.encode_mov` | `src/media/capture_ingest.blood:425` | 5 | **Delete** (with `ingest_mov`) | Legacy ProRes encoder. |
| `cutaway.media.run_ok` | `src/media/capture_ingest.blood:431` | 10 | **Delete** (with `ingest_mov`) | Only caller is `encode_mov`. |
| `cutaway.media.exists_at` | `src/media/capture_ingest.blood:457` | 7 | **Delete** | Follow-symlink helper; dead once `ingest_mov` removed. |
| `cutaway.media.remove_quiet` | `src/media/capture_ingest.blood:465` | 9 | **Delete** (with `ingest_mov`) | Only callers are `ingest_mov` / `build_mov`. |

### 1.3 Unwired Exports in Otherwise Live Modules (`blood lint --dead` test-only)

| Symbol | File:Line | Action | Notes |
| :--- | :--- | :--- | :--- |
| `cutaway.route` | `src/main.blood:23` | **Delete** (migrate `mcp_server_tests.blood` to `route_in` or pure dispatcher) | Duplicates `route_in` (`src/main.blood:47`); refuses live `build`/`render`. |
| `cutaway.harness.handle_acp_line` | `src/harness/acp_driver.blood:111` | **Delete** (keep `handle_acp_line_fs` at `:116` for live path) | Pure duplicate of `handle_acp_line_fs`; tests can pass a temp dir or test `decide_permission` directly. |
| `cutaway.pipeline.run_pipeline_with` (+ 5 helpers) | `src/pipeline/orchestrator.blood:147,181,218,241,269,315` | **Keep (test seam) or Delete unused `Tasks` cap** | Non-live callback harness duplicating live `run_initial_waves_live` / `run_wave4_live_loop` / `rerun_from_target_live`. |
| `cutaway.pipeline.valid_frame_token` | `src/pipeline/runner.blood:93` | **Delete** | Duplicates `frame_index` (`src/cli/args.blood:340`); also has dead `parsed >= 0` on `u64`. |
| `cutaway.pipeline.default_preview_config` | `src/pipeline/runner_preview.blood:48` | **Wire** into `build_preview_config` (`src/main.blood:129`) | Eliminates inline struct literal duplication. |
| `cutaway.pipeline.qa_checks_cmd` / `parse_qa_checks_json` / `run_qa_checks` / `QaChecksReport` | `src/pipeline/verifier.blood:47,102,232,324` | **Wire** into `runner_render.blood` QA gate **or Delete** | `runner_render.blood:219` calls `--flicker --json` only; `--dialogue --sync --flicker` is never invoked. |
| `cutaway.pipeline.pick_cmd` | `src/pipeline/verifier.blood:141` | **Delete** | Superseded by `pick_point_cmd` (`src/pipeline/verifier.blood:136`). |
| `cutaway.pipeline.apply_tier3_override` / `verify_candidate_still` / `evaluate_tier3` / `VerifyOutcome` | `src/pipeline/verifier.blood:61,279,330,413` | **Wire** or **Delete** | `orchestrator.blood:288` calls `apply_tier3_override_with` + `verify_override_live` directly instead of these wrappers. |

### 1.4 Unwired CLI Routes, Flags & `demo.toml` Keys

| Surface | File:Line | Status | Action |
| :--- | :--- | :--- | :--- |
| `cutaway build --cdp-url` | `src/cli/args.blood:45,259,280` | **Staged (parsed only)** | **Delete** or return explicit unsupported error (MVP uses `bloodcap` MCP, not CDP). |
| `cutaway build --storage-state` | `src/cli/args.blood:46,259,281` | **Staged (parsed only)** | **Delete** or return explicit unsupported error. |
| `cutaway build --draft-audio` | `src/cli/args.blood:47,219,259,282` | **Staged (parsed only)** | **Wire** to select Kokoro vs ElevenLabs in Wave 2 Audio, or **Delete**. |
| `cutaway preview --telltale-uds`, `--no-telltale` | `src/cli/args.blood:238,251-252`; `src/main.blood:112-145` | **Parsed, silently dropped** | **Wire** into `PreviewConfig` / `run_preview` **or Delete** from `accepts(.Preview, ...)`. |
| `demo.toml` all fields except `[project].name` | `src/cli/config.blood:16-39`; `src/main.blood:221-232` | **Parsed, silently dropped** | **Wire** `demo.toml` defaults into `build`/`render` before CLI overrides (`read_slug_from_demo_toml` only returns `inv.name`). |
| `demo.toml [project].start_cmd` | `src/cli/config.blood:26` | **Parsed, silently dropped** | **Wire** to `ensure_ready` (with TM-12 loopback check) or **Delete**. |
| `demo.toml [audio].mode` vs `[audio].backend` | `demo.example.toml:25` vs `src/cli/config.blood:91` | **Schema mismatch** | **Align** `demo.example.toml` to `backend = "auto"` (and remove unparsed `fps`, `bpm`, `lufs_target`, `max_critic_bounces`, `[capture].*`, `*_endpoint` or wire them). |
| `cutaway mcp-board` subcommand | `src/main.blood:24,49`; `src/board/mcp_server.blood:15` | **Bypassed parser** | **Note:** `mcp-board` routes *before* `cli.parse_result`, so unknown flags passed to `cutaway mcp-board` are silently ignored (`project_arg` ignores everything except `--project <val>`). |

---

## 2. Bugs, Fail-Open Checks, `let _ =` Discards, Races & Leaks

### 2.1 High / Critical Bugs

1. **`cutaway render` fails 100% of live renders on `.cutaway/bin/<slug>` symlink (`src/pipeline/runner_render.blood:329` + `src/pipeline/runner.blood:169`)**
   - `link_verified_binary` (`src/pipeline/orchestrator.blood:133`) always creates `.cutaway/bin/<slug>` as a **symlink** to `../../target/<slug>`.
   - After rendering and QA finish, `run_render` calls `sha256_file_required(bin_abs)` on `.cutaway/bin/<slug>`, which opens with `std.sys.OpenHow.ReadNonBlockNoFollow` (`runner.blood:169`) and **always fails** with `"cannot open regular file for sha256: <project_dir>/.cutaway/bin/<slug>"`.
   - **Fix:** Resolve the binary symlink safely (or hash `"${cfg.project_dir}/target/${cfg.demo_slug}"` after verifying the symlink target matches `../../target/<slug>`).

2. **`cutaway build --harness claude` references `.cutaway/mcp.json`, which is never written (`src/harness/claude_driver.blood:9,85`)**
   - `headless_argv` passes `--mcp-config .cutaway/mcp.json`, and `run_worker` (`claude_driver.blood:177`) never creates it. No file in `src/` writes `mcp.json`.
   - **Fix:** Write a validated, symlink-safe `0600` `.cutaway/mcp.json` inside `work_dir` pointing at `cutaway_bin mcp-board --project <project_dir>` (with optional `TELLTALE_UDS` env) before spawning `claude -p`.

3. **Parallel Wave 2 ACP workers can bypass isolated staging and write directly to shared `film/` (`src/pipeline/orchestrator.blood:448-449` + `src/harness/acp_driver.blood:207`)**
   - In `run_initial_waves_live`, `run_harness_slot_in` confines `stages[i].film_dir` (`guard_begin`/`guard_end`).
   - However, `run_acp_slot` sets `AcpConfig.project_dir = cfg.project_dir`, and `is_write_path_allowed` (`acp_driver.blood:207`) explicitly permits writes to **`join_abs(cfg.project_dir, cfg.owned_file)`** as well as `join_abs(cfg.work_dir, cfg.owned_file)`.
   - A parallel Wave 2 worker writing to `<project_dir>/film/<owned>` bypasses staging confinement, races with other workers/parent snapshots, and is not committed from staging.
   - **Fix:** Add an explicit `write_root` field on `AcpConfig` (equal to `work_dir` during Wave 2 staging) so `is_write_path_allowed` never grants direct writes to shared `project_dir/film/` while staged.

4. **Wave 2 live and retry paths silently drop `--audio-backend` / `[audio].backend` (`src/pipeline/orchestrator_staging.blood:107,158`)**
   - `prepare_wave2_inputs_staged` (`:107`) and `run_live_slot_retries_staged` (`:158`) call `cutaway.harness.build_prompt(...)` directly instead of `slot_prompt_for(cfg, p, ...)` (`src/pipeline/orchestrator_part2.blood:17`).
   - The `audio_backend_directive` is never appended during real Wave 2 runs.
   - **Fix:** Call `slot_prompt_for` in both functions.

5. **`cutaway preview --mode keyframes|sheet` fails outside the Bloodshot repo (`src/pipeline/runner_preview.blood:251`)**
   - `render_keyframe_sheet` calls `sheet_cmd(cfg.project_dir, stills_dir, sheet_path)` without overriding `program` via `resolve_bloodshot_script(cfg.project_dir)` (unlike `src/pipeline/verifier.blood:307`).
   - **Fix:** Wrap `sheet_cmd(...)` with `resolve_bloodshot_script(cfg.project_dir)`.

6. **`NaN` / non-finite fail-open checks in render config & QA gate (`src/pipeline/runner_render.blood:161-164,235-237,269`)**
   - `validate_render_config` checks `cfg.lufs_min >= cfg.lufs_max` and `cfg.flash_hz_max <= 0.0 || cfg.flash_hz_max > HARD_FLASH_HZ_CEILING`: `NaN` evaluates all comparisons to `false` and passes.
   - `parse_and_check_qa` checks `flashes > flash_cap`, `lufs < min || lufs > max`, `peak > max`: `NaN` passes QA silently.
   - `encode_render_receipt_json` (`:269`) interpolates `flashes_per_s`, `integrated_lufs`, and `true_peak_db` raw (unlike `push_opt_f64_kv` which checks `is_finite`); `-inf`/`inf`/`NaN` produces invalid JSON.
   - **Fix:** Reject `!std.f64.is_finite(...)` in `validate_render_config` and `parse_and_check_qa`.

### 2.2 Medium Bugs, Fail-Open Checks & Divergence

| Area | File:Line | Issue |
| :--- | :--- | :--- |
| Dangling symlink misclassification | `src/harness/claude_driver.blood:294` | `link_state` uses `std.sys.Fs.exists(link)` (follows symlinks). A dangling symlink at `.claude/skills` returns `false` → classified as `LinkState.Missing` instead of `LinkState.Foreign`. Use `lstat`. |
| `MouseTo` `NaN`/`Inf` bypass | `src/media/bloodcap_client.blood:294` | `if x < 0.0 \|\| y < 0.0` lets `NaN` and `+Inf` pass. Require `std.f64.is_finite`. |
| `seconds_to_ms` `NaN`/`Inf`/overflow | `src/media/fal_client.blood:397` | `if secs <= 0.0` is `false` for `NaN`; huge values overflow `.to_u64()`. Clamp non-finite and out-of-range values. |
| Missing loopback check (TM-12) | `src/media/capture_ingest.blood:140,255` | `validate_http_url` / `ensure_ready` allow arbitrary remote HTTP/HTTPS targets. |
| Unvalidated `sha` path interpolation | `src/media/capture_ingest.blood:286,314` | `capture_cache_path` and `ingest_mov` interpolate `sha`/`webm_sha` into `${cas_dir}/${sha}.*` without `valid_sha256` (traversal risk). |
| Partial `.mov` leak on rename error | `src/media/capture_ingest.blood:408` | `build_mov` doc comment promises partial cleanup on every failure, but the `rename` catch arm omits `remove_quiet(partial)`. |
| Unbounded stdout buffering | `src/media/bloodsynth_client.blood:221` | `run_bloodsynth` calls `std.sys.Process.run(cmd)` and checks `BLOODSYNTH_MAX_OUTPUT_BYTES` only *after* buffering the entire output in RAM. Switch to `std.sys.run_bytes`. |
| Executable mode `0` accepted | `src/harness/acp_transport.blood:183` | `is_executable_file` returns `st.mode == 0u16 \|\| (st.mode.to_u64() & 0o111) != 0` (fail-open if `mode == 0`). |
| Symlink-unsafe log write | `src/harness/acp_transport.blood:466` | `write_log_file` calls `make_dir_all` + `write_atomic` without `lstat` checking `.cutaway/logs` or `log_path`. |
| Symlinked `film/` root in `confine` | `src/board/cas.blood:139` | `confine` calls `scan_tree(film_dir)` without verifying `film_dir` itself is a real directory (`lstat`). `prelint_film_dir` (`src/pipeline/prelint.blood:105`) has the same gap. |
| Symlinked parent in `restore_entry` | `src/board/cas.blood:456` | `make_dir_all(join_rel(film_dir, dir_part(e.rel)))` does not re-check intermediate directories with `lstat`. |
| Unvalidated `metrics_json` at commit | `src/board/mcp_tools.blood:505` | `tool_commit_receipt` only checks `metrics_fits` (`<= 1024 B`), not JSON object validity — allowing payloads that later fail `prompts.format_receipt` (`src/harness/prompts.blood:146`). |
| `valid_meta_json` vs `metrics_ok` drift | `src/board/mcp_validate.blood:157` vs `src/harness/prompts.blood:259` | `valid_meta_json` accepts any JSON value; `metrics_ok` requires `{...}` and uses `format_pretty` instead of `Value.parse` + `.is_object()`. |
| Unchecked `kind` in ACP gate | `src/harness/acp_driver.blood:234` | `mcp_raw_input_ok` checks `opt_str(raw, "kind").len() > 0` instead of `cutaway.board.valid_asset_kind`. |
| Silent loss of ACP transcript logging | `src/pipeline/orchestrator.blood:452` | `run_acp_slot` maps `stderr_log_path(...)` errors to `""`, silently disabling both stderr and stdout logging. |
| Discarded `claude -p` stderr | `src/harness/claude_driver.blood:343` | `drain_claude_stderr` fills `stderr_buf` and never persists it to `.cutaway/logs/` or surfaces it in error messages. |
| Stringly-typed bounce detection | `src/pipeline/orchestrator.blood:441` | `.Claude` branch classifies bounce via `why.contains("bounced")`. Return a typed error/enum. |
| Premature metric emission | `src/pipeline/orchestrator_staging.blood:145,179` & `orchestrator.blood:256` | `emit_capture_receipt` fires *before* `commit_completed_staged` validates the receipt and commits the staged file. |
| Misleading Tier 3 error & dropped stderr | `src/pipeline/orchestrator_verify.blood:91` | `verify_override_live` reports `"timed out"` on `out.truncated` and discards `stdout`/`stderr` on non-zero exit. |
| Truncated log head + deadline race | `src/pipeline/runner.blood:277,284` | `run_streaming_checked` may return `"timed out"` if EOF arrives just as `deadline_ns` hits 0; non-zero exit errors print the *head* of 64 KiB rather than the *tail*. |
| Symlink-following `Fs.exists`/`read_text` | `src/pipeline/runner_preview.blood:231,342`; `runner_render.blood:310` | `params.override.json` read/existence checks follow symlinks and have no byte bound in `persist_preview_params`. |
| Stale schema comment & `created_at_ms = 0` | `src/board/seed.blood:4,120` | Doc comment says "v1 schema" (schema is v2); `upsert_project_meta` hardcodes `created_at_ms = 0`. |
| Hardcoded version in `bloodcap` client | `src/media/bloodcap_client.blood:171` | Sends `"0.1.0"` instead of `cutaway.version()`. |
| `demo.toml` keys silently ignored | `src/main.blood:221-232` | Only `[project].name` is extracted; all other parsed fields in `config.blood` are dropped. |
| `validate_render_config` skips `telltale_uds` | `src/pipeline/runner_render.blood:142` | `orchestrator.blood:58` validates `telltale_uds`, `render` does not. |
| `bandage audit` baseline regression | `package.blood:10` | `error new-access`: `bsqlite` can now use `.Random` since `6f7583014e` (needs removal or documented suppression). |

### 2.3 Complete `let _ =` Discard Inventory (non-test `src/**/*.blood`, 26 sites)

| Classification | File:Line | Statement | Notes |
| :--- | :--- | :--- | :--- |
| **Suspicious (drops I/O errors)** | `src/board/mcp_stdio.blood:47` | `let _ = flush_pending(mut runner, mut session)` | Silently drops final stdout flush error on shutdown. |
| **Suspicious (drops RPC reply errors)** | `src/board/mcp_stdio.blood:83` | `let _ = mcp.Session.reply_tool(...)` | Reply encode/queue failure vanishes without stderr report. |
| **Suspicious (drops RPC error replies)** | `src/board/mcp_stdio.blood:95` | `let _ = mcp.Session.reply_error(...)` | Same as above for `method not found`. |
| **Suspicious (drops confine report)** | `src/harness/driver.blood:74` | `let _ = cutaway.board.confine(d.film_dir, snap, "")` | Discards `report.failures` when `owned_rel_in_film` failed. |
| **Suspicious (dead binding)** | `src/harness/claude_driver.blood:277` | `let _ = dst_exists` | Unused variable from `lstat` check; delete binding. |
| **Suspicious (ignores shutdown error)** | `src/telemetry/telltale.blood:326` | `let _ = try { std.sys.Net.shutdown_write(fd)? () } catch { _ => () }` | Swallows half-close failure before `recv_upto` (see §4). |
| **Benign (best-effort cleanup/rollback)** | `src/board/schema.blood:148-149` | `let _ = try { let _ = db.exec("ROLLBACK")? }` | Best-effort rollback on migration failure. |
| **Benign (best-effort rollback)** | `src/board/store.blood:222` | `let _ = try_exec(mut db, "ROLLBACK", [])` | Best-effort rollback preserving original outcome. |
| **Benign (best-effort cleanup)** | `src/pipeline/orchestrator_staging.blood:60,174,181` | `let _ = cutaway.board.cleanup_stage_dir(stage.root)` | Best-effort staging removal. |
| **Benign (best-effort cleanup)** | `src/pipeline/verifier.blood:409` | `let _ = remove_if_exists(temp_path)` | Cleanup on write error. |
| **Benign (wait backoff)** | `src/board/schema.blood:87` | `let _ = flag.wait_timeout(ns)` | Timeout return is expected. |
| **Benign (optional telemetry)** | `src/board/mcp_tools.blood:333`; `orchestrator.blood:470-472`; `orchestrator_verify.blood:70`; `runner_render.blood:319` | `let _ = cutaway.telemetry.emit_*(...)` | Optional fire-and-forget telemetry return `bool`. |
| **Benign (propagates via `?`)** | `src/main.blood:107,144,182`; `board/catalog_batch.blood:14,76`; `board/mcp_validate.blood:162`; `board/seed.blood:124`; `harness/prompts.blood:264`; `pipeline/camera_rig.blood:155-157`; `pipeline/orchestrator_staging.blood:94`; `pipeline/orchestrator_verify.blood:68`; `pipeline/runner_preview.blood:74,79,135,181,251,257,276,284,306`; `pipeline/runner_render.blood:185,305`; `pipeline/verifier_stage.blood:132`; `pipeline/verifier.blood:292,306,307,336,416` | `let _ = fn(...)?` | Error propagates via `?`; only unit/unused success value discarded. |

### 2.4 Catch-All Swallows (`silent_catch`: 80, `empty_catch_swallow`: 20)

Top offenders from `blood lint --dead` (non-test `src/`):
- `src/harness/acp_driver.blood` (**14**), `src/board/mcp_catalog_cache.blood` (**11**), `src/telemetry/telltale.blood` (**10**), `src/harness/claude_driver.blood` (**6**), `src/harness/acp_transport.blood` (**6**), `src/pipeline/runner_preview.blood` (**6**), `src/board/cas.blood` (**5**), `src/cli/doctor.blood` (**4**), `src/harness/acp_critic.blood` (**4**), `src/media/capture_ingest.blood` (**4**), `src/media/fal_client.blood` (**4**), `src/pipeline/orchestrator_verify.blood` (**4**), `src/main.blood` (**4**).
- Notable examples: `src/board/mcp_catalog_cache.blood:82,88,91` (swallows `lstat`/read errors as cache miss), `src/board/mcp_tools.blood:82` (swallows non-`NotFound` `lstat` error as `.Ok(.None)`!), `src/harness/acp_driver.blood:466,469` (encode errors silently become `""`), `src/board/mcp_stdio.blood:101` (`report` swallows stderr errors).

### 2.5 Races, Blocking Waits & Resource Leaks

- **Wave 2 shared-`film/` write race:** `src/harness/acp_driver.blood:207` + `src/pipeline/orchestrator.blood:448` (detailed in §2.1 #3).
- **Per-call fresh `Channel` + DB handle churn:** `src/board/mcp_tools.blood:515` (`write_once`) and `src/board/seed.blood:133` allocate a 64-slot `Channel<WriteCmd>` and open/close a fresh RW SQLite connection just to enqueue and drain 1 synchronous command. Not a leak (`defer` closes both), but bypasses persistent single-writer pooling.
- **TOCTOU windows:** `src/pipeline/verifier_stage.blood:48-55` checks `dest_dir` with `create: false`, reads modules, then creates `dest_dir` with `create: true` before `write_atomic`; `src/board/mcp_tools.blood:480-510` checks `cas_assets` on `open_reader` and later commits on a separate `open_writer`.
- **Blocking backoff:** `src/board/schema.blood:83` (`wait_board_backoff`) uses `std.sync.WaitFlag.wait_timeout(ns)` up to `55` attempts (up to ~4.8 s worst-case wait on contention).
- **Unbounded UDS connect/recv wait:** `src/telemetry/telltale.blood:314,337` has no socket timeout (`SO_RCVTIMEO` / `SO_SNDTIMEO`) — a stalled peer hangs the calling pipeline stage or `mcp-board` handler indefinitely.
- **FD/Child leaks:** Clean in `schema.blood`, `mcp_tools.blood`, `runner.blood`, `acp_transport.blood`, and `claude_driver.blood` (`defer` closes DBs/channels; `abort_live` kills/reaps child process groups on error and exit paths). Only `capture_ingest.blood:408` leaks a `.partial.mov` file on `rename` failure.

---

## 3. Dead & Duplicated Helpers

*(All 25 dead definitions are listed in §1.2 above; 3 naming lint items are `BoardError` at `src/board/store.blood:61`, `PipelineOutcome` at `src/pipeline/orchestrator.blood:34`, and `telltale_cfg` at `src/pipeline/orchestrator.blood:468`.)*

| Helper Family | Locations | Divergence / Consolidation |
| :--- | :--- | :--- |
| Real-dir create + `lstat` check (4 copies) | `src/board/cas.blood:83` (`ensure_film_dir`), `src/board/seed.blood:72` (`ensure_real_dir`), `src/harness/acp_transport.blood:279` (`ensure_work_dir`), `src/pipeline/orchestrator_staging.blood:196` (`ensure_real_dir_or_create`) | Consolidate into one shared `cutaway.board.ensure_real_dir(path, label)`. |
| Control-byte check (2 copies, **semantic drift**) | `src/board/seed.blood:161` (`has_control_byte`: `b < 32 \|\| b == 127`) vs `src/harness/acp_transport.blood:73` (`has_ctrl_byte`: `b == 0 \|\| b == 10 \|\| b == 13`) | `has_ctrl_byte` misses tabs/DEL/ESC (`1..9`, `11..12`, `14..31`, `127`). Unify on full ASCII control range where appropriate. |
| `bloodshot_root` extraction (2 identical copies) | `src/board/mcp_catalog_cache.blood:130` (`bloodshot_root_of`) vs `src/pipeline/verifier_stage.blood:17` (`bloodshot_root_for_script`) | Export one helper from `cutaway.board` and reuse in `cutaway.pipeline`. |
| `exists_at` (3 copies) | `src/board/mcp_server.blood:78`, `src/cli/doctor.blood:220`, `src/media/capture_ingest.blood:457` | All wrap `std.sys.Fs.exists` (follows symlinks). Replace with `lstat` helper where symlink safety matters. |
| JSON object accessors (4 copies) | `src/harness/acp_driver.blood:475-478`, `src/harness/acp_critic.blood:132-146`, `src/harness/claude_driver.blood:427-449`, `src/pipeline/verifier.blood:495-498` | Extract small shared JSON read helpers (note `verifier.blood` uses `get_view` while `acp_*` clone via `get`). |
| `resolve_cutaway_bin` (2 copies) | `src/main.blood:333` vs `src/harness/acp_transport.blood:130` | `main.blood` skips executability & `PATH` fallback; reuse `resolve_cutaway_bin_path`. |
| Optional RO whiteboard open (3 copies) | `src/main.blood:236` (`query_board_opt`), `src/board/mcp_tools.blood:76` (`open_reader`), `src/pipeline/orchestrator.blood:360` (`open_board_ro_if_present`) | Note `mcp_tools.blood:82` swallows non-`NotFound` `lstat` errors; the other two fail closed. |
| Frame/size parsing (2 copies each) | `src/cli/args.blood:350` (`frame_index`) vs `src/pipeline/runner.blood:93` (`valid_frame_token`); `src/cli/args.blood:360` (`frame_size`) vs `src/pipeline/runner.blood:81` (`parse_size_px`) | Delete dead `valid_frame_token`; reuse `parse_size_px` or keep pure parser in `cli`. |
| Tag byte compare (2 copies) | `src/media/capture_ingest.blood:437` (`bytes_are`) vs `src/media/wav_mux.blood:142` (`tag_eq`) | Minor duplication inside `cutaway.media`. |
| Bounded stderr drain (2 copies) | `src/harness/acp_transport.blood:441` (`drain_stderr`) vs `src/harness/claude_driver.blood:343` (`drain_claude_stderr`) | Share one bounded stderr drain helper (and persist Claude stderr). |
| JSON string escaping (2 copies) | `src/harness/prompts.blood:275` (`json_escape`) vs `std.json.push_str` (`telltale.blood`, `runner_preview.blood`, `runner_render.blood`) | Replace custom `json_escape` with `std.json.push_str`. |
| `driver_argv` vs `headless_argv` | `src/harness/driver.blood:116` vs `src/harness/claude_driver.blood:76` | Duplicate `claude -p` argv builders; `driver.blood` hardcodes `CLAUDE_MCP_CONFIG` literal. |
| `run_acp_worker` vs `run_acp_slot` | `src/harness/acp_driver.blood:129` vs `src/pipeline/orchestrator.blood:448` | `run_acp_slot` duplicates `run_acp_worker` inline (leaving `run_acp_worker` dead). |

---

## 4. Opt-In `[telltale, bloodpool]` Audit (`0700` UDS Fail-Closed, Zero Hard Dep)

### 4.1 Dependency Check

- **Zero hard dependencies verified:** `package.blood` lists only `bsqlite`, `toml`, `mcp`, `mcp.stdio`, `jsonrpc`, and `http`. Neither `telltale` nor `bloodpool` appears in `package.blood` or `package.lock`.
- **`bloodpool`:** **0 references** across `src/`, `docs/`, `SPEC.md`, `ARCHITECTURE.md`, and `SECURITY.md`. No runtime code needs `bloodpool` today; keep it excluded unless a real pooled-worker daemon requirement lands.
- **`telltale`:** Implemented purely via `std.sys.Unix` + `std.sys.Net` HTTP/1.1 (`POST /v1/ingest`) in `src/telemetry/telltale.blood` (`442` LOC).

### 4.2 `0700` UDS Fail-Closed Security Gaps in `src/telemetry/telltale.blood`

| Control | Current Code (`file:line`) | Gap | Required Fix (Fail-Closed) |
| :--- | :--- | :--- | :--- |
| World-writable `/tmp` fallback | `telltale.blood:16,163` (`DEFAULT_SOCKET_TMP = "/tmp/telltale.sock"`) | Probes shared `/tmp/telltale.sock` automatically — local user can spoof/intercept socket or stall emitter. | Remove `/tmp/telltale.sock` default fallback; accept only `$XDG_RUNTIME_DIR/telltale.sock`, `$HOME/.cache/telltale/telltale.sock`, or explicit `--telltale-uds` / `$TELLTALE_UDS`. |
| Parent dir `0700` & owner check | `telltale.blood:204` (`discover_socket_path`) & `:310` (`post_ingest_uds`) | Calls `std.sys.Fs.exists(p)` only — never checks `lstat` parent directory mode `(mode & 0o077) == 0` or owner UID. | `lstat` parent dir (must be `Dir`, owned by current UID, mode `0700` / no group/other bits) and socket leaf (must be `Socket`, not `Symlink`, owned by current UID). Reject before `Unix.connect`. |
| Symlink refusal | `telltale.blood:204,310` | `Fs.exists` and `Unix.connect` follow symlinks. | Walk/check leaf and parent with `lstat`; refuse any symlink. |
| `UNIX_PATH_MAX` off-by-one & absolute path | `telltale.blood:145` (`valid_socket_path`) | Checks `path.len() > max_len` (allows `len == UNIX_PATH_MAX` leaving no room for NUL byte) and does not require `path.starts_with("/")` or reject `..`. | Require `path.starts_with("/")`, no `..`, and `path.len() < max_len`. |
| Blocking connect/send/recv timeout | `telltale.blood:314,337` | Zero socket timeout; a peer accepting and stalling blocks `cutaway build` / `render` / `mcp-board` indefinitely. | Configure bounded connect/send/recv timeout (e.g. `250 ms`–`500 ms`) or skip cleanly if unsupported by `std.sys.Unix`. |
| `shutdown_write` discard | `telltale.blood:326` | `let _ = try { shutdown_write(fd)? () } catch { _ => () }` hides half-close errors. | Close socket and return `false` on `shutdown_write` error (or document why ignored). |
| CLI/Env forwarding gaps | `src/main.blood:112-145`; `src/pipeline/runner_render.blood:141`; `src/harness/acp_driver.blood:60` | `preview` drops `--telltale-uds`/`--no-telltale`; `validate_render_config` skips `valid_socket_path(cfg.telltale_uds)`; `session/new` passes empty `env: []` to `cutaway mcp-board` so `--telltale-uds` never reaches `board_check_module`. | Validate in `validate_render_config`, wire or remove on `preview`, and forward `TELLTALE_UDS` in `session/new` `mcpServers[0].env` (and `.cutaway/mcp.json`) when enabled. |
| Fail-closed vs telemetry availability | `telltale.blood:310-343` | Returning `false` on unreachable/refused optional socket is correct for optional telemetry, **but** socket-security violations (`0700` mismatch, symlink, `/tmp`) should refuse to connect (and optionally warn once on stderr). | Keep zero-hard-dep optional behaviour; fail closed on every UDS security check before `Unix.connect`. |

---

## 5. Wave 2B Remediation Tasks (`<= 4` Owned Files Each, Zero Overlap)

Every task below owns a strictly disjoint file set (`<= 4` files per task), so tasks can execute in parallel where desired.

| Task | Owned Files (count) | Scope |
| :--- | :--- | :--- |
| **W2B-1** Render symlink hash, `NaN` QA gate & preview script fix | `src/pipeline/runner_render.blood`, `src/pipeline/runner_preview.blood`, `src/pipeline/runner.blood` (**3**) | Fix `sha256_file_required` on `.cutaway/bin/<slug>` symlink; reject `NaN`/non-finite floats in `validate_render_config` / `parse_and_check_qa` / `encode_render_receipt_json`; validate `telltale_uds` in `validate_render_config`; resolve Bloodshot script in `render_keyframe_sheet`; harden `Fs.exists`/`read_text` on `params.override.json`; capture log tail + fix `n == 0` deadline race in `run_streaming_checked`; delete dead `valid_frame_token`. |
| **W2B-2** Wave 2 staging isolation, `audio_backend` prompt & ACP cleanup | `src/pipeline/orchestrator.blood`, `src/pipeline/orchestrator_staging.blood`, `src/pipeline/orchestrator_verify.blood`, `src/harness/acp_driver.blood` (**4**) | Add `write_root` confinement to `AcpConfig` so parallel Wave 2 workers cannot write shared `film/`; switch Wave 2 live/retry paths to `slot_prompt_for`; emit `capture_frames` only after commit; forward `TELLTALE_UDS` in `session/new` `mcpServers[0].env`; reuse `run_acp_worker` (remove inline `run_acp_slot` dup); fail on `stderr_log_path` error; check `valid_asset_kind` in `mcp_raw_input_ok`; replace `why.contains("bounced")`; fix `verify_override_live` truncated/stderr errors; drop `unused_needs` on `run_pipeline_with`. |
| **W2B-3** Claude driver `.cutaway/mcp.json`, dangling symlink & stderr log | `src/harness/claude_driver.blood`, `src/harness/driver.blood` (**2**) | Generate `0600` symlink-safe `.cutaway/mcp.json` before spawning `claude -p`; fix `link_state` to use `lstat`; persist/report `stderr_buf` on failure; drop `let _ = dst_exists`; log/return `confine` failure report in `driver.blood:74`. |
| **W2B-4** CLI `demo.toml` wiring, `preview` Telltale flags & `route` cleanup | `src/main.blood`, `src/cli/args.blood`, `src/cli/config.blood` (**3**) | Merge parsed `demo.toml` defaults instead of discarding everything except `name`; forward (or remove) `--telltale-uds`/`--no-telltale` on `preview`; decide Wire vs Delete on `--cdp-url`, `--storage-state`, `--draft-audio`, and `[project].start_cmd`; consolidate `route` / `route_in` (after updating `mcp_server_tests.blood` in a follow-up test task if needed). |
| **W2B-5** `0700` UDS fail-closed Telltale hardening | `src/telemetry/telltale.blood` (**1**) | Drop `/tmp/telltale.sock` fallback; enforce absolute path, no `..`, and `len < UNIX_PATH_MAX`; require `lstat` `Socket` + UID match + parent dir `0700` before `Unix.connect`; add bounded connect/send/recv timeout; handle `shutdown_write` explicitly. |
| **W2B-6** Whiteboard CAS confinement, receipt JSON validation & MCP errors | `src/board/cas.blood`, `src/board/mcp_tools.blood`, `src/board/mcp_stdio.blood`, `src/board/seed.blood` (**4**) | Verify `film_dir` via `lstat` in `confine` and parent dirs in `restore_entry`; validate `metrics_json` as JSON object in `tool_commit_receipt`; log dropped reply/flush errors in `mcp_stdio.blood`; set real `created_at_ms` and fix v2 doc comment in `seed.blood`; stop `open_reader` swallowing non-`NotFound` `lstat` errors; drop 2 `unused_needs` in `mcp_tools.blood`. |
| **W2B-7** Media validation, loopback SSRF check & `bloodsynth` stream cap | `src/media/bloodcap_client.blood`, `src/media/bloodsynth_client.blood`, `src/media/capture_ingest.blood`, `src/media/fal_client.blood` (**4**) | Add `is_finite` checks in `MouseTo` and `seconds_to_ms`; switch `run_bloodsynth` to `std.sys.run_bytes`; validate `sha` via `valid_sha256` in `capture_cache_path`/`ingest_mov`; add `remove_quiet(partial)` on `rename` failure (or delete legacy ProRes chain); enforce loopback check in `validate_http_url` (TM-12); delete `probe_bloodcap_bin`; replace `"0.1.0"` with `cutaway.version()`. |
| **W2B-8** ACP transport mode/log symlink hardening & `prelint` dir check | `src/harness/acp_transport.blood`, `src/pipeline/prelint.blood` (**2**) | Fail closed on `st.mode == 0u16` in `is_executable_file`; check `lstat` on `.cutaway/logs` and `log_path` in `write_log_file`; verify `film/` is a real dir via `lstat` in `prelint_film_dir`. |
| **W2B-9** Dead `camera_rig` decision, `demo.example.toml` & `bandage audit` sync | `src/pipeline/camera_rig.blood`, `demo.example.toml`, `package.blood` (**3**) | Decide Wire vs Delete for `camera_rig.blood` (462 LOC); align `demo.example.toml` (`[audio].backend`, drop unparsed keys); resolve `bandage audit` `error new-access` on `package.blood:10` (`bsqlite` `.Random`). |
