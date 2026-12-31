# ⚡ Performance — Sprite Forge

> **APK size is not a goal.** Fluidity, frame time and stability are. A 60–200 MB app that holds 60 fps beats a 1 MB app that drops to 20 fps.

## 1. Acceptance budget

| Metric | Target |
| --- | --- |
| Frame rate | 60 fps (16.7 ms/frame); 90/120 Hz only if the display has it and the budget allows |
| Slow frames (low-end Android) | ≤ 10% of frames per run |
| Slow frames (mid-range and up) | ≤ 5% of frames per run |
| Frozen frames (≥ 700 ms) | 0 after the first run |
| Threads | Measure UI (build) and raster (GPU) threads separately |
| First meaningful frame | ≤ 3 s after launch (app-specific, record it) |
| Memory | Record PSS/RSS during gameplay; no unbounded growth |

## 2. Measurement protocol (mandatory)

1. **Profile/release builds only.** Debug builds are never evidence of performance; Flutter web preview (`app-web-preview`) is for layout only, not for fps.
2. **Real device, not emulator.** Preferred test device: a mid-range Android phone (e.g., Snapdragon 7s Gen 2, Adreno 710, 120 Hz panel). Emulators are for smoke tests and crashes only.
3. Record numbers in the PR/README: average fps, p95 frame time, slow-frame %, frozen frames, memory. Variants are only compared **side by side in the same session** — results vary a lot run to run.
4. If the device drops frames, change the rendering approach (engine, cached layers, fewer effects) instead of micro-tuning — and measure again.

## 3. Stack matrix (pick by workload, never by APK size)

| Project | Stack | Why |
| --- | --- | --- |
| Utility / productivity / tool app | **Flutter** (Material 3, Impeller) | Native-rendered UI at 60/120 fps, no WebView |
| 2D casual/medium game | **Flutter + Flame** | Proven 60 fps on sub-US$100 phones when simulation is pure Dart and components are pooled |
| Heavy 2D / 3D game | **Godot 4** | Dedicated GPU renderer (Mobile for modern phones, Compatibility for 2D/low-end) |
| Wrapping an existing website | Kotlin + WebView | The only allowed WebView case |
| Native-only utility / startup-critical | Kotlin + Compose | Add Baseline Profiles + Macrobenchmark |

**Forbidden for new projects:** HTML/Canvas 2D + WebView "because the APK is 1–2 MB", and wrapping a game in WebView.

## 4. Rules per stack

### Flutter
- Impeller is the default on Android API 29+ (OpenGL ES fallback on older devices). Its cost model differs per backend (Vulkan vs GLES) — measure, never assume.
- Cache everything static; never rebuild heavy trees per frame; keep `build()` cheap; `const` widgets; `RepaintBoundary` around animated subtrees.
- Avoid per-frame `BackdropFilter`, `saveLayer`, full-screen gradients/opacity, `shadowBlur`, large blurs, and custom shaders without profiling.
- Cap DPR (≤ 2, ideally 1.5 for games); use `ListView.builder`/lazy lists; free heavy objects; no allocations in loops.
- Stop tickers/animations when idle or in background; audio packages must not schedule frames while stopped.
- Flame: `ComponentPool` for bullets/particles, atlas + `SpriteBatch` for shared sprites, `HasQuadTreeCollisionDetection`, passive hitboxes, `fixedUpdate`/fixed timestep, `Flame.images` cache, `pauseEngine` when idle.
- Put simulation in pure Dart (no Flutter/Flame imports) with a fixed timestep; render is a thin layer that reads state.

### Godot 4
- Renderer: **Mobile** (Vulkan) for 3D/modern phones, **Compatibility** (OpenGL ES) for 2D and low-end devices — A/B test on device.
- `Engine.max_fps = 60` on 120 Hz displays to avoid uneven frame pacing; tune physics tick.
- Use ASTC/ETC2 texture compression, viewport scaling, MultiMesh for repeated meshes, and avoid glow/fog/SSAO on low-end.
- Export the release template; profile on the device, not in the editor.

### Kotlin / Compose (native apps)
- Baseline Profiles + Macrobenchmark + JankStats (reference: `android/nowinandroid`).
- Avoid recomposition storms, `Modifier.graphicsLayer` misuse, and blocking work on the main thread.

## 5. CI gate

- `build-flutter` / `build-kotlin` / `build-godot` produce the signed release APK (`build-godot` exports headless with Godot 4.8-stable, debug-signed fallback unless the four `ANDROID_KEYSTORE_*` secrets are set; `package/signed` is forced to true in the runner because `false` produces an unsigned APK) (debug key only when the four `ANDROID_KEYSTORE_*` secrets are absent).
- `emulator-smoke` downloads the release APK, installs it on an Android emulator, launches it, checks the process is alive after 15 s and the crash buffer is clean. A green build without launching the app is **not** acceptance.
- `perf-flutter` runs automatically when `integration_test/perf_test.dart` and `test_driver/perf_driver.dart` exist: boots the Android emulator, runs `flutter drive --profile --no-dds`, writes frame timings to the job summary and uploads `perf-report` (`build/*.timeline_summary.json`). Emulator numbers are informational (SwiftShader) — acceptance still requires numbers from a real device.
- A ready harness lives in `antigen-vsa/repo-template` at `templates/flutter-scaffold/app/` (`integration_test/perf_test.dart`, `test_driver/perf_driver.dart`, dev_dependencies `integration_test` + `flutter_driver`). Swap the sample list for the app's real hot path (game loop, scroll, transitions).
- Add an `integration_test/` performance test for gameplay/scroll-heavy apps and run it on device; report the numbers.

## 6. Device test log

| Build | Device | fps avg | p95 frame (ms) | Slow frames % | Frozen | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| _pending first release_ | _reference mid-range device_ | — | — | — | — | — |

## 7. Release checklist

- [ ] Built with `--release`/`--profile` and measured on a real device
- [ ] Budgets above met and numbers reported
- [ ] No per-frame effects/allocations left on hot paths
- [ ] `emulator-smoke` green (APK launches and survives)
- [ ] APK validated (`unzip -t`, `apksigner verify`) and attached to the release
