# tool_snips: flush cutters (Hakko CHP-170 class)

- **Files:**
  - `tool_snips.glb` (visual only)
  - `tool_snips.blend` (source)
  - `tool_snips_basecolor.png`, `tool_snips_normal.png`, `tool_snips_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: about 130 mm overall, 8-10 mm flush jaws.
- **Features:**
  - Two halves that cross at the pivot, so squeezing the handles closes the jaws.
  - Each half is its own piece (`tool_snips_half_a` / `_b`) with its origin on the pivot. Rotate about local Y (glTF) to open them. The default pose is closed.
  - S-bowed forged steel handles with round red dipped grips, a domed pivot boss, and a V leaf spring (its own piece; scale it as the handles open).
- **Nodes:** `tool_snips` (root), with these pieces:
  - `tool_snips_half_a`
  - `_half_b`
  - `_spring`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_grip` | (-80.0, 0, 0) | Handle centre. |
| `snap_jaw` | (10.0, 0, 0) | Jaw tip (where the cut happens). |

- **Tris:** 524
- **Collision:** a `tool_snips-col` box is kept in the `.blend` only.
- **Material:** one material (`tool_snips`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No brands or logos. Sizes come from manufacturer data (Hakko CHP-170, Brother PT-H110, standard 200 mm ties).
