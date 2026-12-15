# Progress

## Status: Milestone 1 built and tested. Waiting for your feel approval before Milestone 2.

### What works (verified by running, 2026-12-15)
- **Movement sim** (`src/sim/`). A deterministic per-tick step over a `CharacterBody3D`.
  It covers:
  - walk, sprint and tactical sprint (duration and recharge)
  - crouch, ADS speed by weapon class, high-acceleration strafing
  - slide with eased decay, cancels, cooldown, chained decay and recovery, steering
  - jump with a 1.0 m apex, repeated-jump height loss, buffer and coyote time
  - smooth stairs to 0.35 m, and automatic mantle to 1.4 m
  All values are in `data/movement/movement.tres`.
- **Input** (`src/input/`). Keyboard/mouse, controller and touch all produce one
  `PlayerInput` per tick.
  - Controller: hot-plugging, instant switching of glyphs and HUD, and the Default,
    Tactical and Bumper Jumper presets. It has separate H/V/ADS sensitivity, inner and
    outer deadzones, linear/standard/dynamic curves, a trigger threshold, and vibration
    with a toggle.
  - Touch: floating stick with push-up sprint lock, a look area, jump, crouch/slide and
    ADS buttons, and multi-touch.
  - Gyro has its own sensitivity, with Off, ADS-only and Always modes.
- **Camera and feedback.**
  - Hor+ 82° FOV, with an ADS zoom placeholder.
  - Slide dip, FOV pushes, smoothed stairs and a landing dip.
  - Rumble on a controller, and a placeholder slide sound.
- **Test course** (main scene). Labelled stations for every SPEC §3 case. The options
  menu works with touch, keys and pad, with visible focus.
- **Tests.** 164 tests pass headless in about 8 s (`tools/run_tests.sh`).
  - Every SPEC §3 number is measured by stepping the real sim (`tests/sim/`).
  - Devices are driven through real input events (`tests/input/`).
  - Also covered: camera, rumble, sound and help panel (`tests/presentation/`), and the
    course's geometry against the stance and jump limits it is labelled with
    (`tests/levels/`).
- **Render.** The course draws in 49 draw calls and 4.1k triangles (GL Compatibility),
  or 31 draw calls (Mobile), with 1 shadow-casting light. Screenshots were taken on both.
- **Android.** `tools/export_android.sh` builds a 27 MB debug APK, checked with
  `apksigner verify` (arm64-v8a, target SDK 36).

### Not verified / known problems
- **Nothing has run on a phone yet.** Still unchecked on a device:
  - frame rate
  - Mobile-renderer lighting (lavapipe draws it too dark, D-011)
  - touch HUD sizes on a real screen
  - gyro direction (D-024)
- **The loopback local server is not in yet** (D-028). The single local body is
  authoritative and fed only input commands. The loopback lands with the match loop in
  Milestone 3.
- **Deferred to later milestones:**
  - per-zoom sensitivity multiplier (needs optics: Milestones 2 and 4)
  - remapping screen, HUD editor and saved settings (Milestone 8)
  - combat buttons (added with the features they drive)
  - aim assist
- **All art and sound are placeholders**, listed in `docs/ASSETS_NEEDED.md`.
- Frame times from this container are software rendering (8–12 fps), not phone
  performance.

### Exact next step
1. You play the course: `docs/PLAYTEST.md` has the 5-minute list and the value to change
   for each thing you might dislike. Tell me what to change, or approve the feel.
2. After approval, Milestone 2:
   - MK4, H-5 and R700 weapons with recoil, hit zones and feedback
   - a firing range with a TTK readout
   - tests that measured TTK matches the table within one tick

### Resume in a fresh session
```bash
tools/bootstrap.sh && godot --headless --path . --import && tools/run_tests.sh
```
Remote: https://github.com/christopherrowley02-crypto/FPS-IDK (`main`).
