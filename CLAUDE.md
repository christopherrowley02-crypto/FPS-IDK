# Project Fuse (working title): 5v5 Search & Destroy mobile FPS

The source of truth is **`docs/SPEC.md`**. Read it before you change anything. Work
milestone by milestone (SPEC §11): finish one, pass its gate, commit, stop and report.
Resume from `docs/PROGRESS.md`. Log every judgement call in `docs/DECISIONS.md`.

## Commands
```bash
tools/bootstrap.sh                 # install Godot 4.8 + export templates + Android SDK (idempotent)
godot --headless --path . --import # build .godot/ cache (fresh clone, or after adding assets)
tools/run_tests.sh                 # full headless test suite; exit code 0 = pass
tools/run_tests.sh --filter=overlay          # tests whose "path::name" contains the text
tools/run_tests.sh --dir=res://tests/unit    # one folder
godot --path .                     # run the game windowed (needs a display)
tools/screenshot.sh /abs/out.png [res://scene.tscn] [1600x720] [frames]   # Xvfb capture
RENDERER=gl_compatibility tools/screenshot.sh /abs/out.png                # fallback renderer
tools/export_android.sh            # build/android/project-fuse-debug.apk
tools/export_android.sh --release  # needs GODOT_ANDROID_KEYSTORE_RELEASE_{PATH,USER,PASSWORD}
```
Under lavapipe (this container's software Vulkan), the Mobile renderer draws shadowed
sunlight far too dark. Judge lighting with `RENDERER=gl_compatibility` until a real phone
has been checked (see PROGRESS.md).

## Ground rules (SPEC §2, enforced by tests in tests/project/)
- Godot 4.8 stable. **Check the class reference for any API you are unsure of.** Never guess.
  Docs: https://docs.godotengine.org/en/stable/ (4.8 changed things, e.g. keyboard
  `InputEvent.device` is now `DEVICE_ID_KEYBOARD` = 16).
- Statically typed GDScript. `untyped_declaration` is an **error**. Give members, parameters,
  returns and loop variables explicit types; `:=` only where the type is obvious.
- Jolt physics, fixed 60 Hz `_physics_process`, physics interpolation ON. Gameplay state
  changes only in physics ticks. Call `reset_physics_interpolation()` after teleports.
- Mobile renderer; materials must also work in GL Compatibility (StandardMaterial3D or
  shaders tested on both).
- **No balance numbers in scripts.** Tunables live in `Resource` scripts whose defaults are
  zero/neutral, with real values in `data/**/*.tres`, and a test asserts the spec values.
- Small single-purpose nodes, signals for decoupling, autoloads only for global services.
  Simulation never references presentation (camera, viewmodel, audio, UI).
- Server-authoritative from day one: clients send input commands; offline = local server.
- No TODO stubs, dead buttons or fake features. Fix causes; never weaken a test.

## Tests
- `tests/**/test_*.gd` extend `TestCase` (`tests/runner/test_case.gd`). Methods `test_*`
  run in declaration order; `before_all/after_all/before_each/after_each` hooks; all may
  `await` (`wait_frames(n)`, `wait_physics_ticks(n)`).
- Asserts: `assert_true/false/eq/ne/near/between/has/not_null`, `fail(msg)`.
- **Any engine/script error logged during a test fails it** (captured via a `Logger`).
  Deliberate errors: call `expect_errors(n)` first. A test with no assertions fails.
- Per-test timeout `timeout_seconds` (30 s default). Tests run with autoloads live.
- Headless window is 64x64: build touch events in window pixels with
  `get_viewport().get_final_transform() * canvas_pos`. Never re-send one event object.

## Architecture map
```
project.godot            settings (generated keys only; tests guard them)
export_presets.cfg       "Android" preset (arm64, prebuilt template, no Gradle)
data/                    .tres balance/config data (debug/perf_budget.tres)
src/core/                engine-agnostic helpers (build_info.gd)
src/debug/               DebugOverlay autoload + FrameStats, PerfSnapshot, PerfBudget
src/levels/render_check/ Milestone 0 main scene (renderer/scale check, no gameplay)
tests/runner/            test runner scene, TestCase base, ErrorCaptureLogger
tests/{unit,integration,project}/   tests
tools/                   bootstrap, run_tests, export_android, screenshot (not exported)
docs/                    SPEC, DECISIONS, PROGRESS, ASSETS, ASSETS_NEEDED
```
Planned layout from Milestone 1 onwards (DECISIONS D-012): `src/sim/` (authoritative
simulation), `src/net/` (transports, replication), `src/input/` (devices → per-tick input
commands), `src/presentation/` (camera, viewmodel, audio, VFX), `src/ui/`, `src/bots/`.

## Debug overlay
Autoload `DebugOverlay`. F3, or hold the top-centre strip of the screen for 0.8 s.
Shows FPS, frame ms, 1% low, tick rate, draw calls, triangles and shadow lights against
`data/debug/perf_budget.tres` (red = over budget), plus memory, renderer and net role.
Add lines with `DebugOverlay.set_line(key, text)` / `clear_line(key)`.

## Conventions
- Tabs, LF. `snake_case` files, `PascalCase` `class_name`. One class per file.
- Commit `.gd.uid` files with their scripts. Delete orphaned `.uid` files.
- Commit small working steps on `main`; keep it runnable and the tests green.
- Assets: log each in `docs/ASSETS.md` (source + license). Placeholders sit behind the same
  scene interface and are listed in `docs/ASSETS_NEEDED.md`. Never call placeholder art final.
