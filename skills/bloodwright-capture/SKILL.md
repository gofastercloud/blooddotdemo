---
name: bloodwright-capture
description: Write Blood capture scripts that drive a WebApp in Chrome with collective-sw/bloodwright v0.1.1 and record a 1920x1080 WebM video and PNG stills for the cutaway film pipeline. Use when a task touches a bloodwright capture script, a capture .blood file under film/, the VideoRecording or ContextOptions of a capture, or the WebM and PNG outputs that cutaway ingests (SPEC.md §7.1).
---

# bloodwright capture (v0.1.1)

`cutaway` records the WebApp that a demo shows. You write a capture script in Blood. It uses `collective-sw/bloodwright` v0.1.1 to open the page, perform the scripted interactions and save a WebM video and PNG stills. `cutaway` then probes the target URL, normalises the video and checks the stills. Your script does not start the dev server and does not do the normalising.

## Toolchain: 0.0.23 only

Bloodwright is pinned to Blood `0.0.23`. Capture scripts compile and run only through the cached Bloodshot workspace at `~/.cache/cutaway/bloodshot/`, which has its own `0.0.23` toolchain. Never build a capture script with the `blood` that compiles the `cutaway` orchestrator (`0.0.25`). Scripts that do not match the pin fail at compile time.

Declare the dependency in the capture package's `package.blood`:

```blood
Package {
    name: "capture"
    toolchain: "0.0.23"
    caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler]
    deps: [
        Dep { name: "bloodwright", source: .Git { url: "https://github.com/collective-sw/bloodwright.git", tag: "v0.1.1", path: "bloodwright" }, caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler] }
    ]
    grants: [
        Grant { via: ["bloodwright", "http"], caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
        Grant { via: ["bloodwright", "http", "schedule"], caps: [.Clock] }
        Grant { via: ["bloodwright", "http", "tls.io"], caps: [.Fs, .Net] }
        Grant { via: ["bloodwright", "tls"], caps: [.Fs] }
    ]
}
```

Then run `blood pkg lock` inside the workspace. Hold the capture to the same limits as the rest of the project: at most 450 non-blank lines per file, and explicit `needs { ... }` on every function that uses a service.

## The capture recipe

Browser and video setup go in one `provide` block. Bundles keep it short:

```blood
namespace film.capture

@tag("chrome")
test "hero walkthrough" {
    provide { bloodwright.ChromeTest } {
        bloodwright.run_test("hero walkthrough") { => try {
            let context = bloodwright.new_context_with(bloodwright.ContextOptions {
                base_url: "http://127.0.0.1:3000",
                viewport: .Some(bloodwright.Viewport { width: 1920, height: 1080 }),
                media: bloodwright.Media { reduced_motion: .Some(false) },
                record_video: .Some(bloodwright.VideoRecording {
                    dir: "capture-raw",
                    size: .Some(bloodwright.Viewport { width: 1920, height: 1080 }),
                }),
            })?
            let page = context.new_page()?
            page.goto("/")?
            page.by_label("Item").fill("Tea")?
            page.by_role("button").named("Add").click()?
            page.locator("#items li").expect(.Text("Tea"))?
            page.screenshot(full_page: false)?.save("capture-raw/hero.png")?
            context.close_and_save()?
        } }?
    }
}
```

- `ChromeTest` starts Chrome, or attaches to `BLOODWRIGHT_ENDPOINT` when that is set, and stops it when the block ends.
- `dir` and `save` paths are relative to the capture folder that `cutaway` gives the script. Keep the raw files there.
- `viewport` and `VideoRecording.size` both take the 1920x1080 frame. Video keeps the page's shape, so a different size gives a different frame.
- `context.close_and_save()` writes the video. Before you close the context, `page.video()` returns an `Option<Video>`; `video.path()` gives where it will be written.
- Set `reduced_motion` to `false` (`prefers-reduced-motion: no-preference`), so the page animates as it would for a viewer.

## Readiness is cutaway's job

`cutaway` checks that `--url` answers HTTP 200..399 before your script runs. If `demo.toml` sets `--start-cmd`, `cutaway` boots the dev server and polls until it is ready. Do not add a `webServer` block or start the app inside the script. Use the URL that `demo.toml` gives, through `base_url`.

## Locators and waits

Use the locators a person would use, in this order: `by_role`, `by_label`, `by_text`, `by_test_id`, then a CSS selector through `locator`. Each action waits for its element, so do not add sleeps. Use `expect` to wait for a state:

```blood
page.by_role("button").named("Checkout").click()?
page.locator("#receipt").expect(.Visible)?
```

Every call that talks to the browser returns `Result`. Use `?` to pass the error on, which fails the capture.

## Interaction timeline

`cutaway` syncs the video with the narration through a timeline that the script writes next to the video: one record per scripted action, `{ action, label, t_offset_ns, x_px, y_px }`. `t_offset_ns` is measured from the first frame. Write the record yourself, next to the WebM in the capture folder. Bloodwright does not write it.

## Authentication

- A public URL needs nothing extra.
- A signed-in developer Chrome: attach with `Wire.Connect(endpoint)` and the `--cdp-url` value, for example `ws://127.0.0.1:9222/devtools/browser/<id>`. Connecting does not close that Chrome.
- Saved cookies and storage: load them with `bloodwright.load_storage_state(".cutaway/auth.json")?` and pass the result as `ContextOptions.storage_state`.

Never print or commit cookies, tokens or storage. A recording holds what the page showed, so take care where it is sent.

## What cutaway does with the outputs

- **WebM** (`raw.webm`, VP9): `cutaway` runs `ffmpeg` to write a 1920x1080, 60 fps, all-intra ProRes `.mov` at `.cutaway/cas/<sha256>.mov`. It verifies the file with `ffprobe` and deletes any cached `.mov` that fails the check, then rebuilds it.
- **PNG** (`*.png`): `cutaway` checks that each still is exactly 1920x1080 before it is used as a hero texture.

So a capture must give exactly 1920x1080 video and stills. A mismatch fails the capture. It is not silently scaled.

Use the WebM from `VideoRecording`. Do not use `VideoFormat.MotionJpeg`: `cutaway` ingests WebM only.

## Common failures

| Symptom | Likely cause |
|---|---|
| `cutaway` reports the URL is not ready | The server is down, or `base_url` is wrong. Check `demo.toml`. |
| The `.mov` check fails on size | `VideoRecording.size` is not 1920x1080. |
| The `.mov` check fails on frame rate | The source is not a WebM from `VideoRecording`. |
| The PNG check fails | The viewport or the `screenshot` clip is not 1920x1080. |
| Chrome does not start | Set `BLOODWRIGHT_CHROME` to the Chrome or `chrome-headless-shell` path. |
| Compile error on `Dep` or `Grant` | The package is not pinned to `0.0.23`, or `blood pkg lock` was not run in the workspace. |

## Reference

- Bloodwright documentation: https://github.com/collective-sw/bloodwright/blob/v0.1.1/docs/README.md
- API reference: https://github.com/collective-sw/bloodwright/blob/v0.1.1/docs/api/README.md
- SPEC.md §7.1 (the capture pipeline) and §6 (how `film/` uses the capture).
