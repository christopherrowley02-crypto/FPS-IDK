# Character models go here

- **`models/`**: the rigged character models.
- **`animations/`**: any animations that come as separate files.

Names don't matter. I sort, import and wire up whatever lands here, and log each file
in `docs/ASSETS.md`.

## How to upload
On GitHub, open `assets/characters/models` (or `animations`), then **Add file › Upload
files**. The website takes files up to 25 MB each; zip a set if it is bigger, or tell me
and I'll set up Git LFS.

## What works best
- **Format:** `.glb` (textures embedded) or `.fbx`. From Blender, export as `.glb`;
  `.blend` files can't be imported here.
- **Rig:** any standard humanoid skeleton (Mixamo, Unreal mannequin, Rigify, Quaternius
  and so on). If every character shares one skeleton, every animation works on all of
  them.
- **Animations, rifle-holding if possible:**
  - Wanted: idle, walk, run/sprint, strafe left and right, walk backwards, crouch idle
    and crouch walk, jump/fall/land, fire, reload, a hit flinch and a death or two.
  - A slide is nice to have; otherwise I'll pose one from the crouch.
  - They can sit inside the model file, or come as separate files on the same skeleton
    (on Mixamo, download "without skin").
- **Size:** real-world scale (about 1.8 m tall), facing any direction; I'll fix it.
- **Budget:** about 10–20k triangles each, with 1K–2K textures. Up to 10 players share a
  300k-triangle budget on a phone.
- **How many:** up to six, one per operator:
  - Vesper (recon)
  - Anvil (anchor)
  - Rook (breacher)
  - Suture (medic)
  - Static (electronic warfare)
  - Haze (entry)

  Fewer is fine: I can make variants with gear and colour accents.

## Licence (required)
**This repository is public, so anyone can download what you upload here.** For each
file, tell me where it came from and its licence. A line in the upload's commit message
or a `SOURCES.txt` in this folder is enough.
- CC0 is ideal.
- Paid packs and "free for use in games" models (Mixamo, asset-store packs) usually
  forbid sharing the raw files publicly. For those, make the repository private first.
- No models taken from other games, including Call of Duty: Mobile.
