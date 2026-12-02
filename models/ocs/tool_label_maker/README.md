# tool_label_maker: handheld label printer (Brother P-touch PT-H110 class), used for labelling in the classroom

- **Files:**
  - `tool_label_maker.glb` (visual only)
  - `tool_label_maker.blend` (source)
  - `tool_label_maker_basecolor.png`, `tool_label_maker_normal.png`, `tool_label_maker_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: 110 x 204 x 57 mm.
- **Features:**
  - Lying flat with the keypad facing up.
  - Light grey body with a navy face plate.
  - QWERTY rubber keypad with no legible text, plus power and print keys.
  - LCD window on a raised tape-bay head.
  - Cutter lever and tape exit slot at the top end.
  - `tool_label_maker_label` is a separate 12 x 60 mm blank label the game can spawn and stick onto parts.
- **Nodes:** `tool_label_maker` (root), with these pieces:
  - `tool_label_maker_body`
  - `_keys`
  - `_label`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_grip` | (0, 15.0, 52.0) | Hand grip. |
| `snap_label_exit` | (0, 21.0, -102.5) | Tape exit slot; local +Y points the way the label comes out. |

- **Tris:** 1,872
- **Collision:** a `tool_label_maker-col` box is kept in the `.blend` only.
- **Material:** one material (`tool_label_maker`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No brands or logos. Sizes come from manufacturer data (Hakko CHP-170, Brother PT-H110, standard 200 mm ties).
