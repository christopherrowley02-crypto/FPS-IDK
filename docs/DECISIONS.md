# Decisions log

Judgement calls the spec leaves open. Newest last. Each entry gives the choice, why,
and what would change it.

## D-001 Engine version: Godot 4.8 stable (2026-12-15)
`godot --version` → `4.8.stable.official.6b1d9928d`, the newest stable release on the
download page. `tools/bootstrap.sh` pins it.

## D-002 Game name "Zero Bravo: Blackout", package `com.zerobravo.blackout`
Milestone 0 used the placeholder "Project Fuse" (`com.projectfuse.game`). The user named
the game "Zero Bravo: Blackout" on 2026-12-15, and the package was derived from that
name. The package name is what Android uses to tell apps apart: changing it after
release makes Android treat the game as a new app, so settle it before any store listing.

## D-003 Own test runner instead of GUT / gdUnit4
The GitHub API was blocked in the build container, and third-party addons can lag
behind a new engine release. A ~300-line runner (`tests/runner/`) also does one thing the
spec needs: it attaches a `Logger` (new in 4.5) so that **any** engine or script error
during a test fails that test, which stops errors being swallowed. It also has per-test
timeouts and fails empty tests. Revisit if we need parameterised tests, mocking or
JUnit output for CI.

## D-004 Strict typing level
`debug/gdscript/warnings/untyped_declaration = Error` (SPEC: "treat untyped declarations
as errors"). `unsafe_property_access`, `unsafe_method_access`, `unsafe_cast` and
`unsafe_call_argument` are set to Warn: making them errors would force a cast on every
`Dictionary`/`Variant` access and add noise without catching untyped declarations.
`tests/project/test_scripts_typed.gd` loads every script under `src/`, `tests/` and `tools/`
and proves that the setting rejects untyped code.

## D-005 Physics and tick
Jolt (`physics/3d/physics_engine = "Jolt Physics"`), 60 ticks/s, physics interpolation
on, `physics_jitter_fix = 0` (a netgame needs the sim clock to follow real time).
`max_physics_steps_per_frame` stays at the default 8. For the first-person camera
(Milestone 1), look rotation is applied every render frame from input for minimum
latency, and only the camera's position follows the interpolated body.

## D-006 Renderer and textures
Mobile renderer with `fallback_to_opengl3 = true` (GL Compatibility on devices without
Vulkan). VRAM compression imports ETC2/ASTC, which Android export requires.

## D-007 Display
Base canvas 1280x720, `canvas_items` stretch, `expand` aspect (fills 19.5:9 / 20:9
phones without letterboxing), sensor-landscape orientation, immersive mode on Android.
UI must anchor to the safe area. The debug overlay already does this on mobile.

## D-008 Debug overlay as an autoload
It is a global developer service, which is the case the spec allows for autoloads. It is
visible by default in debug builds and hidden in release builds (it can still be toggled
there, to profile release builds on a phone). Toggles: F3 (`debug_overlay_toggle`), or
hold the top-centre strip (middle 30% of the width, top 8% of the height) for 0.8 s.
Multi-finger gestures were rejected because the spec needs 4-finger gameplay
(move + look + fire + slide). It has no controller toggle yet, because every candidate
chord collides with a gameplay binding. If one is needed, add it with the remapping work.

## D-009 Android export
Prebuilt export templates. No Gradle build, so no NDK is needed. arm64-v8a only: Google
Play requires 64-bit, and every mid-range phone of the last several years is arm64.
Target SDK 36, the template default. Permissions: INTERNET (LAN/direct-IP play,
remote debugger and profiler) and VIBRATE (controller and touch haptics). JDK 21 is used
here. The Godot docs recommend 17 and say higher versions are supported.

## D-010 Toolchain locations
Android SDK at `~/.local/share/godot/android-sdk`, Godot 4.8's own default path (the one
its "Setup Android Build" uses), so no editor setting needs editing. Godot creates the
debug keystore itself (`~/.local/share/godot/keystores/debug.keystore`). Release signing
goes through the `GODOT_ANDROID_KEYSTORE_RELEASE_*` environment variables and is never
committed.

## D-011 Visual verification in the cloud container
Windowed runs use Xvfb plus lavapipe (software Vulkan) for the Mobile renderer, or Mesa
llvmpipe for GL Compatibility. Under lavapipe the Mobile renderer shades a
shadow-casting directional light about 3x too dark, while Forward+ on the same driver,
GL Compatibility, and Mobile without shadows are all correct. Shadow bias, shadow mode,
16-bit depth, filter quality and atlas size had no effect. It could be a lavapipe bug or
a real Mobile-renderer issue, and only a real phone can tell. Until then, lighting is
judged on the Compatibility renderer (`RENDERER=gl_compatibility tools/screenshot.sh`).

## D-012 Architecture for server authority (starting Milestone 1)
- `src/input/` turns any device (touch, controller, keyboard/mouse, bot) into one
  `PlayerInput` command per tick: move vector, look delta and button bits, with a tick number.
- `src/sim/` holds all authoritative state (movement, weapons, health, bomb, rounds), stepped
  only in `_physics_process`. Movement is a deterministic step function
  `(state, input, config) -> state` over a `CharacterBody3D`, so the client can
  re-simulate unacknowledged inputs when the server corrects it (reconciliation).
- `src/net/` defines a transport interface with two implementations: a loopback transport
  (offline vs bots: a local server and local client in one process, on the same code
  path) and ENet (`MultiplayerAPI`) for LAN, direct IP and the dedicated server.
- `src/presentation/` and `src/ui/` only read sim state and react to signals. They never
  write it.
- Bots implement the same input source interface as players.

## D-013 Performance budgets are data
`data/debug/perf_budget.tres` holds SPEC §2's budgets: 60 fps, 200 draw calls, 300k
triangles, 1 shadow-casting light. The script's defaults are zero, so a missing value is
obvious. Profiling tests in Milestone 9 will read the same resource.
