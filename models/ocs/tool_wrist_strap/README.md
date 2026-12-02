# tool_wrist_strap: anti-static (ESD) wrist strap

- **Files:**
  - `tool_wrist_strap.glb` (visual only)
  - `tool_wrist_strap.blend` (source)
  - `tool_wrist_strap_basecolor.png`, `tool_wrist_strap_normal.png`, `tool_wrist_strap_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: band loop 58 mm inner diameter x 25 mm wide; coiled cord (22 turns, retracted); 50 mm alligator clip.
- **Features:**
  - Blue woven elastic band.
  - 20 mm nickel dome stud with the cord socket.
  - Black coiled cord with a straight lead.
  - Red-booted alligator clip.
  - The clip's jaws are separate pieces, `_jaw_upper` and `_jaw_lower`, pivoting about their local Y at the hinge, so the game can open and close them. They have rear squeeze levers and teeth.
  - Origin is the band centre.
- **Nodes:** `tool_wrist_strap` (root), with these pieces:
  - `tool_wrist_strap_band`
  - `_stud`
  - `_cord`
  - `_clip_boot`
  - `_jaw_upper`
  - `_jaw_lower`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_clip` | (207.9, 0, 0) | Jaw tips: clamp onto bare metal (the case / frame). |
| `snap_wrist` | (0, 0, 0) | Band centre (the wrist), local +Y along the forearm. |

- **Tris:** 2,566
- **Collision:** a `tool_wrist_strap-col` box is kept in the `.blend` only.
- **Material:** one material (`tool_wrist_strap`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No brands or logos. Sizes come from manufacturer catalogue data (Wiha / Wera, ESD strap and paste listings).
