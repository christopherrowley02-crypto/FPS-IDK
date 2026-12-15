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
| Test-course surfaces (flat colours + 1 m grid) | `src/levels/test_course/course_builder.gd` | Nothing needed: the test course stays grey-box on purpose | n/a | No |
| Font (Godot default) | all UI | A legible condensed sans with Latin + numbers, OFL licence | Google Fonts (OFL, not CC0: needs your OK) | Later: your OK on an OFL font |
