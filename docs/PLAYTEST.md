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
| Look speed, any device | Settings › Look in the game, saved per player | Defaults in `data/input/input_settings.tres`, see *Sensitivity* below | |
| Stick twitchy / sluggish at centre | `input_settings.tres` | `look_curve` (2 = Dynamic; 0 Linear, 1 Standard) | Also in the menu |
| Stick drift / dead centre too big | Settings › Look › Controller | `move_inner_deadzone` 0.12, `look_inner_deadzone` 0.10, outer 0.95 | Also in the menu |
| Gyro direction | Settings › Look › Gyro | `gyro_mode` (0 off) | If tilting turns the wrong way, tell me (D-024) |
| Double-tap for tactical too strict | `input_settings.tres` | `double_tap_window` (0.3) | seconds |
| Rumble too strong / weak | `input_settings.tres` | `vibration_strength` (0.7), `vibration_enabled` | Per effect: `data/feedback/rumble.tres` |
| Touch stick too small / big | `data/input/touch_layout.tres` | `stick_radius` (0.11 of screen height) | |
| Sprint lock too easy / hard to hit | `touch_layout.tres` | `sprint_lock_distance` (1.5 radii), `sprint_unlock_pull` (0.4) | |
| Touch buttons in the wrong place | `touch_layout.tres` | `buttons`: (x, y, radius) as screen fractions | |
| Slide sound fade | `src/presentation/player/local_player.tscn`, Audio node | `fade_out_time` (0.08) | seconds |

## Milestone 2: weapons, hit feedback, firing range

### How to run it
- The game now opens in the **firing range**. The menu (≡, Tab or Start) has:
  - weapon 1 and weapon 2 (MK4 Carbine, H-5, R700 Long)
  - Return fire on/off, Reset targets
  - Go to the movement course, Settings, Back to start
- **Fire, aim and reload on each device:**
  - Keyboard and mouse: left mouse fires, right mouse aims, R reloads, Q or the wheel
    swaps.
  - Controller: the preset's triggers, X/□ to reload, Y/△ to swap.
  - Touch: the fire button on the right (drag it to look), ADS, and reload and swap
    along the bottom edge, left of fire. In Settings › Touch, choose the fire mode (manual, ADS-on-fire or
    auto-fire) and turn on the left fire button.
- **The TTK readout** (top centre) shows each kill:
  - time from first hit to kill, in ms and ticks
  - shots and hits per zone
  - whether it matches the table, which is shown under it for the gun in hand

### The 5 minutes
1. **MK4, 1 min.** Start at the 10 m dummy, then the 45 m one.
   - Aim and hold the trigger for a whole magazine at the far wall, and watch the
     pattern (up, then a sway left and right). Then tap-fire.
   - Kill the 10 m dummy with 4 body shots. The readout should say "matches the table"
     (233 ms, 14 ticks).
   - Ask yourself: does the recoil feel learnable? Is aiming down sights fast enough?
2. **H-5, 1 min.** Use the 15 m and 20 m dummies (the drop-off is at 18 m).
   - The kill takes 4 shots at 15 m and 5 at 20 m.
   - Hip-fire while strafing at 5 m.
   - Ask yourself: does it feel faster to handle than the MK4?
3. **R700, 1 min.**
   - Scope the 80 m dummy and hit it in the body: one shot. Then hit a leg: two shots.
   - Notice the bolt between shots, and switch to your other gun mid-bolt.
   - Try a quick-scope at 10 m.
   - Ask yourself: is the scope-in (0.45 s) too slow or too fast?
4. **Cover and the muzzle wall, 1 min.**
   - Shoot the dummies through the wood panel (70% damage) and the metal panel (60%).
     Concrete stops everything.
   - Stand on the yellow mark just behind the low wall right of the start, and fire at
     the dummy beyond it. Fire from the hip, which hits the wall, then aim, which
     clears it.
5. **Feedback, 1 min.**
   - Track the moving target (4.8 m/s).
   - Turn Return fire on: you take damage from a sentry 42 m away. The red arc shows
     where it is. Go down, then press Back to start.
   - Listen for distinct body, head and kill sounds, and check the bullet holes and
     puffs on each surface.
   - Watch the gun's sway, bob, sprint pose and slide tilt, and the tactical and empty
     reloads.

### If you dislike… change this
| What | File | Value now |
|---|---|---|
| Recoil too strong or weak (MK4) | `data/weapons/mk4.tres` | `recoil_pattern` (degrees per shot, x = right, y = up), `recoil_random` (0.06, 0.05) |
| Recoil comes back too fast or slow | `data/weapons/mk4.tres` / `h5.tres` | `recoil_recovery_delay` 0.1 s, `recoil_recovery_rate` 15 °/s |
| Aiming down sights too slow | `data/weapons/*.tres` | `ads_time`: MK4 0.25, H-5 0.2, R700 0.45 s |
| Zoom when aimed | `data/weapons/*.tres` | `ads_zoom`: MK4 1.3, H-5 1.2, R700 4.0 |
| Hip fire too wide or tight | `data/weapons/*.tres` | `hip_spread`: MK4 3.0°, H-5 2.0°, R700 7.0°; extra when moving `hip_spread_moving` (MK4 1.5°) |
| Scope sway (R700) | `data/weapons/r700.tres` | `ads_sway` 0.25° |
| Reload too long | `data/weapons/*.tres` | MK4 `tactical_reload_time` 2.0 / `empty_reload_time` 2.6 s; H-5 1.8 / 2.3; R700 2.8 / 3.4 |
| Firing too slow out of sprint | `data/weapons/*.tres` | MK4 `sprint_to_fire_time` 0.2 s, `tactical_sprint_to_fire_time` 0.3 s, `slide_to_fire_time` 0.12 s |
| Gun too big, close or off to the side | `data/weapons/visuals/mk4.tres` (h5, r700) | `hip_position` (0.15, -0.165, -0.36) m |
| Gun kicks too much on screen | `data/weapons/visuals/*.tres` | MK4 `kick_back` 0.9, `kick_pitch` 60, `kick_yaw` 25, `kick_roll` 40; `ads_kick_scale` 0.45 |
| Screen rolls on each shot | `data/weapons/visuals/*.tres` | `camera_roll_deg` 0.35 (MK4) |
| Gun sways too much when turning | `data/presentation/view_model.tres` | `look_sway_per_dps` 0.012, `look_sway_max_deg` 4.0 |
| Gun bob or tilt when moving | `data/presentation/view_model.tres` | `bob_amount` (0.012, 0.01) m, `strafe_tilt_deg` 3.0 |
| Sprint pose | `data/presentation/view_model.tres` | `sprint_position` (-0.03, -0.03, 0.03), `sprint_rotation_deg` (-10, 25, 8) |
| Muzzle flash | `data/weapons/visuals/*.tres`, `view_model.tres` | `flash_size` 0.14 m (MK4), `flash_time` 0.045 s |
| Hit marker size or time | `data/presentation/hud.tres` | `hit_size` 0.016, `hit_time` 0.3 s, `kill_scale` 1.5 |
| Damage arc stays too long | `data/presentation/hud.tres` | `damage_time` 1.6 s, `damage_flash_alpha` 0.45 |
| Gun too loud or quiet | `data/presentation/combat_audio.tres` | `shot_volume_db` -2, `tail_volume_db` -8, `hit_volume_db` -3 |
| Shot rumble (controller) | `data/weapons/visuals/*.tres` | `shot_rumble` (0.25, 0.1, 0.05) = weak motor, strong motor, seconds |
| Targets stand up too soon | `data/levels/firing_range.tres` | `target_reset_time` 3.0 s |
| Return fire too easy or hard | `data/levels/firing_range.tres` | `sentry_aim_error_deg` 1.2, `sentry_reaction_time` 0.6 s, `sentry_burst_time` 0.4 s, `sentry_pause_time` 1.6 s |

## Sensitivity settings (Settings › Look)

Every look speed is a 1–100 scale: **50 is the base speed and every 25 steps doubles
it** (75 = 2×, 25 = ½×, 100 = 4×, 1 ≈ ¼×). Horizontal and vertical are separate. ADS is
a percent of your hip speed. Zoom is a second percent for the optic in hand: iron
sights and red dots below 2× use "Iron sights", scopes from 2× up use "Scopes". Every
change is saved and applies at once; the section for your device comes first.

### The 2 minutes
1. **Touch.** Set Horizontal to 75 and turn: a swipe should turn twice as far. Set it
   back to 50. Turn Swipe acceleration up to 50: slow drags should feel the same,
   fast flicks should turn further. Set it back to Off if you prefer raw.
2. **Controller.** Set Look acceleration to 50, then hold the right stick fully
   sideways: the turn speeds up over the ramp time (0.4 s). Partial tilts never
   speed up. Raise the look inner deadzone until any stick drift stops.
3. **Aiming.** Scope the R700 and drag: with Scopes at 33% it turns a third as fast as
   iron sights at the same ADS percent.

### Defaults and what 50 means
| Setting | Default (`data/input/input_settings.tres`) | 50 means (`data/input/look_tuning.tres`) |
|---|---|---|
| Mouse H / V / ADS | `mouse_sens_h` 50, `mouse_sens_v` 50, `mouse_ads` 85% | `mouse_degrees_per_pixel` 0.07 °/px |
| Touch H / V / ADS | `touch_sens_h` 50, `touch_sens_v` 50, `touch_ads` 70% | `touch_degrees_per_screen_height` 140° per full-height swipe |
| Swipe acceleration | `touch_acceleration` 0 (off) | at 100, a swipe at `touch_accel_full_speed` 3 screen heights/s turns `touch_accel_max_boost` 1.0 extra = 2× |
| Stick H / V / ADS | `stick_sens_h` 50 (200 °/s), `stick_sens_v` 40 (152 °/s), `stick_ads` 75% | `stick_degrees_per_second` 200 °/s at full tilt |
| Stick acceleration | `stick_acceleration` 0 (off), `stick_accel_ramp_time` 0.4 s | starts past `stick_accel_threshold` 0.9 tilt; at 100 adds `stick_accel_max_boost` 1.0 = 2× yaw |
| Gyro H / V / ADS | `gyro_sens_h` 50, `gyro_sens_v` 50, `gyro_ads` 90% | `gyro_multiplier` 1.4 (degrees of view per degree of tilt) |
| Zoom | `zoom_low` 100%, `zoom_high` 33% | scopes start at `high_zoom_from` 2.0× |
| Scale shape | | `scale_base` 50, `steps_per_doubling` 25 |

To change a default for everyone, edit `input_settings.tres`. To change what a given
number means (say, make 50 slower for every player), edit `look_tuning.tres`. Players'
saved choices are kept either way, since they store the 1–100 numbers.

## Hit impact and zoom
### The 2 minutes
1. **Impact.** In the range, hip-fire a burst into the 10 m dummy, then the cover
   panels and the floor.
   - Check that each hit marker punches in, and that the dummy rocks back and
     topples away from you.
   - Check the spray out of the back of the dummy and the thud.
   - Check the dust and chips off concrete and wood, and the sparks off the metal
     panel.
2. **Zoom.** Aim in and out with the MK4 a few times, then the R700.
   - The MK4 should swing up on a small arc, seat with a click and a tiny settle,
     and the view should snap in a touch.
   - The R700 should dim as the rifle reaches your eye, then the lens opens out.

### If you dislike… change this
| What | File | Value now |
|---|---|---|
| Hit marker pop too big or long | `data/presentation/hud.tres` | `hit_pop_scale` 1.6, `hit_pop_time` 0.08 s, `kill_spin_deg` 45 |
| Bodies jolt too much or too little | `data/presentation/effects.tres` | `flinch_push` 1.6, `flinch_lean_deg` 140, `flinch_head_lean_scale` 1.6; caps `flinch_max_push` 0.04 m, `flinch_max_lean_deg` 3.5 |
| Bodies fall too slowly or fast | `data/presentation/effects.tres` | `fall_time` 0.42 s, `fall_bounce` 0.06, `fall_bounce_time` 0.18 s |
| Body-hit spray too much or too little | `data/presentation/effects.tres` | `body_mist` (amount 14, size 0.1, `end_scale` 3), `body_drops` (amount 8), `head_burst_scale` 1.6, flesh `puff_color` |
| Surface hits too subtle or loud | `data/presentation/effects.tres` | `dust`, `debris`, `sparks` and `impact_flash` (amount, size, speed, lifetime); per-surface `puff_color` and `debris_color` |
| Gun arc too swoopy or flat | `data/presentation/view_model.tres` | `ads_arc_position` (-0.012, -0.022, 0.018) m, `ads_arc_rotation_deg` (-3, 2, 10) |
| Settle too bouncy or not felt | `data/presentation/view_model.tres` | `ads_settle_kick` (0, -0.05, 0.16), `ads_settle_kick_rotation_deg` (-28, 0, -10); spring `spring_stiffness` / `spring_damping` (shared with recoil) |
| Zoom snap too strong (or off) | `data/camera/camera.tres` | `ads_zoom_punch` 0.025 (0 = off), `ads_zoom_punch_rate` 12 |
| Aim sounds too loud | `data/presentation/combat_audio.tres` | `ads_volume_db` -9 |
| Scope-in too slow or abrupt | `data/weapons/visuals/r700.tres` `scope_from_aim` 0.6; `data/presentation/hud.tres` | `scope_blink_alpha` 0.85, `scope_blink_share` 0.45, `scope_open_scale` 0.72, `scope_open_share` 0.6, `scope_edge_width` 0.12, `scope_edge_alpha` 0.55 |
