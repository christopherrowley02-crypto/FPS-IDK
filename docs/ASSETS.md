# Asset log

Every third-party or generated asset in the project, with source and license.
Placeholders are marked as such. None of the current content is final art.

| Path | What | Source | License | Status |
|---|---|---|---|---|
| `icon.svg` | App and launcher icon (fuse ring) | Made for this project | Project-owned | Placeholder |
| `src/levels/render_check/render_check.tscn` | Floor, 20 ft container boxes, 1.8 m reference capsule, procedural sky | Godot built-in primitive meshes and `ProceduralSkyMaterial`, no external files | n/a | Placeholder (renderer and scale check only) |
| `src/debug/debug_overlay.tscn` font | Monospace text | `SystemFont`, which uses the device's own fonts (DejaVu Sans Mono, Roboto Mono, Droid Sans Mono or a fallback). Nothing is bundled | Device fonts, not redistributed | Final for a debug tool |
| `assets/audio/placeholder/slide.wav` | Slide scrape, 0.6 s, 22 kHz mono | Synthesised by `tools/gen_placeholder_audio.gd` (filtered noise, fixed seed) | CC0 (made for this project) | Placeholder |
| `src/levels/test_course/` geometry | Grey-box boxes, stairs, ramp, 1 m grid texture | Built at load by `course_builder.gd` from boxes and an `Image` drawn in code; no external files | Project-owned | Placeholder (test course only) |
| `src/input/touch/touch_controls.gd` art | Touch stick and button circles | Drawn with `CanvasItem` draw calls | Project-owned | Placeholder |
| `assets/ui/touch/{jump,crouch,ads,sprint_lock}.svg` | Touch button icons | Made for this project (hand-written SVG) | CC0 | Placeholder |
| `src/ui/hud/button_glyph.gd` art | Controller prompts (Xbox letters, PlayStation shapes, generic dots, labelled pills) | Drawn with `CanvasItem` draw calls | Project-owned | Placeholder |
| UI text | Course labels, menus, help panel | Godot's built-in default font, Open Sans SemiBold, compiled into the engine (`ThemeDB.fallback_font`); no project file | OFL-1.1 (part of the engine, per Godot's COPYRIGHT.txt), not a project asset | Placeholder |

No third-party packs have been downloaded yet.
