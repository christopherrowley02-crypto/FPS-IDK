# Progress

## Status: Milestone 2 built and tested (gate passed), plus the sensitivity controls. Waiting for your playtest before Milestone 3.

### What works (verified by running, 2026-12-15)
- **Milestone 1** (movement, input, camera, test course) as reported. Since then,
  added at your request:
  - a longer slide (D-030)
  - saved settings and controller remapping (D-031, D-032)
  - the touch HUD editor (D-033) and touch icons (D-034)
  - sensitivity controls in Settings › Look (D-048): 1–100 horizontal and vertical
    scales per device, ADS and scope-zoom percents, swipe and stick acceleration
    (off by default), deadzone and trigger sliders. The settings panel now fills the
    screen, and the debug overlay steps aside while it is open (D-049).
- **Weapons sim** (`src/sim/weapons/`, `src/sim/combat/`).
  - Weapons: MK4 Carbine, H-5 and R700 Long, with all values in `data/weapons/`.
  - Firing: fire rate on 60 Hz ticks (D-036), magazines and reserves, tactical and
    empty reloads with cancel after the magazine is in, swaps and swap-cancel,
    sprint/slide-to-fire, ADS time and zoom.
  - Accuracy: hip spread, ADS sway, and seeded recoil patterns with recovery.
  - Hits: server-side hitscan from the eye with a muzzle check, head/torso/limb zones,
    damage drop-off, wood and sheet-metal penetration, 100 HP with no regeneration.
  - `tools/ttk_table.sh` prints the full TTK table.
- **Input.** Fire, ADS, reload and swap work on keyboard/mouse, controller and touch.
  Touch has three fire modes and an optional left fire button. Saved bindings from
  Milestone 1 get the new actions (D-041).
- **Presentation.**
  - View model: procedural sway, bob, strafe tilt, landing dip, recoil springs, and
    sprint, tactical, slide, reload and lowered poses. ADS lines up the sights. Muzzle
    flash; the gun pulls back near walls. The R700 has a scope overlay.
  - The camera shows the recoil and sway aim point, so the screen centre is where the
    next shot goes (D-037).
  - Effects: pooled tracers, bullet holes and puffs per surface.
  - Sound: layered shots (close, tail, distant) with stereo/3D positioning; bolt,
    magazine, raise and dry-fire sounds; hit, headshot and kill cues; a damage sound.
  - Rumble per shot and when hurt.
  - HUD: dynamic reticle, hit markers, directional damage indicator, health, ammo
    (D-046).
- **Firing range** (main scene, D-045).
  - Distance lane either side of every drop-off; cover lane (wood, metal, concrete).
  - A moving target, the muzzle-check wall, and a return-fire sentry.
  - Targets reset; the TTK readout compares each kill with the table.
- **Tests: 253 pass headless in about 16 s.**
  - **Milestone 2 gate:** every weapon, bracket and zone in the TTK table is measured
    by shooting a dummy with the real simulation. The measured tick count equals the
    table's (`tests/sim/test_weapon_ttk.gd`), so it is within one tick.
  - The range has its own tests: the readout matches the table, cover, the muzzle
    wall, resets, return fire and the render budget.
- **Render** (range, GL Compatibility, 1600x720):
  - about 85–105 draw calls of 200, including the debug overlay
  - 23–24k triangles of 300k
  - 1 shadow-casting light
  - screenshots taken for hip, ADS, scope, firing, sprint, cover, return fire and 16:9

### Not verified / known problems
- **Nothing has run on a phone yet.** Frame rate, Mobile lighting (D-011), touch HUD
  sizes and gyro direction are all still unchecked on a device.
- **All guns, sounds and bodies are placeholders**, listed in `docs/ASSETS_NEEDED.md`:
  - box-built guns
  - synthesised sounds
  - box dummies, with no animation
- **The loopback local server arrives with Milestone 3** (D-028).
- **Exit warning.** A rare engine warning at exit, when quitting mid-sound (D-047).
- **Saved look speeds from before the 1–100 scales are not carried over.** Anyone who
  changed a speed in the earlier test build starts at the new defaults (D-048).

### Exact next step
Wait for your playtest of Milestone 2 and the sensitivity settings
(`docs/PLAYTEST.md`). Milestone 3 (loopback server, then ENet) starts only when you say.

### Resume in a fresh session
```bash
tools/bootstrap.sh && godot --headless --path . --import && tools/run_tests.sh
```
Remote: https://github.com/christopherrowley02-crypto/FPS-IDK (`main`).
