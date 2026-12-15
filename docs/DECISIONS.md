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

## D-014 Movement is a deterministic step over a CharacterBody3D
`MovementSim.step(body, state, input, config, dt)` holds all movement rules.
`PlayerBody` (layer 2 "players", mask 1 "world") calls it once per physics tick with
one `PlayerInput`. That input carries absolute yaw and pitch, not deltas, so a replayed
or late command can't drift the view. Tests and client replay call
`PlayerBody.simulate()` many times in one frame, but only inside a physics frame:
Godot 4.8's `CharacterBody3D.move_and_slide()` takes the process-frame delta when
called outside one (checked in `scene/3d/physics/character_body_3d.cpp`), so
`simulate()` refuses to run there.

## D-015 Cylinder collider; support probe judged by contact position
A cylinder's flat bottom stands on step edges, where a capsule slides off them. Jolt
rounds the cylinder's bottom rim (convex radius ≈3 cm), so a body standing on an edge
reports a tilted (≈52°) contact. Godot calls that a wall and skips its floor snap, so the
body went airborne halfway down stairs. The sim therefore runs its own probes:
- **Ground probe.** After a grounded move it probes down up to the step height. Any
  contact no higher than 5 cm above the feet counts as support, whatever its normal.
- **Step-ups.** A ray just past the riser's contact point measures the step's top, and
  the feet are placed exactly on it.
- **Tolerance.** Heights compared against the 0.35 m and 1.4 m limits get 1 cm of
  tolerance, because measured heights include the physics safe margin.

## D-016 "High acceleration, no floaty drift" as numbers
Ground acceleration is 120 m/s² and deceleration 80 m/s². Tests require that full speed
is reached from rest, and a full stop is made from tactical sprint, each within 0.1 s.
At 100 m/s² a walk strafe reversal took exactly the 100 ms limit (6 ticks); 120 m/s²
gives 83 ms (5 ticks).

## D-017 Slide shape
- **Curve.** speed = end + (launch − end)·(1 − (t/T)^e): the slide holds its speed early,
  then eases down to the end speed. e was 2; it is 3.5 since your first playtest asked
  for a little more distance (D-030). The end speed is 2.6 m/s, the crouch speed, so the
  slide flows into a crouch walk.
- **Why not ease-out.** An ease-out curve (1 − t/T)² dropped below walk speed by 0.23 s,
  so a slide covered less ground than sprinting (2.5 m against 3.5 m). The chosen curve
  covers about 3.7 m (e = 2) or 4.05 m (e = 3.5).
- **Cancels.** A cancel keeps 85 % of the current slide speed. A jump cancel is a stand
  plus a normal jump.
- **Steering.** Limited to 70°/s (about 38° over a full slide).
- **After a natural end.** The player is crouched. If sprint is still held or locked,
  they stand and sprint again at once.
- **Low gaps.** Under a gap lower than crouch height the collider keeps the slide height
  and grows back once there is room.

## D-018 Crouch, sprint and buffers
- A crouch press while sprinting starts a slide. During the slide cooldown the press is
  held in the 100 ms buffer: it slides once the cooldown ends, or becomes a plain crouch
  when the buffer runs out.
- A crouch press while sprint is held blocks sprint until sprint is released, so a
  sprint lock never stands the player straight back up.
- Jump while crouched stands up; the next press jumps.
- Ending a tactical sprint early starts the full 4 s recharge.

## D-019 Time windows at 60 Hz
A window covers every tick whose age is within it:
- **Input buffer (100 ms).** 6 ticks.
- **Coyote time (80 ms).** 4 ticks; the 5th is 83 ms.
- **Slide cancel window (0.22 s).** The first cancel tick is tick 14 (0.233 s).
- **Buffered jump on landing.** Fires on the first tick that starts on the ground.

## D-020 Repeated jumps and mantle
- **Repeated jumps.** A jump within 0.6 s of landing is "repeated". Apexes go 1.0, 0.85,
  0.7 m, and the last factor repeats.
- **Mantle trigger.** The mantle is automatic: no dedicated button. It starts on a jump
  press while pushing forward at a ledge, or while falling against a ledge while pushing
  forward.
- **Mantle height and time.** The height counts from the last ground the player stood
  on. A mantle takes 0.28 s per metre (at least 0.18 s): a rise, then a move over the
  edge.

## D-021 Input layer shape
- **Sources and commands.** Each device fills an `InputSource` (held bits, latched taps,
  move, look). `LocalInputCollector` merges the sources into one `PlayerInput` per
  physics tick.
- **Merging.** Move comes from the strongest device; devices do not add up. A tap
  shorter than a tick is latched into the next command, so it is never lost.
- **Look.** Applied every frame, so the camera turns at display rate. The sim reads the
  same absolute yaw and pitch each tick.
- **Active device.** The `ActiveInput` autoload (`InputDeviceTracker`) tracks which
  device is in use, the active pad and its glyph family (name, or vendor id on desktop).
  The touch HUD hides while a controller or keyboard is in use, and the next touch
  brings it back.
- **Combat controls.** Fire, reload, swap, gadget, lethal, tactical and plant/defuse
  are added with the features they drive (Milestone 2 onwards). They are not shown as
  dead buttons now.

## D-022 Sprint per device
- **Keyboard.** Shift is hold-to-sprint. A second press within 0.3 s asks for tactical
  sprint.
- **Controller.** L3 is a click: sprint stays engaged until the stick is released or
  pulled back. A click while already sprinting asks for tactical sprint.
- **Touch.** Pushing the stick past the lock marker (1.5 radii up) engages hands-free
  sprint lock, which survives lifting the thumb and turns ADS off. Flicking into the
  marker again while sprinting asks for tactical sprint. Pulling the stick down
  releases the lock.
- **Re-engaging after a crouch.** When the player engages sprint again while SPRINT is
  still held (for example after a crouch blocked it, D-018), the collector sends one
  tick without SPRINT, so the sim sees a fresh press.

## D-023 Controller presets and settings
- **Presets.** Default (A jump, B crouch/slide), Tactical (crouch/slide on R3) and Bumper
  Jumper (jump on LB). Each preset also has L3 sprint and LT ADS. They are
  `ControllerLayout` resources (action → button or trigger), so remapping means editing
  one; the remapping screen comes with the settings menus in Milestone 8.
- **Look.** Horizontal 200°/s and vertical 150°/s at full deflection, ADS ×0.75.
- **Stick shaping.** Radial deadzones: move 0.12–0.95, look 0.10–0.95.
- **Curves.** Linear = 1:1, Standard = squared, Dynamic = smoothstep (the default).
- **Trigger and rumble.** Trigger threshold 0.2. Vibration on, at 0.7 strength.
- **Per-zoom multiplier.** Waits for optics with several zoom levels (Milestones 2 and 4).

## D-024 Gyro axes
Godot's Android layer rotates sensor values to the display rotation (checked in
`GodotInputHandler.java`, 4.8). In landscape the gyro therefore reports X = screen right
and Y = screen up, counter-clockwise positive, giving yaw rate = +Y and pitch rate = +X.
Gyro is off by default, with Always and ADS-only modes and its own sensitivity (1.4)
and ADS multiplier. The direction must still be confirmed on a real phone.
`input_devices/sensors/enable_gyroscope` is on.

## D-025 First-person camera
- **FOV.** 82° horizontal on a 16:9 screen, inside SPEC §9's 70–100 range. The camera
  keeps its height (Hor+), so wider phones see more at the sides, never less. The FOV
  setting arrives with the settings menus in Milestone 8.
- **Placement.** The camera is `top_level` and placed every rendered frame from the
  body's interpolated transform, with yaw and pitch read from the input collector. Look
  therefore turns at the display rate, and movement is smooth at 60 Hz ticks.
- **Smoothing.** Eye height blends between stances at 14/s, and drops into a slide at
  20/s (the slide's "short camera dip"). Stair steps are smoothed at 16/s, so a 0.35 m
  step never jumps the view.
- **FOV pushes.** Slide +7°, tactical sprint +5°, sprint +2°, blending at 9/s.
- **ADS.** ADS narrows the FOV to ×0.8 over 0.18 s. This is a stand-in: weapons bring
  their own zoom and ADS time in Milestone 2.
- **Landing dip.** Landings faster than 4 m/s dip the eye by 0.012 m per m/s, at most
  9 cm, recovering at 9/s. An ordinary jump dips about 3 cm; a jump onto a box does not.
- All values are in `data/camera/camera.tres`.

## D-026 Movement feedback
- **Rumble.** The pad rumbles only while a controller is the device in use and
  vibration is on. It is scaled by the player's strength setting (0.7). Effects are
  landings above 5 m/s, slide start, mantle and tactical sprint start. Values are in
  `data/feedback/rumble.tres`.
- **Slide sound.** A placeholder scrape made by `tools/gen_placeholder_audio.gd` (CC0,
  fixed seed). It starts on the slide's first tick and fades out over 80 ms when the
  slide ends.

## D-027 Test course
- **Construction.** The course is built at load by `CourseBuilder` from boxes. All boxes
  of one material are merged into one mesh, giving 4 meshes in total. The collision
  shapes sit on one static body. The layout numbers (positions, step and ledge heights,
  gap widths) are course content, not balance.
- **Labels from the config.** The "too high" labels read `max_step_height` and
  `mantle_max_height` from the movement config, so they stay true if those values change.
- **Stations.**
  - Speed lane: a mark every 5 m.
  - Stairs: 0.15 / 0.25 / 0.35 / 0.45 m.
  - Ledges: 0.9 / 1.2 / 1.4 / 1.6 / 2.0 m.
  - Crouch tunnel: 1.5 m.
  - Slide-only gap: 1.1 m.
  - Jump gaps on 1 m platforms: 2.5 / 3.5 / 4.5 m (walk / sprint / tactical sprint).
  - 25° ramp.
  - Strafe pillars.
  Tests check that the tunnels fit exactly the stances they are labelled for, and that
  each gap can be crossed by the move its label names.
- **Measured cost.** 49 draw calls and 4.1k triangles under GL Compatibility; 31 draw
  calls under Mobile (lavapipe).
- **Options menu.** Tab, Start or the ≡ button opens it. It cycles ADS weapon class,
  controller preset, look curve and gyro mode, toggles invert Y, and has "Back to start".
  Choices last for the run only; saved settings come with the Milestone 8 menus. While
  it is open the player's input is suspended, so keys and sticks drive only the menu.

## D-028 Offline play before the loopback server exists
In Milestone 1 the local `PlayerBody` is the authoritative simulation. It is fed only
`PlayerInput` commands through an `InputProvider`, never device state. The loopback
transport is the local server and client in one process (D-012). It arrives with the
match loop in Milestone 3, where the round, bomb and bot state first need a server.
Putting it in place is a transport change on the same commands: the client keeps
predicting with the same `MovementSim.step`, and the server replays the same commands.

## D-029 Key names in prompts
On Windows, macOS, X11 and Wayland, prompts show the key's label in the user's own
keyboard layout (`DisplayServer.keyboard_get_label_from_physical`). Elsewhere (Android
with a keyboard, headless) they show the US QWERTY name, because that method is only
implemented on those display servers (4.8 class reference).

## D-030 Longer slide (first playtest)
You asked for a little more slide distance. The SPEC §3 start values (8.5 m/s launch,
0.55 s duration) stay as they are. The decay exponent goes from 2.0 to 3.5, so the slide
holds its launch speed longer before easing out. Measured on flat ground, the distance
grows from 3.69 m to 4.05 m (+10%). The step to crouch speed at the end stays small:
the last slide tick is at 3.05 m/s.

## D-031 Saved settings and the settings menu (asked for after the first playtest)
- **Storage.** The `Settings` autoload (`UserSettings`) holds the live input settings,
  the controller bindings and three touch HUD layout slots. It writes
  `user://settings.cfg` (a `ConfigFile`) after every change.
- **Loading.** Values of the wrong type are ignored. Incomplete bindings keep the
  preset. Touch buttons missing from a saved layout (new ones in later milestones) get
  their default place.
- **Tests.** The test runner switches the autoload to memory only and resets it before
  every test, so tests never touch a real settings file.
- **Shared objects.** The player's input collector, rumble and touch HUD use the saved
  objects themselves, so a change applies at once with no restart.
- **The menu.** Settings has three tabs:
  - Controller: preset and press-to-bind.
  - Touch: layout slot, edit, reset.
  - Look: response curve, gyro, invert Y, vibration.
  It opens from the course menu (≡ / Tab / Start).
- **Navigation.** Every row is a button, so d-pad and A work everywhere. LB / RB switch
  tabs; B, Circle or Esc goes back. While any menu is open the player's input is
  suspended and the touch HUD hides.
- **Ahead of schedule.** SPEC §11 puts menus, settings and the HUD editor in
  Milestone 8. You asked for remapping and the HUD editor now, so they are built now on
  the same code the Milestone 8 menus will use.

## D-032 Controller remapping rules
- **Starting point.** Start from a preset, then press an action row and then the button
  or trigger you want for it.
- **No unbound actions.** An input already used by another action swaps the two, so
  every action always stays bound.
- **Reserved.** Start (and Guide) is reserved for menus and cancels a binding. Pressing
  a trigger past 60% picks that trigger. Sticks are ignored while binding, so they
  cannot move menu focus.
- **Naming.** Bindings that match a preset show its name; anything else shows "Custom".

## D-033 Touch HUD editor
- **Editing.** Drag any button or the move stick (with a finger or the mouse). The size
  slider resizes the selected control: buttons 0.04–0.14, stick 0.07–0.18, as fractions
  of the screen height. The opacity slider fades the whole HUD (0.15–1.0).
- **Moving the stick.** Dragging the stick moves the whole zone where a thumb starts
  it; the zone is drawn as an outline.
- **Saving.** Work happens on a copy. Save stores it into the slot, Cancel discards it,
  and Reset starts again from the default layout.
- **Safe area.** Positions stay inside the screen's safe area, as fractions of it, so a
  layout survives any phone shape.
- **No controller editing.** The editor is touch and mouse only (dragging has no
  controller equivalent). A pad can still reach Save and Cancel.

## D-034 Touch button icons
Jump, crouch/slide, ADS and the sprint-lock marker draw SVG icons
(`assets/ui/touch/*.svg`, made for this project, CC0) instead of text. A button without
an icon falls back to its name. Swapping the art means replacing the SVG files.
