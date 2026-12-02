# tool_screwdriver: #2 Phillips screwdriver (PH2 x 100)

- **Files:**
  - `tool_screwdriver.glb` (visual only)
  - `tool_screwdriver.blend` (source)
  - `tool_screwdriver_basecolor.png`, `tool_screwdriver_normal.png`, `tool_screwdriver_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: 214 mm overall: 6 mm shaft, 100 mm blade, 32 mm handle (Wiha / Wera PH2 x 100 sizes).
- **Features:**
  - Chrome-vanadium shaft with a blunt PH2 star point (4 wings) in black oxide.
  - Hex bolster.
  - Two-tone handle: red hard shell, black soft grip with 6 flutes.
  - Origin is the tip point. The tool's local +Y (glTF) runs along the shaft toward the handle, so it drives a screw along local -Y.
- **Nodes:** `tool_screwdriver` (root), with these pieces:
  - `tool_screwdriver_blade`
  - `tool_screwdriver_handle`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_grip` | (0, 160.0, 0) | Handle centre, for the hand. |
| `snap_tip` | (0, 0, 0) | PH2 point (meets the screw head). |

- **Tris:** 1,092
- **Collision:** a `tool_screwdriver-col` box is kept in the `.blend` only.
- **Material:** one material (`tool_screwdriver`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No brands or logos. Sizes come from manufacturer catalogue data (Wiha / Wera, ESD strap and paste listings).
