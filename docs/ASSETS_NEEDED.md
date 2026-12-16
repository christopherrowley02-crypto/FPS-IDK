# Placeholders and assets needed

Every placeholder in the build, what should replace it, and where it can come from.
"Needs you" means I could not get it myself. Swapping any of these in needs no code
changes: replace the file at the path given (same name and format) or tell me the new
path. Nothing listed here is final art.

| Placeholder | Where | Wanted | Likely source (CC0 only) | Needs you? |
|---|---|---|---|---|
| Slide scrape sound (synthesised noise) | `assets/audio/placeholder/slide.wav`, used by `local_player.tscn` → Audio | A 0.5–0.8 s cloth-and-grit slide on concrete, mono WAV or OGG, peak around -3 dB | freesound.org with the licence filter set to Creative Commons 0 | Optional: send one you like, or I pick one in the audio pass |
| Touch button icons (simple line SVGs) | `assets/ui/touch/*.svg`, set in `touch_controls.tscn` | Polished icons for jump, crouch/slide, ADS, sprint lock (and later fire, reload, swap, gadgets); white on transparent SVG | Kenney (kenney.nl, everything CC0) or made for the project | No, art pass (Milestone 8) |
| Touch stick and button rings (drawn shapes) | `src/input/touch/touch_controls.gd` `draw_button` / `draw_stick` | Stick base, knob and button ring art | Kenney (CC0) or made for the project | No, art pass (Milestone 8) |
| Controller prompts (drawn shapes) | `src/ui/hud/button_glyph.gd` | Xbox, PlayStation and generic button prompt icons | Kenney "Input Prompts" (CC0) | No, art pass (Milestone 8) |
| Test-course surfaces (flat colours + 1 m grid) | `src/levels/shared/course_builder.gd` | Nothing needed: the test course stays grey-box on purpose | n/a | No |
| Font (Godot default) | all UI | A legible condensed sans with Latin + numbers, OFL licence | Google Fonts (OFL, not CC0: needs your OK) | Later: your OK on an OFL font |
| Gun models (box-built) | `assets/weapons/placeholder/{mk4,h5,r700}.tscn`, chosen in `data/weapons/visuals/*.tres` (`view_scene`) | First-person models with the same node names: `Sight` (eye point), `Muzzle` and `Magazine`; under 8k triangles each | Made for the project, or CC0 kits (Quaternius, Kenney) adapted to the fictional designs. No real-gun logos or markings | Art pass. Swapping needs only the scene path |
| Gunshot, tail and distant layers (synthesised) | `assets/audio/placeholder/shot_*.wav`, `shot_tail.wav`, `shot_distant.wav` | Recorded close shots with the real counterpart's character (SPEC §4), tails and distant layers, mono WAV 44.1 kHz | freesound.org with the CC0 filter, or Sonniss GDC bundles (royalty-free, needs your OK) | Optional: send ones you like, or I pick them in the audio pass |
| Handling and hit sounds (synthesised) | `assets/audio/placeholder/{bolt,mag_out,mag_in,dry_fire,weapon_raise,hit_*,damage_taken}.wav` | Bolt, magazine and raise Foley; clean hit-marker ticks | freesound.org (CC0) | No, audio pass |
| Impact sounds (synthesised) | `assets/audio/placeholder/impact_*.wav` | Bullet hits on concrete, wood, metal and bodies, 2–3 variations each | freesound.org (CC0) | No, audio pass |
| Aim-in and aim-out sounds (synthesised) | `assets/audio/placeholder/ads_in.wav`, `ads_out.wav` | Weapon raised to the eye and lowered: cloth, sling and a light metal seat | freesound.org (CC0) | No, audio pass |
| Muzzle flash, holes, tracers, impact bursts (gradient quads) | `src/presentation/effects/effect_meshes.gd` and `particle_burst.gd`, styles in `data/presentation/effects.tres` | Flash, dust, chip, spark and body-hit sprite sheets, and decals per surface | Kenney Particle Pack (CC0) | No, art pass |
| Range dummies and sentry (boxes) | `src/presentation/effects/humanoid_proxy.gd` | Rigged humanoid characters with rifle animations, one per operator. Specs in `assets/characters/README.md` | You are supplying these: drop them in `assets/characters/models/` (and `animations/`) | **Yes: you are adding them** |
| Range grey-box | `src/levels/firing_range/firing_range.gd` | Nothing needed: a practice range can stay grey-box | n/a | No |
