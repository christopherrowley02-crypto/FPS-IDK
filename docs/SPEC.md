# Build: a 5v5 Search & Destroy mobile FPS in Godot

You are the lead gameplay engineer on this game. Read this whole file before writing anything. Save it unchanged as `docs/SPEC.md`; it is the source of truth for every later session.

## 1. The game

A first-person, 5v5, Search & Destroy-only mobile shooter for Android (iOS later). The benchmark for responsiveness, polish and readability is Call of Duty: Mobile. It differs in three ways:

1. **Faster, more realistic time to kill.** Most automatic weapons kill in about 185-300 ms inside their ideal range. Positioning and first shot matter.
2. **Grounded operators.** Each has one gadget and one passive, all plausible present-day equipment. No ultimates, magic or wallhacks. Gadgets create openings; guns get the kills.
3. **Fluid movement.** Quick slides, slide cancels and sharp strafing are real skills that win fights.

**When goals conflict, the priority is:** input feel > stable frame rate > gunfight fairness and readability > visuals > amount of content. One superb map and ten superb guns beat five maps and forty mediocre guns.

**Out of scope. Do not build or stub:** other game modes, respawns, battle royale, killstreaks, microtransactions, loot boxes, battle pass, accounts, chat.

## 2. Technical ground rules

- **Engine:** Godot 4.8 stable, or the newest stable 4.x installed. Run `godot --version` first. Your training may predate this version, so check the official docs or class reference for any API you are unsure of. Never guess at an API.
- **Language:** statically typed GDScript. Treat untyped declarations as errors.
- **Physics:** Jolt. **Simulation:** fixed 60 Hz tick, with render interpolation.
- **Renderer:** Mobile. Keep materials compatible with the Compatibility renderer as a low-end fallback.
- **Performance target:** steady 60 fps on a mid-range Android phone, with an uncapped/120 fps option. Starting budgets per frame: at most 200 draw calls, 300k visible triangles, one real-time shadow-casting light. Use baked lightmaps, LODs, occlusion culling, and pooled tracers, decals, casings and particles. Precompile shaders behind the loading screen so the first shot never hitches.
- **Data-driven:** weapons, attachments, operators, movement and match rules are custom `Resource` files. No balance number lives in a script.
- **Structure:** small single-purpose nodes and components, signals for decoupling, and autoloads only for truly global services. Keep simulation separate from presentation (camera, viewmodel, audio, UI).
- **Networking is in the architecture from day one.** The server is authoritative over movement, hits, health, bomb and rounds. Clients send inputs. Offline play against bots runs through the same path as a local server, so online play never needs a rewrite.

## 3. Movement

Build this first and tune it hardest. Starting values, all in `movement.tres`:

| Parameter | Start value |
|---|---|
| Walk / sprint / tactical sprint | 4.8 / 6.4 / 7.4 m/s |
| Tactical sprint duration / recharge | 2.0 s / 4.0 s |
| ADS strafe by weapon class | 2.8-3.9 m/s |
| Full left-to-right strafe reversal | at most 100 ms |
| Slide launch speed / duration | 8.5 m/s / 0.55 s, eased decay |
| Slide cancel window opens | 0.22 s into the slide |
| Slide cooldown | 0.6 s |
| Jump apex | 1.0 m |

- **Quick slide:** crouch while sprinting slides at once, with a short camera dip, slight FOV push, and sound. The player can steer slightly, aim and fire during it. Jump or crouch cancels into a stand with speed partly kept.
- **No infinite momentum.** Chained slides lose launch speed each time (100%, 85%, 70%) and recover after 1.5 s without sliding.
- **Strafing:** high ground acceleration and friction for crisp reversals with no floaty drift. Strafing must be able to make a tracking opponent miss without removing the shooter's own accuracy.
- **Jump accuracy:** airborne hip-fire spread and ADS sway increase sharply. Repeated jumps lose height.
- **Forgiveness:** 100 ms input buffer for jump, slide and reload; 80 ms coyote time; smooth stairs up to 0.35 m; automatic mantle up to 1.4 m.
- Sprint-to-fire, slide-to-fire and ADS time are weapon stats, so handling builds have real value.

## 4. Gunplay

- 100 HP. No passive health regeneration within a round.
- Server-side hitscan from the camera, with a check that the muzzle is not blocked by cover. Snipers may use fast projectiles.
- Torso is 1.0x, limbs 0.9x. Head is 1.5x, or 2.0x for the marksman rifle.
- Recoil is a learnable pattern plus slight randomness. ADS fire is accurate to the sight; difficulty comes from recoil, not hidden bloom. Hip-fire uses spread.
- Thin wood and sheet metal can be penetrated at reduced damage, set by surface material.
- Tactical and empty reloads have separate timings. Reloads can be cancelled after the magazine is inserted. Swap-cancelling works.

### Launch arsenal

Base behavior on the real counterpart: fire rate, caliber, capacity, weight, sound and recoil character. In game, use the fictional names and no manufacturer names or logos.

| In-game name | Based on | Class | RPM | Torso damage close | Shots | Ideal TTK |
|---|---|---|---|---|---|---|
| MK4 Carbine | M4A1 | AR | 800 | 28 | 4 | 225 ms |
| K-47 | AK-47 | AR | 600 | 34 | 3 | 200 ms (300 ms at range) |
| A7 Bullpup | Steyr AUG | AR | 720 | 28 | 4 | 250 ms |
| H-5 | MP5 | SMG | 800 | 26 | 4 | 225 ms (300 ms at range) |
| PDW-7 | MP7 | SMG | 950 | 21 | 5 | 253 ms |
| M9 SAW | M249 | LMG | 800 | 28 | 4 | 225 ms |
| SR-110 | SR-25 | Marksman | 300 semi | 55 | 2 | 200 ms |
| R700 Long | Remington 700 | Sniper | bolt | 120 | 1 torso or head | - |
| M590 Pump | Mossberg 590 | Shotgun | pump | 9 x 14 pellets | 1 inside 6 m | - |
| G17 | Glock 17 | Pistol | 400 semi | 26 | 4 | 450 ms |

TTK is `(shots - 1) * 60000 / RPM`. Balance weapons of similar TTK with recoil, ADS time, mobility, range and reload. Write a script that prints the full TTK table for every weapon, range and build, and run it after every balance change.

## 5. Gunsmith (attachments)

- Nine slots: Muzzle, Barrel, Optic, Stock, Rear Grip, Underbarrel, Laser, Ammunition, Perk. Equip at most **five**. At least three options per slot where the weapon supports it.
- **Every attachment has real upsides and real downsides.** No strictly better choice in any slot.
- Attachments are modifier resources (additive, then multiplicative) applied to base stats. No per-attachment code in the weapon script.
- Attachments may change TTK by at most one shot, and only at specific ranges.
- Attachments show on the model through sockets. Optics are usable, with correct sight alignment and distinct reticles. Suppressors change sound, flash and minimap visibility.
- UI: rotating weapon preview, tap a slot to focus the camera on it, live before/after stat bars with exact numbers, green/red deltas, five saved loadouts per weapon, and a button to test the build in the firing range.

## 6. Operators

One of each operator per team. Gadget charges reset each round. No gadget deals lethal damage alone, and each has an audible or visible tell and a counter.

| Operator | Role | Gadget | Passive | Counter |
|---|---|---|---|---|
| Vesper | Recon | Throwable sensor; pings enemies who **move** within 8 m for 4 s | Enemy footsteps slightly clearer | Stand still, or shoot it |
| Anvil | Anchor | Deployable waist-high ballistic shield | Less flinch while crouched | Flank it, or use explosives |
| Rook | Breacher | Wall or door charge; opens marked soft surfaces | Faster mantle | Hear the 1 s fuse |
| Suture | Medic | Injector; restores 40 HP over 3 s to self or ally, 2 charges | Faster interaction with dropped bomb | Push during the heal |
| Static | Electronic warfare | Jammer; disables gadgets and minimap within 10 m for 8 s | Sees enemy electronics through thin cover within 6 m | Destroy it, or wait it out |
| Haze | Entry | Two fast-blooming smoke canisters | Shorter flash duration | Hold angles, or spam the smoke |

Every player also picks one lethal and one tactical from a small shared pool (frag, semtex, flash, stun).

Each operator needs a distinct silhouette and color accent that can be recognized at 30 m on a phone. Teams must remain distinguishable for colorblind players.

## 7. Search & Destroy rules

- 5v5, one life per round, two bomb sites, one bomb carried by an attacker. It drops on death and any attacker can pick it up.
- First to **6** rounds. Swap sides after round 5. At 5-5, play one deciding round.
- Prep phase 8 s (movement locked, loadout and operator changes allowed). Round 90 s. Plant 5 s. Fuse 45 s. Defuse 5 s. Releasing or being killed resets progress.
- **Attackers win** if the bomb detonates or all defenders die.
- **Defenders win** if the bomb is defused, time expires with no completed plant, or all attackers die **before** a plant. If all attackers die after a plant, defenders must still defuse.
- Resolve simultaneous events in a documented, deterministic order and cover each with a test.
- Dead players spectate living teammates only. Add a killcam only after everything else is solid.
- Beeps accelerate as the fuse runs down. Plant and defuse make audible noise that enemies can hear.
- Include round-end banner, MVP, clutch callouts ("1v3"), scoreboard and match summary.

## 8. Controls

**Touch:** floating left move stick with push-up sprint lock; right-side look area; buttons for fire (right, optional left), ADS, jump, crouch/slide, reload, swap, gadget, lethal, tactical and a contextual plant/defuse button. All buttons can be moved, resized and faded in a HUD editor with saved layouts. Multi-touch must allow move + look + fire + slide together. Offer manual fire, ADS-on-fire and optional simple auto-fire, plus gyro aiming with its own sensitivity.

**Controller (first-class, not an afterthought):**
- Xbox, PlayStation and generic Bluetooth pads; hot-plugging mid-match; instant prompt-glyph switching; touch HUD hides automatically.
- Full remapping plus presets: Default, Tactical (crouch/slide on right stick) and Bumper Jumper.
- Separate horizontal, vertical and ADS sensitivity; per-zoom multiplier; inner and outer deadzones; linear, standard and dynamic response curves; trigger threshold; vibration with a toggle.
- Every menu, including gunsmith, is fully navigable by controller with visible focus.

**Aim assist:** slowdown and light rotational assist, each tuned separately for touch and controller, off for mouse. It never works through smoke or walls, and never snaps. Provide an on/off setting and a debug overlay that draws the assist zones.

Keyboard and mouse must work too, for fast desktop testing.

## 9. Map, art, audio and feel

- **One map:** a compact, original container-port/customs facility. Three lanes, two bomb sites, a mid that matters, 2-3 entrances per site, varied sightlines, some soft walls for Rook, and no spawn-to-spawn sightlines. Attackers reach a site in 12-15 s; defenders set up 3-5 s sooner. Grey-box and playtest with bots before any art pass.
- Do not copy any Call of Duty map, name, logo, UI art or sound.
- **Art direction:** clean, grounded, near-future military. Strong value contrast between characters and background. Golden-hour key light with cool shadows.
- **Assets:** use CC0 or clearly game-licensed packs and log every one, with source and license, in `docs/ASSETS.md`. If you cannot download something, build a clean, correctly scaled placeholder behind the same scene interface, and list in `docs/ASSETS_NEEDED.md` exactly what I should get, where, and which path to drop it in. Swapping art must need no code changes. Never claim placeholder art is final.
- **Viewmodel:** procedural sway, bob, strafe tilt, landing dip, recoil springs, sprint pose, slide cant and smooth ADS alignment, layered over authored animations where available.
- **Hit feedback:** hitmarker and sound within one frame of confirmation, distinct headshot and kill cues, directional damage indicator, surface-based impacts.
- **Audio:** layered shots (close, tail, distant), surface footsteps, occlusion and stereo positioning that let a player locate an enemy with earbuds.
- Add screen shake, motion effects and FOV (70-100 horizontal) settings.

## 10. Bots and multiplayer

- **Bots** fill empty slots. They use the player's input interface, never cheat on vision or health, and have reaction time, tracking error, recoil control and hearing as difficulty settings. They attack, defend, rotate, plant, defuse, trade, use gadgets and retrieve the bomb. Three difficulties.
- **Multiplayer:** Godot high-level multiplayer over ENet. Client-side prediction with server reconciliation, interpolation for remote players, and lag-compensated hits with rewind capped at 200 ms. Ship LAN/direct-IP and a headless dedicated-server build. Matchmaking comes later, behind an interface.
- Server validates fire rate, ammo, speed, range and gadget charges.

## 11. Milestones

Work in order. **Finish one, pass its gate, commit, then stop and report.** Do not start the next until I say so.

| # | Build | Gate |
|---|---|---|
| 0 | Project, folders, `CLAUDE.md`, test runner, Android export preset, debug overlay | Runs on desktop; tests run headless; APK builds, or exact missing setup steps are listed |
| 1 | Movement, camera and all three input types in a test course | Automated tests confirm every number in section 3; I approve the feel |
| 2 | MK4, H-5 and R700 with recoil, hit zones, feedback and firing range with TTK readout | Measured TTK matches the table within one tick |
| 3 | Full S&D loop on the grey-box map with simple bots | 20 bot-only matches finish headless with no errors or stuck rounds; every win condition is tested |
| 4 | Remaining weapons and full gunsmith | No attachment breaks TTK limits; loadouts persist |
| 5 | All six operators and equipment | Each gadget and its counter are tested |
| 6 | Smarter bots | Bots win through objectives as well as kills; neither side wins over 60% of 100 bot matches |
| 7 | Networking hardening, dedicated server | Playable at a simulated 120 ms ping and 2% loss; no desync in a full match |
| 8 | Art, audio, menus, HUD editor, settings | Screenshots reviewed on phone aspect ratios with safe areas respected |
| 9 | Optimization and device polish | Budgets met; profiler results from a real phone recorded |

## 12. How to work

- **Start:** read the repo and this spec, check the tools available, then give me a short plan for Milestone 0 and your three biggest technical risks. Ask only questions that truly block you; otherwise choose sensibly and log it in `docs/DECISIONS.md`. Then begin.
- **`CLAUDE.md`:** keep it under 100 lines: run/test/export commands, conventions, architecture map, and a pointer to `docs/SPEC.md`.
- **Continuity:** after each milestone or at any stopping point, update `docs/PROGRESS.md` with what works, what is broken and the exact next step, so a fresh session can resume.
- **Verify by running.** After each meaningful change, run the project and tests and read the output. For anything visual, capture screenshots from a windowed run and look at them. If you cannot run or measure something, say so plainly. Never report something as working because the code looks right.
- **Fix causes, not symptoms.** Do not weaken a test, swallow an error or hard-code a result to pass a gate.
- **No fake features.** No TODO stubs, dead buttons or "simplified for now" code presented as finished.
- **Commit** small working steps. Keep the main branch runnable.
- **Feel is mine to judge.** At the end of Milestones 1, 2 and 5, give me a 5-minute playtest checklist and the exact resource values to change for each thing I might dislike.
- **Report format:** what now works, how to try it, measured results against the gate, known problems, what you need from me.

Begin with Milestone 0.
