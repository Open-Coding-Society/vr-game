# shipping_box: PC shipping box and packing foam

- **Files:**
  - `shipping_box.glb` (visual only)
  - `shipping_box.blend` (source)
  - `shipping_box_basecolor.png`, `shipping_box_normal.png`, `shipping_box_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Use:** parts list section 7, "PC shipping box and packing foam". Act 1 "Unbox the PC". It holds `pc_tower`.
- **Build:**
  - A kraft corrugated carton with a lighter inner face, no print. Inside 290 x 523 x 553 mm, 5 mm board, outside 300 x 533 x 563 mm (568 mm with the flaps closed).
  - Four top flaps, each its own piece. The short ones lie under the long ones; the long ones have a hinge lip along the wall top.
  - Two black EPE foam end caps, each its own piece, with 25 mm pockets sized to the real `pc_tower` bounds (glass panel, mesh front, slot rail) plus about 1.5 mm. The caps have 2 mm clearance to the walls so they lift out cleanly.
  - The tower stands upright with its front toward glTF +Z.
  - Fit test (Dec 1): `pc_tower` on `snap_tower` doesn't overlap the box or the foam.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the floor, at the centre of the box.
- **Pieces:** `shipping_box_body`, `shipping_box_flap_1..4`, `shipping_box_foam_bottom`, `shipping_box_foam_top`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_tower` | (0, 40, 0) | Put `pc_tower`'s root here; it stands on the bottom foam pocket floor. |
| `snap_flap_1` / `_2` | (∓150, 563, 0) | Long flap hinges, along the side top edges. A positive rotation about local X opens the flap outward (about 100–120°). |
| `snap_flap_3` / `_4` | (0, 558, ±266.5) | Short flap hinges, front and back. A positive rotation about local X opens them outward. Open these after the long flaps. |
| `snap_foam_bottom` | (0, 100, 0) | Grab point for the bottom foam cap, once the tower is out. |
| `snap_foam_top` | (0, 558, 0) | Lift the top foam cap out by this point to reach the tower. |

- **Unboxing order:** open the long flaps, then the short flaps, lift `foam_top`, then lift `pc_tower` out.
- **Tris:** 204
- **Collision:** build the carton body's collider from 5 boxes (floor and 4 walls), not one convex hull, or the foam and tower can't go inside.
