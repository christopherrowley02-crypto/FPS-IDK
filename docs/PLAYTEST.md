# Playtest checklists

Feel is yours to judge (SPEC §12). Each milestone that needs a feel check has a
5-minute run and, for each thing you might dislike, the exact value to change.

## Milestone 1: movement, camera, input (test course)

### How to run it
- **Phone:** install `zero-bravo-blackout-debug.apk` (allow installs from unknown
  sources, or `adb install -r zero-bravo-blackout-debug.apk`). Hold the phone in
  landscape.
- **Desktop:** `godot --path .` from the repo root. Click the window to capture the
  mouse, and press Esc to release it.
- **Controller:** plug it in or pair it at any time. The prompts and HUD switch the moment
  you touch it.
- **Menu:** ≡ (top right), Tab or Start. It changes ADS weapon class, controller preset,
  look curve, gyro, invert Y, and has "Back to start". The debug overlay (F3, or hold
  the top-centre of the screen) shows speed, state and timers.

### The 5 minutes
1. **Speed lane, 1 min.** You start facing it, with a mark every 5 m.
   - Walk, sprint, then double-tap sprint for a tactical sprint. On touch, push the stick
     past ▲ and flick it again; on a controller, click L3 and click again.
   - Stop dead. Strafe left-right fast.
   - Ask yourself: do starts and stops feel instant, or slippery? Does tactical sprint
     feel different enough from sprint?
2. **Slides, 1 min.** Sprint, then crouch.
   - Slide straight, then steer a little.
   - Cancel with jump and with crouch.
   - Chain three slides quickly: each one should be shorter.
   - Ask yourself: is the dip, FOV push and sound right? Is the slide too long, too short
     or too floaty?
3. **Stairs and ledges, 1 min.** These are left and right of the lane.
   - Walk up and down every flight. The 0.45 m flight needs jumps.
   - Jump at each ledge: 1.4 m should climb, 1.6 m should not.
   - Ask yourself: is the camera smooth on stairs? Do mantles feel quick and dependable?
4. **Tunnels and gaps, 1 min.**
   - Crouch through the 1.5 m tunnel.
   - Slide under the 1.1 m gap.
   - Jump the 2.5 / 3.5 / 4.5 m gaps with walk / sprint / tactical sprint.
   - Ask yourself: do jumps feel the right height and length? Does landing feel heavy
     enough, or too heavy?
5. **Aim and devices, 1 min.** At the pillars:
   - ADS-strafe while you cycle the weapon class in the menu.
   - Try each controller preset and look curve. Turn gyro on (Always / ADS only) and
     check that tilting turns the view the right way.
   - Ask yourself: is look speed right on touch, stick and gyro? Do sticks feel twitchy
     at the centre?

Values marked **(SPEC)** are SPEC §3 start values. If you change one, say so and I will
update the test that holds it (`tests/sim/test_movement_config.gd`).

### If you dislike… change this
| If it feels… | File | Value (now) | Direction |
|---|---|---|---|
| Starts/stops slippery or drifty | `data/movement/movement.tres` | `ground_acceleration` (120), `ground_deceleration` (80) | Up = snappier. Too low and the strafe-reversal test (≤ 100 ms, SPEC) fails; 100 was exactly at the limit |
| Too much air control / too little | `movement.tres` | `air_acceleration` (14) | Up = more steering in the air |
| Jumps floaty / too fast | `movement.tres` | `gravity` (20) | Up = quicker, snappier jumps. Apex height stays 1.0 m |
| Jump too high / low | `movement.tres` | `jump_apex_height` (1.0, SPEC) | metres |
| Repeated jumps punished too much / too little | `movement.tres` | `jump_chain_height_factors` (1, 0.85, 0.7), `jump_chain_window` (0.6 s) | Factors nearer 1 = gentler |
| Walk / sprint / tactical too slow or fast | `movement.tres` | `walk_speed` 4.8, `sprint_speed` 6.4, `tactical_sprint_speed` 7.4 (SPEC) | m/s |
| Tactical sprint too short / recharge too long | `movement.tres` | `tactical_sprint_duration` 2.0, `tactical_sprint_recharge` 4.0 (SPEC) | seconds |
| Sprint drops when strafing a bit | `movement.tres` | `sprint_max_input_angle_deg` (50) | Up = sprint at wider stick angles |
| Slide too long / short | `movement.tres` | `slide_duration` 0.55 (SPEC), `slide_launch_speed` 8.5 (SPEC) | |
| Slide loses speed too early / too late | `movement.tres` | `slide_decay_exponent` (3.5; was 2.0) | Up = holds speed longer then drops harder; 1 = steady fade |
| Slide ends too slow / fast | `movement.tres` | `slide_end_speed` (2.6) | m/s at the end |
| Slide steering too stiff / loose | `movement.tres` | `slide_steer_rate_deg` (70) | °/s |
| Slide cancel keeps too little speed | `movement.tres` | `slide_cancel_speed_keep` (0.85) | 0–1 |
| Can't cancel a slide early enough | `movement.tres` | `slide_cancel_window` (0.22, SPEC) | seconds |
| Chained slides too punishing | `movement.tres` | `slide_chain_factors` (1, 0.85, 0.7), `slide_chain_reset_time` (1.5) | |
| Mantle too slow / fast | `movement.tres` | `mantle_seconds_per_meter` (0.28), `mantle_min_duration` (0.18) | Down = faster |
| Mantle misses ledges you meant to climb | `movement.tres` | `mantle_reach` (0.45) | Up = grabs from further away |
| Jump press too early is ignored / coyote too strict | `movement.tres` | `input_buffer_time` 0.1, `coyote_time` 0.08 (SPEC) | seconds |
| FOV too narrow / wide | `data/camera/camera.tres` | `fov_16_9_deg` (82) | 70–100 |
| Slide / sprint FOV push too strong | `camera.tres` | `slide_fov_add_deg` 7, `tactical_fov_add_deg` 5, `sprint_fov_add_deg` 2, `fov_blend_rate` 9 | Down = subtler; blend up = faster |
| Crouch/slide camera drop too sudden / slow | `camera.tres` | `stance_eye_rate` 14, `slide_eye_rate` 20 | Up = faster |
| Stairs make the view bob | `camera.tres` | `step_smooth_rate` (16) | Down = smoother but laggier |
| Landing dip too strong / weak | `camera.tres` | `landing_dip_per_speed` 0.012, `landing_max_dip` 0.09, `landing_min_speed` 4, `landing_recover_rate` 9 | |
| ADS zoom too much / slow | `camera.tres` | `ads_fov_scale` 0.8, `ads_transition_time` 0.18 | Placeholder until weapons (Milestone 2) |
| Mouse look speed | `data/input/input_settings.tres` | `mouse_degrees_per_pixel` (0.07), `mouse_ads_multiplier` (0.85) | |
| Touch look speed | `input_settings.tres` | `touch_degrees_per_screen_height` (140), `touch_ads_multiplier` (0.7) | ° turned by a full-height swipe |
| Stick look speed | `input_settings.tres` | `stick_yaw_speed_deg` 200, `stick_pitch_speed_deg` 150, `controller_ads_multiplier` 0.75 | °/s at full tilt |
| Stick twitchy / sluggish at centre | `input_settings.tres` | `look_curve` (2 = Dynamic; 0 Linear, 1 Standard) | Also in the menu |
| Stick drift / dead centre too big | `input_settings.tres` | `move_inner_deadzone` 0.12, `look_inner_deadzone` 0.10, outer 0.95 | |
| Gyro speed / direction | `input_settings.tres` | `gyro_sensitivity` (1.4), `gyro_ads_multiplier` (0.9), `gyro_mode` (0 off) | If tilting turns the wrong way, tell me (D-024) |
| Double-tap for tactical too strict | `input_settings.tres` | `double_tap_window` (0.3) | seconds |
| Rumble too strong / weak | `input_settings.tres` | `vibration_strength` (0.7), `vibration_enabled` | Per effect: `data/feedback/rumble.tres` |
| Touch stick too small / big | `data/input/touch_layout.tres` | `stick_radius` (0.11 of screen height) | |
| Sprint lock too easy / hard to hit | `touch_layout.tres` | `sprint_lock_distance` (1.5 radii), `sprint_unlock_pull` (0.4) | |
| Touch buttons in the wrong place | `touch_layout.tres` | `buttons`: (x, y, radius) as screen fractions | |
| Slide sound fade | `src/presentation/player/local_player.tscn`, Audio node | `fade_out_time` (0.08) | seconds |
