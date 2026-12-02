# tool_paste_syringe: thermal paste syringe (MX-4 / NT-H1 4 g class)

- **Files:**
  - `tool_paste_syringe.glb` (visual only)
  - `tool_paste_syringe.blend` (source)
  - `tool_paste_syringe_basecolor.png`, `tool_paste_syringe_normal.png`, `tool_paste_syringe_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: about 102 mm long with the plunger, 10.4 mm barrel.
- **Features:**
  - Frosted barrel showing a grey paste column.
  - Finger flange.
  - White plunger (its own piece: push along local -Y to dispense).
  - Push-on grey cap (its own piece; remove it before use).
  - Origin is the nozzle tip.
- **Nodes:** `tool_paste_syringe` (root), with these pieces:
  - `tool_paste_syringe_barrel`
  - `_plunger`
  - `_cap`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_cap` | (0, 0, 0) | Cap seat, for re-capping. |
| `snap_grip` | (0, 45.0, 0) | Barrel centre. |
| `snap_tip` | (0, 0, 0) | Nozzle tip, where the paste comes out. |

- **Tris:** 712
- **Collision:** a `tool_paste_syringe-col` box is kept in the `.blend` only.
- **Material:** one material (`tool_paste_syringe`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No brands or logos. Sizes come from manufacturer catalogue data (Wiha / Wera, ESD strap and paste listings).
