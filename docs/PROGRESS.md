# Progress

## Status: Milestone 0 done. Waiting for approval before Milestone 1.

### What works (verified by running, 2026-12-15)
- **Project:** Godot 4.8 stable, Mobile renderer with GL Compatibility fallback, Jolt,
  60 Hz tick with physics interpolation, untyped declarations are compile errors.
- **Tests:** `tools/run_tests.sh` runs 45 tests headless in about 5 s and exits 0. The
  runner fails a test on any logged engine or script error, a timeout, or no assertions.
  This was checked with a deliberately failing test file, which reported all four kinds.
- **Desktop run:** the main scene (render check) runs windowed on the Mobile/Vulkan path
  (lavapipe) and on GL Compatibility (llvmpipe), with no errors.
- **Debug overlay:** FPS, frame ms, max frame, 1% low, measured tick (60 Hz), physics
  interpolation, draw calls, triangles and shadow lights against the budget resource
  (red when over), RAM/VRAM, renderer/driver/GPU, net role and build. F3 and
  touch-hold toggles are covered by integration tests that send real input events.
- **Android:** `tools/export_android.sh` builds a signed debug APK of about 27 MB
  (arm64-v8a, `com.projectfuse.game`, target SDK 36) with dev folders excluded.
  Checked with `apksigner verify` and `aapt2 dump badging`.

### Not verified / known problems
- **The APK has never run on a device.** This container has no phone and no KVM, so
  no emulator either. First on-device check: install it, confirm the render-check
  scene and overlay appear in landscape and fill the screen, note the FPS, and see
  whether the sunlit floor looks bright (like the Compatibility screenshot) or dark.
- **Mobile renderer under lavapipe:** a shadowed sun renders about 3x too dark
  (DECISIONS D-011). Unknown whether this is lavapipe-only; the phone check above
  answers it.
- **Compatibility renderer under llvmpipe:** faint concentric ripples on the large
  floor plane. Cosmetic, in a placeholder scene. Re-check on a phone.
- Frame-time figures from this container are software rendering (9-20 fps) and say
  nothing about phone performance.
- **The project has no git remote yet.** Work exists only in this container plus the
  bundle file sent in chat. It needs a GitHub repository to push to.

### Exact next step
Milestone 1 (movement, camera, three input types, test course), once approved:
1. `data/movement/movement.tres` + `MovementConfig` resource with every SPEC §3 number.
2. `src/input/`: `PlayerInput` command and keyboard/mouse, touch and controller sources.
3. `src/sim/movement/`: deterministic per-tick movement step on `CharacterBody3D`
   (walk, sprint, tactical sprint, slide with chained decay, cancels, jump with
   coyote time and buffer, stairs, mantle).
4. Tests that measure each SPEC §3 number by stepping the sim headless.
5. Test course scene, first-person camera (D-005) and a playtest checklist.

### Resume in a fresh session
```bash
tools/bootstrap.sh && godot --headless --path . --import && tools/run_tests.sh
```
