# tool_crimper: RJ45 / RJ11 modular crimp tool (HT-568R class)

- **Files:**
  - `tool_crimper.glb` (visual only)
  - `tool_crimper.blend` (source)
  - `tool_crimper_basecolor.png`, `tool_crimper_normal.png`, `tool_crimper_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/net_helpers.py`, `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: about 210 mm.
- **Features:**
  - Pivot at the nose, so squeezing the handles drives the moving jaw's punch teeth up into the nests.
  - Fixed jaw and upper handle are `_head`; moving jaw and lower handle are `_handle`. Both rotate about local Z (glTF) at `snap_pivot`.
  - Real 20 mm-deep nests: 8P (11.9 x 8.4), 6P and 4P.
  - Strip / cut blades at the back of the jaw.
  - Red bowed grips.
- **Nodes:** `tool_crimper` (root), with these pieces:
  - `_head`
  - `_handle`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_crimp_8p` | (16.0, 14.2, 11.0) | 8P nest mouth: drop `cable_ethernet`'s plug here (local +Y out, latch up, away from the punch). |
| `snap_grip` | (-100.0, 0, 0) | Handle centre. |
| `snap_pivot` | (60.0, 10.0, 0) | Nose pivot pin. |

- **Tris:** 728
- **Collision:** a `tool_crimper-col` box is kept in the `.blend` only.
- **Material:** one material (`tool_crimper`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No brands or logos. Sizes come from manufacturer data (UNI-T UT33, HT-568R and similar).
