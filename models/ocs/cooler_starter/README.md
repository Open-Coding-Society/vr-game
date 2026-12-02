# cooler_starter: Intel stock CPU cooler, E97379 class (Starter tier, the classroom rig's cooler)

A round radial aluminium heatsink with a 92 mm fan in a black ring shroud, held by four push-pin legs on the LGA115x 75 × 75 mm hole pattern. It is generic: the hub sticker is a plain blue disc with illegible print and no Intel logo.

- **Files:**
  - `cooler_starter.glb` (visual only)
  - `cooler_starter.blend` (source)
  - `cooler_starter_basecolor.png`, `cooler_starter_normal.png`, `cooler_starter_orm.png` (1024²)
  - previews
  - `src_scripts/`; shared helpers are `tools/cooler_helpers.py` and `tools/simple_mats.py`
- **Scale:** real world, 1 unit = 1 m.
  - About 93 mm across the ring, 92 mm fan, about 47.5 mm tall above the contact face.
  - Fins 3–24.5 mm above the contact face, 87 mm across (Newegg / Galaxus listings).
  - The pin feet reach 7.0 mm below the contact face, which is the board top on board_starter.
- **Origin / snap point:** the center of the heatsink's contact face. glTF +Y is up, away from the CPU.
  - **To install:** put the root at `snap_cpu` of the board, moved up by the CPU height along the snap's +Y: cpu_starter is 4.4 mm.
  - **Apply thermal paste first** (game rule).
- **Nodes:** `cooler_starter` (root), with these pieces:
  - `_heatsink`, `_shroud`, `_fan`
  - `_fan_plug` (its own piece, parked beside the cooler)
- **Snap empties** (glTF mm):

  | Empty | Position | Use |
  |---|---|---|
  | `snap_contact` | (0, 0, 0), local +Y down | Contact face on the CPU IHS. |
  | `snap_fan_lead` | (32.6, 34.5, 32.6) | Where the fan wire leaves the shroud (cable start). |
  | `snap_fan_plug` | (60.0, 30.0, 0) | Mating face of the 4-pin plug; it plugs into the board's `snap_cpu_fan` along its −Y. |

- **Test-fitted:** on board_starter with cpu_starter and 2 × ram_starter, no intersections.
- **Tris:** 5,192.
- **Collision:** a box `cooler_starter-col` is kept in the `.blend` only.
- **Material:** one material (`cooler_starter`), PBR, ORM packed, single-sided, opaque.
- **References:**
  - Classroom photo of the real cooler on the rig.
  - Newegg E97379 product photos (`refs/`; look only).
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
